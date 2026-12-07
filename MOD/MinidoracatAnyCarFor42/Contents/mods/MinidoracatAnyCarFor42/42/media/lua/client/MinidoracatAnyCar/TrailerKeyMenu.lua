-- 「配拖車鑰匙」「鎖上拖車貨箱」「解鎖拖車貨箱」：右鍵點到拖車。
-- 條件不足時照原版的做法：選項不能選、說明列出缺什麼；伺服器在 complete 重新檢查。
require "Vehicles/ISUI/ISVehicleMenu"
require "MinidoracatAnyCar/UprightMenu" -- 包在拆車、翻正選單外面；也用它的 D.vmAllows
require "MinidoracatAnyCar/RepairMenu" -- D.walkToPart
require "MinidoracatAnyCar/TrailerKey"

local D = MinidoracatAnyCar

local TEXT = { make = "ContextMenu_MinidoracatAnyCar_TrailerKey", lock = "ContextMenu_MinidoracatAnyCar_TrailerLock",
    unlock = "ContextMenu_MinidoracatAnyCar_TrailerUnlock" }
local TIP = { make = "Tooltip_MinidoracatAnyCar_TrailerKey", lock = "Tooltip_MinidoracatAnyCar_TrailerLock",
    unlock = "Tooltip_MinidoracatAnyCar_TrailerUnlock" }
local REASON = { nokey = "Tooltip_MinidoracatAnyCar_NeedKey", locked = "Tooltip_MinidoracatAnyCar_TrailerLocked" }

-- 走到第一個貨箱旁再排動作（同拿貨箱裡的東西）。不走車中心的鄰格：找鄰格不看車身，可能挑到車身裡的格子；走不到時原版會連動作一起清掉
function D.onTrailerKey(playerObj, vehicle, job)
    local bins = D.trailerBins(vehicle)
    if #bins == 0 then return end
    D.walkToPart(playerObj, bins[1])
    ISTimedActionQueue.add(ISMinidoracatAnyCarTrailerKey:new(playerObj, vehicle, job))
end

local function addOption(context, playerObj, vehicle, job)
    local why, rows = D.trailerNeeds(playerObj, vehicle, job)
    local lines = {}
    for _, row in ipairs(rows) do
        local label = row.perk and PerkFactory.getPerk(row.perk):getName() or getItemName(row.item)
        lines[#lines + 1] = { row.have >= row.need, label .. " " .. row.have .. "/" .. row.need }
    end
    if REASON[why] then lines[#lines + 1] = { false, getText(REASON[why]) } end
    if not D.vmAllows(playerObj, vehicle, D.TRAILER[job].vm) then
        lines[#lines + 1] = { false, getText("Tooltip_MinidoracatAnyCar_NeedPermission") }
    end
    local ok = why == nil or why == "far" -- 太遠可以選：選了會走過去
    for _, line in ipairs(lines) do ok = ok and line[1] end

    local name = getText(TEXT[job])
    local option = context:addOption(name, playerObj, D.onTrailerKey, vehicle, job)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip:setName(name)
    local description = getText(TIP[job]) .. " <LINE> "
    for _, line in ipairs(lines) do
        description = description .. " <LINE> <RGB:1," .. (line[1] and "1,1" or "0,0") .. "> " .. line[2]
    end
    tip.description = description
    option.toolTip = tip
    option.notAvailable = not ok
end

-- 身上沒有這台拖車的鑰匙才列配鑰匙；鎖上或打開看現在的狀態，沒鑰匙時不能選
local vanillaFill = ISVehicleMenu.FillMenuOutsideVehicle
function ISVehicleMenu.FillMenuOutsideVehicle(player, context, vehicle, test)
    local result = vanillaFill(player, context, vehicle, test)
    if test or not D.sandbox("Keys", true) then return result end
    local bins = D.trailerBins(vehicle)
    if #bins == 0 then return result end
    local playerObj = getSpecificPlayer(player)
    if playerObj:getInventory():haveThisKeyId(vehicle:getKeyId()) == nil then addOption(context, playerObj, vehicle, "make") end
    addOption(context, playerObj, vehicle, D.trailerLocked(bins) and "unlock" or "lock")
    return result
end
