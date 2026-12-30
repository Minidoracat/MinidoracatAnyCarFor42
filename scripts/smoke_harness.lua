--[[
煙霧測試骨架：用假的 PZ 全域載入**真正的** MOD Lua，跑行為情境並斷言結果。

    lua scripts/smoke_harness.lua        （repo 根目錄執行；標準 Lua 5.2 以上：參數名斷言用 debug.getlocal(函式, n)）

為什麼需要（兩類 luac -p 抓不到的錯誤，皆為正式服實際事故）：
- 改函式簽章漏改呼叫點：語法完全合法，要等該路徑真的執行才炸
  （實例：hotspotKey 兩參數改三參數，刪除成功後的 log 聚合路徑必崩）
- 邏輯回歸：安全把關（範圍／阻隔／保護規則）被改壞時，「執行到並斷言」是唯一防線

限制（必須誠實面對）：這是標準 Lua，不是遊戲的 Kahlua。
- 標準 Lua 有 next/xpcall，Kahlua 沒有——本 harness **測不出**誤用，
  那由 scripts/verify_mod.py 的靜態掃描負責（發版前兩者都要跑）
- Kahlua 專屬行為（table.sort 遞迴深度、Java instance field 不暴露、rawget 呼叫形式、
  每個 table 都是 LinkedHashMap 的記憶體成本）只能靠反編譯查證與實機測試

寫情境的原則：
- 情境要「執行到會炸的路徑」——刪除後的收尾、跨 tick 的第二輪、聚合輸出，都是重災區
- 安全邊界要有**反面**斷言（範圍外／被阻隔／受保護的對象必須存活），不是只測 happy path
- 新防線寫完先「植入違規證明它會抓」再信任它——測不出來的測試等於沒有測試
]]

-- 家族佈局固定，直接填死最省事；scaffold 時由模板替換佔位符
local MEDIA = "MOD/MinidoracatAnyCarFor42/Contents/mods/MinidoracatAnyCarFor42/42/media/lua"

-- ===== 假的 PZ 全域（依 MOD 實際用到的 API 增補）=====
-- 起始時間要夠大：週期類邏輯常寫成 now - lastAt >= interval 而 lastAt 初值 0，
-- 從 0 起跳會讓第一輪永遠不觸發（遊戲的 getTimestampMs 本來就是大數）
local nowMs = 5000000
local logLines = {}

