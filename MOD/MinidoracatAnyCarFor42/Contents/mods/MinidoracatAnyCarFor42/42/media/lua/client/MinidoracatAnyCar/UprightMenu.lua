-- 「翻正車輛」「把車拉回地面」的入口：右鍵子選單（OutsideMenu.lua；點到的車、附近沉下去的車）、車外輪盤。
-- 條件不足時照原版的做法：選項不能選、說明列出缺什麼；伺服器在 complete 重新檢查。
require "Vehicles/ISUI/ISVehicleMenu"
require "MinidoracatAnyCar/Upright"

local D = MinidoracatAnyCar

local NEARBY = "ContextMenu_MinidoracatAnyCar_RecoverNear"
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

local function addOption(menu, playerObj, vehicle, key)
    local show, ok, rows = state(playerObj, vehicle)
    if not show then return end
    local name = getText(key or TEXT[D.uprightNeed(vehicle)])
    local option = menu:addOption(name, playerObj, D.onUpright, vehicle)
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

function D.fillUpright(menu, playerObj, vehicle)
    if vehicle then addOption(menu, playerObj, vehicle, nil) end
end

-- 沉下去的車畫在地面下，滑鼠點不到：列附近一台，寫明是「附近」的車。先挑能做的，都不能做才列第一台（說明寫原因）。
-- clicked：點到的車，對地面按右鍵時是 nil。它自己沉著時 D.fillUpright 已經列了：能做就不再列；不能做就保留它的原因，只另列一台能做的
function D.fillNearbySunk(menu, playerObj, clicked)
    if not (D.isAdmin(playerObj) or D.sandbox("Upright", true)) then return end
    local listed, listedOk
    if clicked and D.uprightNeed(clicked) == "sunk" then listed, listedOk = state(playerObj, clicked) end
    if listedOk then return end
    local pick, pickOk
    local it = getCell():getVehicles():iterator() -- HashSet，沒有 get(i)（IsoCell.java:2732）
    while it:hasNext() do
        local vehicle = it:next()
        if vehicle ~= clicked and D.uprightNeed(vehicle) == "sunk" and not D.uprightFar(playerObj, vehicle) then
            local show, ok = state(playerObj, vehicle)
            if show then
                pick = pick or vehicle
                if ok then pick, pickOk = vehicle, true; break end
            end
        end
    end
    if pick and (pickOk or not listed) then addOption(menu, playerObj, pick, NEARBY) end
end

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
