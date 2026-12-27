-- 讓原版的拆殘骸動作也能拆完好的車，並由伺服器重新檢查。
-- 放在 shared：多人時 complete 在伺服器執行。
require "Vehicles/TimedActions/ISRemoveBurntVehicle"
require "MinidoracatAnyCar/Parts"

local D = MinidoracatAnyCar

D.MAX_DIST = 6 -- 拆車時玩家到車中心的格數上限；最長的車身一半約 4 格

-- 原版只收這兩種（ISRemoveBurntVehicle.lua:195-196）
function D.isWreck(vehicle)
    local name = vehicle:getScript():getName()
    return string.match(name, "Burnt") ~= nil or string.match(name, "Smashed") ~= nil
end

-- 回傳：已安裝的零件數、車內各容器的物品總數
function D.count(vehicle)
    local parts, items = 0, 0
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        if part:getInventoryItem() ~= nil then parts = parts + 1 end
        local container = part:getItemContainer()
        if container ~= nil then items = items + container:getItems():size() end
    end
    return parts, items
end

-- 玩家離車中心超過 dist 格，或不在同一層
function D.far(character, vehicle, dist)
    local dx, dy = character:getX() - vehicle:getX(), character:getY() - vehicle:getY()
    return dx * dx + dy * dy > dist * dist or math.abs(character:getZ() - vehicle:getZ()) >= 1
end

-- 拖著別的車，或被別的車拖著
function D.towed(vehicle) return vehicle:getVehicleTowing() ~= nil or vehicle:getVehicleTowedBy() ~= nil end

-- 完好車的金工門檻（沙盒 DismantleWelding）；殘骸照原版不看技能
function D.dismantleSkill(vehicle)
    return D.isWreck(vehicle) and 0 or D.sandbox("DismantleWelding", 0)
end

-- 不能拆的原因；可以拆回 nil。"occupied"、"animals" 也給選單顯示用。
-- confirmedItems：玩家在確認框看到的車內物品數；nil 不檢查。三個參數都要傳（Kahlua 不替少傳的參數補 nil）
function D.blocked(character, vehicle, confirmedItems)
    if vehicle:isRemovedFromWorld() then return "gone" end
    -- 距離放最後：從遠處按右鍵或選好幾台車時，要先說別的原因，回 "far" 就表示其他都過了
    if vehicle:hasPassenger() then return "occupied" end -- BaseVehicle.java:1848
    if vehicle:getAnimals():size() > 0 then return "animals" end -- BaseVehicle.java:10713
    local skill = D.dismantleSkill(vehicle)
    if skill > 0 and character:getPerkLevel(Perks.MetalWelding) < skill then return "skill" end
    if confirmedItems ~= nil then
        local _, items = D.count(vehicle)
        if items > confirmedItems then return "items" end
    end
    if D.far(character, vehicle, D.MAX_DIST) then return "far" end
    return nil
end

-- 這個動作不能做的原因。confirmed：玩家確認過的車內物品數與「不拆拖掛中的車」（一台接一台拆）；
-- 沒經過本 MOD 選單的動作（原版殘骸入口、其他 MOD）沒有
local function refusal(action)
    local confirmed = action.confirmed
    local why = D.blocked(action.character, action.vehicle, confirmed and confirmed.dismantleItems or nil)
    if not why and confirmed and confirmed.untowed and D.towed(action.vehicle) then return "towing" end
    return why
end

-- 完好車的拆解時間乘沙盒 DismantleTimeMult；殘骸照原版
local vanillaGetDuration = ISRemoveBurntVehicle.getDuration
function ISRemoveBurntVehicle:getDuration()
    local time = vanillaGetDuration(self)
    if time <= 1 or not self.vehicle or D.isWreck(self.vehicle) then return time end
    return math.max(1, math.floor(time * D.sandbox("DismantleTimeMult", 1)))
end

-- 參數名要和動作表的欄位同名：引擎照 new 的參數名從動作表取值送到伺服器，再用它們重建動作。
-- confirmed 是 { dismantleItems = n, untowed = 真假 }，不是裸數字：別人只傳兩個參數時，Kahlua 可能留下別的值，表加欄位名才認得出來
-- confirmed 不能改成 ... 接：多人只把 new 的固定參數送到伺服器（NetTimedAction.java:41-51）
local vanillaNew = ISRemoveBurntVehicle.new
function ISRemoveBurntVehicle:new(character, vehicle, confirmed)
    local o = vanillaNew(self, character, vehicle)
    if vehicle ~= nil and o.vehicle == nil then
        o.vehicle = vehicle
        o.maxTime = o:getDuration()
    end
    if type(confirmed) == "table" and type(confirmed.dismantleItems) == "number" then o.confirmed = confirmed end
    return o
end

-- 客戶端：條件不符時動作直接中止，玩家看得到；伺服器在 complete 重新檢查
local vanillaIsValid = ISRemoveBurntVehicle.isValid
function ISRemoveBurntVehicle:isValid()
    if not vanillaIsValid(self) then return false end
    return refusal(self) == nil
end

