-- 拖車鑰匙：替拖車配鑰匙，再用鑰匙鎖上、打開拖車的貨箱。照原版車鑰匙：身上有這台拖車的鑰匙就能鎖、能開，不看是誰的車。
-- 放在 shared：多人時 complete 在伺服器執行，條件由伺服器重新檢查。
-- 拖車沒有車門、沒有駕駛座，原版的鎖門與熱線動作都用不上，所以另開一個動作類別，再登記給 Vehicle Manager（檔尾）。
require "TimedActions/ISBaseTimedAction"
require "MinidoracatAnyCar/Keys"
require "MinidoracatAnyCar/Repair"

local D = MinidoracatAnyCar

D.TRAILER_LOCK = "MinidoracatAnyCar_locked" -- 貨箱零件 modData 的鍵：true＝鎖上
D.TRAILER_LOCKER = "MinidoracatAnyCar_lockedBy" -- 貨箱零件 modData 的鍵：鎖上的車主（帳號名），給 canRekeyLocked 用
-- vm＝登記給 Vehicle Manager 的權限（選單也照它問）：配鑰匙同它對熱線配鑰匙的要求（管理），鎖上、解鎖同原版後車廂的鎖（載貨）
D.TRAILER = {
    make = { log = "TRAILERKEY", time = 600, vm = "MANAGE" },
    lock = { log = "TRAILERLOCK", time = 1, vm = "CARGO" },
    unlock = { log = "TRAILERUNLOCK", time = 1, vm = "CARGO" },
}
-- 不放進 D.KEYS：熱線動作照那張表認工作，條件不同
D.TRAILER_KEY = {
    tools = { { "Base.File", { ItemTag.FILE, ItemTag.SMALL_FILES } } },
    material = { "Base.SmallSheetMetal", 1 },
    perks = function() return { { Perks.MetalWelding, D.sandbox("KeysWelding", 3) } } end,
}

