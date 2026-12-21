-- 「除鏽」：右鍵點到看得到鏽的車。
-- 條件不足時照原版的做法：選項不能選、說明列出缺什麼；伺服器在 complete 重新檢查。
require "Vehicles/ISUI/ISVehicleMenu"
require "MinidoracatAnyCar/TrailerKeyMenu" -- 包在拆車、翻正、拖車鑰匙選單外面；也用 UprightMenu 的 D.vmAllows
require "MinidoracatAnyCar/RepairMenu" -- D.walkToArea
require "MinidoracatAnyCar/Derust"

local D = MinidoracatAnyCar

local NEAR = 3 -- 同一層、離車中心這幾格內就地做，不走過去
-- 走過去時挑的車身區域：原版洗車那 6 個（ISWashVehicle.lua:17-24）；都不行才挑輪胎（半掛拖車只有輪胎區域在 REACH 內），
-- 一般車照洗車的落點。離車中心超過 REACH 格的不挑，免得走到了還被伺服器判太遠
local AREAS = { "SeatFrontLeft", "SeatFrontRight", "SeatLeft", "SeatRight", "Engine", "TruckBed" }
local TIRES = { "TireFrontLeft", "TireFrontRight", "TireRearLeft", "TireRearRight" }
local REACH = D.MAX_DIST - 2

-- 離自己最近的區域。不走車中心的鄰格：找鄰格不看車身，可能挑到車身裡的格子、走不到（同 TrailerKeyMenu.lua 的 onTrailerKey）
local function nearestArea(playerObj, vehicle, areas)
    local best, bestDist
    for _, area in ipairs(areas) do
        local center = vehicle:getAreaCenter(area)
        if center then
            local cx, cy = center:getX() - vehicle:getX(), center:getY() - vehicle:getY()
            local px, py = center:getX() - playerObj:getX(), center:getY() - playerObj:getY()
            local dist = px * px + py * py
            if cx * cx + cy * cy <= REACH * REACH and (not bestDist or dist < bestDist) then best, bestDist = area, dist end
        end
    end
    return best
end

function D.onDerust(playerObj, vehicle)
    if vehicle:isRemovedFromWorld() then return end
    local dx, dy = playerObj:getX() - vehicle:getX(), playerObj:getY() - vehicle:getY()
    if dx * dx + dy * dy <= NEAR * NEAR and math.abs(playerObj:getZ() - vehicle:getZ()) < 1 then
        return ISTimedActionQueue.add(ISMinidoracatAnyCarDerust:new(playerObj, vehicle))
    end
    local area = nearestArea(playerObj, vehicle, AREAS) or nearestArea(playerObj, vehicle, TIRES)
    if D.walkToArea(playerObj, vehicle, area) then
        ISTimedActionQueue.add(ISMinidoracatAnyCarDerust:new(playerObj, vehicle))
    end
end

local function addOption(context, playerObj, vehicle)
    local why, have = D.derustNeeds(playerObj, vehicle)
    if why == "gone" or why == "disabled" or why == "clean" then return end
    local spec = D.DERUST
    local lines = { { have >= spec.uses, getItemName(spec.wool) .. " " .. getText("ContextMenu_Uses") .. " " .. have .. "/" .. spec.uses } }
    if not D.vmAllows(playerObj, vehicle, spec.vm) then lines[#lines + 1] = { false, getText("Tooltip_MinidoracatAnyCar_NeedPermission") } end
    local ok = why == nil or why == "far" -- 太遠可以選：選了會走過去
    for _, line in ipairs(lines) do ok = ok and line[1] end

    local name = getText("ContextMenu_MinidoracatAnyCar_Derust")
    local option = context:addOption(name, playerObj, D.onDerust, vehicle)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip:setName(name)
    local description = getText("Tooltip_MinidoracatAnyCar_Derust") .. " <LINE> "
    for _, line in ipairs(lines) do
        description = description .. " <LINE> <RGB:1," .. (line[1] and "1,1" or "0,0") .. "> " .. line[2]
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
