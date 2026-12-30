-- 零件分類：只看物品腳本，客戶端與伺服器在開機時各做一次，結果相同。
-- 分好的零件填進 scripts 的修法（fixing）與拆解配方（craftRecipe），新車的零件不用另外列清單。
MinidoracatAnyCar = MinidoracatAnyCar or {}
local D = MinidoracatAnyCar

D.LOG = "[MinidoracatAnyCarFor42] "

function D.sandbox(key, default)
    local value = SandboxVars.MinidoracatAnyCar and SandboxVars.MinidoracatAnyCar[key]
    if value == nil then return default end
    return value
end

-- 帳號名稱可以有空白與等號，直接寫進 log 會多出假欄位
function D.who(character)
    return string.gsub(tostring(character:getUsername()), "[%c%s=%[%]]", "_")
end

-- 倍率換成擲骰次數：整數部分是次數，小數部分是多擲一次的機率
function D.rolls(base, mult)
    local total = base * mult
    local rolls = math.floor(total)
    if total > rolls and ZombRandFloat(0, 1) < total - rolls then rolls = rolls + 1 end
    return rolls
end

-- 伺服器拒絕：console 記一行，回 false 給 complete
function D.refuse(what, why, character)
    print(D.LOG .. what .. " refused (" .. why .. "): " .. D.who(character))
    return false
end

-- 在玩家身上（含袋子）找東西的條件：符合 test（沒有就傳 nil），而且不是 Pack & Throw 膠囊裡的貨物。
-- 膠囊帶在身上時引擎會一路找進去；數、列、搬、扣都要經過這裡，少一處就會用掉貨物，或數了貨物卻沒扣（免費修理）。
-- 用到時才查，兩個 MOD 的載入順序不限；沒裝 Pack & Throw 時原樣回傳 test，找法和成本都照舊
function D.own(test)
    local inCapsule = MinidoracatPackThrow and MinidoracatPackThrow.inCapsule
    if not inCapsule then return test end
    return function(item) return (test == nil or test(item)) and not inCapsule(item) end
end

-- 身上（含袋子）有幾個 fullType
function D.ownCount(inventory, fullType)
    local own = D.own(nil)
    if own then return inventory:getCountTypeEvalRecurse(fullType, own) end
    return inventory:getCountTypeRecurse(fullType)
end

-- 身上（含袋子）全部的 fullType
function D.ownItems(inventory, fullType)
    local own = D.own(nil)
    if own then return inventory:getAllTypeEvalRecurse(fullType, own) end
    return inventory:getAllTypeRecurse(fullType)
end

-- 從玩家身上（含袋子）拿走 count 個 fullType，並同步給客戶端
function D.takeItems(inventory, fullType, count)
    local own = D.own(nil)
    local items = own and inventory:getSomeTypeEvalRecurse(fullType, own, count) or inventory:getSomeTypeRecurse(fullType, count)
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local container = item:getContainer()
        container:DoRemoveItem(item)
        sendRemoveItemFromContainer(container, item)
    end
end

-- 照順序比對物品短名（小寫）裡的字，第一個符合的就是類別；都不符合的歸 Accessory
D.RULES = {
    { "Armor", { "armor", "armour", "protection" } },
    { "Tire", { "tire", "tyre", "wheel" } },
    { "Brake", { "brake" } },
    { "Suspension", { "suspension" } },
    { "Window", { "windshield", "window", "sunroof" } },
    { "Hood", { "enginedoor", "hood" } },
    { "TrunkLid", { "trunkdoor", "trunklid", "tailgate" } },
    -- 卡車與拖車的油箱、水箱名稱只有 tank（Tank125、1000Tank）
    { "GasTank", { "gastank", "tank" } },
    { "GloveBox", { "glovebox" } },
    { "Trunk", { "trunk", "roofrack", "toolbox", "bedcover", "bedcap" } },
    { "Door", { "door" } },
    -- 置物箱、工具箱的蓋子；放在 Door 後面，滑門（SlideDoor）才不會被 lid 吃掉
    { "TrunkLid", { "lid" } },
    { "Seat", { "seat", "chair" } },
    { "Muffler", { "muffler" } },
    { "Battery", { "battery" } },
    { "Armor", { "bumper", "bullbar", "guard" } },
}

function D.classify(typeName)
    local name = string.lower(typeName)
    for _, rule in ipairs(D.RULES) do
        for _, word in ipairs(rule[2]) do
            if string.find(name, word, 1, true) then return rule[1] end
        end
    end
    return "Accessory"
end