-- 拖車的貨箱：沒有座位（原版也照這個決定能不能上車，ISVehicleMenu.lua:312）的車上放物品的零件。不是拖車回空表
-- （多人照參數送來的目標不是車，也回空表）
function D.trailerBins(vehicle)
    local bins = {}
    local script = instanceof(vehicle, "BaseVehicle") and not vehicle:isRemovedFromWorld() and vehicle:getScript()
    if not script or script:getPassengerCount() > 0 then return bins end
    for i = 0, vehicle:getPartCount() - 1 do
        local part = vehicle:getPartByIndex(i)
        if part:getItemContainer() ~= nil then bins[#bins + 1] = part end
    end
    return bins
end

-- 先 hasModData：直接 getModData 會替每個零件建一張空表
local function flagged(part)
    return part:hasModData() and part:getModData()[D.TRAILER_LOCK] == true
end

function D.trailerLocked(bins)
    for _, part in ipairs(bins) do
        if flagged(part) then return true end
    end
    return false
end

-- 物品欄列不列這個零件：鎖上、而且沙盒開著就不列（服主關掉鑰匙功能，鎖上的貨箱就打得開）
function D.binLocked(part)
    return part ~= nil and flagged(part) and D.sandbox("Keys", true) == true
end

-- 包 BaseVehicle.canAccessContainer：物品欄列車上容器時會先問它。只影響 Lua 的呼叫端。
-- 不包容器設定的 test 函式：各車輛 MOD 用自己的函式名，引擎也會照名稱快取。寫法同 Vehicle Manager 的車上容器權限。
-- 只在第一次載入時包：重新載入本檔不能把後來包在外面的別的 MOD 換掉；包裝每次呼叫都讀 D.binLocked，重新載入照樣生效
if not D.vanillaAccess then
    local methods = __classmetatables and BaseVehicle and BaseVehicle.class and __classmetatables[BaseVehicle.class]
    methods = methods and methods.__index
    D.vanillaAccess = methods and methods.canAccessContainer
    if D.vanillaAccess then
        methods.canAccessContainer = function(vehicle, partIndex, chr)
            return not D.binLocked(vehicle:getPartByIndex(partIndex)) and D.vanillaAccess(vehicle, partIndex, chr)
        end
        print(D.LOG .. "trailer lock installed")
    else
        print(D.LOG .. "trailer lock NOT installed: BaseVehicle method table not found")
    end
end

-- Vehicle Manager 說這個人是這台拖車的車主。只認 OWNER：沒綁定（UNCLAIMED）、沒有原因或其他原因都不算；
-- 開著越權的管理員（ADMIN）改用取得鑰匙。身分由 VM 在伺服器重新檢查
local function vmOwner(character, vehicle)
    local api = MinidoracatVehicleManagerAPI
    if not (api and api.canUse) then return false end
    local ok, reason = api.canUse(character, vehicle, "MANAGE", { query = true })
    return ok == true and reason == "OWNER"
end

-- 多人時鎖著還能補配鑰匙的人：現在是車主，而且鎖著的貨箱都是他當車主時自己鎖的（上鎖時記的 lockedBy，見 trailerWork）。
-- 車主身分可能是上鎖之後才有的，所以兩項都要
local function canRekeyLocked(character, vehicle, bins)
    local me = character:getUsername()
    for _, part in ipairs(bins) do
        if flagged(part) and part:getModData()[D.TRAILER_LOCKER] ~= me then return false end
    end
    return vmOwner(character, vehicle)
end

-- 回傳：不能做的原因（可以做是 nil）、條件清單（配鑰匙才有，給選單顯示）、貨箱。三個參數都要傳
-- far 排最後：選單把它當成可以選（選了會走過去）
function D.trailerNeeds(character, vehicle, job)
    local spec, bins = D.TRAILER[job], D.trailerBins(vehicle)
    if not spec or #bins == 0 then return "gone", {}, bins end
    local why, rows = nil, {}
    if job == "make" then why, rows = D.keyRows(character, D.TRAILER_KEY) end
    -- 鎖沒裝上（找不到方法表）時鎖不住貨箱：當成功能關閉，不讓玩家鎖一個沒作用的鎖
    if not D.sandbox("Keys", true) or not D.vanillaAccess then return "disabled", rows, bins end
    -- 鑰匙在主背包或鑰匙圈（同原版鎖車門，BaseVehicle.canLockDoor）
    local hasKey = character:getInventory():haveThisKeyId(vehicle:getKeyId()) ~= nil
    local locked = D.trailerLocked(bins)
    if job == "make" then
        if hasKey then return "haskey", rows, bins end
        -- 鎖上後要先打開才配得出新的；單人沒有別人，鑰匙丟了還能再配；綁定拖車的車主自己鎖的也能補配（canRekeyLocked）
        if locked and (isServer() or isClient()) and not canRekeyLocked(character, vehicle, bins) then return "locked", rows, bins end
    elseif not hasKey then
        return "nokey", rows, bins
    elseif locked == (job == "lock") then
        return "same", rows, bins
    end
    if why then return why, rows, bins end
    if D.far(character, vehicle, D.REPAIR_DIST) then return "far", rows, bins end
    return nil, rows, bins
end

local function what(job)
    return D.TRAILER[job] and string.lower(D.TRAILER[job].log) or "trailer"
end

function D.trailerWork(character, vehicle, job)
    local why, _, bins = D.trailerNeeds(character, vehicle, job)
    if why then return D.refuse(what(job), why, character) end
    if job == "make" then
        local key = vehicle:createVehicleKey()
        if not key then return D.refuse(what(job), "nokey", character) end
        D.takeItems(character:getInventory(), D.TRAILER_KEY.material[1], D.TRAILER_KEY.material[2])
        Actions.addOrDropItem(character, key)
    else
        -- 也重送零件物品：客戶端收到零件物品時才通知物品欄重列，收到 modData 不會。
        -- lockedBy 只在伺服器、而且 VM 驗得出鎖的人是車主時記；其他情況不記，鎖著就不能補配
        local by = job == "lock" and isServer() and vmOwner(character, vehicle) and character:getUsername() or nil
        for _, part in ipairs(bins) do
            part:getModData()[D.TRAILER_LOCK] = job == "lock" or nil
            part:getModData()[D.TRAILER_LOCKER] = by
            vehicle:transmitPartModData(part)
            vehicle:transmitPartItem(part)
        end
        if not isServer() then triggerEvent("OnContainerUpdate") end -- 單人：直接通知物品欄
    end
    writeLog("MinidoracatAnyCar", string.format("%s player=%s vehicle=%s id=%d keyid=%d bins=%d", D.TRAILER[job].log, D.who(character),
        tostring(vehicle:getScriptName()), vehicle:getSqlId(), vehicle:getKeyId(), #bins))
    return true
end

-- ===== 動作 =====
ISMinidoracatAnyCarTrailerKey = ISBaseTimedAction:derive("ISMinidoracatAnyCarTrailerKey")

-- 客戶端：只因車不見了或沙盒關掉中止。鑰匙與鎖會被做完那一刻的同步改掉，在這裡中止會連後面排的動作一起清掉；
-- 這些由伺服器在 complete 重新檢查
function ISMinidoracatAnyCarTrailerKey:isValid()
    return instanceof(self.vehicle, "BaseVehicle") and not self.vehicle:isRemovedFromWorld() and D.sandbox("Keys", true) == true
end

function ISMinidoracatAnyCarTrailerKey:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function ISMinidoracatAnyCarTrailerKey:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.MediumWork)
end

function ISMinidoracatAnyCarTrailerKey:start()
    if self.job == "make" then self:setActionAnim("VehicleWorkOnMid") end
end

local vmGuarded = false -- Vehicle Manager 已經收下登記（檔尾）

function ISMinidoracatAnyCarTrailerKey:complete()
    local character = self.character
    if not character then return false end
    -- 有 Vehicle Manager 卻沒登記成功：它不會檢查權限，不做
    if isServer() and MinidoracatVehicleManagerAPI ~= nil and not vmGuarded then return D.refuse(what(self.job), "vm", character) end
    return D.trailerWork(character, self.vehicle, self.job)
end

-- 配鑰匙同熱線的配鑰匙；鎖上、打開一下就好（即時動作也回 1）
function ISMinidoracatAnyCarTrailerKey:getDuration()
    local spec = D.TRAILER[self.job]
    if not spec or self.character:isTimedActionInstant() then return 1 end
    return spec.time
end

-- 參數名要和動作表的欄位同名：多人照參數名送值，伺服器用它們重建動作（NetTimedAction.java:36-56）。job 是 "make" | "lock" | "unlock"
function ISMinidoracatAnyCarTrailerKey:new(character, vehicle, job)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle = vehicle
    o.job = job
    o.maxTime = o:getDuration()
    return o
end

-- Vehicle Manager 依類別名稱保護動作，權限照 D.TRAILER 的 vm；不認得的工作當成最嚴的管理。
-- 兩端登記同一份（它在伺服器 OnServerStarted、其他情況 OnGameStart 安裝防護；本檔在 shared，安裝前就登記好了）
local function registerVM()
    local api = MinidoracatVehicleManagerAPI
    if not api then return end
    vmGuarded = api.registerActionAdapter ~= nil and api.registerActionAdapter({ class = "ISMinidoracatAnyCarTrailerKey",
        action = function(action) return { D.TRAILER[action.job] and D.TRAILER[action.job].vm or "MANAGE" } end,
        stages = { "complete" }, vehicleOf = function(action) return action.vehicle end }) == true
end
if Events.OnServerStarted then Events.OnServerStarted.Add(registerVM) end
Events.OnGameStart.Add(registerVM)
