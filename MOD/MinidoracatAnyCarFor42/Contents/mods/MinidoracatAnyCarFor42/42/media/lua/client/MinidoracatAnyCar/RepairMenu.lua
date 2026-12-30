-- 機械介面的零件右鍵選單：修理、修理全部零件、翻新引擎、修理沒有物品的零件。
-- 原版只對少數零件顯示「修理」（ISVehicleMechanics.lua:224），選項也只寫材料；這裡自己畫一份，寫修法名稱與缺的條件。
require "Vehicles/ISUI/ISVehicleMechanics"
require "ISUI/ISInventoryPaneContextMenu"
require "MinidoracatAnyCar/Repair"
require "MinidoracatAnyCar/Salvage"
require "MinidoracatAnyCar/Menu"

local D = MinidoracatAnyCar

local MAX_LINES = 12 -- 「修理全部零件」說明框每一段最多列幾個零件

local function notBroken(item)
    return not item:isBroken()
end

local function predicateWeldingMask(item)
    return item:hasTag(ItemTag.WELDING_MASK) or item:getType() == "WeldingMask"
end

-- 零件名稱照車輛資訊視窗清單上寫的（別的 MOD 會替自己的車改零件名稱）；清單沒有的：原版翻譯、物品名稱、零件 id
local shown = {}
local function partName(part)
    local item = part:getInventoryItem()
    return shown[part:getId()] or getTextOrNull("IGUI_VehiclePart" .. part:getId()) or item and item:getDisplayName() or part:getId()
end

-- D.engineNeeds 一列條件的名稱
local function rowName(row)
    return row.item and getItemName(row.item) or PerkFactory.getPerk(row.perk):getName()
end

local function newTooltip(option, name, description)
    local toolTip = ISToolTip:new()
    toolTip:initialise()
    toolTip:setVisible(false)
    toolTip:setName(name)
    toolTip.description = description
    option.toolTip = toolTip
end

-- 一列條件：夠的用好色，不夠的用壞色並加「不足」兩個字（不只靠顏色分辨）
local function needLine(name, have, need)
    if have >= need then return " <LINE> " .. ISVehicleMechanics.ghs .. " " .. name .. " " .. have .. "/" .. need end
    return " <LINE> " .. ISVehicleMechanics.bhs .. " " .. name .. " " .. have .. "/" .. need
        .. " " .. getText("Tooltip_MinidoracatAnyCar_Short")
end

-- 選項名稱：本 MOD 的修法寫修法名稱，同一個修法有幾種材料時加上材料；別人的修法照原版寫「數量 材料」
local function fixLabel(fixing, fixer)
    local material = getItemName(fixer:getFixerName())
    local _, method = D.fixName(fixing)
    if not method then return fixer:getNumberOfUse() .. " " .. material end
    local label = getText("ContextMenu_MinidoracatAnyCar_Fix_" .. method)
    if fixing:getFixers():size() > 1 then label = label .. " (" .. material .. ")" end
    return label
end

-- 這個修法的條件，每列 { name, have, need }。reserved：同一輪前面的零件要用掉的次數（物品全名 -> 次數），沒有就傳空表
local function requirements(playerObj, item, fixing, fixer, reserved)
    local rows = {}
    local function material(entry, broken)
        local name = entry:getFixerName()
        table.insert(rows, { name = getItemName(name), need = entry:getNumberOfUse(),
            have = math.max(0, D.available(playerObj, name, broken) - (reserved[name] or 0)) })
    end
    if fixing:getGlobalItem() then material(fixing:getGlobalItem(), nil) end
    material(fixer, item)
    local skills = fixer:getFixerSkills()
    for i = 0, skills and skills:size() - 1 or -1 do
        local perk = Perks.FromString(skills:get(i):getSkillName())
        table.insert(rows, { name = PerkFactory.getPerk(perk):getName(), need = skills:get(i):getSkillLevel(),
            have = playerObj:getPerkLevel(perk) })
    end
    return rows
end

local function firstShort(rows)
    for _, row in ipairs(rows) do
        if row.have < row.need then return row end
    end
    return nil
