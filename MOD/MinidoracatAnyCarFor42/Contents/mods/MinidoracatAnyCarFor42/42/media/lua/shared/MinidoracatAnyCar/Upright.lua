-- 翻正車輛：翻倒的車扶正、沉到地面下的車放回地面。一般玩家要千斤頂，管理員直接做。
-- 放在 shared：多人時 complete 在伺服器執行，條件由伺服器重新檢查。
-- 本 MOD 只有這個動作是自己的類別：Vehicle Manager 依動作類別決定要哪種權限，原版能在車外做的動作都不是「駕駛」，
-- 所以另開類別，再用它的公開介面登記成「駕駛」（檔尾）。
-- 多人時伺服器不跑車輛物理，伺服器改的姿勢傳不到已經載入這台車的客戶端：伺服器把這台車的物理暫時交給動手的人，
-- 由他的客戶端擺好，伺服器看到車擺好停穩（或時間到）就收回。
require "TimedActions/ISBaseTimedAction"
require "MinidoracatAnyCar/Dismantle"

local D = MinidoracatAnyCar

D.UPRIGHT_TIME = 500 -- 伺服器的時長是 getDuration × 20 毫秒：10 秒
D.UPRIGHT_JACK = "Base.Jack"
local LEVEL = 2.44949 -- 一層樓的物理高度（BaseVehicle.getDebugZ）
local SINK = 0.25 -- 物理原點比樓層地板低幾公尺算沉下去（同 Fixes 的 MDFX_VehicleSinkGuard）
local UPRIGHT = 0.8 -- BaseVehicle.MINIMUM_DOT_UPRIGHT
local RAY = 0.02 -- 輪子探測地面的起點離地板不到幾公尺算貼地（實測卡住的車在 −0.084、−0.009，正常停著的同款車在 0.65、0.45）
local WHEEL_RADIUS = 0.5 -- Lua 讀不到輪子半徑，用腳本欄位的預設值（同 MDFX_VehicleSinkGuard）
local MIN_REST = 0.1
local WAIT = 2000 -- 客戶端等物理交過來的上限（實測 0.1–0.3 秒）
local TTL, POLL, STILL, FENCE = 5000, 250, 3, 2 -- 伺服器收回：上限毫秒、每幾毫秒看一次、連幾輪不動算停穩、車移開幾格就收回
local SLOW = 0.2 -- 停穩還要速度低於幾公尺／秒（伺服器的速度來自持權客戶端的物理封包，VehiclePhysicsPacket.java:161-163）

local vec = Vector3f.new() -- 重複用：選單會對附近每台車算一次

-- 車身座標的一點轉到現在的姿勢後，比物理原點高幾公尺（getWorldPos 的 z＝原點的層數＋公尺，BaseVehicle.java:1886-1897）
local function above(vehicle, x, y, z) return vehicle:getWorldPos(x, y, z, vec):z() - vehicle:getDebugZ() end

local function hasFloor(x, y, level)
    local square = getCell():getGridSquare(math.floor(x), math.floor(y), level)
    return square ~= nil and square:getFloor() ~= nil
end

-- 輪子往下探測地面的起點（VehicleScript.toBullet）是不是全都貼到地板以下。底盤高的車摔到車底貼地就會這樣：
-- 輪子探不到地面、撐不起來，開不動也不會自己彈回。以樓層地板算，坡上陷住的車判不到。不算的：
-- 坡道上段的車會被引擎算成上一層，那一層沒有地板；沒有輪子的車、輪胎全卸掉的車，本來就是車底著地
local function wheelsUnder(vehicle)
    local script = vehicle:getScript()
    local count, model = script:getWheelCount(), script:getModelOffset()
    if count == 0 or model == nil then return false end
    local h = (vehicle:getDebugZ() - math.floor(vehicle:getZ())) * LEVEL
    for i = 0, count - 1 do
        local wheel = script:getWheel(i):getOffset()
        if h + above(vehicle, wheel:x() + model:x(), wheel:y() + model:y() + script:getSuspensionRestLength(), wheel:z() + model:z()) > RAY then
            return false
        end
    end
    if not hasFloor(vehicle:getX(), vehicle:getY(), math.floor(vehicle:getZ())) then return false end
    for i = 0, count - 1 do
        local tire = vehicle:getPartById("Tire" .. script:getWheel(i):getId()) -- 引擎也用這個名稱找（BaseVehicle.java:9333）
        if tire == nil or tire:getInventoryItem() ~= nil then return true end
    end
    return false
end