function getTimestampMs() return nowMs end
function isClient() return false end
function isServer() return true end
function writeLog(_, text) logLines[#logLines + 1] = text end
function getText(key) return key end

local tickHandlers, clientCommandHandlers, bootHandlers = {}, {}, {}
Events = setmetatable({}, {
    __index = function(_, name)
        return {
            Add = function(fn)
                if name == "OnTick" then tickHandlers[#tickHandlers + 1] = fn
                elseif name == "OnGameBoot" then bootHandlers[#bootHandlers + 1] = fn
                elseif name == "OnClientCommand" then clientCommandHandlers[#clientCommandHandlers + 1] = fn end
            end,
            Remove = function(fn)
                local list = name == "OnGameBoot" and bootHandlers or tickHandlers
                for i = #list, 1, -1 do if list[i] == fn then table.remove(list, i) end end
            end,
        }
    end,
})

-- java 風格清單（size()/get(i)，0-based）——PZ 回傳的容器幾乎都是這個形狀
local function javaList(items)
    return {
        size = function() return #items end,
        get = function(_, i) return items[i + 1] end,
        _raw = items,
    }
end

-- ===== 載入受測程式碼 =====
local loaded = {}
function require(name)
    if loaded[name] then return true end
    loaded[name] = true
    for _, dir in ipairs({ "shared", "server", "client" }) do
        local chunk = loadfile(MEDIA .. "/" .. dir .. "/" .. name .. ".lua")
        if chunk then chunk() return true end
    end
    error("require 找不到: " .. name)
end

-- 假的原版動作：只保留本 MOD 會包到的行為（ISRemoveBurntVehicle.lua:60-203）
local rolls, randFloat = 0, 0.99
function ZombRandFloat() return randFloat end
SandboxVars = { MinidoracatAnyCar = { LootMult = 1.0 } }
ISRemoveBurntVehicle = {}
ISRemoveBurntVehicle.__index = ISRemoveBurntVehicle
function ISRemoveBurntVehicle:new(character, vehicle)
    local o = setmetatable({ character = character }, self)
    local name = vehicle and vehicle:getScript():getName() or ""
    if name:match("Burnt") or name:match("Smashed") then o.vehicle = vehicle end
    o.maxTime = o:getDuration()
    return o
end
function ISRemoveBurntVehicle:getDuration() return self.vehicle and 800 or 0 end
function ISRemoveBurntVehicle:isValid() return self.vehicle ~= nil and not self.vehicle:isRemovedFromWorld() end
function ISRemoveBurntVehicle:checkAddItem(item)
    rolls = rolls + 1
    self.vehicle:getSquare():AddWorldInventoryItem(item, 0.1, 0.2, 0)
    if vanillaBoom and item == "SteelBar" then error("vanilla roll broke") end
    return true
end
function ISRemoveBurntVehicle:complete()
    if not self.vehicle then return false end
    for _, item in ipairs({ "ScrapMetal", "SteelBar", "ScrapMetal", "IronScrap " }) do self:checkAddItem(item, 12) end
    self.vehicle.removed = true
    return true
end
loaded["Vehicles/TimedActions/ISRemoveBurntVehicle"] = true

require "MinidoracatAnyCar/Dismantle"

local function fakeVehicle(script, opts)
    opts = opts or {}
    local v = { removed = false, x = 100.5, y = 200.5, z = 0, passengers = opts.passengers or 0, animals = opts.animals or {} }
    if not opts.noSquare then
        v.square = { dropped = {} }
        function v.square:AddWorldInventoryItem(item) self.dropped[#self.dropped + 1] = item; return item end
    end
    function v:getSquare() return self.square end
    function v:getAreaCenter(area) return area ~= self.noArea and {} or nil end
    function v:getScript() return { getName = function() return script end } end
    function v:getScriptName() return "Base." .. script end
    function v:isRemovedFromWorld() return self.removed end
    function v:getX() return self.x end
    function v:getY() return self.y end
    function v:getZ() return self.z end
    function v:getSqlId() return 48213 end
    function v:hasPassenger() return self.passengers > 0 end
    function v:getAnimals() return javaList(self.animals) end
    local parts = {
        { getInventoryItem = function() return {} end, getItemContainer = function() return { getItems = function() return javaList({ 1, 2, 3 }) end } end },
        { getInventoryItem = function() return nil end, getItemContainer = function() return nil end },
    }
    function v:getPartCount() return #parts end
    function v:getPartByIndex(i) return parts[i + 1] end
    return v
end

local function fakePlayer(x, y, z, name)
    return { getX = function() return x end, getY = function() return y end, getZ = function() return z or 0 end,
        getUsername = function() return name or "tester" end }
end
-- 假的袋子與物品：建不出名稱不存在的物品（原版清單裡有一個尾巴多空白的名稱）
local stampLog = {}
local function fakeLootItem(name)
    local item = { name = name, stamps = {}, modData = {} }
    function item:getDisplayName() return self.custom or "Garbage Bag" end
    function item:setName(text) self.custom = text end
    function item:getModData() return self.modData end
    function item:hasModData() return next(self.modData) ~= nil end
    function item:isCustomName() return self.renamed == true end
    function item:getFullType() return self.name end
    return item
end
local function fakeBag(full)
    local bag = fakeLootItem(full)
    bag.items = {}
    function bag:getInventory()
        local items = self.items
        return {
            AddItem = function(_, item) items[#items + 1] = item; return item end,
            getItems = function() return { isEmpty = function() return #items == 0 end } end,
        }
    end
    return bag
end
function instanceItem(full)
    if full == "Base.Garbagebag" then return fakeBag(full) end
    if full:match(" $") then return nil end
    return fakeLootItem(full)
end

-- ===== 測試工具 =====
local failures = 0
local function check(ok, label)
    if ok then print("  PASS  " .. label)
    else failures = failures + 1; print("  FAIL  " .. label) end
end

local function runTicks(count)
    for _ = 1, count do
        local handlers = {}
        for i, fn in ipairs(tickHandlers) do handlers[i] = fn end
        for _, fn in ipairs(handlers) do fn() end
    end
end

-- ===== 情境 =====
local near = fakePlayer(101.5, 201.5)

print("情境一：完好車也能建立動作，殘骸照原版")
local intact = fakeVehicle("CarNormal")
local action = ISRemoveBurntVehicle:new(near, intact)
check(action.vehicle == intact and action.maxTime == 800, "完好車：vehicle 補上、maxTime 重算")
check(ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormalBurnt")).maxTime == 800, "燒毀車：照原版")
check(ISRemoveBurntVehicle:new(near, nil).vehicle == nil, "沒有車：不補")

print("情境二：伺服器通過檢查，拆掉並記一行")
rolls = 0
check(action:complete() == true and intact.removed, "完好車移除")
check(#logLines == 1 and logLines[1] == "SCRAP player=tester vehicle=Base.CarNormal id=48213 at=100,200,0 parts=1 items=3",
    "log 一行：" .. tostring(logLines[1]))
check(action:complete() == false and #logLines == 1, "同一台再拆：已移除，不產出不記錄")

local spoof = ISRemoveBurntVehicle:new(fakePlayer(101.5, 201.5, 0, "a player=admin\nid=1"), fakeVehicle("CarNormal"), nil)
spoof:complete()
check(logLines[#logLines]:match("^SCRAP player=a_player_admin_id_1 vehicle=") ~= nil, "帳號名稱的空白、等號、換行不會變成假欄位")
table.remove(logLines)

print("情境三：檢查不過就不產出、不刪車、不記錄")
local function refused(label, player, vehicle, confirmed)
    rolls = 0
    local n = #logLines
    local a = ISRemoveBurntVehicle:new(player, vehicle, confirmed)
    check(a:complete() == false and not vehicle.removed and rolls == 0 and #logLines == n, label)
end
refused("距離太遠", fakePlayer(108, 200.5), fakeVehicle("CarNormal"))
refused("不同樓層", fakePlayer(101.5, 201.5, 1), fakeVehicle("CarNormal"))
refused("車上有人", near, fakeVehicle("CarNormal", { passengers = 1 }))
refused("拖車上有動物", near, fakeVehicle("TrailerAnimal", { animals = { {} } }))
refused("燒毀車也檢查距離", fakePlayer(108, 200.5), fakeVehicle("CarNormalBurnt"))
check(ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormal", { passengers = 1 })):isValid() == false, "客戶端 isValid 同步中止")
check(MinidoracatAnyCar.blocked(fakePlayer(120, 200), fakeVehicle("CarNormal", { passengers = 1 }), nil) == "occupied", "從遠處看：先回車上有人，選單才顯示得出原因")
check(debug.getlocal(ISRemoveBurntVehicle.new, 2) == "character" and debug.getlocal(ISRemoveBurntVehicle.new, 3) == "vehicle" and debug.getlocal(ISRemoveBurntVehicle.new, 4) == "confirmed", "new 的參數名和動作欄位同名（多人靠它送參數）")

print("情境三之二：確認後車內物品變多就不拆")
local function withItems(n) return ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormal"), n and { dismantleItems = n }) end
check(withItems(2):isValid() == false and withItems(2):complete() == false, "確認時 2 件、現在 3 件：中止且伺服器拒絕")
refused("確認時 0 件、現在 3 件（走 refused 斷言：不產出不刪車不記錄）", near, fakeVehicle("CarNormal"), { dismantleItems = 0 })
check(ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormal"), 0):complete() == true, "第三個參數不是確認表（別人少傳留下的值）：當成沒有確認")
check(withItems(3):complete() == true and withItems(5):complete() == true, "確認的數量沒變或變少：照拆")
check(withItems(nil):complete() == true, "沒經過確認流程的動作（原版入口、其他 MOD）：不檢查數量")

print("情境四：LootMult 決定擲骰次數")
local function rollsAt(mult, rand)
    SandboxVars.MinidoracatAnyCar.LootMult = mult
    randFloat = rand
    rolls = 0
    local got = ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormal")):checkAddItem("ScrapMetal", 12)
    return rolls, got
end
check(rollsAt(1.0, 0) == 1, "1.0：一次（原版）")
check(rollsAt(3.0, 0) == 3, "3.0：三次")
local n0, got0 = rollsAt(0.0, 0)
check(n0 == 0 and got0 == false, "0.0：不擲、不加額外經驗")
check(rollsAt(1.5, 0.4) == 2 and rollsAt(1.5, 0.6) == 1, "1.5：一半機率多擲一次")
SandboxVars.MinidoracatAnyCar = nil
rolls = 0
check(ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormal")):checkAddItem("x", 1) == true and rolls == 1, "沒有沙盒值：當成 1.0")

print("情境四之二：拆車的產出收進一個袋子")
local function scrap(mult, player)
    SandboxVars.MinidoracatAnyCar = { LootMult = mult }
    local car = fakeVehicle("CarNormal")
    local a = ISRemoveBurntVehicle:new(player or near, car)
    check(a:complete() == true and a.vehicle == car and a.anycarLoot == nil, "倍率 " .. mult .. "：拆掉，動作上的車換回來")
    return car.square.dropped
end
local function names(bag)
    local list = {}
    for i, item in ipairs(bag.items) do list[i] = item.name end
    return table.concat(list, ",")
end
local dropped = scrap(1)
check(#dropped == 1 and dropped[1].name == "Base.Garbagebag", "地上只多一個袋子")
check(names(dropped[1]) == "ScrapMetal,ScrapMetal,SteelBar", "材料都在袋子裡、同種排在一起、建不出的跳過：" .. names(dropped[1]))
check(dropped[1].modData.MinidoracatAnyCar_scrapBy == "tester" and dropped[1].custom == nil, "袋子記下拆車人，伺服器不替它取名")
check(next(dropped[1].stamps) == nil and next(dropped[1].items[1].stamps) == nil, "沒裝 Item Cleaner：不記")
check(#scrap(2)[1].items == 6, "倍率 2：六件都在同一個袋子")
check(#scrap(0) == 0, "倍率 0：沒有產出就沒有袋子")
check(scrap(1, fakePlayer(101.5, 201.5, 0, "a b=c"))[1].modData.MinidoracatAnyCar_scrapBy == "a_b_c", "袋子上的帳號照 log 的規則清理")

-- 客戶端：物品清單重整前，用這台客戶端的語言替拆車袋子取名
local refreshed = 0
ISInventoryPane = { refreshContainer = function() refreshed = refreshed + 1 end }
ISInventoryPage = { refreshBackpacks = function() refreshed = refreshed + 1 end }
loaded["ISUI/ISInventoryPane"], loaded["ISUI/ISInventoryPage"] = true, true
function getItemName() return "垃圾袋" end
require "MinidoracatAnyCar/ScrapBag"
local plain, renamed = fakeBag("Base.Garbagebag"), scrap(1)[1]
renamed.renamed, renamed.custom = true, "我的袋子"
local listed = { dropped[1], plain, renamed }
ISInventoryPane.refreshContainer({ inventory = { getAllTypeRecurse = function() return javaList(listed) end, getContainingItem = function() return nil end } })
check(dropped[1].custom == "垃圾袋 (tester)" and refreshed == 1, "拆車袋子：客戶端語言的名稱加拆車人，再照原版重整")
check(plain.custom == nil and renamed.custom == "我的袋子", "一般垃圾袋與玩家自己改過名字的不動")
-- 原版會直接選中地上的袋子：清單列的是袋子裡的東西，袋子自己也要取名
local opened = scrap(1)[1]
ISInventoryPane.refreshContainer({ inventory = { getAllTypeRecurse = function() return javaList({}) end, getContainingItem = function() return opened end } })
check(opened.custom == "垃圾袋 (tester)", "清單開的是拆車袋子本身：袋子也取名")
-- 建袋子按鈕之前，腳邊九格的袋子先取名
local onFloor = scrap(1)[1]
local floorAt = { getX = function() return 5 end, getY = function() return 5 end, getZ = function() return 0 end }
function getSpecificPlayer() return { getCurrentSquare = function() return floorAt end } end
function getCell()
    return { getGridSquare = function(_, x, y)
        if x ~= 6 or y ~= 4 then return nil end
        return { getWorldObjects = function() return javaList({ { getItem = function() return onFloor end }, { getItem = function() return nil end } }) end }
    end }
end
local before = refreshed
ISInventoryPage.refreshBackpacks({ player = 0 })
check(onFloor.custom == "垃圾袋 (tester)" and refreshed == before + 1, "物品欄重建袋子按鈕前：腳邊的拆車袋子已經取名")
onFloor.custom = nil
ISInventoryPage.refreshBackpacks({ player = 0, onCharacter = true })
check(onFloor.custom == nil and refreshed == before + 2, "玩家自己的物品欄：不掃地上")

local logsBefore = #logLines
local stuck = fakeVehicle("CarNormal")
function stuck.square:AddWorldInventoryItem() error("square broke") end
check(pcall(function() return ISRemoveBurntVehicle:new(near, stuck):complete() end) == false and #logLines == logsBefore + 1,
    "袋子放不下去：車已經移除，紀錄照樣寫")

local loose = fakeVehicle("CarNormal")
ISRemoveBurntVehicle:new(near, loose):checkAddItem("ScrapMetal", 12)
check(#loose.square.dropped == 1 and loose.square.dropped[1] == "ScrapMetal", "沒經過本 MOD 的 complete：照原版落地")
local noSquare = fakeVehicle("CarNormal", { noSquare = true })
check(pcall(function() return ISRemoveBurntVehicle:new(near, noSquare):complete() end) == false, "車沒有所在的格子：照原版（出錯、不吞產出）")

-- 有裝 Item Cleaner：袋子與袋內每件都記上拆車人，而且在袋子落地前
local traceOn = true
local onGround = 0
MinidoracatCleaner = {
    getOption = function(key) if key == "TouchTraceEnabled" then return traceOn end end,
    stampDrop = function(item, name) item.stamps.drop = name; stampLog[#stampLog + 1] = onGround end,
    stampMove = function(item, name) item.stamps.move = name end,
}
local stampedCar = fakeVehicle("CarNormal")
local vanillaDrop = stampedCar.square.AddWorldInventoryItem
function stampedCar.square:AddWorldInventoryItem(item) onGround = onGround + 1; return vanillaDrop(self, item) end
ISRemoveBurntVehicle:new(fakePlayer(101.5, 201.5, 0, "kenzo"), stampedCar):complete()
local stamped = stampedCar.square.dropped[1]
local allStamped = stamped.stamps.drop == "kenzo" and stamped.stamps.move == "kenzo"
for _, item in ipairs(stamped.items) do allStamped = allStamped and item.stamps.drop == "kenzo" and item.stamps.move == "kenzo" end
check(allStamped and #stampLog == 4, "袋子與三件材料都記上拆車人")
local late = false
for _, at in ipairs(stampLog) do late = late or at > 0 end
check(onGround == 1 and not late, "都在袋子落地前記好")
traceOn = false
check(next(scrap(1)[1].stamps) == nil, "Item Cleaner 關掉搬移紀錄：不記")
traceOn = true
MinidoracatCleaner.stampDrop = function() error("cleaner broke") end
check(#scrap(1)[1].items == 3, "Item Cleaner 記錄時出錯：袋子與材料照樣落地")
MinidoracatCleaner.getOption = function() error("cleaner broke") end
check(#scrap(1)[1].items == 3, "Item Cleaner 讀選項出錯：不記，袋子照樣落地")
MinidoracatCleaner = nil

vanillaBoom = true
local boomCar = fakeVehicle("CarNormal")
local boom = ISRemoveBurntVehicle:new(near, boomCar)
check(pcall(function() return boom:complete() end) == false and boom.vehicle == boomCar and not boomCar.removed and #boomCar.square.dropped == 0,
    "擲骰途中出錯：錯誤照樣往外傳、動作上的車換回來、車還在、沒有袋子")
vanillaBoom = false

-- ===== 修理、零件拆解、引擎：假的原版類別與 Java 物件 =====
SandboxVars.MinidoracatAnyCar = {}
local SB = SandboxVars.MinidoracatAnyCar
Perks = { Mechanics = "Mechanics", MetalWelding = "MetalWelding", Electricity = "Electricity", FromString = function(name) return name end }
ItemTag = { WRENCH = "wrench", SCREWDRIVER = "screwdriver", FILE = "file", SMALL_FILES = "smallfiles", CAR_KEY = "carkey",
    BLOW_TORCH = "torch", WELDING_MASK = "mask" }
CharacterTrait = { BURGLAR = "burglar" }
IsoObjectChange = { MECHANIC_ACTION_DONE = "done" }
function instanceof(object, class) return type(object) == "table" and object.class == class end
local xpGiven = {}
function addXp(_, perk, amount) xpGiven[#xpGiven + 1] = perk .. "=" .. amount end
function sendRemoveItemFromContainer() end

local function fakeItem(full, opts)
    opts = opts or {}
    local item = { full = full, uses = opts.uses, cond = opts.cond or 100, max = 100, tag = opts.tag,
        class = opts.class or opts.uses and "DrainableComboItem" or "InventoryItem" }
    function item:getFullType() return self.full end
    function item:getType() return (self.full:gsub("^.-%.", "")) end
    function item:getCurrentUses() return self.uses end
    function item:getCondition() return self.cond end
    function item:getConditionMax() return self.max end
    function item:isBroken() return self.broken == true end
    function item:getContainer() return self.container end
    function item:hasTag(tag) return self.tag == tag end
    function item:getKeyId() return self.keyId or -1 end
    function item:setKeyId(id) self.keyId = id end
    -- 原版 getName 會加損壞、磨損等前綴，getDisplayName 才是存著的名字
    function item:getName() return "Worn, " .. (self.name or self.full) end
    function item:getDisplayName() return self.name or self.full end
    function item:setName(name) self.name = name end
    function item:getColor() return self.color end
    function item:setColor(color) self.color = color end
    function item:setCustomColor(custom) self.customColor = custom end
    function item:getWorldItem() return self.worldItem end
    function item:setWorldItem(w) self.worldItem = w end
    function item:getAmmoType() return self.ammoType end
    function item:setRoundChambered(on) self.chambered = on end
    function item:setCurrentAmmoCount(n) self.ammo = n end
    return item
end

-- main：主背包的物品；bag：背包裡的袋子裡的物品（Recurse 類的查得到，主背包清單沒有）
local function fakeInventory(main, bag)
    local inv = { main = main, bag = bag or {} }
    for _, item in ipairs(main) do item.container = inv end
    for _, item in ipairs(inv.bag) do item.container = inv end
    -- 引擎連短名相同的別種物品也算同型別（ItemContainer.compareType），條件要回傳真正的 true 才算
    local function same(item, full) return item.full == full or item:getType() == full end
    local function all()
        local list = {}
        for _, item in ipairs(inv.main) do list[#list + 1] = item end
        for _, item in ipairs(inv.bag) do list[#list + 1] = item end
        return list
    end
    function inv:getItems() return javaList(self.main) end
    function inv:getCountTypeRecurse(full)
        local n = 0
        for _, item in ipairs(all()) do if same(item, full) then n = n + 1 end end
        return n
    end
    function inv:getSomeTypeRecurse(full, count)
        local list = {}
        for _, item in ipairs(all()) do if same(item, full) and #list < count then list[#list + 1] = item end end
        return javaList(list)
    end
    function inv:getAllTypeRecurse(full)
        local list = {}
        for _, item in ipairs(all()) do if same(item, full) then list[#list + 1] = item end end
        return javaList(list)
    end
    -- 這兩個只有裝了 Pack & Throw 才該走到：沒裝時的找法要和以前一模一樣
    function inv:getCountTypeEvalRecurse(full, fn)
        assert(MinidoracatPackThrow, "沒裝 Pack & Throw 卻改用 getCountTypeEvalRecurse")
        return self:getAllTypeEvalRecurse(full, fn):size()
    end
    function inv:getSomeTypeEvalRecurse(full, fn, count)
        assert(MinidoracatPackThrow, "沒裝 Pack & Throw 卻改用 getSomeTypeEvalRecurse")
        local found, list = self:getAllTypeEvalRecurse(full, fn)._raw, {}
        for i = 1, math.min(count, #found) do list[i] = found[i] end
        return javaList(list)
    end
    function inv:getBestTypeEvalRecurse(full, comparator)
        local best
        for _, item in ipairs(all()) do if same(item, full) and (not best or comparator(item, best) > 0) then best = item end end
        return best
    end
    function inv:getFirstTagEvalRecurse(tag, fn)
        for _, item in ipairs(all()) do if item.tag == tag and fn(item) == true then return item end end
        return nil
    end
    function inv:getFirstTypeEvalRecurse(full, fn)
        for _, item in ipairs(all()) do if same(item, full) and fn(item) == true then return item end end
        return nil
    end
    function inv:getAllTypeEvalRecurse(full, fn)
        local list = {}
        for _, item in ipairs(all()) do if same(item, full) and fn(item) == true then list[#list + 1] = item end end
        return javaList(list)
    end
    function inv:getFirstEvalRecurse(fn)
        for _, item in ipairs(all()) do if fn(item) == true then return item end end
        return nil
    end
    function inv:containsEvalRecurse(fn) return self:getFirstEvalRecurse(fn) ~= nil end
    function inv:getAllEvalRecurse(fn)
        local list = {}
        for _, item in ipairs(all()) do if fn(item) == true then list[#list + 1] = item end end
        return javaList(list)
    end
    function inv:getCountEvalRecurse(fn) return self:getAllEvalRecurse(fn):size() end
    function inv:getCharacter() return self.owner end
    -- 原版只找主背包與鑰匙圈（ItemContainer.haveThisKeyId）
    function inv:haveThisKeyId(id)
        for _, item in ipairs(self.main) do if item.keyId == id then return item end end
        return nil
    end
    function inv:DoRemoveItem(item)
        for _, list in ipairs({ self.main, self.bag }) do
            for i = #list, 1, -1 do if list[i] == item then table.remove(list, i) end end
        end
    end
    return inv
end

local function mechanic(perks, main, bag, x)
    local inv = fakeInventory(main or {}, bag)
    local p = fakePlayer(x or 101.5, 201.5)
    inv.owner = p
    function p:getPerkLevel(perk) return perks[perk] or 0 end
    function p:getInventory() return inv end
    function p:sendObjectChange() end
    function p:isTimedActionInstant() return false end
    return p, inv
end

-- 身上帶著 Pack & Throw 膠囊（GitHub issue #6）：膠囊的東西排在自己的前面、每樣都是兩倍，最容易被誤拿。
-- kit() 是自己帶的一份；try(main, bag) 做一次，回傳有沒有做成；left 是做成之後自己還剩幾份（消耗品算次數）。
-- needs：少一件就做不成的東西，逐樣拿掉一件自己的、只留膠囊裡的：都要被擋，而且自己的一件都不少
function capsuleCases(label, kit, left, needs, try)
    local function total(items)
        local n = 0
        for _, item in ipairs(items) do
            for _, held in ipairs(item.container and item.container:getAllEvalRecurse(function(x) return x == item end)._raw or {}) do
                n = n + (held.uses or 1)
            end
        end
        return n
    end
    MinidoracatPackThrow = { inCapsule = function(item) return item.cargo == true end }
    local cases = { { "自己的在主背包", true, "main" }, { "自己的在袋子", true, "bag" }, { "只有膠囊有", true }, { "沒帶膠囊", false, "main" } }
    for _, full in ipairs(needs) do cases[#cases + 1] = { "少一件 " .. full, true, "main", full } end
    for _, case in ipairs(cases) do
        local name, capsule, where, missing = case[1], case[2], case[3], case[4]
        local main, bag, cargo, own, before = {}, {}, {}, where and kit() or {}, 0
        for _ = 1, capsule and 2 or 0 do
            for _, item in ipairs(kit()) do
                item.cargo, bag[#bag + 1], cargo[#cargo + 1], before = true, item, item, before + (item.uses or 1)
            end
        end
        for i, item in ipairs(missing and own or {}) do if item.full == missing then table.remove(own, i) break end end
        local can, expect = where ~= nil and not missing, left
        if not can then expect = 0 end
        for _, item in ipairs(own) do
            table.insert(where == "main" and main or bag, item)
            if not can then expect = expect + (item.uses or 1) end
        end
        local done = try(main, bag)
        check(done == can and total(own) == expect and total(cargo) == before, label .. "，" .. name .. "："
            .. (can and "只用自己的" or "當成沒有") .. "、膠囊不變（做成 " .. tostring(done) .. "、自己剩 " .. total(own) .. "、膠囊 "
            .. before .. " -> " .. total(cargo) .. "）")
    end
    MinidoracatPackThrow = nil
end

local function fakeFixer(full, uses, skills)
    local list = {}
    for name, level in pairs(skills or {}) do
        list[#list + 1] = { getSkillName = function() return name end, getSkillLevel = function() return level end }
    end
    return { getFixerName = function() return full end, getNumberOfUse = function() return uses end,
        getFixerSkills = function() return skills and javaList(list) or nil end }
end

local function fakeFixing(name, fixers, global)
    local required = {}
    local f = {}
    function f:getName() return name end
    function f:getFixers() return javaList(fixers) end
    function f:getGlobalItem() return global end
    function f:getRequiredItem()
        local list = javaList(required)
        function list:contains(full) for _, v in ipairs(required) do if v == full then return true end end return false end
        return list
    end
    function f:addRequiredItem(full) required[#required + 1] = full end
    return f
end

-- 假的 FixingManager：照原版的順序，先把狀況加 10 點，再扣當材料的武器（FixingManager.fixItem、useFixer：
-- 先扣選定的材料、再扣修法的共用材料；主背包依序、跳過被修的那件、扣滿數量就停；其他種類的材料這裡不扣）。
-- 要扣的武器帶著上膛記號或子彈、又沒有彈藥種類時原版丟 Java 例外：引擎只記錄、Lua 照常往下跑，
-- 所以狀況已經加了、材料沒扣。這裡記進 fixErrors
local fixCalls, fixErrors = 0, 0
FixingManager = { fixItem = function(item, character, fixing, fixer)
    fixCalls = fixCalls + 1
    item.cond = item.cond + 10
    local main = character:getInventory().main
    for _, use in ipairs({ fixer, fixing:getGlobalItem() }) do
        local left, i = use:getNumberOfUse(), 1
        while left > 0 and main[i] do
            local mat = main[i]
            if mat ~= item and mat.full == use:getFixerName() and mat.class == "HandWeapon" then
                if not mat.ammoType and (mat.chambered or (mat.ammo or 0) > 0) then
                    fixErrors = fixErrors + 1
                    return
                end
                table.remove(main, i)
                left = left - 1
            else
                i = i + 1
            end
        end
    end
end }

local vanillaPartCompletes, vanillaItemCompletes, vanillaEngineCompletes = 0, 0, 0
local function fakeAction(completeFn)
    local class = {}
    class.__index = class
    function class:getDuration() return 60 end
    function class:isValid() return true end
    function class:start() end
    function class:stop() end
    function class:perform() end
    class.complete = completeFn
    return class
end
ISFixVehiclePartAction = fakeAction(function(self)
    vanillaPartCompletes = vanillaPartCompletes + 1
    if self.innerRefused then return false end
    FixingManager.fixItem(self.item, self.character, self.fixing, self.fixer)
    return true
end)
function ISFixVehiclePartAction:new(character, vehiclePart, fixing, fixer)
    local o = setmetatable({ character = character, vehiclePart = vehiclePart, fixing = fixing, fixer = fixer }, self)
    o.item = vehiclePart:getInventoryItem()
    return o
end
-- 原版只看主背包有沒有材料（ISFixVehiclePartAction.lua:5-7）；測試用 vanillaValid 模擬「最後一份剛用掉」
function ISFixVehiclePartAction:isValid() return self.vanillaValid ~= false end
ISFixAction = fakeAction(function(self)
    vanillaItemCompletes = vanillaItemCompletes + 1
    FixingManager.fixItem(self.item, self.character, self.fixing, self.fixer)
    return true
end)
ISRepairEngine = fakeAction(function() vanillaEngineCompletes = vanillaEngineCompletes + 1; return true end)
function ISRepairEngine:new(character, part, item, maxTimeInit)
    return setmetatable({ character = character, part = part, item = item, maxTime = maxTimeInit }, self)
end
ISInflateTire = fakeAction(function() return true end)
-- 原版的時間（ISInflateTire.lua:75-83）由測試直接給：差幾 PSI × 100，瞬間動作 1，沒有零件或打氣筒 0
function ISInflateTire:getDuration() return self.time end
-- 原版 start 依零件選姿勢（ISFixVehiclePartAction.lua:21-29），測試直接給
loaded["Vehicles/TimedActions/ISFixVehiclePartAction"] = true
function ISFixVehiclePartAction:start() self:setActionAnim(self.vanillaAnim) end
loaded["TimedActions/ISFixAction"] = true
loaded["Vehicles/TimedActions/ISRepairEngine"] = true
loaded["Vehicles/TimedActions/ISInflateTire"] = true
Actions = { addOrDropItem = function(_, item) rolls = rolls + 1 end }
function instanceItem(full) return full == "Base.Garbagebag" and fakeBag(full) or fakeItem(full) end
function ZombRand() return 0 end

require "MinidoracatAnyCar/Repair"
require "MinidoracatAnyCar/Salvage"
local D = MinidoracatAnyCar

-- 一台有車門、右前輪胎、右前煞車、引擎、暖氣的車
local function garage(opts)
    opts = opts or {}
    local v = fakeVehicle("CarNormal")
    local parts = {}
    -- 設計上就沒有物品的零件（車輛腳本沒寫 itemType）；其他零件就算沒裝物品也有 itemType
    local bare = { Engine = true, Heater = true, RoofLight = true, Frunk = true, lightbar = true, CabinGlass = true }
    local function part(id, item, tables, container, models)
        local p = { cond = opts.cond or 100 }
        function p:getItemType()
            if bare[id] then return nil end
            local types = javaList({ "Base.Any" })
            function types:isEmpty() return false end
            return types
        end
        function p:getCategory() return id == "CabinGlass" and "nodisplay" or nil end
        function p:getId() return id end
        function p:getVehicle() return v end
        function p:getInventoryItem() return item end
        function p:getScriptPart() return { getModelCount = function() return models or 0 end } end
        function p:getTable(name) return tables and tables[name] end
        function p:getArea() return id == "RoofLight" and "SeatFrontLeft" or "Engine" end
        function p:isContainer() return container == true end
        function p:getItemContainer() return nil end
        function p:getCondition() return self.cond end
        function p:setCondition(c) self.cond = c end
        function p:doInventoryItemStats() end
        function p:getMechanicSkillInstaller() return 0 end
        function p:getContainerContentAmount() return 30 end
        function p:setContainerContentAmount() end
        function p:getWheelIndex() return string.find(id, "^Tire") and 0 or -1 end
        parts[id] = p
        return p
    end
    part("DoorFrontLeft", fakeItem("Base.ModDoor2", { cond = 40 }))
    part("TireFrontRight", opts.noTire == nil and fakeItem("Base.ModTire2", { cond = 50 }) or nil, nil, true)
    part("BrakeFrontRight", fakeItem("Base.ModBrake2", { cond = 30 }), { uninstall = { requireUninstalled = "TireFrontRight" } })
    part("Engine", opts.engineItem, nil, opts.engineContainer, opts.engineModels)
    if opts.pack then
        local tank = part("GasTank", opts.pack, nil, true)
        function tank:getContainerContentType() return opts.content end
    end
    part("Heater", nil)
    part("RoofLight", nil)
    part("Frunk", nil, nil, true)
    part("lightbar", nil)
    part("CabinGlass", nil)
    part("SpareTireRoof", fakeItem("Base.ModTire2"))
    part("Roofrack", fakeItem("Base.ModRoofrack2", { cond = 50 }), { uninstall = { requireUninstalled = "SpareTireRoof" } })
    function v:getPartById(id) return parts[id] end
    function v:getScript()
        return { getName = function() return "CarNormal" end, getEngineRepairLevel = function() return opts.repairLevel or 4 end,
            getEngineForce = function() return 4000 end }
    end
    v.quality, v.power, v.loud = opts.quality or 62, 0, 37
    function v:getEngineQuality() return self.quality end
    function v:getEngineLoudness() return self.loud end
    -- 照原版：存進去的音量是傳入值除以 2.7（VehicleEngine.setFeatures）；updatePartStats 照車輛腳本重算
    function v:setEngineFeature(q, loud, power) self.quality, self.power, self.loud = q, power, math.floor(loud / 2.7) end
    function v:transmitEngine() end
    function v:transmitPartCondition() end
    function v:transmitPartItem(p) self.itemSent = p end
    function v:updatePartStats() self.loud = 37 end
    function v:updateBulletStats() end
    return v, parts
end

print("情境五：零件照物品名稱分類")
local function class(name, expect) check(D.classify(name) == expect, name .. " -> " .. expect) end
class("93fordF350FrontDoor2", "Door")
class("85gmBbodyFrontWindowArmorW", "Armor")
class("3rdGenChevyCKseriesFrontSideWindow2", "Window")
class("93chevySuburbanEngineDoor2", "Hood")
class("86chevyK5Tailgate2", "TrunkLid")
class("VanSeatsTrunk2", "Trunk")
class("GloveBox2", "GloveBox")
class("leafSuspension2", "Suspension")
class("W460SnorkelM", "Accessory")
class("93chevySuburbanBumperRear0", "Armor")
class("Tank125_2", "GasTank")
class("90pierceArrowWaterTank2", "GasTank")
class("93chevyK3500WreckerLid2", "TrunkLid")
class("E150CarSlideDoor2", "Door")
class("69miniMrBChair1", "Seat")
class("91rangeSunRoof2", "Window")

print("情境六：載入時把零件填進修法與拆解配方")
local doorWeld = fakeFixing("AnyCar_Door_Welding", { fakeFixer("Base.SheetMetal", 1, { MetalWelding = 2, Mechanics = 2 }) },
    fakeFixer("Base.BlowTorch", 2))
local tirePatch = fakeFixing("AnyCar_Tire_Patch", { fakeFixer("Base.TirePiece", 1, { Mechanics = 2 }) }, fakeFixer("Base.Glue", 1))
local vanillaDoor = fakeFixing("Fix Door Welding", { fakeFixer("Base.SheetMetal", 1, { MetalWelding = 3 }) }, fakeFixer("Base.BlowTorch", 2))
vanillaDoor:addRequiredItem("Base.FrontCarDoor1")
doorWeld:addRequiredItem("") -- 腳本裡 Require 留空時引擎放進去的空字串
-- 每個配方自己的輸入列數：車門照腳本是 2 列工具；消音器的腳本工具列數和 D.SALVAGE 對不上；引擎蓋 Load 丟例外
local recipeLoads, recipeInputs = {}, { AnyCarSalvageDoor = 2, AnyCarSalvageMuffler = 5, AnyCarSalvageHood = 2 }
local function scriptItem(module, name, mechanic, vehicleType, conditionMax)
    return { getFullName = function() return module .. "." .. name end, getName = function() return name end,
        isMechanicsLoot = function() return mechanic end, getConditionMax = function() return conditionMax or 100 end,
        vehicleType = vehicleType, itemType = "base:normal", getItemType = function(self) return self.itemType end }
end
-- 沒寫 ConditionMax 的物品，引擎給 10（Item.java:133）
local scriptItems = {
    scriptItem("Base", "FrontCarDoor1", true, 1), scriptItem("Base", "ModDoor2", true, 2), scriptItem("Base", "ModTire2", true, 2),
    scriptItem("Base", "ModMuffler2", true, 2), scriptItem("Base", "ModEngineDoor2", true, 2),
    scriptItem("Base", "Jack", true, 0, 10), scriptItem("Base", "Apple", false, 0),
    -- 有 VehicleType 的電池與認不出類別的零件照收：下面的名稱規則只用在沒寫 VehicleType 的
    scriptItem("Base", "CarBattery1", true, 1), scriptItem("Base", "ModGizmo2", true, 2),
    -- 車輛 MOD 沒寫 VehicleType 的零件、別的 MOD 的機具零件、電動車的高壓電池、警示燈、沒寫 ConditionMax 的
    scriptItem("Base", "ModRoofrack9", true, 0), scriptItem("Base", "PumpRotor", true, 0), scriptItem("Base", "EvPackBattery", true, 0),
    scriptItem("Base", "LightbarBlue", true, 0), scriptItem("Base", "LooseTrunk", true, 0, 10),
}
local engineErrors = 0
function instanceItem(full)
    if full == "Base.Garbagebag" then return fakeBag(full) end
    local item = fakeItem(full)
    for _, s in ipairs(scriptItems) do
        if s.getFullName() == full then
            -- 引擎遇到沒有 ItemType 的物品丟 NPE（Item.java:1828），Kahlua 印錯誤堆疊後回 nil（MethodCaller.java:39-43）
            if not s.itemType then engineErrors = engineErrors + 1; return nil end
            item.vehicleType = s.vehicleType
        end
    end
    function item:getMechanicType() return self.vehicleType or 0 end
    return item
end
ArrayList = { new = function() return {} end }
function getScriptManager()
    return {
        getAllFixing = function() return javaList({ doorWeld, tirePatch, vanillaDoor }) end,
        getAllItems = function() return javaList(scriptItems) end,
        getCraftRecipe = function(_, name)
            if not recipeInputs[name] then return nil end
            return { getName = function() return name end, getInputs = function() return { size = function() return recipeInputs[name] end } end,
                Load = function(_, _, body)
                    if name == "AnyCarSalvageHood" then error("bad script") end
                    recipeLoads[#recipeLoads + 1] = body
                    recipeInputs[name] = recipeInputs[name] + 1
                end }
        end,
    }
end
D.registerParts()
check(doorWeld:getRequiredItem():contains("Base.ModDoor2"), "MOD 車門填進本 MOD 的車門修法")
check(not doorWeld:getRequiredItem():contains("Base.FrontCarDoor1"), "原版已有修法的車門不再加一套")
check(tirePatch:getRequiredItem():contains("Base.ModTire2") and not tirePatch:getRequiredItem():contains("Base.ModDoor2"), "輪胎只進輪胎的修法")
check(#D.partsByClass.Door == 2 and #D.partsByClass.Accessory == 1 and D.partsByClass.Accessory[1] == "Base.ModGizmo2",
    "拆解清單含原版車門；有 VehicleType 的照收，認不出類別的歸配件；千斤頂、蘋果不是車輛零件")
check(#D.partsByClass.Trunk == 1 and D.partsByClass.Trunk[1] == "Base.ModRoofrack9"
    and #D.partsByClass.Battery == 1 and D.partsByClass.Battery[1] == "Base.CarBattery1",
    "沒寫 VehicleType 的：名稱認得出類別才收（車頂架）；機具零件、高壓電池、警示燈、沒寫 ConditionMax 的不收")
check(#recipeLoads == 1 and recipeLoads[1]:find("Base.FrontCarDoor1;Base.ModDoor2", 1, true) ~= nil, "車門拆解配方加上零件那一列")
D.registerParts()
check(#recipeLoads == 1 and doorWeld:getRequiredItem():size() == 2, "再跑一次不會重複加")
check(D.salvageTest.Door() == true and D.salvageTest.Armor() == false, "沒有零件的類別，拆解配方關著")
check(D.salvageTest.Muffler() == false and D.salvageTest.Hood() == false and #recipeLoads == 1,
    "工具列數對不上或 Load 失敗：零件那一列沒加上，配方關著")
check(MinidoracatAnyCar_salvageInMenu({ recipe = { getName = function() return "AnyCarSalvageMuffler" end } }) == false,
    "零件那一列沒加上的配方不列在製作清單")
SB.Salvage = false
check(D.salvageTest.Door() == false and MinidoracatAnyCar_salvageInMenu({ recipe = { getName = function() return "AnyCarSalvageDoor" end } }) == false,
    "沙盒關掉零件拆解：不能做、不列在清單")
SB.Salvage = nil

print("情境六之二：本 MOD 排在 damnlib 前面開機（issue #3）")
do
-- 舊格式的 KI5 零件沒有 ItemType，damnlib 的 OnGameBoot 才補上
local ki5Door = scriptItem("KI5", "93fordF350FrontDoor2", true, 1)
ki5Door.itemType = nil
scriptItems[#scriptItems + 1] = ki5Door
D.registerParts()
check(engineErrors == 0 and not doorWeld:getRequiredItem():contains("KI5.93fordF350FrontDoor2"),
    "還沒有 ItemType 的零件略過，不呼叫 instanceItem（引擎錯誤 " .. engineErrors .. " 次）")
local function damnlibBoot()
    for _, s in ipairs(scriptItems) do s.itemType = s.itemType or "base:normal" end
end
bootHandlers[#bootHandlers + 1] = damnlibBoot
-- 照引擎跑 OnGameBoot：照索引往下、每次重讀長度，跑完的那個被拿掉就退一格（Event.java:52-63）
local function bootGame()
    local n = 1
    while n <= #bootHandlers do
        local fn = bootHandlers[n]
        fn()
        local still = false
        for _, h in ipairs(bootHandlers) do still = still or h == fn end
        n = still and n + 1 or n
    end
end
local function count(fn)
    local c = 0
    for _, h in ipairs(bootHandlers) do if h == fn then c = c + 1 end end
    return c
end
check(bootHandlers[1] == D.registerPartsLast and count(D.registerParts) == 0, "開機前：本 MOD 的開機處理排在 damnlib 前面")
bootGame()
check(engineErrors == 0 and doorWeld:getRequiredItem():contains("KI5.93fordF350FrontDoor2"),
    "分類排到 damnlib 之後：KI5 零件照樣填進修法，沒有引擎錯誤")
check(bootHandlers[#bootHandlers] == D.registerParts, "分類排在 OnGameBoot 清單最後")
bootGame()
check(count(D.registerParts) == 1, "再觸發一次 OnGameBoot：分類只留一份")
table.remove(scriptItems)
end

print("情境七：伺服器修理裝在車上的零件")
do
    local test = function() return true end
    check(D.own(test) == test and D.own(nil) == nil, "沒裝 Pack & Throw：找東西的條件原樣傳回，找法照舊")
    MinidoracatPackThrow = {}
    check(D.own(test) == test and D.own(nil) == nil, "Pack & Throw 太舊、沒有 inCapsule：照舊")
    MinidoracatPackThrow = nil
end
local function torch() return fakeItem("Base.BlowTorch", { uses = 10 }) end
check(D.usesTorch(doorWeld) and D.usesTorch(vanillaDoor) and not D.usesTorch(tirePatch), "噴燈修法：本 MOD 與原版的焊接都算，補胎不算")
local function startAnim(hand, fixing, vanillaAnim)
    local chr = { getPrimaryHandItem = function() return hand and fakeItem(hand) end, playSound = function() return 1 end }
    local a = setmetatable({ fixing = fixing, character = chr, vanillaAnim = vanillaAnim }, ISFixVehiclePartAction)
    function a:setActionAnim(name) self.anim = name end
    function a:setOverrideHandModels() end
    a:start()
    return a.anim
end
check(startAnim("Base.BlowTorch", vanillaDoor, "VehicleWorkOnMid") == "BlowTorch"
    and startAnim("Base.BlowTorch", doorWeld, "VehicleWorkOnMid") == "BlowTorch"
    and startAnim("Base.Hammer", vanillaDoor, "VehicleWorkOnMid") == "VehicleWorkOnMid"
    and startAnim(nil, doorWeld, "VehicleWorkOnMid") == "VehicleWorkOnMid",
    "焊接動畫只在主手拿著噴燈時播（原版焊接也算）；沒拿噴燈照原版姿勢")
local function repair(player, part, fixing)
    local n, calls = #logLines, fixCalls
    local action = ISFixVehiclePartAction:new(player, part, fixing, fixing:getFixers():get(0))
    local ok = action:complete()
    return ok, fixCalls - calls, #logLines - n
end
local car, carParts = garage()
local welder = mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() })
local ok, fixed, logged = repair(welder, carParts.DoorFrontLeft, doorWeld)
check(ok == true and fixed == 1 and logged == 1, "材料與技能都夠：修好並記一行")
check(logLines[#logLines] == "REPAIR player=tester vehicle=Base.CarNormal id=48213 part=DoorFrontLeft item=Base.ModDoor2 fix=AnyCar_Door_Welding cond=40>50",
    "log 一行：" .. tostring(logLines[#logLines]))
local function refusedRepair(label, player, part, fixing)
    local r, f, l = repair(player, part, fixing)
    check(r == false and f == 0 and l == 0, label)
end
refusedRepair("材料放在袋子裡、不在主背包", mechanic({ MetalWelding = 2, Mechanics = 2 }, { torch() }, { fakeItem("Base.SheetMetal") }),
    carParts.DoorFrontLeft, doorWeld)
refusedRepair("噴燈剩 1 單位", mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), fakeItem("Base.BlowTorch", { uses = 1 }) }),
    carParts.DoorFrontLeft, doorWeld)
refusedRepair("金工不夠", mechanic({ MetalWelding = 1, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }), carParts.DoorFrontLeft, doorWeld)
refusedRepair("離車太遠", mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }, nil, 120), carParts.DoorFrontLeft, doorWeld)
SB.Repair = false
refusedRepair("沙盒關掉零件修理", welder, carParts.DoorFrontLeft, doorWeld)
local before = vanillaPartCompletes
check(repair(welder, carParts.DoorFrontLeft, vanillaDoor) == true and vanillaPartCompletes == before + 1, "關掉時原版的修法照常（不檢查、不記錄）")
SB.Repair = nil
carParts.DoorFrontLeft:getInventoryItem().cond = 100
refusedRepair("零件已經是滿的", mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }), carParts.DoorFrontLeft, doorWeld)

local brakeFix = fakeFixing("AnyCar_Brake_Bolts", { fakeFixer("Base.SmallSheetMetal", 1, { Mechanics = 3 }) }, fakeFixer("Base.NutsBolts", 2))
for _, fixing in ipairs({ tirePatch, brakeFix }) do
    check(startAnim("Base.BlowTorch", fixing, "VehicleWorkOnTire") == "VehicleWorkOnTire",
        fixing:getName() .. "：非焊接保留原版蹲姿")
end
local function brakeGuy() return mechanic({ Mechanics = 3 }, { fakeItem("Base.SmallSheetMetal"), fakeItem("Base.NutsBolts"), fakeItem("Base.NutsBolts") }) end
refusedRepair("煞車被輪胎擋住", brakeGuy(), carParts.BrakeFrontRight, brakeFix)
local _, bareParts = garage({ noTire = true })
check(repair(brakeGuy(), bareParts.BrakeFrontRight, brakeFix) == true, "卸下輪胎後可以修煞車")
check(D.coveredBy(carParts.Roofrack) == nil and D.coveredBy(carParts.BrakeFrontRight) == carParts.TireFrontRight,
    "只有車輪擋修理：車頂架要先卸的車頂備胎不算")

before = vanillaPartCompletes
local tireGuy = mechanic({ Mechanics = 2 }, { fakeItem("Base.TirePiece"), fakeItem("Base.Glue", { uses = 5 }) })
ok, fixed, logged = repair(tireGuy, carParts.TireFrontRight, tirePatch)
check(ok == true and fixed == 1 and logged == 1 and vanillaPartCompletes == before and carParts.TireFrontRight.cond == 60,
    "輪胎：不經原版那一段也修好、零件狀況跟著物品")

-- 鐵管是近戰武器：地圖生成的可能帶著上膛記號，原版扣它時會出錯。只清這次會扣的那幾根
do -- 主程式的 local 上限是 200 個，這一段自己包起來
    local pipeFix = fakeFixing("AnyCar_Muffler_Welding", { fakeFixer("Base.MetalPipe", 1, { MetalWelding = 2, Mechanics = 2 }) },
        fakeFixer("Base.BlowTorch", 1))
    local function marked(full, ammoType)
        local p = fakeItem(full, { class = "HandWeapon" })
        p.chambered, p.ammo, p.ammoType = true, 1, ammoType
        return p
    end
    local crowbar, used, spare, loadedGun = marked("Base.Crowbar"), marked("Base.MetalPipe"), marked("Base.MetalPipe"),
        marked("Base.MetalPipe", "Base.Bullets9mm")
    local piper, piperInv = mechanic({ MetalWelding = 2, Mechanics = 2 }, { crowbar, used, spare, loadedGun, torch() })
    carParts.DoorFrontLeft:getInventoryItem().cond = 40
    local errorsBefore = fixErrors
    local done = repair(piper, carParts.DoorFrontLeft, pipeFix)
    check(done == true and fixErrors == errorsBefore and carParts.DoorFrontLeft:getInventoryItem().cond == 50
        and piperInv:getCountTypeRecurse("Base.MetalPipe") == 2 and used.chambered == false,
        "帶上膛記號的鐵管當材料：修好、扣掉一根、原版沒出錯（出錯 " .. (fixErrors - errorsBefore) .. " 次）")
    check(spare.chambered == true and spare.ammo == 1 and crowbar.chambered == true and loadedGun.chambered == true and loadedGun.ammo == 1,
        "這次沒扣的鐵管、別種武器、有彈藥種類的武器都不動")
    local benchPipe, benchPart = marked("Base.MetalPipe"), fakeItem("Base.ModMuffler2", { cond = 40 })
    local benchMan, benchInv = mechanic({ MetalWelding = 2, Mechanics = 2 }, { benchPipe, torch() })
    local bench = setmetatable({ character = benchMan, fixing = pipeFix, fixer = pipeFix:getFixers():get(0), item = benchPart }, ISFixAction)
    errorsBefore = fixErrors
    check(bench:complete() == true and fixErrors == errorsBefore and benchPart.cond == 50 and benchInv:getCountTypeRecurse("Base.MetalPipe") == 0,
        "背包裡修（ISFixAction）也一樣（出錯 " .. (fixErrors - errorsBefore) .. " 次）")
    local doublePipe = fakeFixing("AnyCar_Muffler_Welding", { fakeFixer("Base.MetalPipe", 1, { MetalWelding = 2, Mechanics = 2 }) },
        fakeFixer("Base.MetalPipe", 1))
    local third = marked("Base.MetalPipe")
    local twoMan, twoInv = mechanic({ MetalWelding = 2, Mechanics = 2 }, { marked("Base.MetalPipe"), marked("Base.MetalPipe"), third })
    carParts.DoorFrontLeft:getInventoryItem().cond = 40
    errorsBefore = fixErrors
    done = repair(twoMan, carParts.DoorFrontLeft, doublePipe)
    check(done == true and fixErrors == errorsBefore and twoInv:getCountTypeRecurse("Base.MetalPipe") == 1 and third.chambered == true,
        "修法的共用材料也是鐵管：兩根都扣掉、第三根不動（出錯 " .. (fixErrors - errorsBefore) .. " 次）")
    local brokenPipe, loadedPipe = marked("Base.MetalPipe"), marked("Base.MetalPipe", "Base.Bullets9mm")
    brokenPipe.cond = 40
    local selfMan, selfInv = mechanic({ MetalWelding = 2, Mechanics = 2 }, { brokenPipe, loadedPipe, torch() })
    bench = setmetatable({ character = selfMan, fixing = pipeFix, fixer = pipeFix:getFixers():get(0), item = brokenPipe }, ISFixAction)
    errorsBefore = fixErrors
    check(bench:complete() == true and fixErrors == errorsBefore and brokenPipe.cond == 50 and brokenPipe.chambered == true
        and loadedPipe.chambered == true and loadedPipe.ammo == 1 and selfInv:getCountTypeRecurse("Base.MetalPipe") == 1,
        "被修的那件和材料同種：被修的不動；要扣的那件有彈藥種類，也不清（出錯 " .. (fixErrors - errorsBefore) .. " 次）")
end

xpGiven = {}
SB.RepairXPMult = 2.0
carParts.DoorFrontLeft:getInventoryItem().cond = 40
repair(mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }), carParts.DoorFrontLeft, doorWeld)
table.sort(xpGiven)
check(#xpGiven == 2 and tonumber(xpGiven[1]:match("^Mechanics=(.+)$")) == 4 and tonumber(xpGiven[2]:match("^MetalWelding=(.+)$")) == 4,
    "經驗倍率 2.0：每項技能多給 4 點（" .. table.concat(xpGiven, ",") .. "）")
SB.RepairXPMult = nil

local slow = ISFixVehiclePartAction:new(welder, carParts.DoorFrontLeft, doorWeld, doorWeld:getFixers():get(0))
SB.RepairTimeMult = 2.0
check(slow:getDuration() == 300 and ISFixVehiclePartAction:new(welder, carParts.DoorFrontLeft, vanillaDoor, vanillaDoor:getFixers():get(0)):getDuration() == 60,
    "時間倍率只算本 MOD 的修法；原版修法維持 60")
check(setmetatable({ fixing = doorWeld }, ISFixAction):getDuration() == 300 and setmetatable({ fixing = vanillaDoor }, ISFixAction):getDuration() == 60,
    "背包裡修（ISFixAction）也照時間倍率；原版修法維持 60")
SB.RepairTimeMult = nil

local function inflateTime(vanilla) return setmetatable({ time = vanilla }, ISInflateTire):getDuration() end
check(inflateTime(3500) == 3500, "充氣時間沒設倍率時照原版")
SB.InflateTimeMult = 0.5
check(inflateTime(3500) == 1750 and inflateTime(101) == 50, "充氣時間倍率 0.5：時間減半、無條件捨去")
SB.InflateTimeMult = 0.1
check(inflateTime(100) == 10 and inflateTime(1) == 1 and inflateTime(0) == 0,
    "充氣時間倍率 0.1：不到 1 PSI（100）也有時間；瞬間動作（1）、沒有零件（0）照原版")
SB.InflateTimeMult = 0 / 0
check(inflateTime(3500) == 3500, "充氣時間倍率是 NaN（沙盒檔寫壞）：照原版，不會變成瞬間完成")
SB.InflateTimeMult = nil

local swapCar, swapParts = garage()
local swap = ISFixVehiclePartAction:new(welder, swapParts.DoorFrontLeft, doorWeld, doorWeld:getFixers():get(0))
local newDoor = fakeItem("Base.ModDoor2", { cond = 20 })
swapParts.DoorFrontLeft.getInventoryItem = function() return newDoor end
local calls0, logs0 = fixCalls, #logLines
check(swap:complete() == false and fixCalls == calls0 and #logLines == logs0 and newDoor.cond == 20 and swap.item.cond == 40,
    "動作進行中零件被換掉：拒絕，新舊零件都不動")

local function validAction(player, part, fixing, vanillaValid)
    local a = ISFixVehiclePartAction:new(player, part, fixing, fixing:getFixers():get(0))
    a.vanillaValid = vanillaValid
    return a:isValid()
end
local _, vParts = garage()
local noMats = mechanic({ MetalWelding = 2, Mechanics = 2 }, {})
check(validAction(noMats, vParts.DoorFrontLeft, doorWeld, false) == true,
    "客戶端 isValid（本 MOD）：材料剛好用完、原版那條回 false 也不中止（交給伺服器 complete）")
vParts.DoorFrontLeft:getInventoryItem().cond = 100
check(validAction(welder, vParts.DoorFrontLeft, doorWeld) == true, "客戶端 isValid（本 MOD）：狀況已滿（結果先同步到）不中止")
check(validAction(mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }, nil, 120), vParts.DoorFrontLeft, doorWeld) == false,
    "客戶端 isValid（本 MOD）：狀況已滿但離車太遠，照樣中止")
vParts.DoorFrontLeft:getInventoryItem().cond = 40
check(validAction(mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }, nil, 120), vParts.DoorFrontLeft, doorWeld) == false,
    "客戶端 isValid（本 MOD）：離車太遠中止")
local goneAction = ISFixVehiclePartAction:new(welder, vParts.DoorFrontLeft, doorWeld, doorWeld:getFixers():get(0))
vParts.DoorFrontLeft.getInventoryItem = function() return nil end
check(goneAction:isValid() == false, "客戶端 isValid（本 MOD）：零件被卸掉（gone）中止")
check(validAction(welder, carParts.DoorFrontLeft, vanillaDoor, false) == false and validAction(noMats, carParts.DoorFrontLeft, vanillaDoor) == true,
    "客戶端 isValid（原版修法）：照原版（只看材料）")

print("情境七之二：背包裡卸下的零件")
local loose = fakeItem("Base.ModDoor2", { cond = 40 })
local function looseFix(player, fixing)
    local action = setmetatable({ character = player, item = loose, fixing = fixing, fixer = fixing:getFixers():get(0) }, ISFixAction)
    return action:complete()
end
check(looseFix(mechanic({ MetalWelding = 2, Mechanics = 2 }, { fakeItem("Base.SheetMetal"), torch() }), doorWeld) == true and loose.cond == 50, "材料夠：修好")
check(looseFix(mechanic({ MetalWelding = 2, Mechanics = 2 }, { torch() }), doorWeld) == false and loose.cond == 50, "沒有鐵片：拒絕")
check(looseFix(mechanic({}, {}), vanillaDoor) == true, "原版的修法不檢查")

print("情境八：翻新引擎與修理暖氣")
SB.EngineRebuildSkillDiscount = 0 -- 下面照原價測；技工等級的折扣在情境八之一的最後另外測
local function engineParts(n)
    local list = { fakeItem("Base.Wrench", { tag = "wrench" }), fakeItem("Base.Screwdriver", { tag = "screwdriver" }) }
    for _ = 1, n do list[#list + 1] = fakeItem("Base.EngineParts") end
    return list
end
local function engineJob(player, part, job)
    return ISRepairEngine:new(player, part, nil, 600, { job = job }):complete()
end
local car2, parts2 = garage()
local ace, aceInv = mechanic({ Mechanics = 6 }, engineParts(12))
xpGiven = {}
check(engineJob(ace, parts2.Engine, "rebuild") == true and car2.quality == 72 and aceInv:getCountTypeRecurse("Base.EngineParts") == 2
    and car2.power == 4000 and car2.loud == 37 and car2.itemSent == parts2.Engine
    and #xpGiven == 1 and tonumber(xpGiven[1]:match("^Mechanics=(.+)$")) == 10,
    "翻新：一段用 10 個引擎零件、品質 62 -> 72、經驗 10、出力照品質重算、引擎音量不變（" .. car2.loud .. "）、補送零件物品讓客戶端重算")
check(logLines[#logLines] == "REBUILD player=tester vehicle=Base.CarNormal id=48213 value=62>72 parts=10", "log：" .. tostring(logLines[#logLines]))
for label, odd in pairs({ ["自己帶模型"] = { engineModels = 1 }, ["裝著物品"] = { engineItem = fakeItem("Base.ModEngine2") },
    ["是容器"] = { engineContainer = true } }) do
    local oddCar, oddParts = garage(odd)
    check(engineJob(mechanic({ Mechanics = 6 }, engineParts(12)), oddParts.Engine, "rebuild") == true and oddCar.itemSent == nil,
        "引擎零件" .. label .. "的車：翻新照做，不補送零件物品")
end
check(engineJob(ace, parts2.Engine, "rebuild") == true and car2.quality == 74 and aceInv:getCountTypeRecurse("Base.EngineParts") == 0
    and logLines[#logLines] == "REBUILD player=tester vehicle=Base.CarNormal id=48213 value=72>74 parts=2",
    "只剩 2 個引擎零件：照比例修 2 點（" .. tostring(logLines[#logLines]) .. "）")
check(engineJob(ace, parts2.Engine, "rebuild") == false and car2.quality == 74, "零件用完：拒絕")
check(engineJob(mechanic({ Mechanics = 4 }, engineParts(12)), parts2.Engine, "rebuild") == false, "機械 4 級不夠")
parts2.Engine.cond = 80
check(engineJob(mechanic({ Mechanics = 6 }, engineParts(12)), parts2.Engine, "rebuild") == false, "引擎狀況沒滿：先用原版修理")
parts2.Engine.cond = 100
SB.EngineRebuild = false
check(engineJob(mechanic({ Mechanics = 6 }, engineParts(12)), parts2.Engine, "rebuild") == false, "沙盒關掉翻新引擎")
SB.EngineRebuild = nil
SB.EngineRebuildParts = 3
local thrifty, thriftyInv = mechanic({ Mechanics = 6 }, engineParts(3))
check(engineJob(thrifty, parts2.Engine, "rebuild") == true and thriftyInv:getCountTypeRecurse("Base.EngineParts") == 0, "沙盒改成每次 3 個")
SB.EngineRebuildParts = nil
check(engineJob(mechanic({ Mechanics = 6 }, engineParts(12)), parts2.Heater, "rebuild") == false, "對暖氣翻新引擎：拒絕")
local _, fullParts = garage({ quality = 100 })
local fullLogs = #logLines
local fullFixer, fullInv = mechanic({ Mechanics = 6 }, engineParts(12))
xpGiven = {}
check(engineJob(fullFixer, fullParts.Engine, "rebuild") == true and fullInv:getCountTypeRecurse("Base.EngineParts") == 12
    and #logLines == fullLogs and #xpGiven == 0, "品質已經 100（多人合修時多排的一段）：什麼都不做、不扣零件、不給經驗、不記 log，當成完成")
SB.EngineRebuild = false
check(engineJob(fullFixer, fullParts.Engine, "rebuild") == false, "品質 100 但沙盒關掉翻新：照樣拒絕")
SB.EngineRebuild = nil
fullParts.Heater.cond = 100
check(engineJob(fullFixer, fullParts.Heater, "heater") == false, "暖氣狀況已經 100：照樣拒絕（已滿當成完成只限翻新）")

print("情境八之一：翻新照比例、一段的上限與時間")
do
-- 回傳：complete 的結果、之後的品質、剩幾個零件、動作時間、經驗
local function rebuildOnce(n, quality, points)
    local car, parts = garage({ quality = quality })
    local p, inv = mechanic({ Mechanics = 6 }, engineParts(n))
    local action = ISRepairEngine:new(p, parts.Engine, nil, 600, { job = "rebuild", points = points })
    xpGiven = {}
    local ok = action:complete()
    return ok, car.quality, inv:getCountTypeRecurse("Base.EngineParts"), action.maxTime,
        xpGiven[1] and tonumber(xpGiven[1]:match("^Mechanics=(.+)$"))
end
local function same(label, got, want)
    local a, b = table.concat(got, ","), table.concat(want, ",")
    check(a == b, label .. "（" .. a .. "，預期 " .. b .. "）")
end
-- 數字用 %g 印：Lua 5.3 起整數與小數印法不同，Kahlua 一律是小數
local function r(n, quality, points)
    local ok, q2, left, time, xp = rebuildOnce(n, quality, points)
    local function g(v) return type(v) == "number" and string.format("%g", v) or tostring(v) end
    return { tostring(ok), g(q2), g(left), g(time), g(xp) }
end
same("這段 3 點：12 個零件只修 3 點、扣 3、時間 180、經驗 3", r(12, 62, 3), { "true", 65, 9, 180, "3" })
same("這段 1 點、身上 15 個：只修 1 點、時間 60（短時間換不到大修理量）", r(15, 62, 1), { "true", 63, 14, 60, "1" })
for _, bad in ipairs({ 99, 0, -5, 0 / 0, "7" }) do
    same("points 給 " .. tostring(bad) .. "：當一整段", r(12, 62, bad), { "true", 72, 2, 600, "10" })
end
same("points 2.9：當 2 點", r(12, 62, 2.9), { "true", 64, 10, 120, "2" })
same("品質 97、12 個：修 3 點到 100、扣 3", r(12, 97, nil), { "true", 100, 9, 600, "3" })
SB.EngineRebuildParts = 15
same("每 10 點 15 個、只有 1 個：拒絕、不扣", r(1, 62, nil), { "false", 62, 1, 600, "nil" })
same("每 10 點 15 個、2 個：修 1 點", r(2, 62, nil), { "true", 63, 0, 600, "1" })
same("每 10 點 15 個、4 個：修 2 點只扣 3、留 1", r(4, 62, nil), { "true", 64, 1, 600, "2" })
check(logLines[#logLines] == "REBUILD player=tester vehicle=Base.CarNormal id=48213 value=62>64 parts=3", "log 寫用掉幾個：" .. tostring(logLines[#logLines]))
SB.EngineRebuildParts = 3
same("每 10 點 3 個、1 個：修 3 點", r(1, 62, nil), { "true", 65, 0, 600, "3" })
SB.EngineRebuildParts = 1
same("每 10 點 1 個、品質 95、1 個：修到 100", r(1, 95, nil), { "true", 100, 0, 600, "5" })
SB.EngineRebuildParts = 50
same("每 10 點 50 個、4 個：拒絕", r(4, 62, nil), { "false", 62, 4, 600, "nil" })
same("每 10 點 50 個、5 個：修 1 點", r(5, 62, nil), { "true", 63, 0, 600, "1" })
-- 全部沙盒值：一段一段修到停，總點數與總零件數等於一次算到滿；分兩次做不會比一次便宜
local function holder(have)
    return { getInventory = function() return { getCountTypeRecurse = function() return have end } end,
        getPerkLevel = function() return 10 end }
end
local function engineAt(q)
    return { getEngineQuality = function() return q end, getScript = function() return { getEngineRepairLevel = function() return 4 end } end }
end
local sweepBad
for P = 1, 50 do
    SB.EngineRebuildParts = P
    for _, q0 in ipairs({ 0, 37, 89, 95, 99 }) do
        for _, h0 in ipairs({ 0, 1, 2, 3, 5, 14, 19, 50 }) do
            local total, cost = D.rebuildPlan(holder(h0), engineAt(q0), 100)
            local q, h, sum, used = q0, h0, 0, 0
            while true do
                local g, c = D.rebuildPlan(holder(h), engineAt(q), 10)
                if g < 1 then break end
                if g > 10 or c < 1 or c > h then sweepBad = sweepBad or ("P=" .. P .. " q=" .. q .. " h=" .. h) end
                q, h, sum, used = q + g, h - c, sum + g, used + c
            end
            if sum ~= total or used ~= cost or q > 100 then sweepBad = sweepBad or ("P=" .. P .. " q0=" .. q0 .. " h0=" .. h0) end
        end
    end
    for a = 1, 10 do
        for b = 1, 10 do
            local _, ca = D.rebuildPlan(holder(1000), engineAt(0), a)
            local _, cb = D.rebuildPlan(holder(1000), engineAt(0), b)
            local _, cab = D.rebuildPlan(holder(1000), engineAt(0), a + b)
            if ca + cb < cab then sweepBad = sweepBad or ("拆開比較便宜 P=" .. P .. " " .. a .. "+" .. b) end
        end
    end
end
SB.EngineRebuildParts = nil
check(sweepBad == nil, "沙盒 1–50：一段段修的總量等於一次算到滿、每段不超扣、拆開不會比較便宜（" .. tostring(sweepBad) .. "）")

-- 技工折扣：沙盒預設每高 1 級少 10%，從這台車的門檻算，每 10 點的數量先進位成整數
SB.EngineRebuildSkillDiscount = nil
local function perStep(level, repairLevel)
    return D.rebuildPerStep(mechanic({ Mechanics = level }, {}), (garage({ repairLevel = repairLevel })))
end
same("預設折扣、門檻 5：技工 5／6／8／10 級每 10 點 10／9／7／5 個", { perStep(5), perStep(6), perStep(8), perStep(10) }, { 10, 9, 7, 5 })
same("門檻 6 的車：6／8／10 級 10／8／6 個", { perStep(6, 6), perStep(8, 6), perStep(10, 6) }, { 10, 8, 6 })
SB.EngineRebuildParts = 15
same("每 10 點 15 個：技工 6 級 13.5 進位成 14、10 級 7.5 進位成 8", { perStep(6), perStep(10) }, { 14, 8 })
SB.EngineRebuildParts = 1
same("每 10 點 1 個：10 級半價也至少 1 個", { perStep(10) }, { 1 })
SB.EngineRebuildParts = nil
SB.EngineRebuildSkillDiscount = 5
same("每級少 5%：10 級 7.5 進位成 8", { perStep(10) }, { 8 })
SB.EngineRebuildSkillDiscount = 0
same("折扣 0：技工 10 級也是原價", { perStep(10) }, { 10 })
SB.EngineRebuildSkillDiscount = 100 -- 手改設定檔超出範圍
same("設定檔超出範圍：至少 1 個", { perStep(10) }, { 1 })
SB.EngineRebuildSkillDiscount = nil
local car10, parts10 = garage({ quality = 62 })
local pro, proInv = mechanic({ Mechanics = 10 }, engineParts(3))
check(ISRepairEngine:new(pro, parts10.Engine, nil, 600, { job = "rebuild" }):complete() == true and car10.quality == 68
    and proInv:getCountTypeRecurse("Base.EngineParts") == 0
    and logLines[#logLines] == "REBUILD player=tester vehicle=Base.CarNormal id=48213 value=62>68 parts=3",
    "伺服器照折扣扣：技工 10 級每 10 點 5 個，3 個修 6 點（" .. tostring(logLines[#logLines]) .. "）")
SB.EngineRebuildParts = 15
local _, needRows = D.engineNeeds(mechanic({ Mechanics = 10 }, engineParts(1)), parts10.Engine, "rebuild")
local why5 = D.engineNeeds(mechanic({ Mechanics = 5 }, engineParts(1)), parts10.Engine, "rebuild")
check(needRows[2].need == 1 and why5 == "materials", "每 10 點 15 個：技工 10 級修 1 點要 1 個（8 個進位），5 級要 2 個")
SB.EngineRebuildParts = nil
SB.EngineRebuildSkillDiscount = 0 -- 後面的翻新測試照原價
end
do -- 帶著膠囊：3 個自己的零件只修 3 點，不照膠囊的數量多修；加熱器、置物槽只用自己的
    capsuleCases("膠囊：翻新引擎", function() return engineParts(3) end, 2, { "Base.Wrench" }, function(main, bag)
        local car, parts = garage({ quality = 62 })
        local ok = engineJob((mechanic({ Mechanics = 6 }, main, bag)), parts.Engine, "rebuild")
        check(car.quality == (ok and 65 or 62), "膠囊：翻新只照自己的 3 個算點數（品質 " .. car.quality .. "）")
        return ok
    end)
    for _, case in ipairs({ { "heater", "Heater", "Base.ElectronicsScrap", 2, "Base.ElectricWire" }, { "bin", "Frunk", "Base.Screws", 4, "Base.SmallSheetMetal" } }) do
        capsuleCases("膠囊：修 " .. case[2], function()
            local list = { fakeItem("Base.Screwdriver", { tag = "screwdriver" }), fakeItem(case[5]) }
            for _ = 1, case[4] do list[#list + 1] = fakeItem(case[3]) end
            return list
        end, 1, { "Base.Screwdriver", case[3], case[5] }, function(main, bag)
            local _, parts = garage({ cond = 20 })
            return engineJob((mechanic({ Mechanics = 4 }, main, bag)), parts[case[2]], case[1]) and parts[case[2]].cond > 20
        end)
    end
end

parts2.Heater.cond = 20
local sparky = mechanic({ Mechanics = 4 }, { fakeItem("Base.Screwdriver", { tag = "screwdriver" }), fakeItem("Base.ElectronicsScrap"),
    fakeItem("Base.ElectronicsScrap"), fakeItem("Base.ElectricWire") })
check(engineJob(sparky, parts2.Heater, "heater") == true and parts2.Heater.cond == 65, "修暖氣：20 -> 65（25 + 5 × 機械 4）")
check(logLines[#logLines] == "HEATER player=tester vehicle=Base.CarNormal id=48213 value=20>65 part=Heater", "log：" .. tostring(logLines[#logLines]))
check(engineJob(sparky, parts2.Heater, "heater") == false, "材料用完：拒絕")

print("情境八之二：沒有物品的零件")
check(D.partJob(parts2.Engine) == "rebuild" and D.partJob(parts2.Heater) == "heater" and D.partJob(parts2.RoofLight) == "heater"
    and D.partJob(parts2.Frunk) == "bin", "引擎是翻新；沒有物品的零件照是不是容器分兩組")
local _, noTireParts = garage({ noTire = true })
check(D.partJob(parts2.lightbar) == nil and D.partJob(parts2.CabinGlass) == nil and D.partJob(parts2.DoorFrontLeft) == nil
    and D.partJob(noTireParts.TireFrontRight) == nil, "警示燈、看不到的零件、有物品的零件、物品被卸掉的零件都不算")
local function binKit(screws)
    local list = { fakeItem("Base.Screwdriver", { tag = "screwdriver" }), fakeItem("Base.SmallSheetMetal") }
    for _ = 1, screws do list[#list + 1] = fakeItem("Base.Screws") end
    return list
end
parts2.Frunk.cond = 20
local tinker, tinkerInv = mechanic({ Mechanics = 4 }, binKit(5))
check(engineJob(tinker, parts2.Frunk, "bin") == true and parts2.Frunk.cond == 65 and tinkerInv:getCountTypeRecurse("Base.Screws") == 1
    and tinkerInv:getCountTypeRecurse("Base.SmallSheetMetal") == 0, "置物槽：用 1 片小金屬片、4 顆螺絲，20 -> 65")
check(logLines[#logLines] == "BIN player=tester vehicle=Base.CarNormal id=48213 value=20>65 part=Frunk", "log：" .. tostring(logLines[#logLines]))
check(engineJob(mechanic({ Mechanics = 4 }, binKit(3)), parts2.Frunk, "bin") == false and parts2.Frunk.cond == 65, "螺絲只有 3 顆：拒絕")
check(engineJob(mechanic({ Mechanics = 3 }, binKit(4)), parts2.Frunk, "bin") == false, "機械低於這台車的引擎修理等級：拒絕")
parts2.Heater.cond = 20
local kit = { fakeItem("Base.Screwdriver", { tag = "screwdriver" }), fakeItem("Base.ElectronicsScrap"), fakeItem("Base.ElectronicsScrap"),
    fakeItem("Base.ElectricWire"), fakeItem("Base.SmallSheetMetal"), fakeItem("Base.Screws"), fakeItem("Base.Screws"),
    fakeItem("Base.Screws"), fakeItem("Base.Screws") }
local both = mechanic({ Mechanics = 4 }, kit)
check(engineJob(both, parts2.Frunk, "heater") == false and engineJob(both, parts2.Heater, "bin") == false
    and engineJob(both, parts2.Frunk, "rebuild") == false and engineJob(both, parts2.lightbar, "heater") == false
    and engineJob(both, parts2.DoorFrontLeft, "bin") == false and parts2.Frunk.cond == 65 and parts2.Heater.cond == 20 and #kit == 9,
    "工作和零件對不上（客戶端送錯的組別、警示燈、有物品的零件）：拒絕，不扣材料")
check(ISRepairEngine:new(both, parts2.Frunk, nil, 0, { job = "bin" }).jobType == "ContextMenu_Repair"
    and ISRepairEngine:new(both, parts2.Engine, nil, 0, { job = "rebuild" }).jobType == "ContextMenu_MinidoracatAnyCar_rebuild",
    "進度條的字：沒有物品的零件用原版的「修理」，翻新引擎用自己的")
before = vanillaEngineCompletes
check(ISRepairEngine:new(ace, parts2.Engine, nil, 300):complete() == true and vanillaEngineCompletes == before + 1, "原版修引擎（四個參數）照原版")
check(ISRepairEngine:new(ace, parts2.Engine, nil, 300, 7).anycar == nil, "第五個參數不是表：當成原版")
check(debug.getlocal(ISRepairEngine.new, 5) == "maxTimeInit" and debug.getlocal(ISRepairEngine.new, 6) == "anycar",
    "ISRepairEngine.new 的參數名和動作欄位同名")
local quick = ISRepairEngine:new(ace, parts2.Engine, nil, 0, { job = "rebuild" })
check(quick.maxTime == 600 and quick:getDuration() == 600 and ISRepairEngine:new(ace, parts2.Heater, nil, 0, { job = "heater" }).maxTime == 300,
    "本 MOD 的工作用規格的時間，不看傳進來的 maxTimeInit（0）與 item（nil）")
check(ISRepairEngine:new(ace, parts2.Engine, nil, 0).maxTime == 0, "原版修引擎的時間照原版")
check(ISRepairEngine:new(ace, parts2.Engine, nil, 1, { job = "rebuild" }).maxTime == 600, "maxTimeInit 給 1 也照規格 600")
local farAce = mechanic({ Mechanics = 6 }, engineParts(12), nil, 120)
check(ISRepairEngine:new(ace, parts2.Engine, nil, 600, { job = "rebuild" }):isValid() == true
    and ISRepairEngine:new(farAce, parts2.Engine, nil, 600, { job = "rebuild" }):isValid() == false
    and ISRepairEngine:new(mechanic({ Mechanics = 6 }, engineParts(1)), parts2.Engine, nil, 600, { job = "rebuild" }):isValid() == true,
    "客戶端 isValid：太遠就中止；材料不夠交給伺服器（做完那一刻的同步不會把動作打斷）")

print("情境九：零件拆解的額外材料")
local function salvage(mult, perks)
    SB.SalvageMult = mult
    rolls = 0
    D.onSalvage({ getRecipe = function() return { getName = function() return "AnyCarSalvageDoor" end } end }, (mechanic(perks, {})))
    return rolls
end
check(salvage(1.0, {}) == 3 and salvage(2.0, {}) == 6 and salvage(0.0, {}) == 0, "抽 3 次，照倍率變 6 次、0 次")
function ZombRand() return 45 end
check(salvage(1.0, {}) == 0 and salvage(1.0, { Mechanics = 1, MetalWelding = 1 }) == 3, "抽中率 40% 起，技能每級加 3%")
function ZombRand() return 0 end
SB.SalvageMult = nil

print("情境十：整車拆解的金工門檻與時間倍率")
SB.DismantleWelding = 3
local rookie, veteran = mechanic({ MetalWelding = 2 }, {}), mechanic({ MetalWelding = 3 }, {})
check(ISRemoveBurntVehicle:new(rookie, fakeVehicle("CarNormal")):complete() == false, "金工 2、門檻 3：拒絕")
check(ISRemoveBurntVehicle:new(veteran, fakeVehicle("CarNormal")):complete() == true, "金工 3：照拆")
check(ISRemoveBurntVehicle:new(rookie, fakeVehicle("CarNormalBurnt")):complete() == true, "殘骸不看門檻")
SB.DismantleWelding = nil
SB.DismantleTimeMult = 2.5
check(ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormal")).maxTime == 2000 and ISRemoveBurntVehicle:new(near, fakeVehicle("CarNormalBurnt")).maxTime == 800,
    "時間倍率 2.5：完好車 2000，殘骸照原版 800")
SB.DismantleTimeMult = nil

print("情境十一：拆車前先卸零件，等上一個零件真的卸下才排下一個")
-- 單人的順序是 perform（動作離開佇列）→ complete（零件離開車）；多人時結果由伺服器同步，時間不定
ISVehicleMenu = { FillMenuOutsideVehicle = function() end, getVehicleDisplayName = function(v) return "name:" .. v:getScript():getName() end }
loaded["Vehicles/ISUI/ISVehicleMenu"] = true
ISTimedActionQueue = { cancelQueue = function() end }
loaded["TimedActions/ISTimedActionQueue"] = true
require "MinidoracatAnyCar/Menu"
local q = setmetatable({ queue = {} }, { __index = ISTimedActionQueue })
ISTimedActionQueue.getTimedActionQueue = function() return q end
do
local realCount, shownText, carItems = D.count, nil, 1
D.count = function() return 5, carItems end
JoypadState = { players = {} }
ISModalDialog = { new = function(_, _, _, _, _, text)
    shownText = text
    return { initialise = function() end, addToUIManager = function() end }
end }
local asker = { getPlayerNum = function() return 0 end }
D.onDismantle(asker, {})
check(shownText == "IGUI_MinidoracatAnyCar_ConfirmItem", "車內 1 件物品：確認框用單數句")
carItems = 2
D.onDismantle(asker, {})
check(shownText == "IGUI_MinidoracatAnyCar_ConfirmItems", "車內 2 件物品：確認框用複數句")
D.count, ISModalDialog, JoypadState = realCount, nil, nil
end
local dismantled = 0
D.onDismantle = function() dismantled = dismantled + 1 end
local stripCar, stripParts = fakeVehicle("CarNormal"), {}
local function stripPart(id)
    local p = { id = id, item = fakeItem("Base." .. id), cond = 100 }
    function p:getId() return self.id end
    function p:getInventoryItem() return self.item end
    function p:getCondition() return self.cond end
    function p:getTable(name) return name == "uninstall" and {} or nil end
    stripParts[#stripParts + 1] = p
    return p
end
local tire, brake = stripPart("TireFrontLeft"), stripPart("BrakeFrontLeft")
brake.needs = tire
function stripCar:getPartCount() return #stripParts end
function stripCar:getPartByIndex(i) return stripParts[i + 1] end
function stripCar:canUninstallPart(_, part) return part.needs == nil or part.needs.item == nil end
local function removeFromQueue(action)
    for i = #q.queue, 1, -1 do if q.queue[i] == action then table.remove(q.queue, i) end end
end
ISVehiclePartMenu = { onUninstallPart = function(_, part)
    q.queue[#q.queue + 1] = { Type = "ISUninstallVehiclePart", part = part, perform = removeFromQueue }
end }
local mech = { dead = false }
function mech:isDead() return self.dead end
local function step(ms) nowMs = nowMs + ms; runTicks(1) end
local function settle() step(100); step(D.CHAIN_SETTLE) end
local function cancelAll() q:cancelQueue(); q.queue = {} end -- 玩家取消：經過 cancelQueue、佇列清空

D.onStrip(mech, stripCar, {})
check(#q.queue == 1 and q.queue[1].part == tire, "先排輪胎（煞車被擋住）")
q.queue[1]:perform() -- 動作離開佇列，零件還在車上（complete 還沒跑）
step(100)
check(#q.queue == 0 and dismantled == 0, "做完但輪胎還沒卸下：不排下一個、不拆車")
tire.item = nil -- complete
settle()
check(#q.queue == 1 and q.queue[1].part == brake and dismantled == 0, "輪胎卸下後才排煞車")
q.queue[1]:perform()
brake.cond = 93 -- 卸失敗：扣了狀況、零件留在車上
settle()
check(#q.queue == 0 and dismantled == 1, "煞車卸失敗不重試，零件都試過才拆車")

tire.item, brake.cond = fakeItem("Base.TireFrontLeft"), 100
D.onStrip(mech, stripCar, {})
cancelAll()
step(100)
step(D.CHAIN_TIMEOUT)
settle()
check(#q.queue == 0 and dismantled == 1, "玩家取消（沒做完、沒結果）：逾時後停下，不拆車")

D.onStrip(mech, stripCar, {})
q.queue = {} -- 多人：同步先到、動作被自動中止（沒有 perform）
tire.item = nil
settle()
check(#q.queue == 1 and q.queue[1].part == brake, "沒有 perform 但結果出現（多人同步先到）：接下一個")
q.queue[1]:perform()
step(100)
brake.item = nil
step(100)
cancelAll() -- 結果出現後、接下一步之前玩家取消
q.queue[#q.queue + 1] = { Type = "Other" }
cancelAll()
step(D.CHAIN_SETTLE)
step(D.CHAIN_SETTLE)
check(#q.queue == 0 and dismantled == 1, "結果出現後玩家取消：不接下一步、不拆車")

tire.item, brake.item, tire.cond = fakeItem("Base.TireFrontLeft"), fakeItem("Base.BrakeFrontLeft"), 0
brake.needs = nil
D.onStrip(mech, stripCar, {})
q.queue[1]:perform() -- 狀況 0 的零件卸失敗：狀況與零件都沒變
step(100)
step(D.CHAIN_NOCHANGE)
settle()
check(#q.queue == 1 and q.queue[1].part == brake, "做完但結果沒變（狀況 0 卸失敗）：算試過，接下一個")
mech.dead = true
q.queue[1]:perform()
brake.item = nil
settle()
check(dismantled == 1, "玩家死了：不接下一步")
mech.dead = false

print("情境十二：修理全部零件的規劃（兩個零件共用材料）")
ISVehicleMechanics = { doPartContextMenu = function(self) self.context = self.testContext end, ghs = "<GHC>", bhs = "<BHC>" }
ISInventoryPaneContextMenu = { buildFixingMenu = function() end }
loaded["Vehicles/ISUI/ISVehicleMechanics"] = true
loaded["ISUI/ISInventoryPaneContextMenu"] = true
function getItemName(full) return full end
PerkFactory = { getPerk = function(perk) return { getName = function() return perk end } end }
local windowTape = fakeFixing("AnyCar_Window_Tape", { fakeFixer("Base.DuctTape", 3, { Mechanics = 1 }) })
local rackScrews = fakeFixing("AnyCar_Trunk_Screws", { fakeFixer("Base.SmallSheetMetal", 2, { Mechanics = 1 }) }, fakeFixer("Base.Screws", 6))
FixingManager.getFixes = function(item)
    local list = javaList(item.full == "Base.FrontWindow1" and { windowTape } or item.full == "Base.ModRoofrack2" and { rackScrews } or {})
    function list:isEmpty() return self:size() == 0 end
    return list
end
FixingManager.getCondRepaired = function() return 30 end
require "MinidoracatAnyCar/RepairMenu"
local function windowCar()
    local v, list = fakeVehicle("CarNormal"), {}
    for _, id in ipairs({ "WindowFrontLeft", "WindowRearLeft" }) do
        local item = fakeItem("Base.FrontWindow1", { cond = 40 })
        list[#list + 1] = { getId = function() return id end, getInventoryItem = function() return item end, getTable = function() return nil end }
    end
    function v:getPartCount() return #list end
    function v:getPartByIndex(i) return list[i + 1] end
    return v
end
local function tapes(...)
    local items = {}
    for _, uses in ipairs({ ... }) do items[#items + 1] = fakeItem("Base.DuctTape", { uses = uses }) end
    return mechanic({ Mechanics = 2 }, items)
end
local todo, skipped = D.planRepairAll(tapes(3, 3), windowCar(), {})
check(#todo == 2 and #skipped == 0, "膠帶共 6 次：兩扇窗都排進去（不是只數到夠第一個就停）")
todo, skipped = D.planRepairAll(tapes(3, 2), windowCar(), {})
check(#todo == 1 and #skipped == 1 and skipped[1].reason == "Base.DuctTape 2/3", "膠帶共 5 次：第二扇略過，原因寫剩 2/3（" .. tostring(skipped[1] and skipped[1].reason) .. "）")

print("情境十二之二：修理全部零件也排沒有物品的零件")
local function bareCar()
    local v, parts = garage({ cond = 40 })
    local door = { isOpen = function() return false end, isLocked = function() return false end }
    parts.EngineDoor = { getDoor = function() return door end, getInventoryItem = function() return door end }
    local order = { parts.Engine, parts.Heater, parts.RoofLight, parts.Frunk, parts.lightbar, parts.CabinGlass }
    function v:getPartCount() return #order end
    function v:getPartByIndex(i) return order[i + 1] end
    return v, parts
end
local function bareKit(scrap, screws)
    local list = { fakeItem("Base.Screwdriver", { tag = "screwdriver" }), fakeItem("Base.ElectricWire"), fakeItem("Base.ElectricWire"),
        fakeItem("Base.SmallSheetMetal") }
    for _ = 1, scrap do list[#list + 1] = fakeItem("Base.ElectronicsScrap") end
    for _ = 1, screws do list[#list + 1] = fakeItem("Base.Screws") end
    return (mechanic({ Mechanics = 4 }, list))
end
do
    local item = fakeItem("Base.TestPack", { cond = 1 })
    local v, parts = garage({ pack = item, content = "Electricity", cond = 40 })
    local pack = parts.GasTank
    function v:getPartCount() return 2 end
    function v:getPartByIndex(i) return i == 0 and pack or parts.Heater end
    local fixing = fakeFixing("MinidoracatTesla_FixPack", { fakeFixer("Base.ElectronicsScrap", 3) })
    local fixes = javaList({ fixing })
    function fixes:isEmpty() return false end
    local getFixes = FixingManager.getFixes
    FixingManager.getFixes = function(it) return it == item and fixes or getFixes(it) end
    local chr = bareKit(3, 0)
    MinidoracatTeslaAPI = { isTesla = function(vehicle) return vehicle == v end }
    for _, cond in ipairs({ { 0, 1 }, { 1, 0 }, { 0, 0 } }) do
        pack.cond, item.cond = cond[1], cond[2]
        todo, skipped = D.planRepairAll(chr, v, {})
        check(#todo == 1 and todo[1].part == parts.Heater and #skipped == 1 and skipped[1].part == pack,
            "高壓電池零件或物品狀況歸零：不佔暖氣的電子零件")
        local queued = #q.queue
        D.onRepair(chr, pack, 0, 0)
        check(#q.queue == queued, "舊選單點死電池：不搬料、不排動作")
    end
    local a = ISFixVehiclePartAction:new(chr, pack, fixing, fixing:getFixers():get(0))
    local calls = vanillaPartCompletes
    a.innerRefused = true
    check(a:complete() == false and vanillaPartCompletes == calls + 1 and item.cond == 0,
        "Tesla 先載：保留內層拒修結果，不走一般油箱結算")
    pack.cond, item.cond = 1, 1
    todo, skipped = D.planRepairAll(chr, v, {})
    check(#todo == 1 and todo[1].part == pack and skipped[1].part == parts.Heater, "1% 高壓電池仍可修，照順序預留材料")
    local _, other = garage({ pack = fakeItem("Base.ModTank", { cond = 30 }), content = "Gasoline" })
    calls = vanillaPartCompletes
    check(repair(chr, other.GasTank, fixing) and vanillaPartCompletes == calls and other.GasTank.cond == 40,
        "非 Tesla 的第三方容器修法仍同步油箱狀況")
    MinidoracatTeslaAPI, FixingManager.getFixes = nil, getFixes
end
todo, skipped = D.planRepairAll(bareKit(4, 4), bareCar(), {})
check(#todo == 3 and #skipped == 0 and todo[1].job == "heater" and todo[2].job == "heater" and todo[3].job == "bin"
    and todo[3].label == "ContextMenu_Repair", "材料都夠：加熱器、車頂燈、置物槽都排進去；引擎、警示燈、看不到的零件不排")
todo, skipped = D.planRepairAll(bareKit(3, 3), bareCar(), {})
check(#todo == 1 and #skipped == 2 and skipped[1].reason == "Base.ElectronicsScrap 1/2" and skipped[2].reason == "Base.Screws 3/4",
    "電子零件 3 個只夠一個、螺絲 3 顆：其餘略過並寫剩多少（" .. tostring(skipped[1] and skipped[1].reason) .. "、"
    .. tostring(skipped[2] and skipped[2].reason) .. "）")
todo, skipped = D.planRepairAll(mechanic({ Mechanics = 4 }, {}), bareCar(), { Heater = true })
check(#todo == 0 and #skipped == 2 and skipped[1].reason == "Base.Screwdriver 0/1", "這一輪修過的不再排；沒有工具：略過並寫工具")
SB.Repair = false
todo, skipped = D.planRepairAll(bareKit(4, 4), bareCar(), {})
check(#todo == 0 and #skipped == 0, "沙盒關掉零件修理：沒有物品的零件不排")
SB.Repair = nil

do -- 主程式的區域變數有 200 個的上限：這幾個情境的放在區塊裡
print("情境十二之二之二：有物品的零件和沒有物品的零件搶同一批材料")
local function mixedCar(first, second)
    local v, parts = garage({ cond = 40 })
    local order = { parts[first], parts[second] }
    function v:getPartCount() return #order end
    function v:getPartByIndex(i) return order[i + 1] end
    return v
end
local function screwKit(x)
    local list = { fakeItem("Base.Screwdriver", { tag = "screwdriver" }) }
    for _ = 1, 3 do list[#list + 1] = fakeItem("Base.SmallSheetMetal") end
    for _ = 1, 8 do list[#list + 1] = fakeItem("Base.Screws") end
    return (mechanic({ Mechanics = 4 }, list, nil, x))
end
todo, skipped = D.planRepairAll(screwKit(), mixedCar("Roofrack", "Frunk"), {})
check(#todo == 1 and todo[1].part:getId() == "Roofrack" and #skipped == 1 and skipped[1].reason == "Base.Screws 2/4",
    "螺絲 8 顆、車頂架在前（用 6 顆）：置物槽略過，原因寫剩 2/4（" .. tostring(skipped[1] and skipped[1].reason) .. "）")
todo, skipped = D.planRepairAll(screwKit(), mixedCar("Frunk", "Roofrack"), {})
check(#todo == 1 and todo[1].job == "bin" and #skipped == 1 and skipped[1].reason == "Base.Screws 4/6",
    "置物槽在前（用 4 顆）：車頂架略過，原因寫剩 4/6（" .. tostring(skipped[1] and skipped[1].reason) .. "）")

print("情境十二之二之三：別的 MOD 不讓這台車用修引擎的動作")
local openValid = ISRepairEngine.isValid
function ISRepairEngine:isValid() return false end
todo, skipped = D.planRepairAll(screwKit(), mixedCar("Frunk", "Roofrack"), {})
check(#todo == 1 and todo[1].part:getId() == "Roofrack" and #skipped == 1 and skipped[1].part:getId() == "Frunk"
    and skipped[1].reason == "Tooltip_MinidoracatAnyCar_Blocked", "置物槽略過並寫原因、不佔材料，後面的車頂架照樣排")
ISRepairEngine.isValid = openValid
local fullNew = ISRepairEngine.new
function ISRepairEngine:new(character, part, item, maxTimeInit) return fullNew(self, character, part, item, maxTimeInit) end
todo, skipped = D.planRepairAll(screwKit(), mixedCar("Frunk", "Roofrack"), {})
check(#todo == 1 and todo[1].part:getId() == "Roofrack" and #skipped == 1 and skipped[1].reason == "Tooltip_MinidoracatAnyCar_Blocked",
    "別的 MOD 覆寫 new 沒把工作表傳下去：置物槽略過並寫原因（不排成原版修引擎）")
ISRepairEngine.new = fullNew
todo, skipped = D.planRepairAll(screwKit(120), mixedCar("Frunk", "Roofrack"), {})
check(#todo == 1 and todo[1].part:getId() == "Roofrack" and #skipped == 0, "離車太遠：沒有物品的零件這一輪不排、不佔材料")

print("情境十二之三：修理全部零件一次排一個沒有物品的零件，結果出現才排下一個")
ISTimedActionQueue.add = function(action) q.queue[#q.queue + 1] = action end
ISOpenVehicleDoor = { new = function() return { Type = "ISOpenVehicleDoor" } end }
ISCloseVehicleDoor = { new = function() return { Type = "ISCloseVehicleDoor" } end }
-- 佇列裡的動作類型，本 MOD 的修理動作寫成 repair
local function queuedTypes()
    local list = {}
    for _, action in ipairs(q.queue) do list[#list + 1] = action.anycar and "repair" or tostring(action.Type) end
    return table.concat(list, ",")
end
local vanillaWalks = 0
ISPathFindAction = { pathToVehicleArea = function(_, chr) return { Type = "ISPathFindAction", character = chr,
    forceComplete = function(self) self.done = true end } end, update = function() vanillaWalks = vanillaWalks + 1 end }
ISVehiclePartMenu.toPlayerInventory = function() end
local function chainPlayer(scrap, screws)
    local p = bareKit(scrap, screws)
    function p:getVehicle() return nil end
    function p:isDead() return false end
    return p
end
-- 佇列裡本 MOD 的修理動作（走位等其他動作不算）
local function queuedJobs()
    local list = {}
    for _, action in ipairs(q.queue) do if action.anycar then list[#list + 1] = action end end
    return list
end
-- 單人的順序：動作離開佇列並 perform，之後伺服器那一段 complete 才改狀況
local function finish(action)
    q.queue = {}
    action:perform()
    step(100)
end
q.queue = {}
local chainCar, chainParts = bareCar()
local fixer = chainPlayer(4, 4)
D.onRepairAll(fixer, chainCar, {})
local jobs = queuedJobs()
check(#jobs == 1 and jobs[1].part == chainParts.Heater and jobs[1].anycar.job == "heater", "先只排加熱器一個")
check(queuedTypes():find("ISOpenVehicleDoor,repair,ISCloseVehicleDoor", 1, true) ~= nil, "加熱器在引擎區：前後開關引擎蓋（" .. queuedTypes() .. "）")
finish(jobs[1])
check(#queuedJobs() == 0, "動作做完但狀況還沒變：不排下一個")
check(jobs[1]:complete() == true and chainParts.Heater.cond == 85, "伺服器那一段做完：加熱器 40 -> 85")
settle()
jobs = queuedJobs()
check(#jobs == 1 and jobs[1].part == chainParts.RoofLight, "狀況變了才排下一個（車頂燈）")
check(queuedTypes():find("VehicleDoor", 1, true) == nil, "車頂燈不在引擎區：不開引擎蓋（" .. queuedTypes() .. "）")
finish(jobs[1])
jobs[1]:complete()
settle()
jobs = queuedJobs()
check(#jobs == 1 and jobs[1].part == chainParts.Frunk and jobs[1].anycar.job == "bin", "再來是置物槽，用容器那一組")
finish(jobs[1])
jobs[1]:complete()
settle()
check(#queuedJobs() == 0 and chainParts.RoofLight.cond == 85 and chainParts.Frunk.cond == 85
    and fixer:getInventory():getCountTypeRecurse("Base.ElectronicsScrap") == 0 and fixer:getInventory():getCountTypeRecurse("Base.Screws") == 0,
    "三個都修過一次就停：每個零件一輪只修一次，材料照實扣掉")

q.queue = {}
chainCar, chainParts = bareCar()
D.onRepairAll(chainPlayer(4, 4), chainCar, {})
cancelAll()
step(100)
step(D.CHAIN_TIMEOUT)
settle()
check(#queuedJobs() == 0 and chainParts.Heater.cond == 40, "玩家取消第一個：逾時後停下，不排下一個")

q.queue = {}
chainCar, chainParts = bareCar()
D.onRepairAll(chainPlayer(4, 4), chainCar, {})
jobs = queuedJobs()
q.queue = {} -- 多人：伺服器的結果先同步到，客戶端的動作沒有 perform 就離開佇列
chainParts.Heater.cond = 85
settle()
check(#queuedJobs() == 1 and queuedJobs()[1].part == chainParts.RoofLight, "沒有 perform 但狀況變了（多人同步先到）：接下一個")
q.queue = {}

print("情境十二之三之二：翻新引擎一次點擊排到滿，一段 10 點，這段做完才排下一段")
do
ISRepairEngine.Type = "ISRepairEngine" -- 原版類別由 derive 帶 Type
ISTimedActionQueue.addAfter = function(previous, action)
    for i, queued in ipairs(q.queue) do
        if queued == previous then table.insert(q.queue, i + 1, action); return q, action end
    end
end
local function rebuilder(n)
    local p = (mechanic({ Mechanics = 6 }, engineParts(n)))
    function p:getVehicle() return nil end
    function p:isDead() return false end
    return p
end
local function hoodCar(quality, hoodOpen)
    local v, parts = bareCar()
    parts.Engine.cond, v.quality = 100, quality
    if hoodOpen then
        local door = { isOpen = function() return true end, isLocked = function() return false end }
        parts.EngineDoor = { getDoor = function() return door end, getInventoryItem = function() return door end }
    end
    return parts.Engine
end
-- 照原版：perform 時動作還在佇列裡，之後才離開
local function performSeg(action)
    action:perform()
    for i = #q.queue, 1, -1 do if q.queue[i] == action then table.remove(q.queue, i) end end
end
q.queue = {}
local engine, fixer = hoodCar(62), rebuilder(25)
local seg = D.onEngineJob(fixer, engine, "rebuild")
check(seg and seg.anycar.points == 10 and seg.maxTime == 600 and queuedTypes():find("ISOpenVehicleDoor,repair$") ~= nil,
    "品質 62、25 個零件：先只排第一段 10 點、開引擎蓋，還不關（" .. queuedTypes() .. "）")
check(D.onEngineJob(fixer, engine, "rebuild") == nil and #queuedJobs() == 1, "再點一次：已在排，不另外排")
q.queue = { seg }
performSeg(seg)
local next1 = q.queue[1]
check(#q.queue == 1 and next1.anycar and next1.anycar.points == 10, "第一段做完：排第二段 10 點")
performSeg(next1)
local next2 = q.queue[1]
check(queuedTypes() == "repair,ISCloseVehicleDoor" and next2.anycar.points == 5 and next2.maxTime == 300,
    "第二段做完：最後一段 5 點、時間 300，關引擎蓋跟在後面（" .. queuedTypes() .. "）")
performSeg(next2)
check(queuedTypes() == "ISCloseVehicleDoor", "最後一段做完：不再排")

q.queue = {}
seg = D.onEngineJob(rebuilder(25), hoodCar(62), "rebuild")
q.queue = { seg, { Type = "Other" } }
performSeg(seg)
check(q.queue[1].anycar and q.queue[2].Type == "Other", "佇列後面有別的動作：下一段緊接在這段後面")

q.queue = {}
engine = hoodCar(62)
seg = D.onEngineJob(rebuilder(25), engine, "rebuild")
q.queue = { seg, { Type = "Other" } }
engine:getVehicle().quality = 100 -- 多人：別人一起修，這段做完時品質已同步到 100
performSeg(seg)
check(queuedTypes() == "ISCloseVehicleDoor,Other", "這段做完時已經修滿：不再排、關引擎蓋，後面的動作留著（" .. queuedTypes() .. "）")

q.queue = {}
fixer = rebuilder(25)
seg = D.onEngineJob(fixer, hoodCar(62), "rebuild")
q.queue = { seg }
local bag = fixer:getInventory()
for _ = 1, 22 do bag:DoRemoveItem(bag:getSomeTypeRecurse("Base.EngineParts", 1):get(0)) end -- 這段扣的 10 個已同步，玩家又丟掉 12 個，剩 3
performSeg(seg)
check(queuedTypes() == "repair,ISCloseVehicleDoor" and q.queue[1].anycar.points == 3,
    "這段做完時零件只剩 3 個：下一段只排 3 點，關引擎蓋跟在後面（" .. queuedTypes() .. "）")

q.queue = {}
engine = hoodCar(80)
seg = D.onEngineJob(rebuilder(20), engine, "rebuild")
q.queue = { seg, { Type = "Other" } }
performSeg(seg) -- 多人：完成通知先到，客戶端還是 80，照樣排了第二段
local extra = q.queue[1]
engine:getVehicle().quality = 100 -- 伺服器上別人和這段已經修到 100
check(extra.anycar and extra:complete() == true, "完成通知比品質同步早到、多排的一段：伺服器當成完成，不被拒")
performSeg(extra)
check(queuedTypes() == "ISCloseVehicleDoor,Other", "多排的那段做完：關引擎蓋和後面的動作都留著（" .. queuedTypes() .. "）")

q.queue = {}
seg = D.onEngineJob(rebuilder(10), hoodCar(95), "rebuild")
check(seg and seg.anycar.points == 5 and queuedTypes():find("ISOpenVehicleDoor,repair,ISCloseVehicleDoor$") ~= nil,
    "品質 95：一段 5 點就到 100，開蓋、關蓋一起排（" .. queuedTypes() .. "）")
q.queue = { seg }
performSeg(seg)
check(#q.queue == 0, "只有一段：做完不再排")

q.queue = {}
seg = D.onEngineJob(rebuilder(25), hoodCar(62, true), "rebuild")
check(seg and queuedTypes():find("VehicleDoor", 1, true) == nil, "引擎蓋本來就開著：不開也不關（" .. queuedTypes() .. "）")

q.queue = {}
seg = D.onEngineJob(rebuilder(25), hoodCar(62), "rebuild")
q.queue = {} -- 玩家取消：這段沒有 perform 就離開佇列
step(D.CHAIN_TIMEOUT)
settle()
check(#q.queue == 0, "第一段被取消：後面不排")

SB.EngineRebuildParts = 15
q.queue = {}
check(D.onEngineJob(rebuilder(1), hoodCar(62), "rebuild") == nil and #q.queue == 0, "每 10 點 15 個、只有 1 個：不夠修 1 點，不排")
SB.EngineRebuildParts = nil

-- 單人的順序：每段先 perform（排下一段）再 complete（扣零件、改品質）
q.queue = {}
engine, fixer = hoodCar(62), rebuilder(25)
local logsBefore = #logLines
D.onEngineJob(fixer, engine, "rebuild")
for i = #q.queue, 1, -1 do if not q.queue[i].anycar and q.queue[i].Type ~= "ISCloseVehicleDoor" then table.remove(q.queue, i) end end
local rounds = 0
while q.queue[1] and q.queue[1].anycar and rounds < 12 do
    local job = q.queue[1]
    rounds = rounds + 1
    performSeg(job)
    check(job:complete() == true, "第 " .. rounds .. " 段：伺服器那一段成功")
end
check(rounds == 3 and engine:getVehicle().quality == 87 and fixer:getInventory():getCountTypeRecurse("Base.EngineParts") == 0
    and queuedTypes() == "ISCloseVehicleDoor" and #logLines - logsBefore == 3
    and logLines[#logLines] == "REBUILD player=tester vehicle=Base.CarNormal id=48213 value=82>87 parts=5",
    "一次點擊從 62 做到 87：三段、25 個零件用完、三行 log、最後關引擎蓋（" .. tostring(logLines[#logLines]) .. "）")
q.queue = {}

-- 預設折扣、翻新途中升級：第二段照新等級少用 1 個，點數仍照點擊時算（20 點），省下的 1 個留著
SB.EngineRebuildSkillDiscount = nil
engine, fixer = hoodCar(62), rebuilder(20)
local level = 5
function fixer:getPerkLevel() return level end
D.onEngineJob(fixer, engine, "rebuild")
for i = #q.queue, 1, -1 do if not q.queue[i].anycar and q.queue[i].Type ~= "ISCloseVehicleDoor" then table.remove(q.queue, i) end end
rounds = 0
while q.queue[1] and q.queue[1].anycar and rounds < 12 do
    local job = q.queue[1]
    rounds = rounds + 1
    performSeg(job)
    check(job:complete() == true, "途中升級第 " .. rounds .. " 段：伺服器那一段成功")
    level = 6
end
SB.EngineRebuildSkillDiscount = 0
check(rounds == 2 and engine:getVehicle().quality == 82 and fixer:getInventory():getCountTypeRecurse("Base.EngineParts") == 1
    and queuedTypes() == "ISCloseVehicleDoor"
    and logLines[#logLines] == "REBUILD player=tester vehicle=Base.CarNormal id=48213 value=72>82 parts=9",
    "途中升到 6 級：62 做到 82、第二段扣 9、剩 1 個、關引擎蓋（" .. tostring(logLines[#logLines]) .. "）")
q.queue = {}

print("情境十二之三之三：翻新引擎的選項與說明框")
local plainText = getText
getText = function(key, ...)
    local args = { ... }
    return #args > 0 and key .. "(" .. table.concat(args, ",") .. ")" or key
end
ISToolTip = { new = function() return { initialise = function() end, setVisible = function() end, setName = function() end } end }
JoypadState = { players = {} }
local plainOrNull = getTextOrNull
getTextOrNull = function() end
function ISRepairEngine:adjustMaxTime(t) return t > 1 and t * 2 or t end -- 心情差、手痛等讓時間變長（原版 ISBaseTimedAction.adjustMaxTime）
local function partContext(player, part, repair)
    local ctx = { options = { repair }, numOptions = repair and 2 or 1, visible = true }
    function ctx:getOptionFromName(name)
        for _, o in ipairs(self.options) do if o.name == name then return o end end
    end
    function ctx:addOption(name)
        local o = { name = name }
        self.options[#self.options + 1], self.numOptions = o, self.numOptions + 1
        return o
    end
    function ctx:getIsVisible() return self.visible end
    function ctx:setVisible(v) self.visible = v end
    function ctx:removeOptionByName() end
    local savedPlayer = getSpecificPlayer
    getSpecificPlayer = function() return player end
    ISVehicleMechanics.doPartContextMenu({ playerNum = 0, vehiclePart = {}, testContext = ctx }, part, 0, 0)
    getSpecificPlayer = savedPlayer
    return ctx
end
do
    local v, parts = garage({ pack = fakeItem("Base.TestPack", { cond = 0 }), content = "Electricity" })
    function v:getPartCount() return 1 end
    function v:getPartByIndex() return parts.GasTank end
    MinidoracatTeslaAPI = { isTesla = function(vehicle) return vehicle == v end }
    for _, explained in ipairs({ false, true }) do
        local option = { name = "ContextMenu_Repair", subOption = 1 }
        if explained then option.toolTip = { description = "Tesla" } end
        local ctx = partContext(bareKit(3, 0), parts.GasTank, option)
        local repair = ctx:getOptionFromName("ContextMenu_Repair")
        local reason = explained and "Tesla" or "IGUI_MinidoracatTesla_PackInfo_Dead"
        check(repair and repair.notAvailable and not repair.subOption and repair.toolTip and repair.toolTip.description == reason,
            "電池物品歸零：停用單修、移除子選單，" .. (explained and "保留 Tesla 說明" or "補上報廢說明"))
    end
    MinidoracatTeslaAPI = nil
end
local function rebuildOption(player, part)
    local o = partContext(player, part, nil):getOptionFromName("ContextMenu_MinidoracatAnyCar_rebuild")
    if o then return o, o.toolTip.description end
end
local function has(s, sub) return string.find(s, sub, 1, true) ~= nil end
local opt, desc = rebuildOption(rebuilder(25), hoodCar(62))
check(opt and not opt.notAvailable and has(desc, "<GHC> Base.Wrench 1/1") and has(desc, "<GHC> Base.EngineParts 25/25")
    and has(desc, "Tooltip_MinidoracatAnyCar_rebuild(62,87)") and has(desc, "Tooltip_MinidoracatAnyCar_RebuildTime(60)"),
    "25 個、品質 62：材料寫這次用 25 個、品質 62 -> 87、時間照動作自己的時間加總 60 秒（" .. tostring(desc) .. "）")
opt, desc = rebuildOption(rebuilder(0), hoodCar(62))
check(opt and opt.notAvailable and has(desc, "<BHC> Base.EngineParts 0/1") and not has(desc, "Tooltip_MinidoracatAnyCar_rebuild(")
    and not has(desc, "RebuildTime"), "沒有零件：不能選、寫修 1 點要 1 個，不寫品質與時間（" .. tostring(desc) .. "）")
local quick = rebuilder(25)
function quick:isTimedActionInstant() return true end
opt, desc = rebuildOption(quick, hoodCar(62))
check(opt and has(desc, "Tooltip_MinidoracatAnyCar_RebuildTime(1)"), "瞬間動作：時間寫 1 秒（" .. tostring(desc) .. "）")
SB.EngineRebuildSkillDiscount = nil
opt, desc = rebuildOption(rebuilder(25), hoodCar(62))
SB.EngineRebuildSkillDiscount = 0
check(opt and has(desc, "<GHC> Base.EngineParts 25/25") and has(desc, "Tooltip_MinidoracatAnyCar_rebuild(62,89)"),
    "技工 6 級（門檻 5）預設折扣：每 10 點 9 個，25 個修 27 點用 25 個（" .. tostring(desc) .. "）")
local noWrench = mechanic({ Mechanics = 6 }, { fakeItem("Base.EngineParts"), fakeItem("Base.EngineParts") })
opt, desc = rebuildOption(noWrench, hoodCar(62))
check(opt and opt.notAvailable and has(desc, "<BHC> Base.Wrench 0/1") and has(desc, "<GHC> Base.EngineParts 2/2"),
    "沒有扳手：不能選、工具列照寫 0/1（" .. tostring(desc) .. "）")
local keepNew = ISRepairEngine.new
function ISRepairEngine:new(character, part, item, maxTimeInit) return keepNew(self, character, part, item, maxTimeInit) end
opt, desc = rebuildOption(rebuilder(5), hoodCar(95))
ISRepairEngine.new = keepNew
check(opt and opt.notAvailable and has(desc, "Tooltip_MinidoracatAnyCar_Blocked") and not has(desc, "RebuildTime")
    and not has(desc, "Tooltip_MinidoracatAnyCar_rebuild("), "別的 MOD 覆寫 new 弄丟工作表：不能選、寫原因，不預告品質與時間（" .. tostring(desc) .. "）")
getText, getTextOrNull, ISRepairEngine.adjustMaxTime = plainText, plainOrNull, nil
q.queue = {}
end

print("情境十二之四：走位開始時已站在區域裡就直接完成（區域中心在車身碰撞內時原版會原地踏步 8 秒後失敗、清掉後面的動作）")
local function queuedWalk()
    for _, action in ipairs(q.queue) do if action.Type == "ISPathFindAction" then return action end end
end
local inArea = true
chainCar, chainParts = bareCar()
function chainCar:isInArea(area, chr) return inArea and area == "Engine" and chr ~= nil end
D.onRepairAll(chainPlayer(4, 4), chainCar, {})
local walk = queuedWalk()
walk:update()
check(walk.done == true and vanillaWalks == 0, "已在引擎區：第一次 update 就完成，不交給原版走位")
q.queue = {}
inArea = false
D.onRepairAll(chainPlayer(4, 4), chainCar, {})
walk = queuedWalk()
walk:update()
inArea = true
walk:update()
check(walk.done == nil and vanillaWalks == 2, "開始時不在區域：照原版走到底，途中走進區域也不提早停（只在開始時看一次）")
q.queue = {}

print("情境十二之五：帶著膠囊排修理（GitHub issue #6）")
do
    local moved, equipped, worn, real = {}, nil, nil, { FixingManager.getFixes, ISInventoryPaneContextMenu.transferIfNeeded,
        ISInventoryPaneContextMenu.wearItem, ISWorldObjectContextMenu, ISVehiclePartMenu.toPlayerInventory }
    ArrayList = { new = function()
        local list = javaList({})
        function list:add(item) self._raw[#self._raw + 1] = item end
        return list
    end }
    ISInventoryPaneContextMenu.transferIfNeeded = function(_, items) for _, item in ipairs(items._raw) do moved[#moved + 1] = item end end
    ISInventoryPaneContextMenu.wearItem = function(item) worn = item end
    ISWorldObjectContextMenu = { equip = function(_, _, item) equipped = item end }
    ISVehiclePartMenu.toPlayerInventory = function(_, item) moved[#moved + 1] = item end
    -- 做得成：搬了 count 件、排了動作，沒有一件是膠囊裡的；做不成：什麼都沒搬、沒排、沒拿、沒戴
    local function clean(done, count)
        if not done then return #moved == 0 and #q.queue == 0 and not equipped and not worn end
        for _, item in ipairs(moved) do if item.cargo then return false end end
        return #moved == count and #q.queue > 0 and not (equipped and equipped.cargo) and not (worn and worn.cargo)
    end
    local function player(main, bag)
        local p = mechanic({ Mechanics = 6, MetalWelding = 6 }, main, bag)
        function p:getVehicle() return nil end
        function p:getPrimaryHandItem() return nil end
        function p:getPlayerNum() return 0 end
        moved, equipped, worn, q.queue = {}, nil, nil, {}
        return p
    end
    local weld = fakeFixing("AnyCar_Trunk_Welding", { fakeFixer("Base.SheetMetal", 2, { MetalWelding = 2 }) }, fakeFixer("Base.BlowTorch", 5))
    local function fixes(fixing)
        FixingManager.getFixes = function(item)
            local list = javaList(item.full == "Base.ModRoofrack2" and { fixing } or {})
            function list:isEmpty() return self:size() == 0 end
            return list
        end
    end
    local function weldKit()
        return { fakeItem("Base.SheetMetal"), fakeItem("Base.SheetMetal"), fakeItem("Base.BlowTorch", { uses = 3 }),
            fakeItem("Base.BlowTorch", { uses = 3 }), fakeItem("Base.WeldingMask", { tag = "mask" }) }
    end
    capsuleCases("膠囊：修有物品的零件（焊接）", weldKit, 9, { "Base.SheetMetal", "Base.BlowTorch" }, function(main, bag)
        fixes(weld)
        local car, parts = garage()
        parts.SpareTireRoof.getInventoryItem = function() return nil end
        function car:getPartCount() return 1 end
        function car:getPartByIndex() return parts.Roofrack end
        local p = player(main, bag)
        local done = #D.planRepairAll(p, car, {}) == 1
        D.onRepair(p, parts.Roofrack, 0, 0)
        check(clean(done, 4) and (not done or equipped.full == "Base.BlowTorch" and worn ~= nil),
            "膠囊：規劃說做得到才搬材料、拿噴燈、戴面罩（搬 " .. #moved .. " 件）")
        return done
    end)
    -- 別的 MOD 有短名相同的物品（Other.Base.SheetMetal）：不是這個修法的材料，要繼續往袋子裡找真的
    MinidoracatPackThrow = { inCapsule = function() return false end }
    fixes(weld)
    local _, decoyParts = garage()
    local decoy = fakeItem("Other.Base.SheetMetal")
    D.onRepair(player({ decoy }, weldKit()), decoyParts.Roofrack, 0, 0)
    local swapped = false
    for _, item in ipairs(moved) do swapped = swapped or item == decoy end
    check(clean(true, 4) and not swapped, "短名相同的別種物品不當材料，照樣搬齊 4 件真的（搬 " .. #moved .. " 件）")
    MinidoracatPackThrow = nil
    -- 沒裝 Pack & Throw：照舊交給引擎挑
    local asked = 0
    function weld:getRequiredItems(_, _, broken) asked = asked + 1; return broken and javaList({}) end
    fixes(weld)
    local _, parts = garage()
    D.onRepair(player(weldKit(), {}), parts.Roofrack, 0, 0)
    check(asked == 1 and #moved == 0, "沒裝 Pack & Throw：材料照舊由引擎的 getRequiredItems 挑")
    capsuleCases("膠囊：排翻新拿工具", function() return engineParts(3) end, 5, { "Base.Wrench" }, function(main, bag)
        local _, own = bareCar()
        own.Engine.cond = 100
        local action = D.onEngineJob(player(main, bag), own.Engine, "rebuild")
        check(clean(action ~= nil, 1) and (not action or action.item == moved[1] and action.anycar.points == 3),
            "膠囊：排得成才搬自己的扳手，點數只算自己的零件（搬 " .. #moved .. " 件）")
        return action ~= nil
    end)
    FixingManager.getFixes, ISInventoryPaneContextMenu.transferIfNeeded, ISInventoryPaneContextMenu.wearItem, ISWorldObjectContextMenu,
        ISVehiclePartMenu.toPlayerInventory = table.unpack(real, 1, 5)
    ArrayList, q.queue = nil, {}
end
end

print("情境十三：配鑰匙、拆除短接（包原版熱線動作）")
local hotwireTries = 0
ISHotwireVehicle = {}
ISHotwireVehicle.__index = ISHotwireVehicle
function ISHotwireVehicle:isValid()
    local vehicle = self.character:getVehicle()
    return vehicle ~= nil and vehicle:isDriver(self.character)
end
function ISHotwireVehicle:complete()
    hotwireTries = hotwireTries + 1
    self.character:getVehicle():tryHotwire(self.character:getPerkLevel(Perks.Electricity))
    return true
end
function ISHotwireVehicle:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 200 - self.character:getPerkLevel(Perks.Electricity) * 3
end
function ISHotwireVehicle:new(character)
    local o = setmetatable({ character = character }, self)
    o.maxTime = o:getDuration()
    return o
end
loaded["Vehicles/TimedActions/ISHotwireVehicle"] = true
local given = {}
Actions.addOrDropItem = function(_, item) given[#given + 1] = item end
require "MinidoracatAnyCar/Keys"

-- opts：hotwired（預設 true）、running、ignition、door、notDriver
local function keyCar(opts)
    opts = opts or {}
    local v = fakeVehicle("CarNormal")
    v.hotwired = opts.hotwired ~= false
    function v:getKeyId() return 777 end
    function v:isHotwired() return self.hotwired end
    function v:isEngineRunning() return opts.running == true end
    function v:isEngineStarted() return false end
    function v:isKeysInIgnition() return opts.ignition == true end
    function v:isKeyIsOnDoor() return opts.door == true end
    function v:isDriver(chr) return not opts.notDriver and chr == self.driver end
    function v:cheatHotwire(hotwired, broken) self.hotwired, self.broken = hotwired, broken end
    function v:tryHotwire(level) self.triedLevel = level end
    function v:createVehicleKey() local key = fakeItem("Base.CarKey", { tag = "carkey" }); key.keyId = 777; return key end
    return v
end
local function carKey(id) local key = fakeItem("Base.CarKey", { tag = "carkey" }); key.keyId = id; return key end
local function screwdriver() return fakeItem("Base.Screwdriver", { tag = "screwdriver" }) end
local function file(tag) return fakeItem("Base.File", { tag = tag or "file" }) end
local function sheet() return fakeItem("Base.SmallSheetMetal") end
local function driver(car, perks, items, traits)
    local p, inv = mechanic(perks, items)
    function p:getVehicle() return car end
    function p:hasTrait(trait) return traits ~= nil and traits[trait] == true end
    car.driver = p
    return p, inv
end
local function keyJob(player, job) return ISHotwireVehicle:new(player, { job = job }) end
local function makeKey(car, perks, items, traits)
    local p, inv = driver(car, perks, items, traits)
    local n, g = #logLines, #given
    local ok = keyJob(p, "make"):complete()
    return ok, #given - g, #logLines - n, inv
end
local smith = { MetalWelding = 3, Mechanics = 3 }
local function kit() return { screwdriver(), file(), sheet() } end

local made = keyCar()
local ok, gotKeys, logged, inv = makeKey(made, smith, kit())
check(ok == true and gotKeys == 1 and given[#given].keyId == 777 and logged == 1 and inv:getCountTypeRecurse("Base.SmallSheetMetal") == 0
    and made.hotwired == true, "配鑰匙：拿到這台車的鑰匙、用掉 1 片小金屬片、車還是熱線")
check(logLines[#logLines] == "KEYMAKE player=tester vehicle=Base.CarNormal id=48213 keyid=777", "log：" .. tostring(logLines[#logLines]))
check(inv:getCountTypeRecurse("Base.Screwdriver") == 1 and inv:getCountTypeRecurse("Base.File") == 1, "工具不消耗")
check(makeKey(keyCar(), smith, { screwdriver(), file("smallfiles"), sheet() }) == true, "小銼刀組（base:smallfiles）也算銼刀")

local function refusedMake(label, car, perks, items, traits)
    local r, k, l, i = makeKey(car, perks, items, traits)
    check(r == false and k == 0 and l == 0 and i:getCountTypeRecurse("Base.SmallSheetMetal") == 1, label)
end
refusedMake("沒有熱線", keyCar({ hotwired = false }), smith, kit())
refusedMake("身上已經有這台車的鑰匙", keyCar(), smith, { screwdriver(), file(), sheet(), carKey(777) })
check(makeKey(keyCar(), smith, { screwdriver(), file(), sheet(), carKey(778) }) == true, "身上是別台車的鑰匙：照做")
refusedMake("鑰匙插在點火開關", keyCar({ ignition = true }), smith, kit())
refusedMake("鑰匙插在車門上", keyCar({ door = true }), smith, kit())
refusedMake("金工 2", keyCar(), { MetalWelding = 2, Mechanics = 3 }, kit())
refusedMake("技工 2", keyCar(), { MetalWelding = 3, Mechanics = 2 }, kit())
refusedMake("沒有螺絲起子", keyCar(), smith, { file(), sheet() })
refusedMake("沒有銼刀", keyCar(), smith, { screwdriver(), sheet() })
local brokenDriver = screwdriver()
brokenDriver.broken = true
refusedMake("只有壞掉的螺絲起子", keyCar(), smith, { brokenDriver, file(), sheet() })
local r0, k0, l0 = makeKey(keyCar(), smith, { screwdriver(), file() })
check(r0 == false and k0 == 0 and l0 == 0, "沒有小金屬片：不給鑰匙、不記錄")
refusedMake("引擎在跑", keyCar({ running = true }), smith, kit())
refusedMake("不是駕駛", keyCar({ notDriver = true }), smith, kit())
SB.Keys = false
refusedMake("沙盒關掉鑰匙功能", keyCar(), smith, kit())
SB.Keys = nil
SB.KeysWelding, SB.KeysMechanics = 5, 4
refusedMake("沙盒門檻改成金工 5、技工 4：金工 3 不夠", keyCar(), smith, kit())
check(makeKey(keyCar(), { MetalWelding = 5, Mechanics = 4 }, kit()) == true, "沙盒門檻 5／4：剛好夠就照做")
SB.KeysWelding, SB.KeysMechanics = nil, nil

local function unwire(car, perks, items, traits)
    local p = driver(car, perks, items, traits)
    local n = #logLines
    local ok = keyJob(p, "unwire"):complete()
    return ok, #logLines - n
end
local wire = { Electricity = 1, Mechanics = 2 }
local cut = keyCar()
ok, logged = unwire(cut, wire, { screwdriver(), carKey(777) })
check(ok == true and logged == 1 and cut.hotwired == false and cut.broken == false, "拆除短接：身上有鑰匙，熱線取消")
check(logLines[#logLines] == "UNWIRE player=tester vehicle=Base.CarNormal id=48213 keyid=777", "log：" .. tostring(logLines[#logLines]))
local inIgnition = keyCar({ ignition = true })
check(unwire(inIgnition, wire, { screwdriver() }) == true and inIgnition.hotwired == false, "鑰匙插在點火開關也可以")
local burglar = keyCar()
check(unwire(burglar, {}, { screwdriver(), carKey(777) }, { burglar = true }) == true and burglar.hotwired == false, "竊賊特質不看技能（和原版熱線相同）")
local function refusedUnwire(label, car, perks, items, traits)
    local wasHotwired = car.hotwired
    local r, l = unwire(car, perks, items, traits)
    check(r == false and l == 0 and car.hotwired == wasHotwired and car.broken == nil, label)
end
refusedUnwire("沒有鑰匙", keyCar(), wire, { screwdriver(), carKey(778) })
refusedUnwire("沒有熱線", keyCar({ hotwired = false }), wire, { screwdriver(), carKey(777) })
refusedUnwire("電工 0", keyCar(), { Mechanics = 2 }, { screwdriver(), carKey(777) })
refusedUnwire("技工 1", keyCar(), { Electricity = 1, Mechanics = 1 }, { screwdriver(), carKey(777) })
refusedUnwire("沒有螺絲起子", keyCar(), wire, { carKey(777) })
refusedUnwire("引擎在跑", keyCar({ running = true }), wire, { screwdriver(), carKey(777) })
SB.Keys = false
refusedUnwire("沙盒關掉鑰匙功能", keyCar(), wire, { screwdriver(), carKey(777) })
SB.Keys = nil

local timer = driver(keyCar(), { Electricity = 4 }, {})
check(keyJob(timer, "make").maxTime == 600 and keyJob(timer, "unwire").maxTime == 200 and ISHotwireVehicle:new(timer).maxTime == 188,
    "時間：配鑰匙 600、拆除短接 200；原版熱線照原版（200 - 電工 × 3）")
function timer:isTimedActionInstant() return true end
check(keyJob(timer, "make"):getDuration() == 1, "瞬間完成（除錯）照原版回 1")

local vanillaCar = keyCar({ hotwired = false })
local thief = driver(vanillaCar, { Electricity = 2 }, {})
local tries, logs1 = hotwireTries, #logLines
check(ISHotwireVehicle:new(thief):complete() == true and hotwireTries == tries + 1 and vanillaCar.triedLevel == 2 and #logLines == logs1,
    "沒有 anycar：原版熱線（tryHotwire 帶電工等級、不記錄）")
check(ISHotwireVehicle:new(thief, 7).anycar == nil and ISHotwireVehicle:new(thief, { job = "x" }).anycar == nil, "第二個參數不是本 MOD 的工作：當成原版")
check(debug.getlocal(ISHotwireVehicle.new, 2) == "character" and debug.getlocal(ISHotwireVehicle.new, 3) == "anycar",
    "ISHotwireVehicle.new 的參數名和動作欄位同名")

local synced = keyCar()
local queued = keyJob(driver(synced, wire, { screwdriver(), carKey(777) }), "unwire")
synced.hotwired = false -- 多人：結果比客戶端的動作先同步到
check(queued:isValid() == true, "客戶端 isValid：結果先同步到（已不是熱線）不中止")
SB.Keys = false
check(queued:isValid() == false, "客戶端 isValid：沙盒關掉時中止")
SB.Keys = nil
check(keyJob(driver(keyCar({ notDriver = true }), wire, {}), "unwire"):isValid() == false, "客戶端 isValid：不是駕駛照原版中止")

capsuleCases("膠囊：配車鑰匙", kit, 2, { "Base.Screwdriver", "Base.File", "Base.SmallSheetMetal" }, function(main, bag)
    local car = keyCar()
    local p = mechanic(smith, main, bag)
    function p:getVehicle() return car end
    car.driver = p
    return keyJob(p, "make"):complete()
end)
capsuleCases("膠囊：拆除短接", function() return { screwdriver() } end, 1, {}, function(main, bag)
    local car = keyCar({ ignition = true })
    local p = mechanic(wire, main, bag)
    function p:getVehicle() return car end
    function p:hasTrait() return false end
    car.driver = p
    return keyJob(p, "unwire"):complete()
end)

print("情境十四：複製鑰匙（craftRecipe OnCreate／OnTest）")
local source = carKey(777)
source.name, source.color = "Vehicle Key - Chevalier Nyala", "blue"
local output = fakeItem("Base.CarKey", { tag = "carkey" })
local copier, copierInv = mechanic({ MetalWelding = 2 }, { source, output })
local recipeData = {
    getFirstInputItemWithTag = function(_, tag) return tag == "carkey" and source or nil end,
    getFirstCreatedItem = function() return output end,
}
local g0, n0 = #given, #logLines
D.onCopyKey(recipeData, copier)
local copy = given[#given]
check(#given == g0 + 1 and copy.keyId == 777 and copy.name == source.name and copy.color == "blue" and copy.customColor == true,
    "新鑰匙的編號、名稱、顏色照來源鑰匙")
check(copierInv:getCountTypeRecurse("Base.CarKey") == 1 and copierInv.main[1] == source, "沒有編號的預設產出拿掉，來源鑰匙留著")
check(#logLines == n0 + 1 and logLines[#logLines] == "KEYCOPY player=tester keyid=777", "log：" .. tostring(logLines[#logLines]))
check(D.copyKeyTest(source, copier) == true and D.copyKeyTest(carKey(-1), copier) == false and D.copyKeyTest(file(), copier) == true,
    "OnTest：有編號的車鑰匙與其他輸入可以，沒有編號的車鑰匙不行")
SB.Keys = false
check(D.copyKeyTest(source, copier) == false and D.copyKeyTest(file(), copier) == false and MinidoracatAnyCar_keysInMenu() == false,
    "沙盒關掉：OnTest 全部不行、不列在製作清單")
SB.Keys = nil
check(MinidoracatAnyCar_keysInMenu() == true, "沙盒開著：列在製作清單")
-- 背包超重：預設產出被 addOrDropItem 放在地上（沒有容器、有 worldItem）
local floorCalls = {}
local floorSquare = {
    transmitRemoveItemFromSquare = function(_, w) floorCalls[#floorCalls + 1] = "transmit:" .. tostring(w.tag) end,
    removeWorldObject = function(_, w) floorCalls[#floorCalls + 1] = "remove:" .. tostring(w.tag) end,
}
local dropped = fakeItem("Base.CarKey", { tag = "carkey" })
dropped.worldItem = { tag = "w1", getSquare = function() return floorSquare end }
local heavyInv
copier, heavyInv = mechanic({ MetalWelding = 2 }, { source })
recipeData.getFirstCreatedItem = function() return dropped end
g0 = #given
D.onCopyKey(recipeData, copier)
check(#given == g0 + 1 and given[#given].keyId == 777, "超重：照樣給設好編號的鑰匙")
check(table.concat(floorCalls, ",") == "transmit:w1,remove:w1" and dropped.worldItem == nil and heavyInv.main[1] == source,
    "超重：地上那把沒有編號的預設產出移除並同步（" .. table.concat(floorCalls, ",") .. "）")

;(function() -- 主程式的區域變數有 200 個的上限，區塊裡的也算：這個情境放在函式裡
print("情境十五：翻正與救回車輛（本 MOD 自己的動作類別）")
ISBaseTimedAction = {}
ISBaseTimedAction.__index = ISBaseTimedAction
function ISBaseTimedAction:derive(name)
    local cls = setmetatable({ Type = name }, self)
    cls.__index = cls
    return cls
end
function ISBaseTimedAction.new(cls, character) return setmetatable({ character = character, maxTime = -1 }, cls) end
function ISBaseTimedAction:perform() self.performed = true end
loaded["TimedActions/ISBaseTimedAction"] = true
-- 照引擎把結果寫進傳進來的向量再回傳它：同一個向量重複用會互相蓋掉
Vector3f = { new = function()
    local v = { 0, 0, 0 }
    function v:set(x, y, z) self[1], self[2], self[3] = x, y, z; return self end
    function v:x() return self[1] end
    function v:y() return self[2] end
    function v:z() return self[3] end
    function v:length() return math.sqrt(self[1] ^ 2 + self[2] ^ 2 + self[3] ^ 2) end
    return v
end }
Transform = { new = function() return {} end }
Metabolics = { MediumWork = 1 }
Capability = { ManipulateVehicle = "ManipulateVehicle" }
local admins, connected, vehiclesById, playersById, vmSpecs = {}, {}, {}, {}, {}
-- 比照伺服器：找不到連線（正在斷線）或權限是 nil 時回 true。本 MOD 不該拿它判斷管理員
function checkPermissions(p, cap) if cap == nil or not connected[p] then return true end; return admins[p] == true end
function getVehicleById(id) return vehiclesById[id] end
function getPlayerByOnlineID(id) return playersById[id] end
MinidoracatVehicleManagerAPI = { registerActionAdapter = function(spec) vmSpecs[#vmSpecs + 1] = spec; return true end }
GameTime = { getServerTimeMills = function() return nowMs - 1e12 end } -- 伺服器的單調時鐘，起點可以是負數；租約不看 getTimestampMs
-- cell：cellFloors 的那幾層格子有地板（預設只有 0 層），0 層以上有格子、地面下只有地下室有；
-- 車是 cellCars（HashSet，只有 size 與 iterator，IsoCell.java:2732；用 get(i) 會在實機丟錯）
local cellCars, cellScans, cellFloors, cellSlope = {}, 0, { [0] = true }, function() return 0 end -- cellSlope(x, y)：0 層的坡面高幾層
getCell = function()
    return { getGridSquare = function(_, x, y, z)
            if z < 0 and not cellFloors[z] then return nil end
            return { z = z, getFloor = function() return cellFloors[z] and {} or nil end, getSlopedSurfaceHeight = function(_, dx, dy) return z == 0 and cellSlope(x + dx, y + dy) or 0 end }
        end,
        getVehicles = function()
            cellScans = cellScans + 1
            return { size = function() return #cellCars end, iterator = function()
                local i = 0
                return { hasNext = function() return i < #cellCars end, next = function() i = i + 1; return cellCars[i] end }
            end }
        end }
end
-- 接住載入時登記的 OnGameStart（VM 登記）；OnTick 照舊進 tickHandlers
local gameStart, realEvents = {}, Events
Events = setmetatable({ OnGameStart = { Add = function(fn) gameStart[#gameStart + 1] = fn end } }, { __index = realEvents })
require "MinidoracatAnyCar/Upright"
Events = realEvents
for _, fn in ipairs(gameStart) do fn() end -- 登記 Vehicle Manager：有它卻沒登記成功時伺服器不做

local M = 2.44949
local nextCarId = 40
-- oy：物理原點高度（公尺）；up：getUpVectorDot（繞車頭方向側倒）；nose：車頭每公尺翹高幾公尺。停放高度照 D.restHeight：輪子底 0−0.2−0.5＝−0.7、車身底 0−1.2/2＝−0.6 → 0.7
-- 輪子探測地面的起點：−0.2＋懸吊 0.5＝+0.3。spring＝懸吊長；body＝{ 車身中心高, 車身高 }；wheels＝各輪 { 中心高, 前後位置 }；
-- shapes＝碰撞箱；chassis＝物理底盤箱；model＝模型偏移高；bare＝輪胎全卸掉
local function uprightCar(opts)
    opts = opts or {}
    local v = fakeVehicle(opts.script or "CarNormal", { passengers = opts.passengers })
    nextCarId = nextCarId + 1
    v.id, v.up, v.oy, v.netId, v.z = nextCarId, opts.up or 1, opts.oy or 0.27, opts.netId or -1, opts.z or 0
    v.authCalls, v.changed, v.poses, v.active = 0, {}, 0, false
    vehiclesById[v.id] = v
    local name = opts.script or "CarNormal"
    function v:getScript()
        local function vec3(x, y, z) return Vector3f.new():set(x, y, z) end
        local wheels, body, shapes, chassis = opts.wheels or { { -0.2, 1.4 }, { -0.2, -1.4 } }, opts.body or { 0, 1.2 }, opts.shapes or {}, opts.chassis
        return { getName = function() return name end, getWheelCount = function() return #wheels end,
            getModelOffset = function() return not opts.noModel and vec3(0, opts.model or 0, 0) or nil end,
            getSuspensionRestLength = function() return opts.spring or 0.5 end,
            getWheel = function(_, i)
                return { getOffset = function() return vec3(0, wheels[i + 1][1], wheels[i + 1][2]) end, getId = function() return "Wheel" .. i end }
            end,
            getCenterOfMassOffset = function() return vec3(0, body[1], 0) end, getExtents = function() return vec3(1.2, body[2], 4) end,
            hasPhysicsChassisShape = function() return chassis ~= nil end, useChassisPhysicsCollision = function() return not opts.noChassis end,
            getPhysicsChassisShape = function() return vec3(1.2, chassis or 0, 4) end,
            getPhysicsShapeCount = function() return #shapes end,
            getPhysicsShape = function(_, i)
                local s = shapes[i + 1]
                return { getTypeString = function() return s.radius and "sphere" or "box" end, getRadius = function() return s.radius end,
                    getOffset = function() return vec3(0, s.y, s.z or 0) end, getExtents = function() return vec3(1.2, s.high, s.long or 4) end }
            end }
    end
    function v:getPartById(id)
        return id:match("^TireWheel%d$") and { getInventoryItem = function() return not opts.bare and {} or nil end } or nil
    end
    function v:getWorldPos(x, y, z, out)
        local nose = self.nose or 0
        return out:set(self.x + x, self.y + z, self:getDebugZ() + y * self.up + x * math.sqrt(1 - self.up * self.up) + z * nose)
    end
    function v:getId() return self.id end
    function v:getUpVectorDot() return self.up end
    function v:getDebugZ() return self.oy / M end
    function v:getNetPlayerId() return self.netId end
    function v:isLocalPhysicSim() return self.localSim == true end
    function v:setPhysicsActive(active) self.active = active end
    function v:getLinearVelocity(out) return out:set(0, self.speed or 0, 0) end
    function v:getVehicleTowing() return opts.towing end
    function v:getVehicleTowedBy() return opts.towedBy end
    function v:getDriver() return self.driver end
    function v:authorizationServerOnSeat(p, enter)
        self.authCalls = self.authCalls + 1
        if enter and self.netId == -1 and not opts.stuck then self.netId = p:getOnlineID() end
    end
    function v:authorizationChanged(chr) self.changed[#self.changed + 1] = chr or "server"; self.netId = chr and chr:getOnlineID() or -1 end
    function v:getForwardVector() return { x = function() return 0.6 end, z = function() return 0.8 end } end
    function v:setAngles(x, y, z)
        self.angles = { x, y, z }
        if self.active then self.up, self.nose = 1, 0 end
    end
    function v:getWorldTransform()
        local car = self
        local origin = { y = function() return car.oy end, x = function() return 0 end, z = function() return 0 end }
        function origin:set(_, y) car.pendingY = y end
        return { getOrigin = function() return origin end }
    end
    -- 物理靜止的車擺了也會被下一步蓋回去：沒喚醒就不算（BaseVehicle.setPhysicsActive）
    function v:setWorldTransform() if self.active then self.oy, self.up, self.poses = self.pendingY, 1, self.poses + 1 end end
    return v
end
local function flipped(opts) opts = opts or {}; opts.up, opts.oy = opts.up or -0.9, opts.oy or 1.08; return uprightCar(opts) end
local function sunk(opts) opts = opts or {}; opts.oy = opts.oy or -32; return uprightCar(opts) end
local function jackGuy(name, oid, opts)
    opts = opts or {}
    local p, inv = mechanic({}, opts.noJack and {} or { fakeItem("Base.Jack") }, nil, opts.x)
    function p:getUsername() return name end
    function p:getOnlineID() return oid end
    function p:getRole() return admins[p] and { hasCapability = function(_, cap) return cap == Capability.ManipulateVehicle end } or nil end
    if opts.admin then admins[p] = true end
    connected[p] = true
    playersById[oid] = p
    return p, inv
end
local bob = jackGuy("bob", 7)
local function step(n) for _ = 1, n or 1 do nowMs = nowMs + 250; runTicks(1) end end

check(debug.getlocal(ISMinidoracatAnyCarUpright.new, 2) == "character" and debug.getlocal(ISMinidoracatAnyCarUpright.new, 3) == "vehicle"
    and ISMinidoracatAnyCarUpright.Type == "ISMinidoracatAnyCarUpright", "new 的參數名是 character、vehicle；類別名稱與全域名相同")

check(D.uprightNeed(uprightCar({ up = 0.79 })) == "flipped" and D.uprightNeed(uprightCar({ up = 0.8 })) == nil, "翻倒門檻 0.8")
check(D.uprightNeed(uprightCar({ oy = -0.26 })) == "sunk" and D.uprightNeed(uprightCar({ oy = -0.24 })) == nil, "下沉門檻：比地面低 0.25 公尺")
-- 車頂朝下的高車原點 2.4 公尺：引擎在上一層有格子時算成 1 層（BaseVehicle.java:3404-3410）
local tall = flipped({ z = 1, oy = 2.4 })
check(D.uprightNeed(tall) == "flipped" and D.uprightLevel(tall) == 0 and D.uprightLevel(sunk()) == 0, "高車被算成上一層：翻倒、用原點高度取整回 0 層")
check(D.uprightNeed(sunk({ up = -1 })) == "sunk", "又翻又沉回 sunk")
local shallow = flipped({ oy = -0.1 })
check(D.uprightNeed(shallow) == "flipped" and D.uprightLevel(shallow) == 0 and D.uprightBlocked(bob, shallow) == nil,
    "翻倒、略低於地板（還不算沉）：0 層，旁邊的人可以做")
cellFloors[-1], cellFloors[1] = true, true
check(D.uprightLevel(shallow) == 0 and D.uprightLevel(flipped({ z = 1, oy = 2.449 - 0.1 })) == 1,
    "略低於地板的翻倒車，下面有地下室、或停在樓上：留在原來那層")
check(D.uprightLevel(flipped({ z = 1, oy = 2.4 })) == 1, "那一層有地板：不當成被算高一層的高車")
cellFloors[-1], cellFloors[1] = nil, nil

local far, noJack, boss = jackGuy("far", 8, { x = 120 }), jackGuy("nojack", 9, { noJack = true }), jackGuy("boss", 10, { admin = true, noJack = true, x = 120 })
local gone = flipped()
gone.removed = true
local cases = {
    { "gone", bob, gone }, { "upright", bob, uprightCar() }, { "occupied", bob, flipped({ passengers = 1 }) },
    { "towing", bob, flipped({ towing = {} }) }, { "towing", bob, flipped({ towedBy = {} }) }, { "busy", bob, flipped({ netId = 3 }) }, { "far", far, flipped() },
    { "tool", noJack, flipped() }, { "occupied", far, flipped({ passengers = 1 }) }, { "upright", bob, uprightCar({ passengers = 1 }) },
}
for _, c in ipairs(cases) do
    local why = D.uprightBlocked(c[2], c[3])
    check(why == c[1], "擋下：" .. c[1] .. "（得到 " .. tostring(why) .. "）")
end
check(D.uprightBlocked(bob, flipped()) == nil and D.uprightBlocked(bob, sunk()) == nil and D.uprightBlocked(bob, flipped({ z = 1, oy = 2.4 })) == nil,
    "有千斤頂、在旁邊：翻倒、下沉、被算成上一層的高車都可以")
capsuleCases("膠囊：翻正的千斤頂", function() return { fakeItem("Base.Jack") } end, 1, {}, function(main, bag)
    local p = mechanic({}, main, bag)
    function p:getRole() return nil end
    local why = D.uprightBlocked(p, flipped())
    check(why == nil or why == "tool", "膠囊：翻正被擋只因為沒有千斤頂（" .. tostring(why) .. "）")
    return why == nil
end)
SB.Upright = false
check(D.uprightBlocked(bob, flipped()) == "disabled" and D.uprightBlocked(boss, flipped()) == nil, "沙盒關掉：一般玩家 disabled，管理員照做")
SB.Upright = nil
check(D.uprightBlocked(boss, flipped()) == nil, "管理員不查距離、不要千斤頂")
check(D.uprightBlocked(boss, flipped({ passengers = 1 })) == "occupied" and D.uprightBlocked(boss, flipped({ towing = {} })) == "towing"
    and D.uprightBlocked(boss, flipped({ netId = 3 })) == "busy" and D.uprightBlocked(boss, uprightCar()) == "upright", "管理員照查車上有人、拖車、有人在動、不需要")
check(ISMinidoracatAnyCarUpright:new(bob, flipped()).maxTime == 500 and ISMinidoracatAnyCarUpright:new(boss, flipped()).maxTime == 1, "時長：一般 500、管理員 1")

local function leaseLogs() local n = 0; for _, l in ipairs(logLines) do if l:match("^UPRIGHT ") then n = n + 1 end end; return n end
for _, c in ipairs(cases) do
    local n = leaseLogs()
    local ok = ISMinidoracatAnyCarUpright:new(c[2], c[3]):complete()
    step(25)
    check(ok == false and c[3].authCalls == 0 and leaseLogs() == n, "伺服器拒絕 " .. c[1] .. "：不交物理、不記 log")
end
local stuck = flipped({ stuck = true })
local n0 = leaseLogs()
local stuckOk = ISMinidoracatAnyCarUpright:new(bob, stuck):complete()
step(25)
check(stuckOk == false and stuck.authCalls == 1 and leaseLogs() == n0, "物理給不出去：當 busy 拒絕、沒有租約")

-- 租約：伺服器每 250 毫秒看一次
local function grant(car, who)
    local ok = ISMinidoracatAnyCarUpright:new(who or bob, car):complete()
    return ok and car.authCalls == 1 and car.netId == (who or bob):getOnlineID()
end
local okCar = flipped()
local n1 = #logLines
check(grant(okCar) and #logLines == n1, "放行：交物理一次，還沒記 log")
okCar.oy, okCar.up = 0.27, 1 -- 客戶端擺好、落地
step(3)
check(#logLines == n1 and okCar.netId == 7, "擺好後還沒停穩三輪：不收回")
step(1)
check(logLines[#logLines] == "UPRIGHT player=bob vehicle=Base.CarNormal id=48213 at=100,200,0 need=flipped admin=0 up=-0.90>1.00 h=0.44>0.11 moved=0.00 ms=1000 end=ok"
    and okCar.changed[1] == "server" and okCar.netId == -1, "停穩三輪：收回給伺服器並記 log：" .. tostring(logLines[#logLines]))
local function ends(label, car, act, polls, expect, changed)
    check(grant(car), label .. "：放行")
    act(car)
    step(polls)
    local line = logLines[#logLines]
    check(line:match("end=(%a+)$") == expect and #car.changed == changed, label .. "：end=" .. expect .. "（" .. line .. "）")
end
ends("沒人擺", flipped(), function() end, 20, "ttl", 1)
ends("車被移開", flipped(), function(c) c.x = c.x + 2.1 end, 1, "fence", 1)
ends("車被抬上一層", flipped(), function(c) c.oy = M * 1.5 end, 1, "fence", 1)
ends("判斷出錯", flipped(), function(c) function c:getDebugZ() error("boom") end end, 1, "error", 1)
local tallCar = flipped({ z = 1, oy = 2.4 })
check(grant(tallCar), "高車：放行")
tallCar.oy, tallCar.up = 0.7, 1 -- 擺好：引擎還沒重算樓層，還是 1 層
step(1)
tallCar.z, tallCar.oy = 0, 0.6 -- 落回地面
step(4)
check(logLines[#logLines]:match("at=%d+,%d+,0 .* end=ok$") ~= nil, "高車擺好後落回地面：不算越界（" .. logLines[#logLines] .. "）")
local seated = flipped()
ends("有人上車", seated, function(c) c.passengers, c.driver = 1, far end, 1, "occupied", 1)
check(seated.changed[1] == far, "有人上車：物理交給駕駛")
ends("玩家離線", flipped(), function() playersById[7] = nil end, 1, "offline", 1)
playersById[7] = bob
ends("別人拿走物理", flipped(), function(c) c.netId = 99 end, 1, "auth", 0)
ends("車不見了", flipped(), function(c) vehiclesById[c.id] = nil end, 1, "gone", 0)
local admin = flipped()
check(grant(admin, boss) and admin.netId == 10, "管理員：遠處、沒千斤頂也放行")
admin.oy, admin.up = 0.27, 1
step(4)
check(logLines[#logLines]:match("player=boss .* admin=1 .* end=ok$") ~= nil, "管理員的 log：admin=1")
do
    local nL = leaseLogs()
    local moving = flipped()
    check(grant(moving), "還在動：放行")
    moving.oy, moving.up, moving.speed = 0.27, 1, 1 -- 封包停了幾輪：位置不變，最後的速度還在
    step(5)
    check(leaseLogs() == nL and moving.netId == 7, "位置不變但速度還在：不算停穩")
    moving.speed = 0
    step(3)
    check(leaseLogs() == nL + 1 and logLines[#logLines]:match("end=ok$") ~= nil, "速度降下來：停穩收回")
end
do
    local realTs = getTimestampMs
    getTimestampMs = function() return 0 end -- 牆上時鐘往回調：租約只看伺服器的單調時鐘
    ends("牆上時鐘倒退", flipped(), function() end, 20, "ttl", 1)
    getTimestampMs = realTs
end
do
    local again = flipped()
    check(grant(again), "重交：第一次放行")
    again.netId = -1 -- 上一位的物理沒了（例：上車又下車），還沒輪到收回
    local nA = leaseLogs()
    check(ISMinidoracatAnyCarUpright:new(bob, again):complete() and leaseLogs() == nA + 1 and logLines[#logLines]:match("end=auth$") ~= nil,
        "還沒收回就又交出去：先替上一筆記 end=auth")
    step(20)
    check(leaseLogs() == nA + 2 and logLines[#logLines]:match("end=ttl$") ~= nil, "新的一筆照樣收回、只記一行")
end
do
    local orig, other = flipped(), flipped()
    check(grant(orig), "換車：放行")
    vehiclesById[orig.id] = other -- 卸載後同一個編號給了別台
    step(1)
    check(logLines[#logLines]:match("end=gone$") ~= nil and #other.changed == 0 and #orig.changed == 0, "編號換成別台：記 gone、兩台都不碰")
end
do
    local bad, good = flipped(), flipped()
    check(grant(bad) and grant(good), "收回出錯：兩台放行")
    function bad:authorizationChanged() error("boom2") end
    bad.x, good.x = bad.x + 2.1, good.x + 2.1
    local nB = leaseLogs()
    step(1)
    check(leaseLogs() == nB + 2 and #good.changed == 1, "一台收回出錯：另一台照樣收回、兩台都記 log")
    local errs = 0
    for i = #logLines - 1, #logLines do if logLines[i]:match("end=error$") then errs = errs + 1 end end
    check(errs == 1, "收回出錯的那台 log 記 end=error")
    step(2)
    check(leaseLogs() == nB + 2, "出錯的那筆不會每輪重來")
end
do
    local tw = {}
    local car = flipped(tw)
    check(grant(car), "租約中掛拖車：放行")
    tw.towing = {}
    step(1)
    check(logLines[#logLines]:match("end=auth$") ~= nil and #car.changed == 0, "租約中掛上拖車：交給原版的拖車處理、不收回")
end
do
    playersById[7] = nil
    local off = flipped()
    check(ISMinidoracatAnyCarUpright:new(bob, off):complete() == false and off.authCalls == 0, "玩家正在斷線：不交物理")
    playersById[7], connected[bob] = bob, nil
    check(D.isAdmin(bob) == false, "一般玩家正在斷線（角色還在、連線已經不在）：不當管理員")
    connected[bob] = true
    check(D.isAdmin(boss) == true and D.isAdmin(bob) == false, "管理員看角色的權限")
end

print("情境十五之二：單人直接擺；多人客戶端拿到物理才擺一次")
local realServer, realClient = isServer, isClient
isServer = function() return false end
local spFlip, spSunk = flipped(), sunk()
admins[bob] = true -- 角色有權限也一樣：單人沒有管理員
check(ISMinidoracatAnyCarUpright:new(bob, spFlip):getDuration() == 500, "單人不當管理員")
admins[bob] = nil
check(ISMinidoracatAnyCarUpright:new(bob, spFlip):complete() == true and spFlip.authCalls == 0 and spFlip.poses == 1, "單人：不交物理，直接擺")
check(math.abs(spFlip.angles[2] - math.deg(math.atan2(0.6, 0.8))) < 1e-6 and spFlip.angles[1] == 0 and spFlip.angles[3] == 0, "車頭方向保留、扶正")
-- 斜躺（up −0.9）：車身最低點＝1.08 − 0.6×0.9 − 0.6×√0.19 ＝ 0.278
check(math.abs(spFlip.oy - (1.08 - 0.54 - 0.6 * math.sqrt(0.19) + 0.7)) < 1e-6, "壓在別的東西上：從車身最低點＋停放高度放下（" .. spFlip.oy .. "）")
check(logLines[#logLines]:match("need=flipped .* end=sp$") ~= nil, "單人 log：end=sp")
check(ISMinidoracatAnyCarUpright:new(bob, spSunk):complete() == true and math.abs(spSunk.oy - 0.7) < 1e-6, "沉下去：放到地板＋停放高度，不多抬（" .. spSunk.oy .. "）")
local spTall = flipped({ z = 1, oy = 2.4, up = -1, body = { 1.2, 2.4 } })
check(ISMinidoracatAnyCarUpright:new(bob, spTall):complete() == true and math.abs(spTall.oy - 0.7) < 1e-6, "被算成上一層的高車：放回地面，不放到二樓、不從翻倒時的高度放（" .. spTall.oy .. "）")
local spShallow = flipped({ oy = -0.1 })
check(ISMinidoracatAnyCarUpright:new(bob, spShallow):complete() == true and math.abs(spShallow.oy - 0.7) < 1e-6,
    "翻倒又略低於地板：墊到停放高度（" .. spShallow.oy .. "）")

isClient = function() return true end
local mp = flipped()
local action = ISMinidoracatAnyCarUpright:new(bob, mp)
action:perform()
step(2)
check(action.performed and mp.poses == 0, "客戶端：物理還沒交過來不擺")
mp.localSim, mp.netId = true, 7
step(3)
check(mp.poses == 1, "物理交過來：擺一次就停")
local late = flipped()
ISMinidoracatAnyCarUpright:new(bob, late):perform()
step(9)
late.localSim, late.netId = true, 7
step(2)
check(late.poses == 0, "等超過 2 秒：不再擺")
local fixed = flipped()
ISMinidoracatAnyCarUpright:new(bob, fixed):perform()
fixed.up, fixed.localSim, fixed.netId = 1, true, 7
step(1)
check(fixed.poses == 0, "交過來時別的 MOD 已經放回：不再擺")
local hooked, realPose = 0, D.uprightPose
D.uprightPose = function() hooked = hooked + 1 end
local spied = flipped()
ISMinidoracatAnyCarUpright:new(bob, spied):perform()
spied.localSim, spied.netId = true, 7
step(1)
D.uprightPose = realPose
check(hooked == 1, "客戶端經 MinidoracatAnyCar.uprightPose 擺（E2E 換掉它驗收回）")
do
    local other = flipped()
    ISMinidoracatAnyCarUpright:new(bob, other):perform()
    other.localSim, other.netId = true, 3 -- 本機在模擬，但權限是別人的（碰撞物理、同一台電腦的另一位玩家）
    step(1)
    check(other.poses == 0, "物理不是交給自己：不擺")
    local boarded = flipped()
    ISMinidoracatAnyCarUpright:new(bob, boarded):perform()
    boarded.localSim, boarded.netId, boarded.passengers = true, 7, 1
    step(1)
    check(boarded.poses == 0, "交過來前有人上車：不擺")
    local swapped, stranger = flipped(), flipped()
    ISMinidoracatAnyCarUpright:new(bob, swapped):perform()
    vehiclesById[swapped.id] = stranger
    stranger.localSim, stranger.netId = true, 7
    step(1)
    check(stranger.poses == 0 and swapped.poses == 0, "等的期間編號換成別台：不擺")
end

print("情境十五之三：右鍵選單")
ISToolTip = { new = function() return { initialise = function() end, setVisible = function() end, setName = function() end } end }
function getItemName() return "Jack" end
local menuPlayer
getSpecificPlayer = function() return menuPlayer end
-- 車外輪盤：原版先跑（開著時是關掉），再看游標指的車
local radialCar, radialOpen, slices = nil, false, {}
ISVehicleMenu.showRadialMenuOutside = function() end
ISVehicleMenu.getVehicleToInteractWith = function() return radialCar end
function getTexture() return "icon" end
function getPlayerRadialMenu()
    return { isReallyVisible = function() return radialOpen end,
        addSlice = function(_, text, _, command, _, car) slices[#slices + 1] = { text = text, command = command, car = car } end }
end
require "MinidoracatAnyCar/UprightMenu"
local function rowsOf(fill, player, car)
    local menu = { options = {} }
    function menu:addOption(name, target, fn, arg) local o = { name = name, fn = fn, arg = arg }; self.options[#self.options + 1] = o; return o end
    fill(menu, player, car)
    return menu.options
end
local function menuFor(player, car) return rowsOf(D.fillUpright, player, car)[1] end
local burnt = function(opts) opts = opts or {}; opts.script = "CarNormalBurnt"; return flipped(opts) end
check(menuFor(bob, uprightCar()) == nil and menuFor(bob, nil) == nil, "正常的車、沒點到車：沒有選項")
local o = menuFor(bob, burnt())
check(o and o.name == "ContextMenu_MinidoracatAnyCar_Upright" and o.notAvailable == false and o.fn == D.onUpright, "翻倒、有千斤頂：翻正可以選")
o = menuFor(bob, sunk({ script = "CarNormalBurnt" }))
check(o and o.name == "ContextMenu_MinidoracatAnyCar_Recover", "沉下去：拉回地面")
check(menuFor(far, burnt()).notAvailable == false, "太遠：可以選（會走過去）")
local farNoJack = jackGuy("farnojack", 11, { x = 120, noJack = true })
check(menuFor(farNoJack, burnt()).notAvailable == true, "太遠又沒千斤頂：不能選")
capsuleCases("膠囊：翻正的選單", function() return { fakeItem("Base.Jack") } end, 1, {}, function(main, bag)
    local p = mechanic({}, main, bag, 120)
    function p:getRole() return nil end
    return menuFor(p, burnt()).notAvailable == false
end)
o = menuFor(bob, burnt({ passengers = 1 }))
check(o.notAvailable == true and o.toolTip.description:match("Tooltip_MinidoracatAnyCar_Occupied") ~= nil, "車上有人：不能選、寫出原因")
check(menuFor(boss, burnt()).notAvailable == false, "管理員：遠處、沒千斤頂也能選")
MinidoracatVehicleManagerAPI.canUse = function() return false end
o = menuFor(bob, burnt())
check(o.notAvailable == true and o.toolTip.description:match("Tooltip_MinidoracatAnyCar_NeedDrive") ~= nil, "Vehicle Manager 不給駕駛：不能選")
MinidoracatVehicleManagerAPI.canUse = nil
local function nearby(player, clicked) return rowsOf(D.fillNearbySunk, player, clicked) end
function bob:getVehicle() return self.seat end
local sunkNear = sunk()
cellCars = { flipped(), sunkNear }
local opts = nearby(bob, nil)
check(#opts == 1 and opts[1].name == "ContextMenu_MinidoracatAnyCar_RecoverNear" and opts[1].arg == sunkNear, "對地面按右鍵：列出附近沉下去的車、寫明附近，翻倒的不列")
opts = nearby(bob, uprightCar())
check(#opts == 1 and opts[1].arg == sunkNear, "點到正常的車：附近的沉車照列")
check(#nearby(far, nil) == 0, "太遠的沉車不列")
do
    local walked
    luautils = { walkAdj = function(_, sq) walked = sq; return false end }
    local mid = jackGuy("mid", 12, { x = 104.5 }) -- 離車 4 格：在 D.MAX_DIST 內、車旁 3 格外
    D.onUpright(mid, flipped({ z = 1, oy = 2.4 }))
    check(walked ~= nil and walked.z == 0, "高車被算成上一層：走到 0 層那格")
    walked = nil
    local queued = #q.queue
    D.onUpright(bob, sunk())
    check(walked == nil and #q.queue == queued + 1, "車旁 3 格內：不走過去、直接排入")
    D.onUpright(boss, flipped())
    check(walked == nil and #q.queue == queued + 2, "管理員：不走過去、直接排入")
    isClient = function() return false end -- 單人
    D.onUpright(mid, sunk())
    check(walked == nil and #q.queue == queued + 3, "單人的沉車：離車 4 格也不走過去、直接排入")
    check(D.uprightBlocked(far, sunk()) == nil and D.uprightBlocked(far, flipped()) == nil, "單人不查距離")
    isClient = function() return true end
    luautils = nil
end
do
    local blockedSunk, okSunk = sunk({ towing = {} }), sunk()
    cellCars = { blockedSunk, okSunk }
    local got = nearby(bob, nil)
    check(#got == 1 and got[1].arg == okSunk, "先遇到不能做的沉車：列後面能做的那台")
    cellCars = { blockedSunk, sunk({ towing = {} }) }
    got = nearby(bob, nil)
    check(#got == 1 and got[1].arg == blockedSunk and got[1].notAvailable == true, "都不能做：列第一台、寫原因")
    cellCars = { blockedSunk, okSunk }
    got = nearby(bob, blockedSunk)
    check(#got == 1 and got[1].arg == okSunk and got[1].notAvailable == false, "點到的沉車不能做：另列附近能做的那台")
    cellCars = { okSunk, sunk() }
    check(#nearby(bob, okSunk) == 0, "點到的沉車可以做：旁邊還有別台能做的也不再列")
    cellCars = { blockedSunk, sunk({ towing = {} }) }
    check(#nearby(bob, blockedSunk) == 0, "點到的不能做、附近也沒有能做的：不再列第二個")
    SB.Upright = false
    local scans = cellScans
    check(#nearby(bob, nil) == 0 and cellScans == scans, "沙盒關掉：一般玩家不掃車")
    function boss:getX() return 101.5 end
    check(#nearby(boss, nil) == 1, "沙盒關掉：管理員照列")
    boss.getX = far.getX
    SB.Upright = nil
end
function bob:getPlayerNum() return 0 end
local function radial(car, open)
    radialCar, radialOpen, slices = car, open == true, {}
    ISVehicleMenu.showRadialMenuOutside(bob)
    return slices
end
local flipCar = flipped()
local s = radial(flipCar)
check(#s == 1 and s[1].text == "ContextMenu_MinidoracatAnyCar_Upright" and s[1].command == D.onUpright and s[1].car == flipCar, "輪盤：翻倒、有千斤頂：可以選")
check(#radial(flipCar, true) == 0, "輪盤：開著時這次是關掉，不加")
bob.seat = uprightCar()
check(#radial(flipCar) == 0, "輪盤：坐在車上不加")
bob.seat = nil
check(#radial(uprightCar()) == 0, "輪盤：正常的車不加")
s = radial(flipped({ passengers = 1 }))
check(#s == 1 and s[1].command == nil and s[1].text:match("\nTooltip_MinidoracatAnyCar_Occupied$") ~= nil, "輪盤：不能用時沒有動作、原因換行接在後面")
isServer, isClient = realServer, realClient

print("情境十五之五：底盤高的車（GitHub issue #5）")
;(function()
    local server, client, slope = isServer, isClient, cellSlope
    isServer, isClient = function() return false end, function() return false end
    local SLOPE = 0.05 -- 原版坡道每格升 5% 層
    -- 照實測：F350 車底 +0.129、車頂 1.400、輪子探測起點 +0.12、停放高度 0.56，陷住時原點 −0.129；M923 是 +0.348、2.144、+0.264、0.38、−0.348
    local function f350(opts)
        opts = opts or {}
        opts.body, opts.spring = { 0.7645, 1.271 }, 0.18
        opts.wheels = opts.wheels or { { -0.06, 1.95 }, { -0.06, 1.95 }, { -0.06, -1.95 }, { -0.06, -1.95 } }
        return uprightCar(opts)
    end
    local function m923(opts)
        opts.body, opts.spring, opts.wheels = { 1.246, 1.796 }, 0.144, { { 0.12, 2.6 }, { 0.12, -1.4 }, { 0.12, -2.6 } }
        return uprightCar(opts)
    end
    -- 原版馬廂拖車：輪子的探測起點比原點低 0.46，正常停著原點約在地面上 1.04
    local function horsebox(opts)
        opts.body, opts.spring, opts.wheels = { -0.045, 1.572 }, 0.2, { { -0.66, 0.5 }, { -0.66, -0.5 } }
        return uprightCar(opts)
    end
    local stuckCar = f350({ oy = -0.129 })
    check(D.uprightNeed(stuckCar) == "sunk" and D.uprightBlocked(bob, stuckCar) == nil, "輪子全貼到地板以下、停穩：算沉車，可以拉回地面")
    stuckCar.speed = 1
    check(D.uprightNeed(stuckCar) == nil, "還在動（正常落地回彈）：不算沉車")
    isServer = function() return true end
    check(D.uprightNeed(stuckCar) == "sunk", "多人沒人持權：速度是最後一包留下的，不看")
    stuckCar.netId = 7
    check(D.uprightNeed(stuckCar) == nil, "多人有人持權、還在動：不算沉車")
    stuckCar.netId, stuckCar.speed, isServer = -1, nil, function() return false end
    check(D.uprightNeed(f350({ oy = 0.334 })) == nil and D.uprightNeed(f350({ oy = 0.069 })) == nil and D.uprightNeed(m923({ oy = 0.097 })) == nil
        and D.uprightNeed(m923({ oy = -0.146 })) == nil, "正常停著、載重壓低懸吊（M923 2200、2600 公斤）：不算沉車")
    local tilted = f350({ oy = -0.129 })
    tilted.nose = 0.05
    check(D.uprightNeed(tilted) == nil, "車頭翹起、前輪的起點還在地板上：不算沉車")
    check(D.uprightNeed(f350({ oy = 0, model = -0.2 })) == "sunk", "模型偏移算進輪子的高度")
    check(D.uprightNeed(f350({ oy = -0.129, bare = true })) == nil, "輪胎全卸掉、車底本來就著地：不算沉車")
    check(D.uprightNeed(f350({ oy = -0.129, wheels = {} })) == nil and D.uprightNeed(f350({ oy = -0.129, noModel = true })) == nil,
        "沒有輪子、沒有模型：略過、不出錯")
    check(D.uprightNeed(f350({ oy = -0.129, up = -1 })) == "flipped", "翻倒的先算翻倒")

    -- 坡道上段的車：引擎算成 1 層，那一層有格子、沒有地板
    check(D.uprightNeed(horsebox({ oy = 2.44, z = 1 })) == nil, "停在坡道上段、被引擎算成上一層的拖車：不算沉車")
    cellFloors[1] = true
    check(D.uprightNeed(f350({ oy = M + 0.334, z = 1 })) == nil and D.uprightNeed(f350({ oy = M - 0.05, z = 1, model = -0.2 })) == "sunk",
        "二樓有地板：照二樓的地板算")
    cellFloors[1] = nil

    local made, realNew = 0, Vector3f.new
    local still = f350({ oy = 0.334 })
    local script = still:getScript()
    local fixed = { off = script:getWheel(0):getOffset(), model = script:getModelOffset() }
    function script:getModelOffset() return fixed.model end
    function script:getWheel() return { getOffset = function() return fixed.off end } end
    function still:getScript() return script end
    Vector3f.new = function() made = made + 1; return realNew() end
    for _ = 1, 5 do D.uprightNeed(still) end
    Vector3f.new = realNew
    check(made == 0, "判斷不配置新的向量")

    local row = menuFor(bob, stuckCar)
    check(row and row.name == "ContextMenu_MinidoracatAnyCar_Recover" and row.notAvailable == false, "點到陷住的車：拉回地面")
    local away = f350({ oy = 0.334 })
    away.x = 160
    function away:getWorldPos() error("遠處的車不用算") end
    cellCars = { away, f350({ oy = 0.334 }), stuckCar }
    row = nearby(bob, nil)
    check(#row == 1 and row[1].arg == stuckCar, "對地面按右鍵：只列陷住的，不列正常停著的，遠處的車不算輪子")
    cellCars = {}

    local function posed(car, want, label)
        check(D.uprightPose(car) == true and math.abs(car.oy - want) < 1e-6, label .. "（" .. car.oy .. "，要 " .. want .. "）")
    end
    posed(stuckCar, 0.56, "陷住的車：放回停放高度")
    local nudged = f350({ oy = -0.129 })
    nudged.speed = 1 -- 客戶端剛接手物理的那一刻可能有速度
    posed(nudged, 0.56, "陷住的車剛好有速度：照樣擺")
    check(D.uprightPose(f350({ oy = 0.334 })) == false, "已經正常：不擺")
    posed(f350({ oy = 1.4, up = -1 }), 0.56, "F350 車頂朝下壓在地上：從停放高度放下，不保留翻倒時的高度")
    posed(m923({ oy = 2.144, up = -1 }), 0.38, "M923 車頂朝下：同上")
    posed(f350({ oy = 1.4 + 0.5, up = -1 }), 1.06, "車頂朝下壓在 0.5 公尺高的東西上：從那個高度放下")
    cellFloors[1] = true
    posed(f350({ oy = M + 1.4, up = -1, z = 1 }), M + 0.56, "二樓：放在二樓的停放高度")
    cellFloors[1] = nil
    -- 碰撞箱：照引擎的規則挑（有底盤箱就加底盤箱，都沒有才用外框），取最低的一點；球形看半徑
    posed(f350({ oy = 2.3, up = -1, shapes = { { y = 0.5, high = 1 }, { y = 1.5, high = 1 } } }), 0.86, "多個碰撞箱：取最低的一點")
    posed(f350({ oy = 2.3, up = -1, shapes = { { y = 0.5, high = 1 }, { y = 1.5, radius = 0.4 } } }), 0.96, "球形碰撞箱：看半徑")
    posed(f350({ oy = 2.3, up = -1, chassis = 2, shapes = { { y = 0.5, high = 1 } } }), 2.3 - 1.7645 + 0.56, "有物理底盤箱：算進去")
    posed(f350({ oy = 2.3, up = -1, chassis = 2, noChassis = true, shapes = { { y = 0.5, high = 1 } } }), 1.86, "底盤箱不參與碰撞：不算")
    local nosed = f350({ oy = 1.9, up = -1 })
    nosed.nose = 0.2
    posed(nosed, 1.9 - 1.4 - 0.2 * 2 + 0.56, "車頭朝下斜插：前後長度算進最低點")

    -- 坡道：沿車頭方向每格升 5% 層（車長 4 公尺，上坡側比車中心高 0.245 公尺）
    cellSlope = function(_, y) return 0.3 + SLOPE * (y - 200.5) end
    posed(f350({ oy = 0.3 * M + 1.2, up = -1 }), 0.3 * M + 0.56, "坡道：最低的一角在下坡側，改從車中心的坡面算起")
    posed(uprightCar({ oy = 0.3 * M + 0.09, up = -1, wheels = {}, body = { 0, 0.18 } }), (0.3 + 2 * SLOPE) * M + 0.09,
        "坡道上沒有輪子的燒毀車：車底不低於上坡側的坡面")
    -- 高車翻在坡上：原點超過一整層、引擎算成 1 層，那一層沒有地板
    local high = m923({ oy = 0.3 * M + 2.144, up = -1, z = 1 })
    check(D.uprightLevel(high) == 0, "原點高過一整層、那一層沒有地板：算下一層")
    posed(high, 0.3 * M + 0.38, "坡道上翻倒的高車：照坡面放，不從上一層放下")
    cellSlope = slope

    isServer, isClient = server, client
    local lost = flipped({ body = { 0.7645, 1.271 }, wheels = { { -0.06, 1.95 }, { -0.06, -1.95 } }, spring = 0.18 })
    ends("擺好後陷住", lost, function(c) c.oy, c.up = -0.129, 1 end, 20, "ttl", 1)
    local bounce = flipped({ body = { 0.7645, 1.271 }, wheels = { { -0.06, 1.95 }, { -0.06, -1.95 } }, spring = 0.18 })
    check(grant(bounce), "回彈：放行")
    bounce.oy, bounce.up, bounce.speed = -0.152, 1, 2
    step(1)
    bounce.oy, bounce.speed = 0.334, 0
    step(4)
    check(logLines[#logLines]:match("ms=1250 end=ok$") ~= nil, "落地時短暫低於地板又彈回：照樣 ok，不變慢（" .. logLines[#logLines] .. "）")
end)()

print("情境十五之四：Vehicle Manager 登記")
for _, fn in ipairs(gameStart) do fn() end
local spec, probe = vmSpecs[#vmSpecs], { vehicle = {} }
check(spec and spec.class == "ISMinidoracatAnyCarUpright" and spec.action == "DRIVE" and spec.stages[1] == "complete" and #spec.stages == 1
    and spec.vehicleOf(probe) == probe.vehicle, "登記成駕駛權限、只包 complete、車是動作的 vehicle")
MinidoracatVehicleManagerAPI = nil
for _, fn in ipairs(gameStart) do fn() end
check(true, "沒裝 Vehicle Manager：登記時不出錯")
check(grant(flipped()), "沒裝 Vehicle Manager：照做")
MinidoracatVehicleManagerAPI = { registerActionAdapter = function() return false end }
for _, fn in ipairs(gameStart) do fn() end
local vmCar = flipped()
check(ISMinidoracatAnyCarUpright:new(bob, vmCar):complete() == false and vmCar.authCalls == 0, "Vehicle Manager 不收登記：伺服器不做")
MinidoracatVehicleManagerAPI = { canUse = function() return true end }
for _, fn in ipairs(gameStart) do fn() end
check(ISMinidoracatAnyCarUpright:new(bob, flipped()):complete() == false, "Vehicle Manager 沒有登記介面：伺服器不做")
MinidoracatVehicleManagerAPI = nil
for _, fn in ipairs(gameStart) do fn() end
end)()

;(function()
print("情境十六：拖車鑰匙與貨箱鎖")
-- 假的 BaseVehicle 方法表：原版這裡一律放行，看本 MOD 擋不擋
local vanillaCalls = 0
local vehicleMethods = { canAccessContainer = function() vanillaCalls = vanillaCalls + 1; return true end }
local vanillaAccess = vehicleMethods.canAccessContainer
BaseVehicle = { class = {} }
__classmetatables = { [BaseVehicle.class] = { __index = vehicleMethods } }
local triggered = 0
function triggerEvent(name) if name == "OnContainerUpdate" then triggered = triggered + 1 end end
local got = {}
Actions.addOrDropItem = function(chr, item)
    got[#got + 1] = item
    local inv = chr:getInventory()
    inv.main[#inv.main + 1] = item
    item.container = inv
end
local function bin()
    local part = {}
    function part:hasModData() return self.md ~= nil end
    function part:getModData() self.md = self.md or {}; return self.md end
    function part:getItemContainer() return {} end
    function part:getVehicle() return self.vehicle end
    function part:getTable() return nil end
    function part:getArea() return "TruckBed" end
    return part
end
local function trailer(opts)
    opts = opts or {}
    local v = fakeVehicle("Trailer", opts)
    v.parts, v.keyId, v.sent = { bin(), { hasModData = function() return false end, getItemContainer = function() return nil end }, bin() }, 555, {}
    v.class, v.parts[1].vehicle, v.parts[3].vehicle = "BaseVehicle", v, v
    function v:getScript() return { getName = function() return "Trailer" end, getPassengerCount = function() return opts.seats or 0 end } end
    function v:getPartCount() return #self.parts end
    function v:getPartByIndex(i) return self.parts[i + 1] end
    function v:getKeyId() return self.keyId end
    function v:transmitPartModData() self.sent[#self.sent + 1] = "md" end
    function v:transmitPartItem() self.sent[#self.sent + 1] = "item" end
    function v:createVehicleKey() if opts.noKey then return nil end; return carKey(self.keyId) end
    return v
end
local function smith(main, opts)
    opts = opts or {}
    local p, inv = mechanic({ MetalWelding = opts.welding or 3 }, main, opts.bag, opts.x)
    function p:isTimedActionInstant() return opts.instant == true end
    return p, inv
end
local function job(p, v, name) return ISMinidoracatAnyCarTrailerKey:new(p, v, name) end
local function locks(v) return (v.parts[1].md or {})[D.TRAILER_LOCK], (v.parts[3].md or {})[D.TRAILER_LOCK] end

local started, realEvents = {}, Events
local capture = { Add = function(fn) started[#started + 1] = fn end }
Events = setmetatable({ OnGameStart = capture, OnServerStarted = capture }, { __index = realEvents })
require "MinidoracatAnyCar/TrailerKey"
Events = realEvents
check(debug.getlocal(ISMinidoracatAnyCarTrailerKey.new, 2) == "character" and debug.getlocal(ISMinidoracatAnyCarTrailerKey.new, 3) == "vehicle"
    and debug.getlocal(ISMinidoracatAnyCarTrailerKey.new, 4) == "job", "new 的參數名和動作欄位同名（多人靠它送參數）")
check(D.KEYS.trailer == nil and D.KEYS.lock == nil and D.KEYS.unlock == nil, "拖車的工作不在熱線動作認的 D.KEYS")
check(vehicleMethods.canAccessContainer ~= vanillaAccess and D.vanillaAccess == vanillaAccess, "載入時包上 BaseVehicle.canAccessContainer")

local t = trailer()
local p, inv = smith({ file(), sheet() })
check(#D.trailerBins(t) == 2 and not D.trailerLocked(D.trailerBins(t)) and t.parts[1].md == nil, "拖車：有容器的零件都是貨箱；只讀不替零件建 modData")
local car = trailer({ seats = 4 })
check(#D.trailerBins(car) == 0 and job(p, car, "make"):complete() == false, "有座位的車不是拖車：不做")
check(job(p, t, "steal"):getDuration() == 1 and job(p, t, "steal"):complete() == false, "不認得的工作：時長 1、不做")
local notCar = job(p, { class = "IsoPlayer" }, "lock")
check(not notCar:isValid() and notCar:complete() == false, "目標不是車：不做")

print("情境十六之一：伺服器配鑰匙、鎖上、打開")
local make = job(p, t, "make")
check(make.maxTime == 600 and job(p, t, "lock").maxTime == 1, "配鑰匙 600、鎖上一下就好")
check(make:complete() == true and #got == 1 and got[1].keyId == 555, "配鑰匙：給這台拖車的鑰匙")
check(inv:getCountTypeRecurse("Base.SmallSheetMetal") == 0 and inv:getCountTypeRecurse("Base.File") == 1, "用掉小鐵片、銼刀留著")
check(logLines[#logLines] == "TRAILERKEY player=tester vehicle=Base.Trailer id=48213 keyid=555 bins=2", "log：" .. logLines[#logLines])
inv.main[#inv.main + 1] = sheet()
check(job(p, t, "make"):complete() == false and #got == 1, "身上已有鑰匙：不再配")
check(job(p, t, "unlock"):complete() == false and t.parts[1].md == nil, "沒鎖：打不開")
check(job(p, t, "lock"):complete() == true, "有鑰匙：鎖上")
local a, b = locks(t)
check(a == true and b == true and table.concat(t.sent, ",") == "md,item,md,item" and triggered == 0, "每個貨箱都鎖上、送 modData 與零件物品；伺服器不自己通知物品欄")
check(t.parts[1].md[D.TRAILER_LOCKER] == nil and t.parts[3].md[D.TRAILER_LOCKER] == nil, "沒裝 Vehicle Manager：不記鎖上的人")
check(logLines[#logLines] == "TRAILERLOCK player=tester vehicle=Base.Trailer id=48213 keyid=555 bins=2", "log：" .. logLines[#logLines])
vanillaCalls = 0
check(vehicleMethods.canAccessContainer(t, 0, p) == false and vehicleMethods.canAccessContainer(t, 2, p) == false and vanillaCalls == 0,
    "鎖上的貨箱：物品欄不列（拿鑰匙的人也一樣）")
check(vehicleMethods.canAccessContainer(t, 1, p) == true and vanillaCalls == 1, "其他零件照原版")
check(job(p, t, "lock"):complete() == false, "已經鎖上：不再鎖")
local stranger = smith({ file(), sheet() })
check(job(stranger, t, "unlock"):complete() == false and job(stranger, t, "lock"):complete() == false, "沒鑰匙：不能鎖、不能開")
check(D.trailerNeeds(stranger, t, "make") == "locked" and job(stranger, t, "make"):complete() == false and #got == 1, "多人：鎖著不能配新鑰匙")
local bagged = smith({}, { bag = { carKey(555) } })
check(D.trailerNeeds(bagged, t, "unlock") == "nokey", "鑰匙在背包的袋子裡：不算（同原版鎖車門）")
SB.Keys = false
check(vehicleMethods.canAccessContainer(t, 0, p) == true and not job(p, t, "unlock"):isValid() and job(p, t, "unlock"):complete() == false,
    "沙盒關掉：鎖上的貨箱照常列出、不能開關")
SB.Keys = nil
t.sent = {}
check(job(p, t, "unlock"):complete() == true and table.concat(t.sent, ",") == "md,item,md,item", "有鑰匙：打開")
a, b = locks(t)
check(a == nil and b == nil and vehicleMethods.canAccessContainer(t, 0, p) == true and vehicleMethods.canAccessContainer(t, 2, p) == true,
    "打開後每個貨箱都照原版列出")
check(logLines[#logLines]:match("^TRAILERUNLOCK ") ~= nil, "log：TRAILERUNLOCK")
capsuleCases("膠囊：配拖車鑰匙", function() return { file(), sheet() } end, 1, { "Base.File", "Base.SmallSheetMetal" }, function(main, bag)
    return job((smith(main, { bag = bag })), trailer(), "make"):complete()
end)

print("情境十六之二：配鑰匙的條件")
check(D.trailerNeeds(smith({ sheet() }), t, "make") == "tools", "沒銼刀")
check(D.trailerNeeds(smith({ file() }), t, "make") == "materials", "沒小鐵片")
check(D.trailerNeeds(smith({ file(), sheet() }, { welding = 2 }), t, "make") == "skill", "金工不夠")
SB.KeysWelding = 5
check(D.trailerNeeds(smith({ file(), sheet() }), t, "make") == "skill", "金工門檻照沙盒 KeysWelding")
SB.KeysWelding = nil
check(D.trailerNeeds(smith({ file(), sheet() }, { x = 130 }), t, "make") == "far", "太遠")
local broke, brokeInv = smith({ file(), sheet() })
check(job(broke, trailer({ noKey = true }), "make"):complete() == false and brokeInv:getCountTypeRecurse("Base.SmallSheetMetal") == 1,
    "鑰匙做不出來：不拿材料")
check(job(smith({}, { instant = true }), t, "make"):getDuration() == 1, "即時動作：1")

print("情境十六之三：單人")
local realServer = isServer
isServer = function() return false end
local spT = trailer()
local owner = smith({ carKey(555) })
triggered = 0
check(job(owner, spT, "lock"):complete() == true and triggered == 1, "單人：鎖上後直接通知物品欄")
check(D.trailerNeeds(smith({ file(), sheet() }), spT, "make") == nil, "單人：鑰匙丟了，鎖著也能再配")
isServer = realServer

print("情境十六之四：右鍵選單")
function getItemName(full) return full end
local realClient = isClient
isServer, isClient = function() return false end, function() return true end
require "MinidoracatAnyCar/TrailerKeyMenu"
local asked
MinidoracatVehicleManagerAPI = { canUse = function(_, _, action) asked[#asked + 1] = action; return true, "UNCLAIMED" end }
local function menu(player, v)
    asked = {}
    local context = { options = {} }
    function context:addOption(name, target, fn, arg1, arg2)
        local o = { name = name, fn = fn, arg1 = arg1, arg2 = arg2 }
        self.options[#self.options + 1] = o
        return o
    end
    D.fillTrailerKey(context, player, v)
    return context.options
end
local mt = trailer()
local o = menu(smith({ file(), sheet() }), mt)
check(#o == 2 and o[1].name == "ContextMenu_MinidoracatAnyCar_TrailerKey" and o[1].notAvailable == false and o[1].fn == D.onTrailerKey
    and o[1].arg1 == mt and o[1].arg2 == "make", "沒鑰匙、條件夠：配鑰匙可以選")
check(o[2].name == "ContextMenu_MinidoracatAnyCar_TrailerLock" and o[2].notAvailable == true
    and o[2].toolTip.description:match("Tooltip_MinidoracatAnyCar_NeedKey") ~= nil, "沒鑰匙：鎖上不能選、寫出原因")
check(table.concat(asked, ",") == "MANAGE,CARGO", "問 Vehicle Manager：配鑰匙要管理、鎖要載貨")
o = menu(smith({}), mt)
check(o[1].notAvailable == true and o[1].toolTip.description:match("<RGB:1,0,0> Base.File 0/1") ~= nil, "條件不夠：配鑰匙不能選、紅字列出")
local holder = smith({ carKey(555) })
o = menu(holder, mt)
check(#o == 1 and o[1].name == "ContextMenu_MinidoracatAnyCar_TrailerLock" and o[1].notAvailable == false, "有鑰匙：只列鎖上")
mt.parts[1]:getModData()[D.TRAILER_LOCK] = true
mt.parts[1]:getModData()[D.TRAILER_LOCKER] = "tester"
o = menu(holder, mt)
check(#o == 1 and o[1].name == "ContextMenu_MinidoracatAnyCar_TrailerUnlock" and o[1].notAvailable == false, "鎖著：列打開")
o = menu(smith({ file(), sheet() }), mt)
check(o[1].notAvailable == true and o[1].toolTip.description:match("Tooltip_MinidoracatAnyCar_TrailerLocked") ~= nil, "多人鎖著：配鑰匙不能選、寫出原因")
MinidoracatVehicleManagerAPI.canUse = function(_, _, action) asked[#asked + 1] = action; return true, "OWNER" end
o = menu(smith({ file(), sheet() }), mt)
check(o[1].name == "ContextMenu_MinidoracatAnyCar_TrailerKey" and o[1].notAvailable == false, "多人鎖著、自己鎖的綁定拖車車主：配鑰匙可以選")
check(menu(smith({ file(), sheet() }, { x = 120 }), trailer())[1].notAvailable == false, "太遠：可以選（會走過去）")
MinidoracatVehicleManagerAPI.canUse = function() return false end
o = menu(holder, mt)
check(o[1].notAvailable == true and o[1].toolTip.description:match("Tooltip_MinidoracatAnyCar_NeedPermission") ~= nil, "Vehicle Manager 不給：不能選")
MinidoracatVehicleManagerAPI = nil
check(#menu(holder, car) == 0 and #menu(holder, nil) == 0, "不是拖車、沒點到車：不列")
SB.Keys = false
check(#menu(holder, mt) == 0, "沙盒關掉：不列")
SB.Keys = nil
local queued, realAdd, realPath, path = {}, ISTimedActionQueue.add, ISPathFindAction.pathToVehicleArea, nil
ISPathFindAction.pathToVehicleArea = function(_, chr, v, area)
    path = { Type = "ISPathFindAction", character = chr, vehicle = v, area = area }
    return path
end
ISTimedActionQueue.add = function(action) queued[#queued + 1] = action end
D.onTrailerKey(holder, mt, "unlock")
check(#queued == 2 and queued[1] == path and path.vehicle == mt and path.area == "TruckBed" and queued[2].job == "unlock"
    and queued[2].vehicle == mt and queued[2].character == holder, "選了：走到貨箱旁（不是車中心的鄰格）再排動作")
D.onTrailerKey(holder, car, "unlock")
check(#queued == 2, "不是拖車：不走、不排")
local walkedTo
luautils = { walkAdj = function(_, sq) walkedTo = sq; return false end }
queued, mt.noArea = {}, "TruckBed"
D.onTrailerKey(holder, mt, "unlock")
check(walkedTo == mt:getSquare() and #queued == 1 and queued[1].job == "unlock", "車輛腳本沒有貨箱區域：改走到車旁，照樣排動作")
luautils, mt.noArea = nil, nil
ISTimedActionQueue.add, ISPathFindAction.pathToVehicleArea = realAdd, realPath
isServer, isClient = realServer, realClient

print("情境十六之五：Vehicle Manager 登記")
local specs = {}
MinidoracatVehicleManagerAPI = { registerActionAdapter = function(spec) specs[#specs + 1] = spec; return true end }
for _, fn in ipairs(started) do fn() end
local spec, probe = specs[#specs], { vehicle = {} }
check(spec and spec.class == "ISMinidoracatAnyCarTrailerKey" and spec.action({ job = "make" })[1] == "MANAGE"
    and spec.action({ job = "lock" })[1] == "CARGO" and spec.action({ job = "unlock" })[1] == "CARGO" and spec.action({ job = "steal" })[1] == "MANAGE"
    and spec.stages[1] == "complete" and #spec.stages == 1 and spec.vehicleOf(probe) == probe.vehicle,
    "配鑰匙登記成管理、鎖與開登記成載貨，只包 complete")
local vt = trailer()
-- 鎖著補配鑰匙：VM 說是車主（只認 OWNER），而且貨箱是他當車主時自己鎖的才放行
local answer = { ok = true, reason = "MEMBER" }
MinidoracatVehicleManagerAPI.canUse = function(_, _, action, ctx)
    answer.asked = action .. "/" .. tostring(ctx and ctx.query)
    return answer.ok, answer.reason
end
check(job(smith({ carKey(555) }), vt, "lock"):complete() == true and locks(vt) == true and vt.parts[1].md[D.TRAILER_LOCKER] == nil,
    "登記好：照做；鎖的人不是車主（MEMBER）：不記鎖上的人")
answer = { ok = true, reason = "OWNER" }
check(D.trailerNeeds(smith({ file(), sheet() }), vt, "make") == "locked", "不是當車主時鎖的：現在是車主也不能補配")
check(job(smith({ carKey(555) }), vt, "unlock"):complete() == true and job(smith({ carKey(555) }), vt, "lock"):complete() == true
    and vt.parts[1].md[D.TRAILER_LOCKER] == "tester" and vt.parts[3].md[D.TRAILER_LOCKER] == "tester", "車主鎖上：每個貨箱記下他")
for _, c in ipairs({ { false, "NOT_AUTHORIZED", "locked" }, { false, "NOT_READY", "locked" }, { true, "UNCLAIMED", "locked" },
    { true, "ADMIN", "locked" }, { true, nil, "locked" }, { true, "OWNER", nil } }) do
    answer = { ok = c[1], reason = c[2] }
    check(D.trailerNeeds(smith({ file(), sheet() }), vt, "make") == c[3] and answer.asked == "MANAGE/true",
        "自己鎖的、VM 回 " .. tostring(c[2]) .. "：" .. (c[3] or "可以補配"))
end
answer = { ok = true, reason = "OWNER" }
local other = smith({ file(), sheet() })
other.getUsername = function() return "other" end
check(D.trailerNeeds(other, vt, "make") == "locked" and answer.asked == nil, "別人鎖的、後來綁定的車主：不能補配（不問 VM）")
vt.parts[3].md[D.TRAILER_LOCKER] = nil
check(D.trailerNeeds(smith({ file(), sheet() }), vt, "make") == "locked", "有一個貨箱沒記鎖上的人（舊版鎖的）：不能補配")
vt.parts[3].md[D.TRAILER_LOCKER] = "tester"
local keysBefore = #got
check(job(smith({ file(), sheet() }), vt, "make"):complete() == true and #got == keysBefore + 1 and locks(vt) == true,
    "綁定拖車的車主鎖著補配：拿到鑰匙、貨箱照樣鎖著")
check(job(smith({ carKey(555) }), vt, "unlock"):complete() == true and vt.parts[1].md[D.TRAILER_LOCKER] == nil
    and vt.parts[3].md[D.TRAILER_LOCKER] == nil and job(smith({ carKey(555) }), vt, "lock"):complete() == true, "打開時清掉鎖上的人")
MinidoracatVehicleManagerAPI.canUse = nil
check(D.trailerNeeds(smith({ file(), sheet() }), vt, "make") == "locked", "VM 沒有 canUse：鎖著照舊不能配")
MinidoracatVehicleManagerAPI = { registerActionAdapter = function() return false end }
for _, fn in ipairs(started) do fn() end
check(job(smith({ carKey(555) }), vt, "unlock"):complete() == false and locks(vt) == true, "Vehicle Manager 不收登記：伺服器不做")
MinidoracatVehicleManagerAPI = { canUse = function() return true end }
for _, fn in ipairs(started) do fn() end
check(job(smith({ carKey(555) }), vt, "unlock"):complete() == false, "Vehicle Manager 沒有登記介面：伺服器不做")
MinidoracatVehicleManagerAPI = nil
for _, fn in ipairs(started) do fn() end

print("情境十六之六：重新載入")
Events = setmetatable({ OnGameStart = capture, OnServerStarted = capture }, { __index = realEvents })
loaded["MinidoracatAnyCar/TrailerKey"] = nil
local outer = vehicleMethods.canAccessContainer
vehicleMethods.canAccessContainer = function() return false end -- 後來包在外面的別的 MOD（例：Vehicle Manager 的車上容器權限）
require "MinidoracatAnyCar/TrailerKey"
check(D.vanillaAccess == vanillaAccess and vehicleMethods.canAccessContainer(trailer(), 0, p) == false, "再載一次：不包兩層、不換掉別的 MOD 後來包的")
vehicleMethods.canAccessContainer = outer
D.vanillaAccess, __classmetatables = nil, nil
loaded["MinidoracatAnyCar/TrailerKey"] = nil
check(pcall(require, "MinidoracatAnyCar/TrailerKey") and D.vanillaAccess == nil, "找不到方法表：照樣載入、不裝鎖")
check(D.trailerNeeds(smith({ carKey(555) }), trailer(), "lock") == "disabled", "鎖沒裝上：當成功能關閉，不讓人鎖")
D.vanillaAccess = vanillaAccess -- 情境十八也要用鎖
Events = realEvents
end)()

;(function()
print("情境十七：除鏽（本 MOD 自己的動作類別）")
local started, realEvents = {}, Events
local capture = { Add = function(fn) started[#started + 1] = fn end }
Events = setmetatable({ OnGameStart = capture, OnServerStarted = capture }, { __index = realEvents })
require "MinidoracatAnyCar/Derust"
Events = realEvents
check(debug.getlocal(ISMinidoracatAnyCarDerust.new, 2) == "character" and debug.getlocal(ISMinidoracatAnyCarDerust.new, 3) == "vehicle"
    and ISMinidoracatAnyCarDerust.Type == "ISMinidoracatAnyCarDerust", "new 的參數名是 character、vehicle；類別名稱與全域名相同")

local function rusty(opts)
    opts = opts or {}
    local v = fakeVehicle("CarNormal", opts)
    v.class, v.rust, v.wheels, v.sent, v.hooks = "BaseVehicle", opts.rust or 1, opts.wheels or 4, 0, opts.hooks or {}
    function v:getScript() return { getName = function() return "CarNormal" end, getWheelCount = function() return v.wheels end } end
    function v:getRust() return self.rust end
    function v:setRust(rust) self.rust = rust end
    function v:transmitRust() self.sent = self.sent + 1 end
    function v:getPartById(id) return self.hooks[id] end
    -- 車身區域中心（世界座標）：預設是車中心 100.5,200.5 四周
    v.areas = opts.areas or { SeatFrontLeft = { 99.3, 200 }, SeatFrontRight = { 101.7, 200 }, SeatLeft = { 99.3, 201.2 },
        SeatRight = { 101.7, 201.2 }, Engine = { 100.5, 197.8 }, TruckBed = { 100.5, 203.4 } }
    function v:getAreaCenter(area)
        local c = self.areas[area]
        return c and { getX = function() return c[1] end, getY = function() return c[2] end } or nil
    end
    return v
end
-- 鋼絲球：每次 UseAndSync 少一次，用完從容器拿走（DrainableComboItem 的行為）
local function wool(n)
    local item = fakeItem("Base.SteelWool", { uses = n })
    function item:UseAndSync()
        self.uses = self.uses - 1
        if self.uses <= 0 then self.container:DoRemoveItem(self) end
    end
    return item
end
local function derust(p, v) return ISMinidoracatAnyCarDerust:new(p, v) end

local p, inv = mechanic({}, { wool(5) })
local car = rusty()
check(derust(p, car).maxTime == 1000 and derust(p, car):isValid(), "時長 1000（20 秒）；有鏽的車可以做")
check(derust(p, car):complete() == true and car.rust == 0 and car.sent == 1, "除鏽：鏽歸零、送給附近的玩家")
check(inv:getCountTypeRecurse("Base.SteelWool") == 0, "用掉一整個（5 次）")
check(logLines[#logLines] == "DERUST player=tester vehicle=Base.CarNormal id=48213 rust=1.00>0 uses=5", "log：" .. logLines[#logLines])
check(derust(p, car):isValid(), "鏽已經沒了：客戶端不停（做完那一刻的同步就會變 0，停下會清掉後面排的動作）")
local p2, inv2 = mechanic({}, { wool(5) })
check(derust(p2, car):complete() == false and inv2.main[1].uses == 5 and car.sent == 1, "已經除完（重送或別人先做完）：拒絕、不扣料")
local w1, w2 = wool(3), wool(4)
local p3, inv3 = mechanic({}, { w1 }, { w2 })
local c3 = rusty({ rust = 0.6 })
check(derust(p3, c3):complete() == true and c3.rust == 0 and inv3:getCountTypeRecurse("Base.SteelWool") == 1 and w2.uses == 2,
    "主背包 3 次＋袋子裡 4 次：湊滿 5 次，剩 2 次")
check(logLines[#logLines]:match(" rust=0%.60>0 uses=5$") ~= nil, "log 記除鏽前的鏽值：" .. logLines[#logLines])
local p4, inv4 = mechanic({}, { wool(2) }, { wool(2) })
local c4 = rusty()
check(D.derustNeeds(p4, c4) == "materials" and derust(p4, c4):complete() == false and c4.rust == 1
    and inv4.main[1].uses == 2 and inv4.bag[1].uses == 2, "只有 4 次：拒絕、一次都不扣")
local deep = wool(1)
local p5, inv5 = mechanic({}, { wool(4) }, { deep })
deep.container = { getCharacter = function() return nil end } -- 超過 16 層的袋子：引擎找不到玩家，扣完送不出通知
local c5 = rusty()
check(D.derustNeeds(p5, c5) == "materials" and derust(p5, c5):complete() == false and c5.rust == 1
    and inv5.main[1].uses == 4 and deep.uses == 1, "4 次＋太深的袋子裡 1 次：那 1 次不算，拒絕、一次都不扣")
local empty = wool(0)
local p6, inv6 = mechanic({}, { empty, wool(5) })
check(derust(p6, rusty()):complete() == true and empty.uses == 0 and inv6:getCountTypeRecurse("Base.SteelWool") == 1,
    "排在前面的那個已經用完：跳過它，從下一個扣")
local loadedHook, emptyHook = { getInventoryItem = function() return {} end }, { getInventoryItem = function() return nil end }
check(D.derustNeeds(mechanic({}, { wool(5) }), rusty({ wheels = 0 })) == "clean", "沒有車輪（燒毀殘骸）：看不到鏽，不做")
check(D.derustNeeds(mechanic({}, { wool(5) }), rusty({ hooks = { ATAVehicleWrecker = loadedHook } })) == "clean"
    and D.derustNeeds(mechanic({}, { wool(5) }), rusty({ hooks = { ATA2VehicleWrecker = loadedHook } })) == "clean", "tsarslib 拖吊車正載著車：不做")
check(D.derustNeeds(mechanic({}, { wool(5) }), rusty({ hooks = { ATAVehicleWrecker = emptyHook } })) == nil, "拖吊車沒載車：可以做")
local far, farInv = mechanic({}, { wool(5) }, nil, 107)
check(derust(far, rusty()):complete() == false and farInv.main[1].uses == 5, "離車中心超過 6 格：拒絕、不扣料")
local upstairs = rusty()
upstairs.z = 1
check(D.derustNeeds(mechanic({}, { wool(5) }), upstairs) == "far", "不在車那一層：太遠")
SB.Derust = false
local off, offP = rusty(), mechanic({}, { wool(5) })
check(not derust(offP, off):isValid() and derust(offP, off):complete() == false and off.rust == 1, "沙盒關掉：不能做")
SB.Derust = nil
local notCar = derust(p, { class = "IsoPlayer" })
check(not notCar:isValid() and notCar:complete() == false, "目標不是車：不做")
local gone = rusty()
gone.removed = true
check(D.derustNeeds(mechanic({}, { wool(5) }), gone) == "gone", "車已經移除：不做")
local quick = mechanic({}, {})
function quick:isTimedActionInstant() return true end
check(derust(quick, rusty()):getDuration() == 1, "即時動作：1")
capsuleCases("膠囊：除鏽", function() return { wool(3), wool(4) } end, 2, { "Base.SteelWool" }, function(main, bag)
    return derust((mechanic({}, main, bag)), rusty()):complete()
end)

print("情境十七之一：Vehicle Manager 登記")
local specs = {}
MinidoracatVehicleManagerAPI = { registerActionAdapter = function(spec) specs[#specs + 1] = spec; return true end }
for _, fn in ipairs(started) do fn() end
local spec, vmCar = specs[#specs], rusty()
check(spec and spec.class == "ISMinidoracatAnyCarDerust" and spec.action == "REPAIR" and spec.stages[1] == "complete" and #spec.stages == 1
    and spec.vehicleOf({ vehicle = vmCar }) == vmCar, "登記成修理，只包 complete")
check(spec.vehicleOf({ vehicle = { class = "IsoPlayer" } }) == nil, "目標不是車：交給 VM 的是 nil（VM 不判，由 complete 拒絕）")
check(derust(mechanic({}, { wool(5) }), rusty()):complete() == true, "登記好：照做")
MinidoracatVehicleManagerAPI = { registerActionAdapter = function() return false end }
for _, fn in ipairs(started) do fn() end
local vp, vInv = mechanic({}, { wool(5) })
local vc = rusty()
check(derust(vp, vc):complete() == false and vc.rust == 1 and vInv.main[1].uses == 5, "Vehicle Manager 不收登記：伺服器不做、不扣料")
MinidoracatVehicleManagerAPI = { canUse = function() return true end }
for _, fn in ipairs(started) do fn() end
check(derust(mechanic({}, { wool(5) }), rusty()):complete() == false, "Vehicle Manager 沒有登記介面：伺服器不做")
MinidoracatVehicleManagerAPI = nil
for _, fn in ipairs(started) do fn() end
check(derust(mechanic({}, { wool(5) }), rusty()):complete() == true, "沒裝 Vehicle Manager：照做")

print("情境十七之二：右鍵選單")
function getItemName(full) return full end
local realServer, realClient = isServer, isClient
isServer, isClient = function() return false end, function() return true end
require "MinidoracatAnyCar/DerustMenu"
local asked
MinidoracatVehicleManagerAPI = { canUse = function(_, _, action) asked[#asked + 1] = action; return true end }
local function menu(player, v)
    asked = {}
    local context = { options = {} }
    function context:addOption(name, target, fn, arg1)
        local o = { name = name, target = target, fn = fn, arg1 = arg1 }
        self.options[#self.options + 1] = o
        return o
    end
    D.fillDerust(context, player, v)
    return context.options
end
local mc = rusty()
local o = menu(mechanic({}, { wool(5) }), mc)
check(#o == 1 and o[1].name == "ContextMenu_MinidoracatAnyCar_Derust" and o[1].notAvailable == false and o[1].fn == D.onDerust and o[1].arg1 == mc,
    "有鏽、鋼絲球夠：除鏽可以選")
check(o[1].toolTip.description:match("<RGB:1,1,1> Base%.SteelWool ContextMenu_Uses 5/5") ~= nil and table.concat(asked, ",") == "REPAIR",
    "說明列出鋼絲球次數；問 Vehicle Manager 修理權限")
o = menu(mechanic({}, { wool(3) }), mc)
check(o[1].notAvailable == true and o[1].toolTip.description:match("<RGB:1,0,0> Base%.SteelWool ContextMenu_Uses 3/5") ~= nil, "不夠：不能選、紅字列出")
check(menu(mechanic({}, { wool(5) }, nil, 120), mc)[1].notAvailable == false, "太遠：可以選（會走過去）")
check(#menu(p, rusty({ rust = 0 })) == 0 and #menu(p, rusty({ wheels = 0 })) == 0 and #menu(p, nil) == 0, "沒鏽、沒車輪、沒點到車：不列")
SB.Derust = false
check(#menu(mechanic({}, { wool(5) }), mc) == 0, "沙盒關掉：不列")
SB.Derust = nil
MinidoracatVehicleManagerAPI.canUse = function() return false end
o = menu(mechanic({}, { wool(5) }), mc)
check(o[1].notAvailable == true and o[1].toolTip.description:match("Tooltip_MinidoracatAnyCar_NeedPermission") ~= nil, "Vehicle Manager 不給：不能選、寫出原因")
MinidoracatVehicleManagerAPI = nil
local queued, realAdd, realPath, path = {}, ISTimedActionQueue.add, ISPathFindAction.pathToVehicleArea, nil
ISPathFindAction.pathToVehicleArea = function(_, chr, v, area)
    path = { Type = "ISPathFindAction", character = chr, vehicle = v, area = area, forceComplete = function(self) self.done = true end }
    return path
end
ISTimedActionQueue.add = function(action) queued[#queued + 1] = action end
local walkedTo, walkOk = nil, true
luautils = { walkAdj = function(_, sq) walkedTo = sq; return walkOk end }
local nearP, farP = mechanic({}, {}), mechanic({}, {}, nil, 110)
D.onDerust(nearP, mc)
check(#queued == 1 and queued[1].vehicle == mc and queued[1].character == nearP and path == nil and walkedTo == nil, "3 格內：就地做，不走")
D.onDerust(farP, mc)
check(#queued == 3 and queued[2] == path and path.area == "SeatRight" and queued[3].character == farP and walkedTo == nil,
    "遠了：走到離自己最近的車身區域（不是車中心的鄰格）再排")
local long = rusty({ areas = { TruckBed = { 105.5, 200.5 }, SeatFrontLeft = { 99.3, 200 } } })
D.onDerust(farP, long)
check(#queued == 5 and path.area == "SeatFrontLeft" and queued[5].vehicle == long, "離車中心超過 4 格的區域不挑：走到了也會被判太遠")
local semi = rusty({ areas = { TruckBed = { 104.7, 200.5 }, TireRearRight = { 102.3, 201.5 }, TireFrontLeft = { 98.7, 199.5 } } })
D.onDerust(farP, semi)
check(#queued == 7 and path.area == "TireRearRight" and queued[7].vehicle == semi, "半掛拖車（貨斗區離中心 4.2 格）：走到最近的輪胎區域")
local tyred = rusty({ areas = { SeatRight = { 101.7, 201.2 }, TireRearRight = { 102.3, 201.5 } } })
D.onDerust(farP, tyred)
check(#queued == 9 and path.area == "SeatRight", "座位區域走得到時照洗車的落點，不挑比較近的輪胎")
queued = {}
local bare = rusty({ areas = {} })
D.onDerust(farP, bare)
check(#queued == 1 and walkedTo == bare:getSquare() and queued[1].vehicle == bare, "車輛腳本沒有這些區域：走到車旁再排")
walkOk, walkedTo = false, nil
D.onDerust(farP, bare)
check(#queued == 1 and walkedTo == bare:getSquare(), "走不到：不排")
walkOk = true
D.onDerust(farP, rusty({ areas = {}, noSquare = true }))
check(#queued == 1, "車沒有格子（翻倒的高車可能算到上一層）：不排、不出錯")
mc.removed = true
D.onDerust(nearP, mc)
check(#queued == 1, "車不見了：不排")
local upP, under = mechanic({}, {}, nil, 101.7), rusty()
function upP:getZ() return 1 end
function under:isInArea(area) return area == "SeatRight" end -- 引擎只比平面
D.onDerust(upP, under)
path:update()
check(path.area == "SeatRight" and not path.done, "站在樓上、平面位置在車身區域裡：照樣走下去，不當成已到")
function upP:getZ() return 0 end
D.onDerust(upP, under)
check(#queued == 4 and queued[4].vehicle == under and queued[4].Type ~= "ISPathFindAction", "同一層而且在車旁：就地做")
ISTimedActionQueue.add, ISPathFindAction.pathToVehicleArea, luautils = realAdd, realPath, nil
isServer, isClient = realServer, realClient
end)()

;(function()
print("情境十八：車外右鍵的子選單")
local P, TIP = "ContextMenu_MinidoracatAnyCar_", "Tooltip_MinidoracatAnyCar_"
local realServer, realClient = isServer, isClient
isServer, isClient = function() return false end, function() return true end
-- 原版選單的形狀：空選單 numOptions == 1，子選單用 addSubMenu 掛上（ISContextMenu.lua:1075-1102,1199）
ISContextMenu = {}
ISContextMenu.__index = ISContextMenu
local function newMenu() return setmetatable({ options = {}, numOptions = 1 }, ISContextMenu) end
function ISContextMenu:getNew() return newMenu() end
function ISContextMenu:isEmpty() return self.numOptions == 1 end
local function row(name, target, fn, param1, param2) return { name = name, target = target, onSelect = fn, param1 = param1, param2 = param2 } end
function ISContextMenu:addOption(...)
    local o = row(...)
    self.options[self.numOptions], self.numOptions = o, self.numOptions + 1
    return o
end
function ISContextMenu:addOptionOnTop(...)
    local o = row(...)
    table.insert(self.options, 1, o)
    self.numOptions = self.numOptions + 1
    return o
end
function ISContextMenu:getOptionFromName(name) for _, o in ipairs(self.options) do if o.name == name then return o end end end
function ISContextMenu:addSubMenu(option, menu) option.sub = menu end
local vanillaRows = 0
ISVehicleMenu.FillMenuOutsideVehicle = function(_, context, _, test)
    if not test then context:addOption("vanilla"); vanillaRows = vanillaRows + 1 end
    return "kept"
end
ISVehicleMenu.onMechanic = function() end
-- 選車層與提示列只驗算得出來的部分，畫面交給實機
local function derive(self, name)
    local cls = setmetatable({ Type = name }, self)
    cls.__index = cls
    return cls
end
ISUIElement = { derive = derive }
ISUIElement.__index = ISUIElement
ISButton = derive(ISUIElement, "ISButton")
for _, name in ipairs({ "ISUIElement", "ISButton" }) do loaded["ISUI/" .. name] = true end
Keyboard = { KEY_ESCAPE = 1, KEY_RETURN = 28, KEY_NUMPADENTER = 156 }
local fillWorld
local realEvents = Events
Events = setmetatable({ OnFillWorldObjectContextMenu = { Add = function(fn) fillWorld = fn end } }, { __index = realEvents })
require "MinidoracatAnyCar/OutsideMenu"
Events = realEvents

local menuPlayer
getSpecificPlayer = function() return menuPlayer end
local cellCars = {}
getCell = function()
    return { getGridSquare = function() return { getFloor = function() return {} end } end, getVehicles = function()
        return { iterator = function()
            local i = 0
            return { hasNext = function() return i < #cellCars end, next = function() i = i + 1; return cellCars[i] end }
        end }
    end }
end
local function player(admin)
    local p, inv = mechanic({ MetalWelding = 10 }, { fakeItem("Base.Jack") })
    function inv:containsEvalRecurse() return true end
    function inv:getBestTypeEvalRecurse() return { getCurrentUses = function() return 10 end } end
    function p:getVehicle() return self.seat end
    function p:getRole() return admin and { hasCapability = function() return true end } or nil end
    return p
end
-- 一台車可以同時翻倒、生鏽、是拖車：每一列都會出現
local function car(opts)
    local v = fakeVehicle(opts.script or "CarNormal", {})
    v.class = "BaseVehicle"
    local bin = { hasModData = function() return false end, getItemContainer = function() return { getItems = function() return javaList({}) end } end,
        getInventoryItem = function() return nil end }
    function v:getPartCount() return opts.trailer and 1 or 0 end
    function v:getPartByIndex() return bin end
    function v:getPartById(id) return id == "Engine" and not opts.trailer and bin or nil end
    function v:getKeyId() return 555 end
    function v:getRust() return opts.rust or 0 end
    function v:getUpVectorDot() return opts.up or 1 end
    function v:getNetPlayerId() return -1 end
    function v:getVehicleTowing() return opts.towing end
    function v:getVehicleTowedBy() return nil end
    function v:getScript()
        local function y(n) return { x = function() return 0 end, y = function() return n end, z = function() return 0 end } end
        return { getName = function() return opts.script or "CarNormal" end, getPassengerCount = function() return opts.trailer and 0 or 4 end,
            getWheelCount = function() return 1 end, getModelOffset = function() return y(0) end,
            getWheel = function() return { getOffset = function() return y(-0.2) end } end,
            getCenterOfMassOffset = function() return y(0) end, getExtents = function() return y(1.2) end, getSuspensionRestLength = function() return 0.3 end }
    end
    function v:getDebugZ() return (opts.oy or 0.27) / 2.44949 end
    function v:getWorldPos(_, y) return { z = function() return v:getDebugZ() + y * v:getUpVectorDot() end } end
    function v:getLinearVelocity() return { length = function() return 0 end } end
    function v:getWorldTransform() return { getOrigin = function() return { y = function() return opts.oy or 0.27 end } end } end
    return v
end
local me, admin = player(false), player(true)
-- 點到車：原版的處理先呼叫 FillMenuOutsideVehicle，同一個事件再輪到本 MOD
local function click(who, v)
    menuPlayer = who
    local context = newMenu()
    if v then
        check(ISVehicleMenu.FillMenuOutsideVehicle(0, context, v, false) == "kept" and context.options[1].name == "vanilla", "原版選項先列、回傳值照傳")
    end
    fillWorld(0, context, {}, false)
    local entries, sub = 0, nil
    for _, o in ipairs(context.options) do
        if o.name == P .. "Menu" then entries, sub = entries + 1, o.sub end
    end
    check(entries <= 1 and #context.options == (v and 1 or 0) + entries, "最外層最多一個入口，沒有別的列")
    local names = {}
    for _, o in ipairs(sub and sub.options or {}) do names[#names + 1] = o.name:gsub("^" .. P, "") end
    return table.concat(names, " "), sub and sub.options or {}
end
local function hints(rows)
    for _, o in ipairs(rows) do
        if o.name == P .. "Where" then return (o.toolTip.description:gsub(TIP .. "Where_", ""):gsub(" <LINE> ", " ")), o end
    end
end
local sunkCar = car({ oy = -32 })
cellCars = { sunkCar }
local all = car({ trailer = true, rust = 1, up = -0.9, oy = 1.08 })
local names, rows = click(me, all)
check(names == "Upright Mechanics Derust TrailerKey TrailerLock RecoverNear Dismantle Strip Select Where", "全部都有時的順序：" .. names)
check(rows[2].target == me and rows[2].onSelect == ISVehicleMenu.onMechanic and rows[2].param1 == all and not rows[2].notAvailable
    and rows[2].toolTip.description == TIP .. "Mechanics <LINE> " .. TIP .. "MechanicsParts", "修理零件：打開這台車的車輛資訊；拖車沒有引擎，不寫翻新")
check(rows[6].param1 == sunkCar and rows[1].param1 == all, "翻正是點到的車、附近那列是附近的車")
local text, where = hints(rows)
check(text == "Parts Engine Hotwire CopyKey Salvage Trailer Upright Derust Select" and where.isDisabled == true and where.onSelect == nil, "說明列：灰字、點了沒反應、九行：" .. text)
cellCars = {}
local holder = player(false)
function holder:getInventory() return setmetatable({ haveThisKeyId = function() return {} end }, { __index = me:getInventory() }) end
names, rows = click(holder, car({ trailer = true }))
check(names == "Mechanics TrailerLock Dismantle Strip Select Where" and rows[2].notAvailable == false, "身上有鑰匙的拖車：只列鎖貨箱，可以選：" .. names)
names, rows = click(me, car({}))
check(names == "Mechanics Dismantle Strip Select Where" and rows[1].toolTip.description
    == TIP .. "Mechanics <LINE> " .. TIP .. "MechanicsParts <LINE> " .. TIP .. "MechanicsEngine", "正常的車：修理零件在最上面，寫修理與翻新")
check(click(me, sunkCar) == "Recover Mechanics Dismantle Strip Select Where", "點到沉車：拉回地面在最上面、不重複列附近")
local blocked = car({ oy = -32, towing = {} })
cellCars = { blocked, sunkCar }
names, rows = click(me, blocked)
check(names == "Recover Mechanics RecoverNear Dismantle Strip Select Where" and rows[1].notAvailable == true and rows[3].param1 == sunkCar, "點到的沉車不能做：另列附近能做的")
cellCars = {}

SB.Repair = false
names, rows = click(me, car({}))
check(names == "Mechanics Dismantle Strip Select Where" and rows[1].toolTip.description == TIP .. "Mechanics <LINE> " .. TIP .. "MechanicsEngine"
    and hints(rows) == "Engine Hotwire CopyKey Salvage Trailer Upright Derust Select", "關掉修理：修理那行拿掉，引擎照列")
SB.EngineRebuild = false
names, rows = click(me, car({}))
check(names == "Where Dismantle Strip Select" and rows[1].isDisabled == true, "修理與翻新都關：第一列會是拆車，說明列改放最上面")
SB.EngineRebuild = nil
check(click(me, car({ trailer = true })) == "TrailerKey TrailerLock Dismantle Strip Select Where", "只開翻新的拖車：沒有引擎，不列修理零件")
SB.EngineRebuild = false
check(click(me, car({ rust = 1 })) == "Derust Dismantle Strip Select Where", "前面還有別的列：說明列照舊放最後")
SB.Repair = nil
names, rows = click(me, car({}))
check(names == "Mechanics Dismantle Strip Select Where" and rows[1].toolTip.description == TIP .. "Mechanics <LINE> " .. TIP .. "MechanicsParts", "只關翻新：說明只剩修理")
SB.EngineRebuild = nil
SB.Keys, SB.Salvage, SB.Derust, SB.Upright, SB.MultiDismantle = false, false, false, false, false
names, rows = click(me, all)
check(names == "Mechanics Dismantle Strip Where" and hints(rows) == "Parts Engine", "關掉的功能：列和說明都不出現")
names, rows = click(admin, all)
check(names == "Upright Mechanics Dismantle Strip Where" and hints(rows) == "Parts Engine Upright", "翻正關掉時管理員照樣看得到")
SB.Repair, SB.EngineRebuild = false, false
names, rows = click(me, all)
check(names == "Where Dismantle Strip" and rows[1].isDisabled == true and rows[1].onSelect == nil
    and rows[1].toolTip.description == TIP .. "Dismantle" and rows[2].onSelect == D.onDismantle, "功能全關：第一列照樣是灰字，說明寫拆車")
check(click(me, car({ script = "CarNormalBurnt" })) == "", "功能全關時的殘骸：不出現入口")
SB.Keys, SB.Salvage, SB.Derust, SB.Upright, SB.Repair, SB.EngineRebuild, SB.MultiDismantle = nil, nil, nil, nil, nil, nil, nil

check(click(me, car({ script = "CarNormalBurnt" })) == "Select Where", "殘骸：只有拖曳選車（單台拆車原版已經有）")
check(click(me, car({ script = "CarNormalSmashedFront", up = -0.9, oy = 1.08, rust = 1 })) == "Upright Derust Select Where", "翻倒的撞毀車：不列修理零件與單台拆車")
check(click(me, nil) == "", "對地面按右鍵、附近沒有沉車：不出現入口")
cellCars = { sunkCar }
names, rows = click(me, nil)
check(names == "RecoverNear Where" and rows[1].param1 == sunkCar, "對地面按右鍵：只列附近的沉車")
me.seat = all
check(click(me, nil) == "", "坐在車上：不列")
me.seat = nil
menuPlayer = me
local probe, before = newMenu(), vanillaRows
check(ISVehicleMenu.FillMenuOutsideVehicle(0, probe, all, true) == "kept" and vanillaRows == before, "手把先問：照傳給原版")
fillWorld(0, probe, {}, true)
check(#probe.options == 0, "手把先問：不建選單")
isServer, isClient = realServer, realClient
end)()

;(function()
print("情境十九：一台接一台拆")
local realAdd, realGet, realClear = ISTimedActionQueue.add, ISTimedActionQueue.getTimedActionQueue, ISTimedActionQueue.clear
local q = { queue = {} }
function q:removeFromQueue(action) for i, x in ipairs(self.queue) do if x == action then table.remove(self.queue, i) return end end end
ISTimedActionQueue.getTimedActionQueue = function() return q end
ISTimedActionQueue.add = function(action) q.queue[#q.queue + 1] = action end
ISTimedActionQueue.clear = function() for i = #q.queue, 1, -1 do local x = table.remove(q.queue, i); if x.stop then x:stop() end end end
ISWorldObjectContextMenu = { equip = function() end }
ISInventoryPaneContextMenu = ISInventoryPaneContextMenu or {}
local wore, realWear = 0, ISInventoryPaneContextMenu.wearItem
ISInventoryPaneContextMenu.wearItem = function() wore = wore + 1 end
BehaviorResult = { Failed = "Failed" }
local walkOk = true
luautils = { walkAdj = function(_, sq) if walkOk and sq.far then ISTimedActionQueue.add({ Type = "walk", square = sq, stop = function() end }) end return walkOk end }
local byId = {}
getVehicleById = function(id) return byId[id] end
ISRemoveBurntVehicle.stop, ISRemoveBurntVehicle.perform = function() end, function() end
local function wreck(id, opts)
    opts = opts or {}
    local v = fakeVehicle(opts.script or "CarNormalBurnt", opts)
    v.class, v.towing = "BaseVehicle", nil
    function v:getId() return id end
    function v:getAreaCenter() return nil end
    function v:getPartCount() return opts.items and 1 or 0 end
    function v:getPartByIndex() return { getInventoryItem = function() end, getItemContainer = function() return { getItems = function() return javaList(opts.items) end } end } end
    function v:getVehicleTowing() return self.towing end
    function v:getVehicleTowedBy() return nil end
    byId[id] = v
    return v
end
local torch = fakeItem("Base.BlowTorch", { uses = 100, tag = "torch" })
local p, inv = mechanic({ MetalWelding = 5 }, { torch, fakeItem("Base.WeldingMask", { tag = "mask" }) })
local state = {}
function p:isDead() return state.dead == true end
function p:pressedMovement() return state.moving == true end
function p:pressedCancelAction() return state.cancel == true end
function p:isAiming() return state.aiming == true and state.ignore ~= true end -- 瞄準輸入關著時引擎一律回 false（IsoGameCharacter.java:13786-13792）
function p:isAimControlActive() return state.aimKey == true or state.forced == true end
function p:isForceAim() return state.forced == true end
function p:hasHitReaction() return state.hit == true end
function p:isPlayerMoving() return state.moving == true end
function p:getVehicle() return nil end
function p:getPrimaryHandItem() return nil end
function p:getPlayerNum() return 0 end
function p:isEquippedClothing() return true end
local function run(ms)
    for _ = 1, ms / 100 do
        nowMs = nowMs + 100
        for _, fn in ipairs({ table.unpack(tickHandlers) }) do fn() end
    end
end
local function action() return q.queue[#q.queue] end
-- 做完一台：動作離開佇列、車不見
local function work(part)
    local a = action()
    a.action, a.getJobDelta = {}, function() return part or 1 end
    run(100)
    return a
end
local function finishCar()
    local a = work()
    table.remove(q.queue)
    a:perform()
    a.vehicle.removed = true
    run(700)
end
local ended
local function go(list)
    q.queue, ended, state = {}, nil, {}
    local entries = {}
    for i, v in ipairs(list) do entries[i] = { vehicle = v, items = 0 } end
    return D.startQueue(p, entries, function(job) ended = job.ended end)
end
local a, b, c = wreck(1), wreck(2), wreck(3)
local job = go({ a, b, c })
check(#q.queue == 1 and action().vehicle == a and action().confirmed.dismantleItems == 0 and action().confirmed.untowed == true
    and action().stopOnWalk and action().stopOnAim and action().stopOnRun and wore == 0,
    "一次只排一台：原版的拆車動作、帶物品數，走動或瞄準會停；面罩已經戴著就不重戴")
finishCar()
check(job.done == 1 and #q.queue == 1 and action().vehicle == b, "第一台不見了才排第二台")
b.passengers = 1
work(0.4)
table.remove(q.queue):stop()
run(1200)
check(#job.skipped == 1 and job.skipped[1].result == "occupied" and action().vehicle == c, "有人上車：略過那台，接下一台")
finishCar()
check(ended == "done" and job.done == 2, "全部看過：結束")
a, b = wreck(1), wreck(2)
job = go({ a, b })
work(0.95)
state.moving = true
table.remove(q.queue):stop()
run(1200)
check(ended == "interrupted" and #q.queue == 0 and job.done == 0, "最後 5% 才走開：算玩家中斷，不接下一台")
a, b = wreck(1), wreck(2)
job = go({ a, b })
work(0.95)
state.moving = true
table.remove(q.queue):stop()
state.moving = false
run(1200)
check(ended == "interrupted" and #q.queue == 0, "動作停下那一刻在走動，下一刻就放開按鍵：還是玩家中斷")
job = go({ a, b })
work(0.95)
table.remove(q.queue):stop()
run(1200)
check(ended == nil and job.skipped[1].result == "refused" and action().vehicle == b, "站著沒動卻在最後停下：伺服器沒接受，略過那台")
local halted, current = false, action()
current.stop = function() halted = true end
D.stopQueue(job)
check(#q.queue == 0 and halted, "按停止：正在做的這台也停下")
local later = { Type = "later" }
ISTimedActionQueue.add(later)
run(200)
check(ended == "interrupted" and q.queue[1] == later, "按停止：馬上結束；停止後才排的事不會被清掉")
a, b = wreck(1), wreck(2)
a.square.far, a.x = true, 110
q.queue, ended, state = { { Type = "eat" } }, nil, {}
job = D.startQueue(p, { { vehicle = a, items = 0 }, { vehicle = b, items = 0 } }, function(done) ended = done.ended end)
check(#q.queue == 3, "前面還有別的事：排在後面")
state.moving = true
run(200)
check(ended == "interrupted" and #q.queue == 1 and q.queue[1].Type == "eat", "前面的事可以邊走邊做：走動只撤掉拆車那幾個，正在做的照樣做完")
a, b = wreck(1), wreck(2)
job = go({ a, b })
local act = work()
table.remove(q.queue)
act:perform()
a.removed = true
state.moving = true
run(700)
check(ended == "interrupted" and job.done == 1 and #q.queue == 0, "等下一台的空檔走開：做完的算數，不接下一台")
a, b = wreck(1), wreck(2)
a.square.far, a.x = true, 110
job = go({ a, b })
check(#q.queue == 2 and q.queue[1].Type == "walk", "離遠了：先走到車旁的空格")
q.queue[1].result = "Failed"
q.queue[1]:stop()
q.queue = {}
run(1200)
check(ended == nil and job.skipped[1].result == "unreachable" and action().vehicle == b, "走到一半走不過去：略過那台")
a = wreck(1)
a.square.far, a.x = true, 110
job = go({ a, b })
state.aiming = true
run(100)
state.aiming = false
run(1200)
check(ended == "interrupted" and #q.queue == 0 and job.done == 0, "走過去的路上瞄準了一下：還沒拆的整串撤掉")
a = wreck(1)
job = go({ a, b })
work(0.4)
check(action():isValid() == true, "拆到一半：照常")
a.towing = {}
check(action():isValid() == false, "拆到一半被掛上別的車：停下")
local bags = #a.square.dropped
check(action():complete() == false and a.removed ~= true and #a.square.dropped == bags, "伺服器也不收：車還在、沒有材料")
action().confirmed = { dismantleItems = 0 }
check(action():isValid() == true, "單台拆車照舊：拖掛中也能拆")
action().confirmed = { dismantleItems = 0, untowed = true }
table.remove(q.queue):stop()
run(1200)
check(job.skipped[1].result == "towing" and action().vehicle == b, "掛上車的略過，接下一台")
a = wreck(1)
job = go({ a, b })
work(0.6)
a.removed = true
table.remove(q.queue):stop()
run(1200)
check(job.done == 0 and job.skipped[1].result == "gone", "拆到六成車就不見了：是別人拆走的，不算自己拆完")
a = wreck(1)
job = go({ a, b })
work(0.95)
a.removed = true
table.remove(q.queue):stop()
run(1200)
check(job.done == 1 and #job.skipped == 0, "進度 95% 車不見了：伺服器早一點做完，算自己拆完")
a = wreck(1)
a.square.far, a.x = true, 110
job = go({ a, b })
q.queue[1].result = "Failed"
q.queue[1]:stop()
q.queue = {}
run(1200)
byId[2] = wreck(9)
q.queue = {}
run(700)
check(job.skipped[2].result == "gone" and ended == "done", "編號換成別的車：當成不見了，不算拆完")
a = wreck(1)
a.square.far, a.x, q.queue = true, 110, {}
local missed = 0
D.walkToCar(p, a, function() missed = missed + 1 end)
q.queue[1]:stop()
check(missed == 0, "走到一半自己停下：不算走不到")
q.queue[1].result = "Failed"
q.queue[1]:stop()
check(missed == 1, "過不去：通知一次")
local realArea = D.walkToArea -- 走到車身區域（不是旁邊的空格）：失敗時走 setOnFail 那條回呼
D.walkToArea = function() ISTimedActionQueue.add({ Type = "walk", setOnFail = function(self, fn) self.fail = fn end }) return true end
q.queue, missed = {}, 0
D.walkToCar(p, a, function() missed = missed + 1 end)
q.queue[1].fail()
check(missed == 1, "走到車身區域的半路過不去：一樣通知")
D.walkToArea = realArea
torch.uses = 5
go({ wreck(1) })
check(ended == "torch", "噴燈不夠拆一台：整串停")
torch.uses = 100
function p:isEquippedClothing() return false end
local masks = D.hasMask
D.hasMask = function() return false end
go({ wreck(1) })
check(ended == "mask" and #q.queue == 0, "沒有焊接面罩：整串停")
D.hasMask = masks
function p:isEquippedClothing() return true end
SB.MultiDismantle = false
go({ wreck(1) })
check(ended == "off" and #q.queue == 0, "做到一半伺服器關掉這個功能：不再排")
SB.MultiDismantle = nil
walkOk = false
a = wreck(1)
a.x = 110
job = go({ a })
check(ended == "done" and job.skipped[1].result == "unreachable", "旁邊沒有空格：略過")
walkOk = true
local towing = wreck(4)
towing.towing = {}
check(D.queueBlocked(p, towing, 0) == "towing" and D.queueBlocked(p, wreck(5, { items = { 1 } }), 0) == "items" and D.queueBlocked(p, wreck(5, { items = { 1 } }), 1) == nil,
    "拖著車的、東西變多的：不拆")
local away = wreck(5, { items = { 1 } })
away.x = 110
check(D.queueBlocked(p, away, 0) == "items" and D.queueBlocked(p, away, 1) == nil, "離得遠：還是先說裡面有東西；只是遠就可以選，會走過去")
function inv:getBestTypeEvalRecurse() return torch end
local function row()
    local m = { options = {} }
    function m:addOption(name) local o = { name = name }; self.options[#self.options + 1] = o; return o end
    D.fillDismantle(m, p, wreck(6, { script = "CarNormal" }))
    return m.options
end
check(not row()[1].notAvailable and not row()[2].notAvailable, "單台拆車：工具夠就能選")
MinidoracatVehicleManagerAPI = { canUse = function(_, _, act2) return act2 ~= "MANAGE" end }
check(D.queueBlocked(p, wreck(5), 0) == "permission", "別人登記的車：不拆")
check(row()[1].notAvailable and row()[2].notAvailable and row()[1].toolTip.description:find("NeedPermission", 1, true), "別人登記的車：單台拆車兩列都不能選、寫出原因")
MinidoracatVehicleManagerAPI = nil
state = { dead = true }
job = go({ wreck(1) })
state.dead = true
run(100)
check(ended == "dead", "玩家死了：結束")

print("情境十九之一：滑鼠選車")
local S = D.Select
getPlayerScreenLeft, getPlayerScreenTop = function() return 0 end, function() return 0 end
local screenW, screenH = 1920, 1080
getPlayerScreenWidth, getPlayerScreenHeight = function() return screenW end, function() return screenH end
isoToScreenX = function(_, x, y) return 960 + (x - y + 100) * 32 end -- 玩家在畫面中間；等角投影：一格 64×32 像素，一層高 96
isoToScreenY = function(_, x, y, z) return -4000 + (x + y) * 16 - z * 96 end
local mouse, ctrl, left = { 0, 0 }, false, false
getMouseX, getMouseY = function() return mouse[1] end, function() return mouse[2] end
isMouseButtonDown = function(n) return n == 0 and left end
isCtrlKeyDown = function() return ctrl end
JoypadState = { players = {} }
Joypad = { AButton = "A", BButton = "B", XButton = "X" }
getFocusForPlayer, setJoypadFocus = function() return nil end, function() end
getCore = function() return { isToggleToAim = function() return state.toggle == true end } end
getTextManager = function() return { MeasureStringX = function(_, _, t) return #t * 7 end, getFontHeight = function() return 16 end } end
UIFont = { Small = 1, Medium = 2, Title = 3 }
Vector3f = { new = function() return { x = function(t) return t[1] end, y = function(t) return t[2] end } end }
ISWorldObjectContextMenu.disableWorldMenu = false
local function element(cls, x, y, w, he) return setmetatable({ x = x, y = y, width = w, height = he }, cls) end
ISUIElement.new = element
ISButton.new = function(cls, x, y, w, he, title, target, fn) local o = element(cls, x, y, w, he); o.title, o.target, o.onclick, o.enable = title, target, fn, true; return o end
local clipped = 0 -- 裁切開著幾層；wild＝沒裁切就畫的線
local wild = 0
function ISUIElement:setWantKeyEvents(on) self.keys = on end
function ISUIElement:setStencilRect(x, y, w, he) if x == 0 and y == 0 and w == self.width and he == self.height then clipped = clipped + 1 end end
function ISUIElement:clearStencilRect() clipped = clipped - 1 end
function ISUIElement:drawLine() if clipped ~= 1 then wild = wild + 1 end end
for _, name in ipairs({ "initialise", "instantiate", "addToUIManager", "backMost", "addChild", "removeFromUIManager", "setVisible",
    "drawPolygon", "drawRectBorder" }) do ISUIElement[name] = function() end end
local wrote, dots, widest = {}, 0, 0
function ISUIElement:setHeight(he) self.height = he end
function ISUIElement:setTitle(t) self.title = t end
function ISUIElement:drawRect(_, _, w, he) if w == 12 and he == 12 then dots = dots + 1 end end
function ISUIElement:drawTextCentre(text, _, y) wrote[text] = true; wrote[text .. "@"] = y end
function ISUIElement:drawText(text, x)
    wrote[text] = true
    for row in string.gmatch(text, "[^\n]+") do widest = math.max(widest, x + #row * 7) end
end
function ISUIElement:getIsVisible() return self.hidden ~= true end
function ISUIElement:isMouseOver() return true end
function ISUIElement:setX(x) self.x = x end
function ISUIElement:setY(y) self.y = y end
function ISUIElement:setWidth(w) self.width = w end
local cars = {}
getCell = function() return { getVehicles = function() return { iterator = function()
    local i = 0
    return { hasNext = function() return i < #cars end, next = function() i = i + 1; return cars[i] end }
end } end } end
-- 一台 2×4 格的車，停在 (x, y)，車頭朝 y
local function at(id, x, y, opts)
    local v = wreck(id, opts)
    v.x, v.y, v.keyId, v.seen = x, y, (opts or {}).key or 9000 + id, true
    function v:getKeyId() return self.keyId end
    function v:getWorldPos(lx, _, lz, out) out[1], out[2] = self.x + lx, self.y + lz end
    function v.square:isSeen() return v.seen end
    function v.square:isCouldSee() return v.seen end
    local script = v:getScript()
    function v:getScript()
        return { getName = script.getName, getExtents = function() return { x = function() return 2 end, z = function() return 4 end } end,
            getCenterOfMassOffset = function() return { x = function() return 0 end, z = function() return 0 end } end }
    end
    return v
end
function p:getX() return 100.5 end
function p:getY() return 200.5 end
function p:isIgnoringAimingInput() return state.ignore == true end
function p:setIgnoreAimingInput(on) state.ignore = on end
function p:setForceAim(on) state.forced = on end
function p:getStats() return { getNumVeryCloseZombies = function() return state.close or 0 end, getNumChasingZombies = function() return state.chased or 0 end } end
local function screen(x, y) return isoToScreenX(0, x, y, 0), isoToScreenY(0, x, y, 0) end
local layer
local function to(x, y) mouse = { screen(x, y) }; layer:prerender() end
local function press(x, y) mouse = { screen(x, y) }; left = true; layer:onMouseDown() end
local function release() left = false; layer:prerender() end
local function picked()
    local ids = {}
    for _, v in ipairs(layer.picked) do ids[#ids + 1] = v:getId() end
    return table.concat(ids, " ")
end
local function open(list)
    S.close()
    run(500)
    state, cars, q.queue = {}, list, {}
    S.open(p)
    layer = S.layer
end
open({ at(1, 104, 200), at(2, 108, 200), at(3, 112, 200), at(4, 104, 208) })
check(state.ignore == true and ISWorldObjectContextMenu.disableWorldMenu == true, "打開：角色不瞄準、右鍵不開世界選單")
press(104, 200)
check(layer.drag.sweep == true, "從車上按下：掃過去")
wrote, dots = {}, 0
layer:prerender()
check(wrote.IGUI_MinidoracatAnyCar_Sel_Sweep and dots == 1 and not layer.drag.moved, "還沒拖動就畫出起點、寫出是哪一種：掃過去")
check(wrote["IGUI_MinidoracatAnyCar_Sel_Sweep@"] > mouse[2], "寫在游標下面")
layer.height, wrote = mouse[2] + 20, {}
layer:prerender()
check(wrote["IGUI_MinidoracatAnyCar_Sel_Sweep@"] + 16 < mouse[2], "靠近畫面下緣：改寫在游標上面")
layer.height = 1080
to(108, 200)
mouse = { screen(112, 200) }
release()
check(picked() == "1 2 3", "掃過三台；最後一段一口氣放開也算到：" .. picked())
check(S.bar.job == nil and #q.queue == 0, "放開滑鼠只是選，不開工")
layer.picked = {}
press(104.92, 201.5)
to(108, 201.5)
release()
check(picked() == "1 2", "從車邊按下去拖走：按下的那台也算：" .. picked())
ctrl = true
press(104.92, 201.5)
to(106.5, 201.5)
release()
ctrl = false
check(picked() == "2", "Ctrl 從車邊按下去：按下的那台拿掉：" .. picked())
layer.picked = {}
press(112, 200)
to(108.92, 201.5)
release()
check(picked() == "3", "掃過去只擦到下一台的邊：不算：" .. picked())
layer.picked = {}
press(103.5, 202.4)
check(layer.drag.sweep == false, "起點在車旁 0.4 格的空地：框起來")
wrote = {}
layer:prerender()
check(wrote.IGUI_MinidoracatAnyCar_Sel_Frame, "還沒拖動就寫出是哪一種：框起來")
to(109.5, 197)
release()
check(picked() == "1 2", "框住車中心的才算：" .. picked())
press(104, 200)
release()
check(picked() == "2", "點一下已經選的：拿掉")
press(104, 208)
release()
check(picked() == "2 4", "點一下沒選的：加入")
ctrl = true
press(108, 200)
ctrl = false
to(112, 200)
release()
check(picked() == "4", "按下時有按 Ctrl：掃過的拿掉，中途放開 Ctrl 也一樣")
ctrl = true
press(100, 203)
to(108, 212)
release()
ctrl = false
check(picked() == "", "Ctrl＋從空地拖：框住的拿掉")
layer.picked = { cars[1], cars[2] }
ctrl = true
press(100, 203)
ctrl = false
to(108, 212)
layer:onKeyPress(Keyboard.KEY_RETURN)
layer:onKeyRelease(Keyboard.KEY_RETURN)
check(S.bar.job == nil and #q.queue == 0, "還按著滑鼠拖的時候按 Enter：不開工，不會照舊名單拆")
release()
layer.picked = {}
check(wild == 0 and clipped == 0, "車框和軌跡都裁在自己的畫面裡，畫完就解除")
local bodyX, bodyY = screen(104, 200)
mouse = { bodyX, bodyY - 50 } -- 車頂的高度
left = true
layer:onMouseDown()
check(layer.drag.sweep == true, "按在車頂（畫面上比貼地的外框高）：也是從車上開始")
release()

local mine, full, driver = at(5, 104, 200, { key = 777 }), at(6, 108, 200, { items = { 1 } }), at(7, 112, 200, { passengers = 1 })
local key = fakeItem("Base.CarKey", { class = "Key" })
key.keyId, key.container = 777, inv
inv.main[#inv.main + 1] = key
open({ mine, full, driver, at(8, 104, 208) })
press(104, 200)
to(112, 200)
release()
check(picked() == "", "拖過：自己有鑰匙的、車裡有東西的、有人的都不選")
press(108, 200)
release()
check(picked() == "", "車裡有東西的：點也不選")
press(104, 200)
release()
check(picked() == "5", "自己有鑰匙的：點它才選")
local far = {}
for i = 1, 7 do far[i] = at(20 + i, 97 + i * 2.5, 200) end
open(far)
press(94, 196)
to(116, 204)
release()
check(#layer.picked == 5 and layer.overAt ~= nil, "一次最多 5 台，多的不加進來")
far[1].seen = false
layer:refresh()
local hidden = 0
for _, e in ipairs(layer.cars) do if e.vehicle == far[1] then hidden = hidden + 1 end end
press(98.7, 201)
check(hidden == 0 and layer.drag.sweep == false, "看不到的車：不畫、也點不到")
left, layer.drag = false, nil

local good = at(30, 104, 200, { script = "CarNormal" })
SB.DismantleWelding = 0
open({ good, at(31, 108, 200) })
layer:toggle(layer.byCar[good])
S.go(true)
check(layer.confirm == true and S.bar.job == nil, "有不是殘骸的車：第一次只問")
local was = #layer.picked
layer.picked[was + 1] = { gone = true }
run(1)
layer:refresh()
check(#layer.picked == was and layer.confirm == false, "問完名單變了：要重新確認")
S.go(true)
state.chased = 2
local first, second = S.bar:lines()
check(first:find("Sel_Confirm", 1, true) and second:find("Sel_Zombies", 1, true), "這時有殭屍追：還是看得到「拆掉就沒了」")
state.chased = nil
wrote = {}
layer:prerender()
check(wrote["name:CarNormal"], "車上寫出車名")
S.go(true)
check(S.bar.job == nil, "再按 Enter 也不開工")
layer:toggle(layer.byCar[cars[2]])
check(layer.confirm == false, "改選就取消確認")
S.go(false)
S.go(false)
check(S.bar.job ~= nil and action().vehicle == good and state.ignore == false, "用按鈕再按一次才開工；開工後角色照常能瞄準")
S.stop()
run(300)
check(S.bar.job.ended == "interrupted" and S.layer ~= nil, "按停止：停下，提示列留著寫結果")
S.stop()
check(S.layer == nil, "再按一次：收掉提示列")
open({ at(31, 104, 200) })
layer:toggle(layer.byCar[cars[1]])
layer:onKeyRelease(Keyboard.KEY_RETURN)
check(S.bar.job == nil, "只收到放開 Enter（在聊天框按下的）：不開工")
wrote = {}
S.bar.go:prerender()
S.bar.off:prerender()
check(wrote[S.bar.go.title] and wrote[S.bar.off.title], "提示列的兩個按鈕畫得出字")
S.go(true)
check(S.bar.job ~= nil, "全部是殘骸：Enter 直接開工")
S.stop()
run(300)
open({ at(30, 104, 200, { script = "CarNormal" }), at(31, 108, 200) })
local keyText, minutes, rest = getText, 0, 0
getText = function(key, m, s)
    if string.find(key, "Sel_Time", 1, true) then minutes, rest = m, s end
    return key
end
local function total() S.bar:lines() return minutes * 60 + rest end
layer.picked = { cars[1], cars[2] }
local plain = total()
SB.DismantleTimeMult = 10
check(plain == 44 and total() == 44 + 14 * 9, "估計時間：完好車乘沙盒的拆解時間倍率，殘骸照原本：" .. plain .. "、" .. total())
S.go(false)
S.go(false)
check(S.bar.job ~= nil and total() == 44 + 14 * 9, "開工後的倒數也一樣")
SB.DismantleTimeMult = nil
check(total() == 44, "還沒動手：改沙盒就照新的估")
SB.DismantleTimeMult = 10
work(0.5) -- 動手的時候提示列沒有重畫（介面隱藏）
SB.DismantleTimeMult = nil
run(100)
check(total() == (22 + 14 * 9) / 2 + 22, "動手後再改：手上這台照動手時的時長倒數")
getText = keyText
S.stop()
run(300)
S.close()
run(300)
-- 同機第二位玩家：用手把，鍵盤和世界右鍵選單是第一位玩家的
local realNum = p.getPlayerNum
function p:getPlayerNum() return 1 end
function p:getJoypadBind() return 1 end
isJoypadLTPressed = function() return false end
JoypadState.players[2] = {}
open({ at(31, 104, 200) })
check(layer.keys == false and ISWorldObjectContextMenu.disableWorldMenu == false, "第二位玩家選車：不收第一位玩家的按鍵、不擋他的右鍵選單")
ISWorldObjectContextMenu.disableWorldMenu = true -- 第一位玩家這時在用會關掉世界選單的工具
S.close()
run(300)
check(ISWorldObjectContextMenu.disableWorldMenu == true, "第二位玩家離開：不動第一位玩家的世界選單")
ISWorldObjectContextMenu.disableWorldMenu = false
local realX = isoToScreenX
screenW, isoToScreenX = 700, function(_, x, y) return 350 + (x - y + 100) * 32 end -- 玩家在自己畫面中間；第一台投影在左緣外
open({ at(33, 88, 200), at(32, 104, 200), at(34, 90, 200) })
check(layer.pad == cars[2], "手把一開始停在畫面裡的車")
layer:onJoypadDirLeft()
check(layer.pad == cars[3], "往左跳到旁邊那台")
layer:onJoypadDirLeft()
check(layer.pad == cars[3], "再往左只剩畫面外的車：不跳過去")
local halfX = isoToScreenX
isoToScreenX = function(_, x, y) return 350 + (x - y + 100) * 64 end -- 拉近鏡頭，停著的那台跑到左緣外
layer:prerender()
layer:onJoypadDown(Joypad.AButton)
check(layer.pad == nil and picked() == "", "手把停著的車離開畫面：按 A 不選")
isoToScreenX = halfX
layer:prerender()
layer:onJoypadDirLeft()
layer:onJoypadDown(Joypad.AButton)
check(picked() == "34", "回到畫面裡：重新跳過去就能選")
cars[3].seen = false
run(500)
layer:prerender()
layer:onJoypadDirDown()
check(picked() == "34" and layer.pad == cars[2], "選好的車走到牆後：名單不掉，方向鍵改從畫面中間找")
open({ at(41, 104, 196), at(42, 108, 192) }) -- 第二台投影在右緣外，和第一台在同一個地面框裡
press(98, 189)
to(111, 202)
release()
check(picked() == "41", "框選超出自己的畫面：看不到的車不選：" .. picked())
layer.picked = {}
press(104, 196)
to(108, 192)
release()
check(picked() == "41", "掃到另一位玩家那邊：看不到的車不選：" .. picked())
S.close()
run(300)
screenW, isoToScreenX, JoypadState.players[2], p.getPlayerNum = 1920, realX, nil, realNum
open({ at(31, 104, 200) })
check(layer.keys == true, "第一位玩家：收鍵盤")
S.close()
run(300)

open({ at(31, 104, 200) })
check(layer:onRightMouseDown() == false and S.layer == nil and state.ignore == false, "右鍵：離開，而且不接走這一下")
check(ISWorldObjectContextMenu.disableWorldMenu == true, "右鍵那一下還不還原世界選單")
run(300)
check(ISWorldObjectContextMenu.disableWorldMenu == false, "之後才還原")
open({ at(31, 104, 200) })
S.close()
S.open(p)
run(300)
check(ISWorldObjectContextMenu.disableWorldMenu == true, "離開又馬上進來：上一次的還原不會跑出來")
S.close()
run(300)
check(ISWorldObjectContextMenu.disableWorldMenu == false, "再離開：還原成最初的值")
open({ at(31, 104, 200) })
layer.hidden = true
run(100)
check(S.layer == nil and state.ignore == false, "玩家把介面整個隱藏：自動離開")
open({ at(31, 104, 200) })
press(104, 200)
for i = 1, 500 do to(104 + (i % 2) * 8, 200) end
check(#layer.drag.trail <= 402, "來回拖很久：軌跡線有上限")
release()
open({ at(31, 104, 200) })
state.aimKey, ctrl = true, true
run(100)
check(S.layer ~= nil, "按著 Ctrl：是取消選取，不離開")
state.aimKey, ctrl, state.forced = false, false, true
run(100)
check(S.layer ~= nil and state.forced == false, "「切換瞄準」點過 Ctrl：不離開，切換的狀態馬上清掉")
state.aimKey = true
run(100)
check(S.layer == nil, "之後按別的瞄準鍵：照樣離開")
screenW = 420
open({ at(1, 104, 200), at(2, 108, 200) })
local bar = S.bar
bar.go.height, bar.off.height = 30, 30
local function shown()
    wrote, widest = {}, 0
    bar:prerender()
    return widest <= bar.width - 14 and bar.go.y + 30 <= bar.height and bar.go.y >= 13 + 16 + 16
end
check(bar.compact and shown() and wrote.IGUI_MinidoracatAnyCar_Sel_Frame, "畫面很窄：字不超出、按鈕自己一排，還是看得到現在是掃還是框")
layer:toggle(layer.byCar[cars[1]])
state.chased, bar.width, bar.folded = 1, 200, {}
check(shown(), "畫面很窄、有殭屍追：警告也折行，一樣不超出")
state.chased, screenW = nil, 1920
-- 有警告時按著拖：提示列還是寫出這一拖是哪一種，字也不會壓到按鈕（別的字都縮短，讓這一行最長）
local realText, long = getText, { Count = true, Torches = true, Time = true, Sweep = true, Frame = true }
getText = function(key, ...) return long[string.match(key, "Sel_(%a+)$") or ""] and realText(key, ...) or "h" end
for _, spot in ipairs({ { 104, 200, "Sweep" }, { 120, 215, "Frame" } }) do
    open({ at(1, 104, 200), at(2, 108, 200) })
    state.chased = 1
    local function first()
        wrote, widest = {}, 0
        S.bar:prerender()
        for text in pairs(wrote) do if string.find(text, "Sel_Count", 1, true) then return text end end
    end
    local still = first()
    press(spot[1], spot[2])
    local now = first()
    check(string.sub(now, 1, #still) ~= still and string.find(now, "Sel_" .. spot[3], 1, true) and widest <= S.bar.go.x, "殭屍追著時按下去：提示列看得出是 " .. spot[3])
    release()
end
state.chased, getText = nil, realText
for _, why in ipairs({ "aimKey", "hit", "dead" }) do
    open({ at(31, 104, 200) })
    state[why] = true
    run(100)
    check(S.layer == nil, "自動離開：" .. why)
end
open({ at(31, 104, 200) })
state.close, state.toggle, ctrl = 1, true, true
run(100)
check(S.layer == nil and state.forced == false, "殭屍到 3 格內：自動離開；切換瞄準的狀態清掉")
state.forced = "raised"
run(300)
check(state.forced == "raised", "Ctrl 還按著：先不動")
ctrl = false
run(300)
check(state.forced == false, "放開之後再清一次：角色不會自己舉起武器")
S.open(p)
S.bar.go:onRightMouseDown()
check(S.layer == nil, "在提示列的按鈕上按右鍵：一樣離開")
-- 斷行：# 當成中文字、! 當成全形驚嘆號（標準 Lua 一次只看一個位元組）
local realByte = string.byte
string.byte = function(c) return c == "#" and 20013 or c == "!" and 65281 or c == "[" and 12300 or c == "]" and 12301 or realByte(c) end
check(D.wrap("aaa bbb ccc", 49, 1) == "aaa bbb\nccc" and D.wrap("aa\nbb", 49, 1) == "aa\nbb", "斷行：英文在空格斷、保留原本的換行")
check(D.wrap("##a b########", 42, 1) == "##a b#\n######\n#", "斷行：中文字之間也能斷，不會只剩很短的一行")
check(D.wrap("#####!##", 35, 1) == "####\n#!##", "斷行：標點不放行首")
check(D.wrap("####[##]#", 35, 1) == "####\n[##]#", "斷行：左引號不留在行尾")
check(D.wrap("a bbbbbbbb c", 35, 1) == "a\nbbbbb\nbbb c" and D.wrap("abc", 0, 1) == "a\nb\nc", "斷行：一個字就比一行寬時從中間切開")
check(D.wrap("", 35, 1) == "" and D.wrap("a\n\nb", 35, 1) == "a\n\nb" and D.wrap("aaaaa   b", 35, 1) == "aaaaa\n  b", "斷行：空字串、連續換行與空格")
string.byte = realByte
print("情境十九之二：帶著膠囊拆車（GitHub issue #6）")
capsuleCases("膠囊：拆車的噴燈與面罩", function()
    return { fakeItem("Base.BlowTorch", { uses = 40, tag = "torch" }), fakeItem("Base.WeldingMask", { tag = "mask" }) }
end, 41, { "Base.BlowTorch", "Base.WeldingMask" }, function(main, bag)
    local p = mechanic({ MetalWelding = 10 }, main, bag)
    function p:getPrimaryHandItem() return nil end
    function p:isEquippedClothing() return false end
    function p:getPlayerNum() return 0 end
    local torch, mask
    local realEquip, realWears = ISWorldObjectContextMenu.equip, ISInventoryPaneContextMenu.wearItem
    -- 原版 equip 收到函式就自己找第一個符合的（ISWorldObjectContextMenu.lua:2454）
    ISWorldObjectContextMenu.equip = function(player, _, test) torch = player:getInventory():getFirstEvalRecurse(test) end
    ISInventoryPaneContextMenu.wearItem = function(item) mask = item end
    local options = {}
    D.fillDismantle({ addOption = function(_, name) options[#options + 1] = { name = name }; return options[#options] end }, p, wreck(1, { script = "CarNormal" }))
    q.queue = {}
    D.addDismantle(p, wreck(2), 0, false)
    q.queue = {}
    ISWorldObjectContextMenu.equip, ISInventoryPaneContextMenu.wearItem = realEquip, realWears
    local text = options[1].toolTip.description
    check(D.torchCount(p) == (torch and 1 or 0) and D.hasMask(p) == (mask ~= nil) and text:find(torch and " 40/10" or " 0/10", 1, true) ~= nil
        and text:find("WeldingMask" .. (mask and " 1/1" or " 0/1"), 1, true) ~= nil and not (torch and torch.cargo) and not (mask and mask.cargo),
        "膠囊：拆車選單、拿起的噴燈、戴上的面罩都只看自己的")
    return not options[1].notAvailable
end)
-- 自己的噴燈剩 5 次、膠囊裡的剩 40 次：說明框寫自己的
for _, with in ipairs({ true, false }) do
    MinidoracatPackThrow = with and { inCapsule = function(item) return item.cargo == true end } or nil
    local full = fakeItem("Base.BlowTorch", { uses = 40, tag = "torch" })
    full.cargo = true
    local p, option = mechanic({ MetalWelding = 10 }, { fakeItem("Base.BlowTorch", { uses = 5, tag = "torch" }), fakeItem("Base.WeldingMask", { tag = "mask" }) }, { full })
    D.fillDismantle({ addOption = function() option = {}; return option end }, p, wreck(1, { script = "CarNormal" }))
    check(option.toolTip.description:find(with and " 5/10" or " 40/10", 1, true) ~= nil and (option.notAvailable == true) == with,
        with and "膠囊：自己的噴燈剩 5 次就寫 5/10、不能選" or "沒裝 Pack & Throw：照舊看剩最多的那一支")
end
MinidoracatPackThrow = nil
inv:DoRemoveItem(key)
SB.DismantleWelding = nil
ISTimedActionQueue.add, ISTimedActionQueue.getTimedActionQueue, ISTimedActionQueue.clear = realAdd, realGet, realClear
ISInventoryPaneContextMenu.wearItem = realWear
end)()

print()
if failures > 0 then
    print(failures .. " 項失敗")
    os.exit(1)
end
print("全部通過")