end

-- 走到車輛的某個區域（和原版卸零件、洗車相同）；沒有區域或車輛腳本沒定義時走到車旁。回傳有沒有排好走路（或已在車旁）。
-- 開始走時已站在區域裡就不走：區域中心在車身碰撞內時，原版從上一次走位的終點再走同一區會直線走向中心、走不到，
-- 原地踏步約 8 秒判失敗並清掉後面排的動作（42.22.2 PathFindBehavior2.java:550-573,823-824、WalkingOnTheSpot.java:15-35）。
-- 「在區域裡」要同一層：isInArea 只比平面（42.23.0 BaseVehicle.java:8325-8348），站在樓上會被當成已到
function D.walkToArea(playerObj, vehicle, area)
    if area and vehicle:getAreaCenter(area) then -- 車輛腳本沒定義這個區域時原版走位會直接失敗
        local walk = ISPathFindAction:pathToVehicleArea(playerObj, vehicle, area)
        walk.update = function(self)
            if not self.anycarChecked then
                self.anycarChecked = true
                if math.abs(self.character:getZ() - vehicle:getZ()) < 1 and vehicle:isInArea(area, self.character) then
                    return self:forceComplete()
                end
            end
            return ISPathFindAction.update(self)
        end
        ISTimedActionQueue.add(walk)
        return true
    end
    local sq = vehicle:getSquare() -- 翻倒的高車可能算到上一層沒有格子的地方
    return sq ~= nil and luautils.walkAdj(playerObj, sq, true) -- 保留剛排的搬材料動作
end

-- 走到零件旁。拖車鑰匙也用它走到貨箱旁（TrailerKeyMenu.lua）
function D.walkToPart(playerObj, part)
    local uninstall = part:getTable("uninstall")
    D.walkToArea(playerObj, part:getVehicle(), (uninstall and uninstall.area) or part:getArea())
end

local function deadPack(part, item)
    return D.isTeslaPack(part) and (part:getCondition() <= 0 or item:getCondition() <= 0)
end

-- 這次修理要搬的材料，湊不夠回 nil。引擎的 getRequiredItems 會挑到膠囊裡的貨物，裝了 Pack & Throw 時照它的挑法自己挑（Fixing.java:166-178、247-262）
local function requiredItems(playerObj, fixing, fixer, broken)
    if not D.own(nil) then return fixing:getRequiredItems(playerObj, fixer, broken) end
    local items = ArrayList.new()
    for _, use in ipairs({ fixer, fixing:getGlobalItem() }) do -- 共用材料可能是 nil
        local name, left = use:getFixerName(), use:getNumberOfUse()
        local found = D.ownItems(playerObj:getInventory(), name)
        for i = 0, found:size() - 1 do
            local item = found:get(i)
            local uses = instanceof(item, "DrainableComboItem") and item:getCurrentUses() or 1
            -- 背包的搜尋連短名相同的別種物品也給，修法只認全名
            if left > 0 and uses > 0 and item:getFullType() == name then
                items:add(item)
                left = left - uses
            end
        end
        if left > 0 then return nil end
    end
    return items
end