-- 正常落地回彈時輪子也會短暫低於地板，要停穩才算。多人時沒人持權的車沒有人在模擬、不會動；
-- 這時伺服器的速度停在最後一包的值，不能拿來看（VehiclePhysicsPacket.java:161-163）
local function settled(vehicle)
    if (isServer() or isClient()) and vehicle:getNetPlayerId() == -1 then return true end
    return vehicle:getLinearVelocity(vec):length() < SLOW
end

-- 物理原點比所在樓層地板低 SINK 以上
function D.uprightDeep(vehicle)
    return vehicle:getDebugZ() < math.floor(vehicle:getZ()) - SINK / LEVEL
end

-- "sunk"：沉到地板下（D.uprightDeep），或正立停穩但輪子全貼到地板以下；"flipped"：翻倒；其他回 nil。又低又翻時回 "sunk"
-- 引擎每 tick 用 floor(原點高度 / 一層 + 0.05) 重算樓層，那格或下一格有地板才採用、否則是 0（BaseVehicle.java:3421-3426）：
-- 地面的車沉下去還是 0 層；樓上的車原點比地板低約 0.12 公尺就算成下一層，所以只有地面判得到下沉
function D.uprightNeed(vehicle)
    if D.uprightDeep(vehicle) then return "sunk" end
    if vehicle:getUpVectorDot() < UPRIGHT then return "flipped" end
    if wheelsUnder(vehicle) and settled(vehicle) then return "sunk" end
    return nil
end

-- 車停在哪一層。車頂朝下的高車、坡道上段的車，原點離地超過約 2.33 公尺、上一層又有格子時，引擎會算成上一層（BaseVehicle.java:3421-3426）：
-- 這時那一層的格子沒有地板、下一層有。那一層有地板的，是略低於地板的翻倒車（樓上、地下室上方也一樣），留在原來那層
function D.uprightLevel(vehicle)
    local level = math.floor(vehicle:getZ())
    local x, y = vehicle:getX(), vehicle:getY()
    if not hasFloor(x, y, level) and hasFloor(x, y, level - 1) then return level - 1 end
    return level
end

-- 玩家離車中心超過 D.MAX_DIST 格，或不在車那一層
function D.uprightFar(character, vehicle)
    local dx, dy = character:getX() - vehicle:getX(), character:getY() - vehicle:getY()
    return dx * dx + dy * dy > D.MAX_DIST * D.MAX_DIST or math.abs(character:getZ() - D.uprightLevel(vehicle)) >= 1
end

-- 管理員：和 Vehicle Manager 管理頁同一個權限，看角色本身（伺服器上角色和連線的權限一起更新）；單人沒有管理員
function D.isAdmin(character)
    if not isServer() and not isClient() then return false end
    local role = character:getRole()
    return role ~= nil and role:hasCapability(Capability.ManipulateVehicle) == true
end

-- 不能做的原因；可以做回 nil。車的狀態先於距離，玩家從遠處按右鍵時選單也看得到原因
function D.uprightBlocked(character, vehicle)
    if vehicle == nil or vehicle:isRemovedFromWorld() then return "gone" end
    local admin = D.isAdmin(character)
    if not admin and not D.sandbox("Upright", true) then return "disabled" end
    if D.uprightNeed(vehicle) == nil then return "upright" end
    if vehicle:hasPassenger() then return "occupied" end
    if vehicle:getVehicleTowing() ~= nil or vehicle:getVehicleTowedBy() ~= nil then return "towing" end
    if (isServer() or isClient()) and vehicle:getNetPlayerId() ~= -1 then return "busy" end -- 有人正在開或正在翻這台車
    if admin then return nil end
    -- 單人不查距離：沒有要防的人，沉到地下的車還會邊掉邊漂（選單只列 6 格內的沉車）
    if (isServer() or isClient()) and D.uprightFar(character, vehicle) then return "far" end
    if character:getInventory():getCountTypeRecurse(D.UPRIGHT_JACK) == 0 then return "tool" end
    return nil
end

-- 停放時物理原點比樓層地板高多少（同 MDFX_VehicleSinkGuard 的 restHeight，照原版生車的算法）
function D.restHeight(script)
    local wheelBottom = 0
    if script:getWheelCount() > 0 then
        local offset = script:getModelOffset()
        wheelBottom = (offset and offset:y() or 0) + script:getWheel(0):getOffset():y() - WHEEL_RADIUS
    end
    return math.max(-math.min(wheelBottom, script:getCenterOfMassOffset():y() - script:getExtents():y() / 2), MIN_REST)
end

