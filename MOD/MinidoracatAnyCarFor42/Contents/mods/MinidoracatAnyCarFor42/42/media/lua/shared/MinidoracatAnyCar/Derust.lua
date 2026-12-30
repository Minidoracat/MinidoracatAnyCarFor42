-- 除鏽：用鋼絲球把整台車的鏽刷掉。只改外觀，不修零件、不改塗裝。
-- 放在 shared：多人時 complete 在伺服器執行，條件由伺服器重新檢查。
-- 原版沒有除鏽的動作可包（洗車只洗血跡），所以另開類別，再登記給 Vehicle Manager 成「修理」（檔尾）。
require "TimedActions/ISBaseTimedAction"
require "MinidoracatAnyCar/Repair"

local D = MinidoracatAnyCar

-- time：伺服器的時長是 getDuration × 20 毫秒，1000 是 20 秒。vm：登記給 Vehicle Manager 的權限，選單也照它問
D.DERUST = { log = "DERUST", wool = "Base.SteelWool", uses = 5, time = 1000, vm = "REPAIR" }

-- tsarslib 的拖吊車正載著車：卸車時會把拖吊車的鏽寫到被載的車上（tsarslib 42.23/…/ATAISLaunchVehicle.lua:444,571），這時不讓人改
local WRECKERS = { "ATAVehicleWrecker", "ATA2VehicleWrecker" }
function D.derustCarrying(vehicle)
    for _, id in ipairs(WRECKERS) do
        local part = vehicle:getPartById(id)
        if part and part:getInventoryItem() then return true end
    end
    return false
end

-- 多人時伺服器扣完一個要通知玩家拿掉它；引擎從物品所在的容器往外最多找 16 層玩家（ItemContainer.getCharacter），
-- 更深的袋子收不到通知，所以只算、只扣找得到玩家的那些
local function usable(item)
    return item:getCurrentUses() > 0 and item:getContainer():getCharacter() ~= nil
end

local function woolUses(character)
    local items, total = character:getInventory():getAllTypeEvalRecurse(D.DERUST.wool, D.own(usable)), 0
    for i = 0, items:size() - 1 do total = total + items:get(i):getCurrentUses() end
    return total
end

-- 回傳：不能做的原因（可以做是 nil）、身上（含袋子）鋼絲球的次數。兩個參數都要傳。
-- far 排最後：選單把它當成可以選（選了會走過去）
function D.derustNeeds(character, vehicle)
    if not instanceof(vehicle, "BaseVehicle") or vehicle:isRemovedFromWorld() then return "gone", 0 end
    if not D.sandbox("Derust", true) then return "disabled", 0 end
    -- 引擎不畫沒有車輪的車的鏽（燒毀殘骸都沒有車輪，BaseVehicle.java:5869-5871）
    if vehicle:getRust() <= 0 or vehicle:getScript():getWheelCount() == 0 or D.derustCarrying(vehicle) then return "clean", 0 end
    local have = woolUses(character)
    if have < D.DERUST.uses then return "materials", have end
    if D.far(character, vehicle, D.MAX_DIST) then return "far", have end
    return nil, have
end

-- 一次扣一次（同原版刷油漆，ISPaintAction.lua:80）；用完的那塊會被拿走或換掉，所以每次重找
local function takeUses(character, fullType, count)
    local inventory, own = character:getInventory(), D.own(usable)
    for _ = 1, count do
        local item = inventory:getFirstTypeEvalRecurse(fullType, own)
        if not item then return false end
        item:UseAndSync()
    end
    return true
end

function D.derustWork(character, vehicle)
    local why = D.derustNeeds(character, vehicle)
    if why then return D.refuse("derust", why, character) end
    local spec, before = D.DERUST, vehicle:getRust()
    if not takeUses(character, spec.wool, spec.uses) then return D.refuse("derust", "materials", character) end
    vehicle:setRust(0)
    vehicle:transmitRust() -- 伺服器：送給附近的玩家（同原版的設定鏽值指令，VehicleCommands.lua:282-283）；單人沒有作用
    writeLog("MinidoracatAnyCar", string.format("%s player=%s vehicle=%s id=%d rust=%.2f>0 uses=%d", spec.log, D.who(character),
        tostring(vehicle:getScriptName()), vehicle:getSqlId(), before, spec.uses))
    return true
end

-- ===== 動作 =====
ISMinidoracatAnyCarDerust = ISBaseTimedAction:derive("ISMinidoracatAnyCarDerust")

-- 客戶端：只因車不見了或沙盒關掉中止。鏽會被做完那一刻的同步改成 0，在這裡中止會連後面排的動作一起清掉；
-- 鏽已經沒了（別人先除完）由伺服器在 complete 拒絕
function ISMinidoracatAnyCarDerust:isValid()
    return instanceof(self.vehicle, "BaseVehicle") and not self.vehicle:isRemovedFromWorld() and D.sandbox("Derust", true) == true
end

function ISMinidoracatAnyCarDerust:waitToStart()
    self.character:faceThisObject(self.vehicle)
    return self.character:shouldBeTurning()
end

function ISMinidoracatAnyCarDerust:update()
    self.character:faceThisObject(self.vehicle)
    self.character:setMetabolicTarget(Metabolics.HeavyDomestic) -- 同原版洗車
end

function ISMinidoracatAnyCarDerust:start()
    self:setActionAnim("VehicleWash")
    self:setOverrideHandModels(nil, nil) -- 手上的東西收起來（同原版洗車，ISWashVehicle.lua:176）
end

local vmGuarded = false -- Vehicle Manager 已經收下登記（檔尾）

function ISMinidoracatAnyCarDerust:complete()
    local character = self.character
    if not character then return false end
    -- 有 Vehicle Manager 卻沒登記成功：它不會檢查修理權限，不做
    if isServer() and MinidoracatVehicleManagerAPI ~= nil and not vmGuarded then return D.refuse("derust", "vm", character) end
    return D.derustWork(character, self.vehicle)
end

-- 時長由各端自己算，不讀客戶端送來的值：即時動作 1，其他 D.DERUST.time
function ISMinidoracatAnyCarDerust:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return D.DERUST.time
end

-- 參數名要和動作表的欄位同名：多人照參數名送值，伺服器用它們重建動作（NetTimedAction.java:36-56）
function ISMinidoracatAnyCarDerust:new(character, vehicle)
    local o = ISBaseTimedAction.new(self, character)
    o.vehicle = vehicle
    o.maxTime = o:getDuration()
    return o
end

-- Vehicle Manager 依類別名稱保護動作：兩端登記同一份（它在伺服器 OnServerStarted、其他情況 OnGameStart 安裝防護；
-- 本檔在 shared，安裝前就登記好了）
local function registerVM()
    local api = MinidoracatVehicleManagerAPI
    if not api then return end
    vmGuarded = api.registerActionAdapter ~= nil and api.registerActionAdapter({ class = "ISMinidoracatAnyCarDerust", action = D.DERUST.vm,
        stages = { "complete" }, vehicleOf = function(action) -- 不是車就交 nil：VM 不判，由 complete 拒絕（gone）
            return instanceof(action.vehicle, "BaseVehicle") and action.vehicle or nil
        end }) == true
end
if Events.OnServerStarted then Events.OnServerStarted.Add(registerVM) end
Events.OnGameStart.Add(registerVM)