-- 排一次修理：搬材料、走到零件旁、焊接的修法拿噴燈並戴面罩、引擎室裡的零件先開引擎蓋。沒排入回 nil
local function queueFix(playerObj, part, fixingNum, fixerNum)
    local item = part:getInventoryItem()
    if not item or deadPack(part, item) then return nil end
    local fixing = FixingManager.getFixes(item):get(fixingNum)
    local fixer = fixing:getFixers():get(fixerNum)
    local items = requiredItems(playerObj, fixing, fixer, item)
    if not items then return nil end
    if playerObj:getVehicle() then ISVehicleMenu.onExit(playerObj) end
    ISInventoryPaneContextMenu.transferIfNeeded(playerObj, items)
    D.walkToPart(playerObj, part)
    if D.usesTorch(fixing) then
        local torchType = fixing:getGlobalItem():getFixerName()
        for i = 0, items:size() - 1 do
            if items:get(i):getFullType() == torchType then
                ISWorldObjectContextMenu.equip(playerObj, playerObj:getPrimaryHandItem(), items:get(i), true)
                break
            end
        end
        local mask = playerObj:getInventory():getFirstEvalRecurse(D.own(predicateWeldingMask))
        if mask then ISInventoryPaneContextMenu.wearItem(mask, playerObj:getPlayerNum()) end
    end
    -- 引擎蓋的做法照 ISVehiclePartMenu.onUninstallPart（ISVehiclePartMenu.lua:216-231）
    local install = part:getTable("install")
    local cover = install and install.door and part:getVehicle():getPartById(install.door)
    if cover and not (cover:getDoor() and cover:getInventoryItem() and not cover:getDoor():isOpen()) then cover = nil end
    local action = ISFixVehiclePartAction:new(playerObj, part, fixingNum, fixerNum)
    if cover then ISTimedActionQueue.add(ISOpenVehicleDoor:new(playerObj, part:getVehicle(), cover)) end
    ISTimedActionQueue.add(action)
    if cover then ISTimedActionQueue.add(ISCloseVehicleDoor:new(playerObj, part:getVehicle(), cover)) end
    return action
end

function D.onRepair(playerObj, part, fixingNum, fixerNum)
    queueFix(playerObj, part, fixingNum, fixerNum)
end

local function addRepair(context, playerObj, part)
    local item = part:getInventoryItem()
    if not item then return end
    if deadPack(part, item) then
        local name = getText("ContextMenu_Repair")
        local option = context:getOptionFromName(name)
        if option then
            option.notAvailable, option.subOption = true, nil
            if not option.toolTip then newTooltip(option, name, getText("IGUI_MinidoracatTesla_PackInfo_Dead")) end
        end
        return
    end
    if item:getCondition() >= item:getConditionMax() or not D.sandbox("Repair", true) then return end
    local fixes = FixingManager.getFixes(item)
    if fixes:isEmpty() then return end
    local name = getText("ContextMenu_Repair")
    if part:getScriptPart():isRepairMechanic() then context:removeOptionByName(name) end -- 原版那一份
    local option = context:addOptionOnTop(name, nil, nil)
    local subMenu = ISContextMenu:getNew(context)
    context:addSubMenu(option, subMenu)
    local cover = D.coveredBy(part)
    for i = 0, fixes:size() - 1 do
        local fixing = fixes:get(i)
        for j = 0, fixing:getFixers():size() - 1 do
            local fixer = fixing:getFixers():get(j)
            local label = fixLabel(fixing, fixer)
            local rows = requirements(playerObj, item, fixing, fixer, {})
            local description = ""
            for _, row in ipairs(rows) do description = description .. needLine(row.name, row.have, row.need) end
            if cover then
                description = description .. " <LINE> " .. ISVehicleMechanics.bhs .. " "
                    .. getText("Tooltip_MinidoracatAnyCar_RemoveFirst", partName(cover))
            end
            description = description .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_potentialRepair") .. " "
                .. math.ceil(FixingManager.getCondRepaired(item, playerObj, fixing, fixer)) .. "% <LINE> "
                .. getText("Tooltip_chanceSuccess") .. " "
                .. math.ceil(100 - FixingManager.getChanceOfFail(item, playerObj, fixing, fixer)) .. "%"
            local fixOption = subMenu:addOption(label, playerObj, D.onRepair, part, i, j)
            newTooltip(fixOption, label, description)
            if cover or firstShort(rows) then fixOption.notAvailable = true end
        end
    end
end

-- 條件都夠、動作卻不成立：別的 MOD 包住這個原版動作，不讓它用在這台車上，或覆寫 new 時沒把工作表傳下去（排進去會變成原版修引擎）。
-- 這時選項不能選、「修理全部零件」略過，都寫出原因
local function blocked(playerObj, part, job)
    local probe = ISRepairEngine:new(playerObj, part, nil, 0, { job = job })
    return not probe.anycar or not probe:isValid()
end