-- 車身碰撞箱現在最低的一點，物理高度幾公尺：翻倒的車壓在多高的地方。碰撞箱照 VehicleScript.toBullet 挑；
-- 箱子自己的旋轉不算（實測六款車車頂朝下都量到地面，誤差 0）：斜的箱子剛好最低時會估高幾公分，車多落下幾公分
local function lowest(vehicle)
    local script = vehicle:getScript()
    local rx, ry, rz = above(vehicle, 1, 0, 0), above(vehicle, 0, 1, 0), above(vehicle, 0, 0, 1)
    local low = math.huge
    local function add(center, reach) low = math.min(low, center:x() * rx + center:y() * ry + center:z() * rz - reach) end
    local function box(center, size)
        add(center, (math.abs(rx) * size:x() + math.abs(ry) * size:y() + math.abs(rz) * size:z()) / 2)
    end
    local shapes = script:getPhysicsShapeCount()
    if script:hasPhysicsChassisShape() and script:useChassisPhysicsCollision() then
        box(script:getCenterOfMassOffset(), script:getPhysicsChassisShape())
    elseif shapes == 0 then
        box(script:getCenterOfMassOffset(), script:getExtents())
    end
    for i = 0, shapes - 1 do
        local shape = script:getPhysicsShape(i)
        if shape:getTypeString() == "sphere" then add(shape:getOffset(), shape:getRadius()) else box(shape:getOffset(), shape:getExtents()) end
    end
    return vehicle:getDebugZ() * LEVEL + low
end

-- 這一點的地面高度（公尺），坡道算到坡面
local function ground(x, y, level)
    local sx, sy = math.floor(x), math.floor(y)
    local square = getCell():getGridSquare(sx, sy, level)
    return (level + (square and square:getSlopedSurfaceHeight(x - sx, y - sy) or 0)) * LEVEL
end

-- 扶正、保留車頭方向，從停放高度直接放下：放高了，底盤高的車會摔到車底貼地、輪子再也撐不起來（GitHub issue #5）。
-- 從車壓著的東西或地面算起，取高的：車可能壓在別的東西上；坡上最低的一角在下坡側，只看它會埋進坡面。
-- 擺好時是水平的，坡上再讓上坡側的車底角不低於坡面。
-- 只在模擬這台車的那一端呼叫（單人、或拿到物理的客戶端）。高度用絕對值：setDebugZ 只改樓層內的小數，
-- 抬不出地面下（BaseVehicle.java:4161-4167）。停著不動的車物理會被設成靜止，先喚醒，不然下一步會被蓋回去
-- （setPhysicsActive，BaseVehicle.java:4170-4201）
function D.uprightPose(vehicle)
    if D.uprightNeed(vehicle) == nil and not wheelsUnder(vehicle) then return false end -- 別的 MOD 已經放回來了
    local script, level = vehicle:getScript(), D.uprightLevel(vehicle)
    local base = math.max(lowest(vehicle), ground(vehicle:getX(), vehicle:getY(), level)) -- 扶正前先量
    vehicle:setPhysicsActive(true)
    local f = vehicle:getForwardVector(Vector3f.new())
    vehicle:setAngles(0, math.deg(math.atan2(f:x(), f:z())), 0)
    local xfrm = vehicle:getWorldTransform(Transform.new())
    local origin = xfrm:getOrigin()
    local y = base + D.restHeight(script)
    local belly = vehicle:getDebugZ() * LEVEL - lowest(vehicle) -- 扶正後，原點比車底高幾公尺
    local center, size = script:getCenterOfMassOffset(), script:getExtents()
    for side = -0.5, 0.5 do
        for fore = -0.5, 0.5 do
            vehicle:getWorldPos(center:x() + side * size:x(), 0, center:z() + fore * size:z(), vec)
            y = math.max(y, ground(vec:x(), vec:y(), level) + belly)
        end
    end
    origin:set(origin:x(), y, origin:z())
    vehicle:setWorldTransform(xfrm)
    return true
end

-- 多人客戶端：伺服器放行後等物理交給這個角色，擺一次。經 D.uprightPose 呼叫（E2E 會換掉它）。
-- 等的期間車換了（卸載後同一個編號給了別台）、有人上車或掛上拖車就不擺：伺服器下一輪會收回
function D.uprightWait(vehicle, character)
    local id, deadline = vehicle:getId(), getTimestampMs() + WAIT
    local function tick()
        local v = getVehicleById(id)
        if v ~= vehicle or getTimestampMs() > deadline then
            Events.OnTick.Remove(tick)
        elseif v:isLocalPhysicSim() and v:getNetPlayerId() == character:getOnlineID() then
            Events.OnTick.Remove(tick)
            if not v:hasPassenger() and v:getVehicleTowing() == nil and v:getVehicleTowedBy() == nil then D.uprightPose(v) end
        end
    end
    Events.OnTick.Add(tick)
