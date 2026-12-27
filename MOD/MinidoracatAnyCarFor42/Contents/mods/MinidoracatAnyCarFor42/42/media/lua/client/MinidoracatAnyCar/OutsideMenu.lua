-- 車外右鍵的子選單「修車與拆車」：本 MOD 在車外的右鍵選項都收在這裡，上下順序也只寫在這裡；每個功能的列由各自的選單檔填。
-- 這個檔要在各選單檔之後載入：FILLERS 載入時就取值，寫在前面的檔裡會拿到 nil，ipairs 停在第一格，一列都不會出現。
require "Vehicles/ISUI/ISVehicleMenu"
require "MinidoracatAnyCar/Menu"
require "MinidoracatAnyCar/UprightMenu"
require "MinidoracatAnyCar/TrailerKeyMenu"
require "MinidoracatAnyCar/DerustMenu"
require "MinidoracatAnyCar/SelectCars"

local D = MinidoracatAnyCar

local MENU = "ContextMenu_MinidoracatAnyCar_Menu"

-- 「全部功能在哪裡」一行一個功能：翻譯鍵的結尾、管它的沙盒選項（關掉就不寫）
local HINTS = {
    { "Parts", "Repair" }, { "Engine", "EngineRebuild" }, { "Hotwire", "Keys" }, { "CopyKey", "Keys" },
    { "Salvage", "Salvage" }, { "Trailer", "Keys" }, { "Upright", "Upright" }, { "Derust", "Derust" },
    { "Select", "MultiDismantle" },
}

local function setTip(option, lines)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip:setName(option.name)
    tip.description = table.concat(lines, " <LINE> ")
    tip.maxLineWidth = 500 -- 原版約 220 就換行（ISToolTip.lua:193-199）：英文的九行說明會變成很高的一條
    option.toolTip = tip
end

-- 「修理零件（車輛資訊）」：和車外輪盤的「車輛資訊」同一個函式（ISVehicleMenu.lua:299）；原版右鍵的這一項已經註解掉（:607）
local function fillMechanics(menu, playerObj, vehicle)
    if not vehicle or D.isWreck(vehicle) then return end
    local repair = D.sandbox("Repair", true)
    local rebuild = D.sandbox("EngineRebuild", true) and vehicle:getPartById("Engine") -- 拖車沒有引擎
    if not (repair or rebuild) then return end
    local lines = { getText("Tooltip_MinidoracatAnyCar_Mechanics") }
    if repair then lines[#lines + 1] = getText("Tooltip_MinidoracatAnyCar_MechanicsParts") end
    if rebuild then lines[#lines + 1] = getText("Tooltip_MinidoracatAnyCar_MechanicsEngine") end
    setTip(menu:addOption(getText("ContextMenu_MinidoracatAnyCar_Mechanics"), playerObj, ISVehicleMenu.onMechanic, vehicle), lines)
end

-- 灰字說明列：滑鼠點、手把按都沒反應，說明框照常出現（ISContextMenu.lua:66,256,410-413）
local function addHints(menu, playerObj, onTop)
    local lines = {}
    for _, hint in ipairs(HINTS) do
        -- 沙盒關掉翻正時管理員照樣能翻（D.uprightBlocked）
        if D.sandbox(hint[2], true) or (hint[2] == "Upright" and D.isAdmin(playerObj)) then
            lines[#lines + 1] = getText("Tooltip_MinidoracatAnyCar_Where_" .. hint[1])
        end
    end
    if #lines == 0 then lines[1] = getText("Tooltip_MinidoracatAnyCar_Dismantle") end -- 功能全關時只剩拆車：照樣要有這一列擋在前面
    local name = getText("ContextMenu_MinidoracatAnyCar_Where")
    local option = onTop and menu:addOptionOnTop(name, nil, nil) or menu:addOption(name, nil, nil)
    option.isDisabled = true
    setTip(option, lines)
end

-- 救車在上，會讓車消失的在下
local FILLERS = { D.fillUpright, fillMechanics, D.fillDerust, D.fillTrailerKey, D.fillNearbySunk, D.fillDismantle, D.fillSelect }

-- vehicle：點到的車；對地面按右鍵時是 nil，只會有附近沉車那一列
local function build(context, playerObj, vehicle)
    local menu = ISContextMenu:getNew(context)
    for _, fill in ipairs(FILLERS) do fill(menu, playerObj, vehicle) end
    if menu:isEmpty() then return end
    -- 手把進子選單就選中第一列（ISContextMenu.lua:174,249）：第一列會是拆車時改放說明列，連按 A 才不會拆掉車
    addHints(menu, playerObj, menu.options[1].onSelect == D.onDismantle)
    context:addSubMenu(context:addOption(getText(MENU), nil, nil), menu)
end

-- test（手把先問有沒有選項）不用回：人在車外時原版一定回有（ISWorldObjectContextMenuLogic.java:1180-1191）
local vanillaFill = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
    local result = vanillaFill(player, context, vehicle, test)
    if not test then build(context, getSpecificPlayer(player), vehicle) end
    return result
end

-- 對地面按右鍵：原版的處理先跑，點到車時子選單已經建好（ISVehicleMenu.lua:21-51）
local function onFillWorld(player, context, _, test)
    local playerObj = getSpecificPlayer(player)
    if test or playerObj:getVehicle() or context:getOptionFromName(getText(MENU)) then return end
    build(context, playerObj, nil)
end
Events.OnFillWorldObjectContextMenu.Add(onFillWorld)
