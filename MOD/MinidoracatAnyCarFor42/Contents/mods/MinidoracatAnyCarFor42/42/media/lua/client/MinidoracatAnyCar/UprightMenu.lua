-- 「翻正車輛」「把車拉回地面」的入口：右鍵點到車、右鍵任何地方（沉下去的車看不到、點不到）、車外輪盤。
-- 條件不足時照原版的做法：選項不能選、說明列出缺什麼；伺服器在 complete 重新檢查。
require "Vehicles/ISUI/ISVehicleMenu"
require "MinidoracatAnyCar/Menu" -- 先載入拆車選單，這裡包在它外面：殘骸提早 return 時也擋不到翻正
require "MinidoracatAnyCar/Upright"

local D = MinidoracatAnyCar

local TEXT = { sunk = "ContextMenu_MinidoracatAnyCar_Recover", flipped = "ContextMenu_MinidoracatAnyCar_Upright" }
local REASON = { occupied = "Tooltip_MinidoracatAnyCar_Occupied", towing = "Tooltip_MinidoracatAnyCar_Towing",
    busy = "Tooltip_MinidoracatAnyCar_UprightBusy" }
local ICON = "Item_CarJack"

local NEAR = 3 -- 同一層、離車中心這幾格內就地做，不走過去

function D.onUpright(playerObj, vehicle)
    if vehicle:isRemovedFromWorld() then return end
    local level = D.uprightLevel(vehicle)
    local dx, dy = playerObj:getX() - vehicle:getX(), playerObj:getY() - vehicle:getY()
    -- 管理員不必走過去（伺服器不查管理員的距離）；已經在車旁也不走。單人的沉車也不走：它在地下一直往下掉，
    -- 側翻的會邊掉邊漂，地面上留著看不見的路徑障礙，走過去可能一直繞路（單人不查距離）
    if D.isAdmin(playerObj) or (not isClient() and D.uprightNeed(vehicle) == "sunk")
        or (dx * dx + dy * dy <= NEAR * NEAR and math.abs(playerObj:getZ() - level) < 1) then
        return ISTimedActionQueue.add(ISMinidoracatAnyCarUpright:new(playerObj, vehicle))
    end
    -- 走到 D.uprightLevel 那層：車頂朝下的高車，引擎可能算成上一層（vehicle:getSquare() 會是上一層的格子）
    local sq = getCell():getGridSquare(math.floor(vehicle:getX()), math.floor(vehicle:getY()), level)
    if sq and luautils.walkAdj(playerObj, sq) then
        ISTimedActionQueue.add(ISMinidoracatAnyCarUpright:new(playerObj, vehicle))
    end
end

-- Vehicle Manager 綁定的車要那一種權限（DRIVE、CARGO…）；沒裝就不擋。query：只問，不記拒絕。拖車鑰匙選單也用
function D.vmAllows(playerObj, vehicle, action)
    local api = MinidoracatVehicleManagerAPI
    if not (api and api.canUse) then return true end
    return api.canUse(playerObj, vehicle, action, { query = true }) == true
end

-- 回傳：要不要列、能不能用、條件（每列 { 滿足嗎, 文字 }）。距離不擋：選了會走過去
local function state(playerObj, vehicle)
    local why = D.uprightBlocked(playerObj, vehicle)
    if why == "gone" or why == "disabled" or why == "upright" then return false end
    local rows = {}
    if not D.isAdmin(playerObj) then
        local has = playerObj:getInventory():getCountTypeRecurse(D.UPRIGHT_JACK) > 0
        rows[#rows + 1] = { has, getItemName(D.UPRIGHT_JACK) .. (has and " 1/1" or " 0/1") }
    end
    if REASON[why] then rows[#rows + 1] = { false, getText(REASON[why]) } end
    if not D.vmAllows(playerObj, vehicle, "DRIVE") then rows[#rows + 1] = { false, getText("Tooltip_MinidoracatAnyCar_NeedDrive") } end
    local ok = true
    for _, row in ipairs(rows) do ok = ok and row[1] end
    return true, ok, rows
end

local function addOption(context, playerObj, vehicle)
    local show, ok, rows = state(playerObj, vehicle)
    if not show then return end
    local name = getText(TEXT[D.uprightNeed(vehicle)])
    local option = context:addOption(name, playerObj, D.onUpright, vehicle)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip:setName(name)
    local description = getText("Tooltip_MinidoracatAnyCar_Upright") .. " <LINE> "
    for _, row in ipairs(rows) do
        description = description .. " <LINE> <RGB:1," .. (row[1] and "1,1" or "0,0") .. "> " .. row[2]
    end
    tip.description = description
    option.toolTip = tip
    option.notAvailable = not ok
end

local vanillaFill = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
    local result = vanillaFill(player, context, vehicle, test)
    if not test then addOption(context, getSpecificPlayer(player), vehicle) end
    return result
end

-- 右鍵任何地方：沉下去的車畫在地面下，滑鼠點不到。列附近一台：先挑能做的，都不能做才列第一台（說明寫原因）。
-- 點到的車已經列了：能做就不再列；不能做就保留它的原因，只另列一台能做的。
-- 手把先用 test 問有沒有選項（ISWorldObjectContextMenu.lua:121-127,210-216），有就 setTest
local function onFillWorld(player, context, _, test)
    local playerObj = getSpecificPlayer(player)
    if playerObj:getVehicle() or not (D.isAdmin(playerObj) or D.sandbox("Upright", true)) then return end
    local listed = not test and context:getOptionFromName(getText(TEXT.sunk))
    if listed and not listed.notAvailable then return end
    local pick, pickOk
    local it = getCell():getVehicles():iterator() -- HashSet，沒有 get(i)（IsoCell.java:2732）
    while it:hasNext() do
        local vehicle = it:next()
        if D.uprightNeed(vehicle) == "sunk" and not D.uprightFar(playerObj, vehicle) then
            local show, ok = state(playerObj, vehicle)
            if show then
                if test then return ISWorldObjectContextMenu.setTest() end
                pick = pick or vehicle
                if ok then pick, pickOk = vehicle, true; break end
            end
        end
    end
    if pick and (pickOk or not listed) then addOption(context, playerObj, pick) end
end
Events.OnFillWorldObjectContextMenu.Add(onFillWorld)

-- 車外輪盤（V 鍵）：原版開著時這次是關掉、在車上時不是車外輪盤（ISVehicleMenu.lua:279-293），都不加
local vanillaOutside = ISVehicleMenu.showRadialMenuOutside
function ISVehicleMenu.showRadialMenuOutside(playerObj)
    local menu = getPlayerRadialMenu(playerObj:getPlayerNum())
    local closing = playerObj:getVehicle() ~= nil or menu:isReallyVisible()
    vanillaOutside(playerObj)
    if closing then return end
    local vehicle = ISVehicleMenu.getVehicleToInteractWith(playerObj)
    if not vehicle then return end
    local show, ok, rows = state(playerObj, vehicle)
    if not show then return end
    local text = getText(TEXT[D.uprightNeed(vehicle)])
    if ok then
        menu:addSlice(text, getTexture(ICON), D.onUpright, playerObj, vehicle)
        return
    end
    -- 輪盤只認 \n；不能用時沒有灰色狀態（RadialMenu.java:222-240），command 給 nil
    for _, row in ipairs(rows) do
        if not row[1] then text = text .. "\n" .. row[2] end
    end
    menu:addSlice(text, getTexture(ICON), nil, playerObj, vehicle)
end