end

-- ===== 伺服器：交出去的物理，到收回為止 =====
-- 時間用伺服器的單調時鐘（GameTime.java:158-171，伺服器是 nanoTime）：牆上時鐘往回調會讓輪詢停到追回為止
local leases, leaseCount, nextPoll = {}, 0, -math.huge -- 單調時鐘的起點可以是負數
local function clock() return GameTime.getServerTimeMills() end

local function uprightLog(lease, ending, ms)
    writeLog("MinidoracatAnyCar", string.format(
        "UPRIGHT player=%s vehicle=%s id=%d at=%d,%d,%d need=%s admin=%d up=%.2f>%.2f h=%.2f>%.2f moved=%.2f ms=%d end=%s",
        lease.who, lease.script, lease.sqlId, math.floor(lease.x), math.floor(lease.y), lease.level, lease.need,
        lease.admin and 1 or 0, lease.up, lease.lastUp, lease.h, lease.lastH, lease.moved, ms, ending))
end

local function snapshot(character, vehicle)
    local x, y, up, h = vehicle:getX(), vehicle:getY(), vehicle:getUpVectorDot(), vehicle:getDebugZ()
    return { who = D.who(character), username = character:getUsername(), script = tostring(vehicle:getScriptName()),
        sqlId = vehicle:getSqlId(), x = x, y = y, level = D.uprightLevel(vehicle), up = up, h = h,
        lastX = x, lastY = y, lastUp = up, lastH = h, moved = 0, still = 0, need = D.uprightNeed(vehicle), admin = D.isAdmin(character) }
end

-- 交物理給動手的人。玩家正在斷線時不交；別人已經拿著（伺服器剛判斷完就被拿走）時給不出去，當成 busy
function D.uprightGrant(character, vehicle)
    if getPlayerByOnlineID(character:getOnlineID()) ~= character then return D.refuse("upright", "offline", character) end
    local lease = snapshot(character, vehicle)
    vehicle:authorizationServerOnSeat(character, true)
    if vehicle:getNetPlayerId() ~= character:getOnlineID() then return D.refuse("upright", "busy", character) end
    lease.playerId, lease.t0, lease.vehicle = character:getOnlineID(), clock(), vehicle
    local id = vehicle:getId()
    local old = leases[id]
    -- 上一筆還沒輪到收回就又交出去：上一位已經不是持權人（不然擋在 busy），先替它記一行
    if old then uprightLog(old, old.vehicle == vehicle and "auth" or "gone", lease.t0 - old.t0) else leaseCount = leaseCount + 1 end
    leases[id] = lease
    return true
end

-- 這一輪該不該收回；回結束原因或 nil。vehicle 不是 nil
local function leaseEnd(lease, vehicle, now)
    if vehicle:getNetPlayerId() ~= lease.playerId then return "auth" end -- 權限已經換人（例：有人掛上或解開拖車，引擎改回伺服器），不碰
    if vehicle:getVehicleTowing() ~= nil or vehicle:getVehicleTowedBy() ~= nil then return "auth" end -- 掛上拖車：權限交給原版的拖車處理
    if vehicle:hasPassenger() then return "occupied" end
    local owner = getPlayerByOnlineID(lease.playerId)
    if owner == nil or owner:getUsername() ~= lease.username then return "offline" end -- onlineID 會給新玩家重用
    local x, y, h = vehicle:getX(), vehicle:getY(), vehicle:getDebugZ()
    local still = math.abs(x - lease.lastX) < 0.05 and math.abs(y - lease.lastY) < 0.05 and math.abs(h - lease.lastH) < 0.02
        and vehicle:getLinearVelocity(Vector3f.new()):length() < SLOW -- 封包斷了幾輪時位置不變，但最後的速度還在
    lease.lastX, lease.lastY, lease.lastH, lease.lastUp = x, y, h, vehicle:getUpVectorDot()
    local dx, dy = x - lease.x, y - lease.y
    lease.moved = math.sqrt(dx * dx + dy * dy)
    -- 被搬走：水平超過 FENCE 格，或抬到比原本（或所在樓層）高一層以上。往下掉是正常的（高車落回地面）
    if lease.moved > FENCE or h > math.max(lease.h, lease.level) + 1 then return "fence" end
    lease.still = (still and D.uprightNeed(vehicle) == nil) and lease.still + 1 or 0
    if lease.still >= STILL then return "ok" end
    if now - lease.t0 >= TTL then return "ttl" end
    return nil