-- 噴燈進度條上的字：完好車顯示本 MOD 的選項名稱，殘骸照原版
local vanillaUpdate = ISRemoveBurntVehicle.update
function ISRemoveBurntVehicle:update()
    vanillaUpdate(self)
    if not D.isWreck(self.vehicle) then
        self.item:setJobType(getText("ContextMenu_MinidoracatAnyCar_Dismantle"))
    end
end

-- 拆車的產出收進一個袋子放在車的位置：一台車幾百件材料只佔一個地上物件
D.BAG = "Base.Garbagebag"
D.BAG_BY = "MinidoracatAnyCar_scrapBy" -- 袋子 modData：拆車人帳號

-- 收產出的假車：原版 checkAddItem 只對 self.vehicle 呼叫 getSquare():AddWorldInventoryItem(物品, …)
-- shortcut: 假車只有 getSquare，別的 MOD 在 checkAddItem 裡對車呼叫其他方法會出錯，遇到再把其他方法轉給真的車
local function newLoot()
    local loot = { names = {}, count = {} }
    local square = {}
    function square:AddWorldInventoryItem(name)
        if not loot.count[name] then
            loot.names[#loot.names + 1] = name
            loot.count[name] = 0
        end
        loot.count[name] = loot.count[name] + 1
    end
    loot.vehicle = { getSquare = function() return square end }
    return loot
end

-- 伺服器有裝 Item Cleaner 而且開著搬移紀錄時，回傳替物品記上拆車人的函式；否則 nil
local function stamper(character)
    local C = MinidoracatCleaner
    if not C or not C.stampDrop or not C.stampMove or not C.getOption then return nil end
    local ok, on = pcall(C.getOption, "TouchTraceEnabled")
    if not ok or on == false then return nil end
    local name = character:getUsername()
    return function(item)
        C.stampDrop(item, name)
        C.stampMove(item, name)
    end
end

-- 同種材料排在一起放進袋子。袋子只記拆車人，名稱由每台客戶端用自己的語言組（client/…/ScrapBag.lua）。
-- 紀錄要在袋子落地前寫好：落地後改的不會同步給玩家
function D.dropBag(character, square, loot)
    if #loot.names == 0 then return end
    local bag = instanceItem(D.BAG)
    local inventory = bag:getInventory()
    local stamp = stamper(character)
    -- 車已經移除了：記不上搬移紀錄不能擋住材料落地
    local function mark(item)
        if stamp and not pcall(stamp, item) then
            print(D.LOG .. "item trace skipped: Item Cleaner call failed")
            stamp = nil
        end
    end
    for _, name in ipairs(loot.names) do
        for _ = 1, loot.count[name] do
            local item = instanceItem(name) -- 和原版落地用同一個建立方式；建不出來的跳過
            if item then
                inventory:AddItem(item)
                mark(item)
            end
        end
    end
    if inventory:getItems():isEmpty() then return end
    bag:getModData()[D.BAG_BY] = D.who(character)
    mark(bag)
    square:AddWorldInventoryItem(bag, 0.5, 0.5, 0)
end

local vanillaComplete = ISRemoveBurntVehicle.complete
function ISRemoveBurntVehicle:complete()
    local character, vehicle = self.character, self.vehicle
    if not character or not vehicle then return false end
    local who = D.who(character)
    local why = refusal(self)
    if why then
        print(D.LOG .. "refused (" .. why .. "): " .. who)
        return false
    end
    -- 車移除前先取資料
    local parts, items = D.count(vehicle)
    local line = string.format("SCRAP player=%s vehicle=%s id=%d at=%d,%d,%d parts=%d items=%d",
        who, tostring(vehicle:getScriptName()), vehicle:getSqlId(),
        math.floor(vehicle:getX()), math.floor(vehicle:getY()), math.floor(vehicle:getZ()), parts, items)
    local square = vehicle:getSquare()
    if square then self.anycarLoot = newLoot() end
    local ok = vanillaComplete(self)
    local loot = self.anycarLoot
    self.anycarLoot = nil
    if ok then writeLog("MinidoracatAnyCar", line) end
    if loot then D.dropBag(character, square, loot) end
    return ok
end

-- 產出倍率：每次擲骰重複 LootMult 次，小數部分當成多擲一次的機率。只有 complete 會呼叫，所以在伺服器生效
local vanillaCheckAddItem = ISRemoveBurntVehicle.checkAddItem
local function roll(action, item, baseChance)
    local got = false
    for _ = 1, D.rolls(1, D.sandbox("LootMult", 1)) do
        if vanillaCheckAddItem(action, item, baseChance) then got = true end
    end
    return got
end

-- 經過本 MOD 的 complete 時，擲骰期間把車換成收產出的假車，材料不落地；擲骰出錯也把車換回來
function ISRemoveBurntVehicle:checkAddItem(item, baseChance)
    local loot, vehicle = self.anycarLoot, self.vehicle
    if not loot then return roll(self, item, baseChance) end
    self.vehicle = loot.vehicle
    local ok, got = pcall(roll, self, item, baseChance)
    self.vehicle = vehicle
    if not ok then error(got) end
    return got
end