-- 修理全部零件：每個零件挑現在材料與技能都夠、修最多的修法；沒有物品的零件用 D.partJob 的那一組。
-- 回傳 todo（每列 { part, label }，加上 fixingNum、fixerNum 或 job）與 skipped（每列 { part, reason }）。tried：這一輪修過的零件 id
function D.planRepairAll(playerObj, vehicle, tried)
    local todo, skipped, reserved = {}, {}, {}
    for index = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(index)
        local item = part:getInventoryItem()
        local job = not item and D.partJob(part)
        if job and job ~= "rebuild" and not tried[part:getId()] then
            local why, rows = D.engineNeeds(playerObj, part, job)
            -- 離車太遠時這一輪不排（選單上也不能選）：這時問不出動作有沒有被別的 MOD 擋下
            if why ~= "gone" and why ~= "disabled" and why ~= "full" and why ~= "far" then
                local short
                for _, row in ipairs(rows) do
                    local have = math.max(0, row.have - (row.item and not row.keep and reserved[row.item] or 0))
                    if have < row.need and not short then short = { name = rowName(row), have = have, need = row.need } end
                end
                if short then
                    table.insert(skipped, { part = part, reason = short.name .. " " .. short.have .. "/" .. short.need })
                elseif not why and blocked(playerObj, part, job) then
                    table.insert(skipped, { part = part, reason = getText("Tooltip_MinidoracatAnyCar_Blocked") })
                else
                    for _, row in ipairs(rows) do
                        if row.item and not row.keep then reserved[row.item] = (reserved[row.item] or 0) + row.need end
                    end
                    table.insert(todo, { part = part, job = job, label = D.jobName(job) })
                end
            end
        end
        local candidate = item and not tried[part:getId()]
        local dead = candidate and deadPack(part, item)
        local fixes = candidate and not dead and item:getCondition() < item:getConditionMax() and FixingManager.getFixes(item)
        if dead then
            table.insert(skipped, { part = part, reason = getText("Tooltip_MinidoracatAnyCar_Blocked") })
        elseif fixes and not fixes:isEmpty() then
            local cover = D.coveredBy(part)
            local best, short
            for i = 0, not cover and fixes:size() - 1 or -1 do
                local fixing = fixes:get(i)
                for j = 0, fixing:getFixers():size() - 1 do
                    local fixer = fixing:getFixers():get(j)
                    local lack = firstShort(requirements(playerObj, item, fixing, fixer, reserved))
                    local gain = FixingManager.getCondRepaired(item, playerObj, fixing, fixer)
                    if lack then
                        short = short or lack
                    elseif not best or gain > best.gain then
                        best = { part = part, fixingNum = i, fixerNum = j, gain = gain, fixing = fixing, fixer = fixer,
                            label = fixLabel(fixing, fixer) }
                    end
                end
            end
            if best then
                local global = best.fixing:getGlobalItem()
                if global then
                    reserved[global:getFixerName()] = (reserved[global:getFixerName()] or 0) + global:getNumberOfUse()
                end
                local name = best.fixer:getFixerName()
                reserved[name] = (reserved[name] or 0) + best.fixer:getNumberOfUse()
                table.insert(todo, best)
            elseif cover then
                table.insert(skipped, { part = part, reason = getText("Tooltip_MinidoracatAnyCar_RemoveFirst", partName(cover)) })
            elseif short then
                table.insert(skipped, { part = part, reason = short.name .. " " .. short.have .. "/" .. short.need })
            end
        end
    end
    return todo, skipped
end

-- 一次只排一個零件，修完（結果真的出現）再排下一個：前一個用掉材料之後，下一個才知道還剩什麼
function D.onRepairAll(playerObj, vehicle, tried)
    if vehicle:isRemovedFromWorld() then return end
    local entry = D.planRepairAll(playerObj, vehicle, tried)[1]
    if not entry then return end
    tried[entry.part:getId()] = true
    local part = entry.part
    local item = part:getInventoryItem()
    local before = item and item:getCondition() or part:getCondition()
    local action
    if entry.job then
        action = D.onEngineJob(playerObj, part, entry.job)
    else
        action = queueFix(playerObj, part, entry.fixingNum, entry.fixerNum)
    end
    if not action then return D.onRepairAll(playerObj, vehicle, tried) end
    D.afterAction(playerObj, action, function()
        if not item then return part:getCondition() ~= before end
        return part:getInventoryItem() ~= item or item:getCondition() ~= before
    end, function() D.onRepairAll(playerObj, vehicle, tried) end)