end

function D.uprightTick()
    if leaseCount == 0 then return end
    local now = clock()
    if now < nextPoll then return end
    nextPoll = now + POLL
    for id, lease in pairs(leases) do
        local vehicle = getVehicleById(id)
        local ending, err = "gone", nil
        if vehicle == lease.vehicle then -- 卸載後同一個編號可能給了別台（VehicleIDMap 會重用）
            local ok, why = pcall(leaseEnd, lease, vehicle, now)
            if ok then ending = why else ending, err = "error", why end -- 判斷出錯也要收回，不然這台車一直留在玩家手上
        end
        if ending then
            leases[id] = nil -- 刪的是 pairs 目前這個鍵；先刪，收回出錯也不會每輪重來
            leaseCount = leaseCount - 1
            if ending ~= "gone" and ending ~= "auth" then
                local ok, why = pcall(function() vehicle:authorizationChanged(vehicle:getDriver()) end) -- 沒人＝伺服器、有駕駛＝他
                if not ok then -- log 記 error：這台沒收回
                    err, ending = (err and tostring(err) .. "; " or "") .. "revoke after " .. ending .. ": " .. tostring(why), "error"
                end
            end
            uprightLog(lease, ending, now - lease.t0)
            if err then print(D.LOG .. "upright lease " .. ending .. ": " .. tostring(err)) end
        end
    end
end
Events.OnTick.Add(D.uprightTick)

-- ===== 動作 =====
ISMinidoracatAnyCarUpright = ISBaseTimedAction:derive("ISMinidoracatAnyCarUpright")

function ISMinidoracatAnyCarUpright:isValid()
    return self.vehicle ~= nil and not self.vehicle:isRemovedFromWorld() and not self.vehicle:hasPassenger()
end

function ISMinidoracatAnyCarUpright:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function ISMinidoracatAnyCarUpright:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.MediumWork)
end

function ISMinidoracatAnyCarUpright:start()
    self:setActionAnim("VehicleWorkOnTire")
end

function ISMinidoracatAnyCarUpright:perform()
    if isClient() then D.uprightWait(self.vehicle, self.character) end -- 多人：伺服器 complete 放行後才會走到這裡
    ISBaseTimedAction.perform(self)
end

local vmGuarded = false -- Vehicle Manager 已經收下登記（檔尾）

function ISMinidoracatAnyCarUpright:complete()
    local character, vehicle = self.character, self.vehicle
    if not character then return false end
    -- 有 Vehicle Manager 卻沒登記成功：它不會檢查駕駛權限，不做
    if isServer() and MinidoracatVehicleManagerAPI ~= nil and not vmGuarded then return D.refuse("upright", "vm", character) end
    local why = D.uprightBlocked(character, vehicle)
    if why then return D.refuse("upright", why, character) end
    if isServer() then return D.uprightGrant(character, vehicle) end
    local lease = snapshot(character, vehicle) -- 單人：直接擺
    D.uprightPose(vehicle)
    lease.lastUp, lease.lastH = vehicle:getUpVectorDot(), vehicle:getDebugZ()
    uprightLog(lease, "sp", 0)
    return true
end

-- 時長由各端自己算：管理員與即時動作 1，其他 D.UPRIGHT_TIME
function ISMinidoracatAnyCarUpright:getDuration()
    if self.character:isTimedActionInstant() or D.isAdmin(self.character) then return 1 end
    return D.UPRIGHT_TIME
end

-- 參數名要和動作表的欄位同名：多人照參數名送值，伺服器用它們重建動作（NetTimedAction.java:36-56）
function ISMinidoracatAnyCarUpright:new(character, vehicle)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle = vehicle
    o.maxTime = o:getDuration()
    return o
end

-- Vehicle Manager 依類別名稱保護動作：兩端登記同一份（它在伺服器 OnServerStarted、其他情況 OnGameStart 安裝防護；
-- 本檔在 shared，事件比它的 server 檔先登記，安裝前就登記好了）
local function registerVM()
    local api = MinidoracatVehicleManagerAPI
    if not api then return end
    vmGuarded = api.registerActionAdapter ~= nil and api.registerActionAdapter({ class = "ISMinidoracatAnyCarUpright", action = "DRIVE",
        stages = { "complete" }, vehicleOf = function(action) return action.vehicle end }) == true
end
if Events.OnServerStarted then Events.OnServerStarted.Add(registerVM) end
Events.OnGameStart.Add(registerVM)
