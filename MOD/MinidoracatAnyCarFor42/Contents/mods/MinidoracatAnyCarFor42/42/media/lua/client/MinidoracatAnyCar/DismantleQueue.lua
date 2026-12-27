-- 一台接一台拆：每台都排原版的單台拆車動作，伺服器照舊逐台重新檢查。
-- 做完一台、車真的不見了，才檢查並排下一台；車的問題（有人上車、有東西、沒權限）略過那台，玩家的問題（走動、死亡、噴燈用完）整串停。
require "MinidoracatAnyCar/Menu"
require "MinidoracatAnyCar/DerustMenu" -- D.walkToCar

local D = MinidoracatAnyCar

D.QUEUE_MAX = 5
local SETTLE, WAIT, GRACE = 500, 5000, 1000 -- 車不見後停多久再接下一台；做完後最多等結果多久；動作沒開始就離開佇列時等多久（毫秒）
local SECONDS = 22 -- 每台估計秒數（實測平均 21.8～22.6，含走路）
local BURN = 14    -- 其中動手拆的秒數（金工 5 級）；完好車這一段要乘沙盒的拆解時間倍率
local ALMOST = 0.9 -- 多人時伺服器比進度條早一點做完：進度到這裡以後才停下或車才不見，算伺服器給的結果

local function gone(vehicle)
    return vehicle:isRemovedFromWorld() or getVehicleById(vehicle:getId()) ~= vehicle -- 編號會給別的車重用
end

function D.carSeconds(wreck) return wreck and SECONDS or SECONDS + BURN * (D.sandbox("DismantleTimeMult", 1) - 1) end

-- 這台現在不能拆的原因（距離不算：會走過去）。items：玩家選它時看到的件數
function D.queueBlocked(playerObj, vehicle, items)
    local why = D.blocked(playerObj, vehicle, items)
    if why and why ~= "far" then return why end
    if gone(vehicle) then return "gone" end
    if D.towed(vehicle) then return "towing" end
    if not D.vmAllows(playerObj, vehicle, "MANAGE") then return "permission" end
    return nil
end

local step

local function finish(job, why)
    job.ended = why
    if job.tick then Events.OnTick.Remove(job.tick) end
    job.tick = nil
    if job.onEnd then job.onEnd(job) end
end

local function result(job, entry, what)
    if job.tick then Events.OnTick.Remove(job.tick) end
    job.tick = nil
    entry.result = what
    if what == "done" then job.done = job.done + 1
    else job.skipped[#job.skipped + 1] = entry end
    if job.cancel then return finish(job, "interrupted") end
    step(job)
end

-- 玩家自己要停：走動、按取消、瞄準、被打到
local function stopping(playerObj)
    return playerObj:pressedMovement(false) or playerObj:pressedCancelAction() or playerObj:isAiming() or playerObj:hasHitReaction()
        or playerObj:getVehicle() ~= nil
end

-- 撤掉為這台排的動作（走過去、換裝備、拆）。玩家排在前面的事不動，照樣做完；正在做的就是這幾個時照原版整串取消
local function withdraw(playerObj, own)
    local queue = ISTimedActionQueue.getTimedActionQueue(playerObj)
    local first = queue.queue[1]
    if first and own[first] then return ISTimedActionQueue.clear(playerObj) end
    for action in pairs(own) do queue:removeFromQueue(action) end
end

-- 等這台的動作離開佇列，判斷是做完、走不到、條件變了、伺服器拒絕，還是整串被打斷
local function watch(job, entry, action)
    local playerObj, vehicle = job.playerObj, entry.vehicle
    local queue = ISTimedActionQueue.getTimedActionQueue(playerObj)
    local perform, performed, leftAt, goneAt = action.perform, false, nil, nil
    action.perform = function(self)
        performed = true
        return perform(self)
    end
    local stop = action.stop
    action.stop = function(self) -- 伺服器拒絕時引擎也只呼叫 stop：站著不動卻停下來才算拒絕
        job.cancel = job.cancel or stopping(playerObj) or playerObj:isPlayerMoving()
        return stop(self)
    end
    job.tick = function()
        local now = getTimestampMs()
        if playerObj:isDead() then return finish(job, "dead") end
        if stopping(playerObj) then job.cancel = true end -- 走過去、換裝備、等同步、等下一台的空檔都算
        if not leftAt then
            -- 原版走路時瞄準不會停、換裝備時走動也不會停：這台還沒開始拆就一起撤掉
            if job.cancel and not entry.part then withdraw(playerObj, entry.own) end
            for _, queued in ipairs(queue.queue) do
                if queued == action then
                    if action.action and action:getJobDelta() > 0 then
                        entry.part = action:getJobDelta()
                        entry.seconds = entry.seconds or D.carSeconds(entry.wreck) -- 動手後時長就定了，途中改沙盒不影響這一台
                    end
                    return
                end
            end
            leftAt = now
        end
        if gone(vehicle) then -- 做完了；還沒快做完就不見是被別人拆走或收走
            goneAt = goneAt or now
            if now - goneAt >= SETTLE then result(job, entry, (performed or (entry.part or 0) >= ALMOST) and "done" or "gone") end
            return
        end
        if job.cancel and not performed then return finish(job, "interrupted") end
        if entry.unreachable then return result(job, entry, "unreachable") end
        if now - leftAt < (performed and WAIT or GRACE) then return end -- 多人：等伺服器把車拿掉
        local why = D.queueBlocked(playerObj, vehicle, entry.items)
        if why then return result(job, entry, why) end
        if performed or (entry.part or 0) >= ALMOST then return result(job, entry, "refused") end -- 快做完才停、玩家又沒動：伺服器拒絕
        finish(job, "interrupted") -- 整串停下，不自己接著做
    end
    Events.OnTick.Add(job.tick)
end

step = function(job)
    job.index = job.index + 1
    local entry, playerObj = job.list[job.index], job.playerObj
    if not entry then return finish(job, "done") end
    if not D.sandbox("MultiDismantle", true) then return finish(job, "off") end
    local why = D.queueBlocked(playerObj, entry.vehicle, entry.items)
    if why then return result(job, entry, why) end
    if D.torchCount(playerObj) == 0 then return finish(job, "torch") end
    if not D.hasMask(playerObj) then return finish(job, "mask") end
    local queue = ISTimedActionQueue.getTimedActionQueue(playerObj).queue
    local before = #queue
    if not D.walkToCar(playerObj, entry.vehicle, function() entry.unreachable = true end) then return result(job, entry, "unreachable") end
    local action = D.addDismantle(playerObj, entry.vehicle, entry.items, true)
    entry.own = {}
    for i = before + 1, #queue do entry.own[queue[i]] = true end
    watch(job, entry, action)
end

-- list：{ { vehicle, items }, … } 照要拆的順序。回傳的 job：index、done（拆完幾台）、skipped（略過的，result 是原因）、ended（結束的原因）
function D.startQueue(playerObj, list, onEnd)
    local job = { playerObj = playerObj, list = list, index = 0, done = 0, skipped = {}, onEnd = onEnd }
    step(job)
    return job
end

-- 玩家按停止
function D.stopQueue(job)
    if job.ended then return end
    job.cancel = true
    withdraw(job.playerObj, job.list[job.index].own)
end