end

local function addRepairAll(context, playerObj, vehicle)
    if not D.sandbox("Repair", true) then return end
    local todo, skipped = D.planRepairAll(playerObj, vehicle, {})
    if #todo == 0 and #skipped == 0 then return end
    local name = getText("ContextMenu_MinidoracatAnyCar_RepairAll")
    local option = context:addOption(name, playerObj, D.onRepairAll, vehicle, {})
    local description = ""
    for i = 1, math.min(#todo, MAX_LINES) do
        description = description .. " <LINE> " .. ISVehicleMechanics.ghs .. " " .. partName(todo[i].part) .. ": " .. todo[i].label
    end
    if #todo > MAX_LINES then description = description .. " <LINE> +" .. (#todo - MAX_LINES) end
    for i = 1, math.min(#skipped, MAX_LINES) do
        description = description .. " <LINE> " .. ISVehicleMechanics.bhs .. " "
            .. getText("Tooltip_MinidoracatAnyCar_Skipped", partName(skipped[i].part), skipped[i].reason)
    end
    if #skipped > MAX_LINES then description = description .. " <LINE> +" .. (#skipped - MAX_LINES) end
    newTooltip(option, name, description)
    if #todo == 0 then option.notAvailable = true end
end

-- 玩家佇列裡已經有這個引擎的翻新：一次點擊會排到滿，再點一次不另外排
local function rebuildQueued(playerObj, part)
    for _, queued in ipairs(ISTimedActionQueue.getTimedActionQueue(playerObj).queue) do
        if queued.Type == "ISRepairEngine" and queued.part == part and queued.anycar and queued.anycar.job == "rebuild" then
            return true
        end
    end
    return false
end

-- 翻新一次排一段（最多 step 點），這段的 perform 再把下一段排在它後面；關引擎蓋跟最後一段一起排。
-- perform 時用客戶端當下的零件與品質再算一次剩幾點：多人時這段的結果多半已同步，別人一起修到滿或零件少了就少排，
-- 免得排一段注定被拒的（被拒會清掉後面的動作）；還沒同步時算出來不會比點擊時少。伺服器每段再照當下的零件與品質夾一次。
-- 多人時客戶端的 perform 要等伺服器完成這段（被拒就 forceStop，後面不排）；單人 perform 在 complete 前，被拒時後面那段也會被拒，段數有上限。
-- 不在點擊時一次排完：車輛保護類 MOD 在排入時開始計時，長的一輪尾段與關引擎蓋會過期
local function queueRebuild(playerObj, part, tool, left, cover, previous)
    local spec, vehicle = D.ENGINE.rebuild, part:getVehicle()
    local points = math.min(spec.step, left)
    local action = ISRepairEngine:new(playerObj, part, tool, spec.time, { job = "rebuild", points = points })
    if previous then ISTimedActionQueue.addAfter(previous, action) else ISTimedActionQueue.add(action) end
    if left > points then
        local perform = action.perform
        action.perform = function(self)
            local rest = D.rebuildPlan(playerObj, vehicle, left - points)
            if rest >= 1 then
                queueRebuild(playerObj, part, tool, rest, cover, self)
            elseif cover then
                ISTimedActionQueue.addAfter(self, ISCloseVehicleDoor:new(playerObj, vehicle, cover))
            end
            return perform(self)
        end
    elseif cover then
        ISTimedActionQueue.addAfter(action, ISCloseVehicleDoor:new(playerObj, vehicle, cover))
    end
    return action
end

-- 排翻新引擎或修理沒有物品的零件，回傳排進去的（第一個）動作（沒有工具、翻新已在排或零件不夠修 1 點回 nil）；
-- 走位與開引擎蓋照 ISVehicleMechanics.onRepairEngine（ISVehicleMechanics.lua:418-447）
function D.onEngineJob(playerObj, part, job)
    local spec, vehicle = D.ENGINE[job], part:getVehicle()
    local left = 0
    if job == "rebuild" then
        if rebuildQueued(playerObj, part) then return end
        left = D.rebuildPlan(playerObj, vehicle, 100)
        if left < 1 then return end
    end
    local tool = playerObj:getInventory():getFirstTagEvalRecurse(ItemTag[spec.tool], D.own(notBroken))
    if not tool then return end
    if playerObj:getVehicle() then ISVehicleMenu.onExit(playerObj) end
    ISVehiclePartMenu.toPlayerInventory(playerObj, tool)
    D.walkToPart(playerObj, part)
    local cover = part:getArea() == "Engine" and vehicle:getPartById("EngineDoor")
    if cover and not (cover:getDoor() and cover:getInventoryItem() and not cover:getDoor():isOpen()) then cover = nil end
    if cover then
        if cover:getDoor():isLocked() and VehicleUtils.RequiredKeyNotFound(cover, playerObj) then
            ISTimedActionQueue.add(ISUnlockVehicleDoor:new(playerObj, cover))
        end
        ISTimedActionQueue.add(ISOpenVehicleDoor:new(playerObj, vehicle, cover))
    end
    if job == "rebuild" then return queueRebuild(playerObj, part, tool, left, cover or nil, nil) end
    local action = ISRepairEngine:new(playerObj, part, tool, spec.time, { job = job })
    ISTimedActionQueue.add(action)
    if cover then ISTimedActionQueue.add(ISCloseVehicleDoor:new(playerObj, vehicle, cover)) end
    return action
end

local function addEngineJob(context, playerObj, part, job)
    local why, rows = D.engineNeeds(playerObj, part, job)
    -- 關掉、已經滿了、引擎狀況還沒修滿（先用原版的修理引擎）時不列
    if why == "gone" or why == "disabled" or why == "full" or why == "condition" then return end
    local name = D.jobName(job)
    local option = context:addOption(name, playerObj, D.onEngineJob, part, job)
    local spec, vehicle = D.ENGINE[job], part:getVehicle()
    -- 翻新：一次修到 100 或零件用完；材料列寫這一輪會用掉幾個，不夠修 1 點時照 engineNeeds 寫修 1 點要幾個
    local total, cost = 0, 0
    if job == "rebuild" then total, cost = D.rebuildPlan(playerObj, vehicle, 100) end
    local description = ""
    for _, row in ipairs(rows) do
        description = description .. needLine(rowName(row), row.have, total > 0 and row.item and not row.keep and cost or row.need)
    end
    local stopped = not why and blocked(playerObj, part, job)
    if stopped then
        description = description .. " <LINE> " .. ISVehicleMechanics.bhs .. " " .. getText("Tooltip_MinidoracatAnyCar_Blocked")
    end
    if job == "rebuild" then
        -- 被擋時不預告品質與時間：做不到，而且工作表被弄丟時探測動作的時間是原版的
        if total > 0 and not stopped then
            local quality = vehicle:getEngineQuality()
            -- 每段照動作自己的時間（瞬間動作、心情、手痛、體溫照原版 adjustMaxTime）加總；時間單位約 20 毫秒（NetTimedAction.java:78）。
            -- 無條件進位：寫的是「約」，寧可多 1 秒（體溫修正常有 1.0006 這種尾數，18.01 秒會寫成 19 秒）
            local ticks = 0
            for done = 0, total - 1, spec.step do
                local probe = ISRepairEngine:new(playerObj, part, nil, spec.time, { job = job, points = math.min(spec.step, total - done) })
                ticks = ticks + probe:adjustMaxTime(probe.maxTime)
            end
            description = description .. " <LINE> <LINE> <RGB:1,1,1> "
                .. getText("Tooltip_MinidoracatAnyCar_rebuild", quality, quality + total)
                .. " <LINE> " .. getText("Tooltip_MinidoracatAnyCar_RebuildTime", math.ceil(ticks / 50))
        end
    else
        local condition = part:getCondition()
        description = description .. " <LINE> <LINE> <RGB:1,1,1> " .. getText("Tooltip_MinidoracatAnyCar_heater", condition,
            math.min(100, condition + spec.gain + spec.perLevel * playerObj:getPerkLevel(Perks.Mechanics)))
    end
    newTooltip(option, name, description)
    if why or stopped then option.notAvailable = true end
end

local function allOurs(fixes)
    if fixes:isEmpty() then return false end
    for i = 0, fixes:size() - 1 do
        if not D.fixName(fixes:get(i)) then return false end
    end
    return true
end

local vanillaPartMenu = ISVehicleMechanics.doPartContextMenu
function ISVehicleMechanics:doPartContextMenu(part, x, y)
    self.context = nil -- 原版在遊戲暫停或人在車上時不開選單，這時留著 nil
    vanillaPartMenu(self, part, x, y)
    local context = self.context
    if not context then return end
    shown = {}
    for _, category in pairs(self.vehiclePart) do
        for _, row in ipairs(category.parts) do
            local id = row.part:getId()
            -- 沒有翻譯的零件，清單上寫的是翻譯鍵本身：不拿來用
            if row.name ~= "IGUI_VehiclePart" .. id then shown[id] = row.name end
        end
    end
    local playerObj = getSpecificPlayer(self.playerNum)
    addRepair(context, playerObj, part)
    local job = D.partJob(part)
    if job then addEngineJob(context, playerObj, part, job) end
    addRepairAll(context, playerObj, part:getVehicle())
    -- 關掉零件修理時，修法全是本 MOD 的零件不留原版那個空的「修理」
    local item = part:getInventoryItem()
    if item and not D.sandbox("Repair", true) and part:getScriptPart():isRepairMechanic() and allOurs(FixingManager.getFixes(item)) then
        context:removeOptionByName(getText("ContextMenu_Repair"))
    end
    -- 原版沒有選項時把選單藏起來（ISVehicleMechanics.lua:408-415）；這裡依最後的選項數再判一次
    local joypad = JoypadState.players[self.playerNum + 1]
    if context.numOptions <= 1 then
        context:setVisible(false)
        -- 原版開著選單時已把手把焦點交給它（ISVehicleMechanics.lua:410-415）；藏起來就還給機械視窗
        if joypad and joypad.focus == context then
            joypad.focus = self
            updateJoypadFocus(joypad)
        end
    elseif not context:getIsVisible() then
        context:setVisible(true)
        if joypad then
            context.mouseOver = 1
            context.origin = self
            joypad.focus = context
            updateJoypadFocus(joypad)
        end
    end
end

-- 沙盒關掉零件修理時，背包的修理選單不列本 MOD 的修法。
-- 原版有呼叫點只傳 6 個參數（ISInventoryPaneContextMenu.lua:910），vehiclePart 用 ... 原樣轉，不讀 Kahlua 留下的殘值
local vanillaFixingMenu = ISInventoryPaneContextMenu.buildFixingMenu
ISInventoryPaneContextMenu.buildFixingMenu = function(brokenObject, player, fixing, fixingNum, fixOption, subMenuFix, ...)
    if D.fixName(fixing) and not D.sandbox("Repair", true) then return end
    return vanillaFixingMenu(brokenObject, player, fixing, fixingNum, fixOption, subMenuFix, ...)
end

-- 背包右鍵：關掉零件修理時，只有本 MOD 修法的零件會剩一個空的「修理 <物品>」（ISInventoryPaneContextMenu.lua:903-911），拿掉
Events.OnFillInventoryObjectContextMenu.Add(function(player, context, items)
    if D.sandbox("Repair", true) then return end
    local prefix = getText("ContextMenu_Repair") .. " "
    for i = context.numOptions - 1, 1, -1 do
        local option = context.options[i]
        if option and option.subOption and string.sub(option.name, 1, #prefix) == prefix then
            local sub = context:getSubMenu(option.subOption)
            if not sub or sub.numOptions <= 1 then context:removeOptionByName(option.name) end
        end
    end
end)