-- 本 MOD 的修法名稱是 AnyCar_<類別>_<修法>；回傳類別與修法，別人的修法回 nil
function D.fixName(fixing)
    return string.match(fixing:getName(), "^AnyCar_(%a+)_(%a+)$")
end

D.partsByClass = {} -- 類別 -> { 物品全名, ... }
D.salvageReady = {} -- 類別 -> true：拆解配方的零件那一列確定加上了（OnTest、OnAddToMenu 看它）

function D.registerParts()
    local scripts = getScriptManager()
    local ours, taken = {}, {}
    local fixings = scripts:getAllFixing(ArrayList.new())
    for i = 0, fixings:size() - 1 do
        local fixing = fixings:get(i)
        local class = D.fixName(fixing)
        if class then
            ours[class] = ours[class] or {}
            table.insert(ours[class], fixing)
        else
            -- 原版或別的 MOD 已經有修法的零件，不再加一套
            local required = fixing:getRequiredItem()
            for j = 0, required and required:size() - 1 or -1 do taken[required:get(j)] = true end
        end
    end

    D.partsByClass = {}
    local untyped = 0
    local items = scripts:getAllItems()
    for i = 0, items:size() - 1 do
        local script = items:get(i)
        -- 車輛零件：物品腳本有 VehicleType 的都算（工具、油桶、燈泡、收音機都沒有）。
        -- 車輛 MOD 沒寫 VehicleType 的零件：有寫 ConditionMax（沒寫時引擎給 10）而且名稱認得出類別才算。
        -- 認不出類別的多半不是車的零件（別的 MOD 的機具、警示燈）；電池不收（電動車 MOD 的高壓電池）
        local part = script:isMechanicsLoot() and script:getConditionMax() > 0
        if part and not script:getItemType() then
            -- 沒有 ItemType 的物品 instanceItem 在 Java 丟 NPE（Item.java:1485 沒有對應分支，:1828 對 null 取值），Kahlua 印錯誤堆疊後回 nil
            untyped = untyped + 1
        elseif part then
            local full = script:getFullName()
            local class = D.classify(script:getName())
            local item = instanceItem(full)
            if item and (item:getMechanicType() > 0
                or script:getConditionMax() > 10 and class ~= "Accessory" and class ~= "Battery") then
                D.partsByClass[class] = D.partsByClass[class] or {}
                table.insert(D.partsByClass[class], full)
                if not taken[full] then
                    for _, fixing in ipairs(ours[class] or {}) do
                        if not fixing:getRequiredItem():contains(full) then fixing:addRequiredItem(full) end
                    end
                end
            end
        end
    end
    if untyped > 0 then print(D.LOG .. "skipped " .. untyped .. " vehicle parts without ItemType") end

    -- 拆解配方：腳本只寫工具，零件那一列在這裡加上。這一類沒有零件、或那一列沒加上，配方就關著（OnTest 看 salvageReady）
    D.salvageReady = {}
    for class, list in pairs(D.partsByClass) do
        local pool = D.SALVAGE[class]
        local recipe = pool and scripts:getCraftRecipe("AnyCarSalvage" .. class)
        if pool and not recipe then print(D.LOG .. "salvage recipe missing: AnyCarSalvage" .. class) end
        if recipe then
            if recipe:getInputs():size() == pool.tools then
                local ok, err = pcall(function()
                    recipe:Load(recipe:getName(), "craftRecipe " .. recipe:getName() .. " { inputs { item 1 ["
                        .. table.concat(list, ";") .. "] mode:destroy flags[AllowDestroyedItem;ItemCount], } }")
                end)
                if not ok then print(D.LOG .. "salvage recipe " .. class .. " load failed: " .. tostring(err)) end
            end
            local inputs = recipe:getInputs():size()
            if inputs == pool.tools + 1 then
                D.salvageReady[class] = true
            else
                print(D.LOG .. "salvage recipe " .. class .. " off: " .. inputs .. " inputs, script tools " .. pool.tools)
            end
        end
    end
end

-- 舊格式的車輛 MOD 零件（只寫 Type = Normal）42.13 起沒有 ItemType，要等前置 MOD（KI5 的 damnlib）在 OnGameBoot 補上。
-- 引擎照索引跑 OnGameBoot 的清單、每次重讀長度（Event.java:31、:52），開機當中再加進去的排在這一輪最後，
-- 所以分類不受 MOD 載入順序影響。先 Remove：同一個 Lua 環境再觸發一次 OnGameBoot 時不會加兩份
function D.registerPartsLast()
    Events.OnGameBoot.Remove(D.registerParts)
    Events.OnGameBoot.Add(D.registerParts)
end

Events.OnGameBoot.Add(D.registerPartsLast)
