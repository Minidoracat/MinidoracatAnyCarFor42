-- 用滑鼠在畫面上選車，再一台接一台拆（DismantleQueue.lua）。
-- 從車上開始拖＝掃過去，經過的車都算；從空地開始拖＝貼著地面的框，車中心在框裡就算。點一下＝加入或拿掉，Ctrl＋拖＝拿掉。
-- 放開滑鼠只是選，按「開始拆」才動工。右鍵離開並直接瞄準；殭屍靠近、被打到也會離開。
-- 兩個元件：Layer（蓋住畫面的透明層，接左鍵與按鍵、畫框和編號，動工時拿掉）、Bar（上方中間的提示列）。
require "ISUI/ISUIElement"
require "MinidoracatAnyCar/Look"
require "MinidoracatAnyCar/DismantleQueue"

local D = MinidoracatAnyCar

local RANGE = 15         -- 只看這麼多格內的車
local SCAN = 500         -- 重找附近的車（毫秒）
local CLICK = 6          -- 移動不到這麼多像素就算點一下
local BRUSH = 0.8        -- 掃過去時車身只算中間這個比例，擦到邊不算
local TRAIL = 400        -- 軌跡最多留幾個數字（兩個一點，每點隔 16 像素）
local LINGER = 10000     -- 拆完後提示列停留多久（毫秒）
local ESC, ENTER, NUMENTER = Keyboard.KEY_ESCAPE, Keyboard.KEY_RETURN, Keyboard.KEY_NUMPADENTER
local floor, min, max, abs = math.floor, math.min, math.max, math.abs

local function T(key, ...) return getText("IGUI_MinidoracatAnyCar_Sel_" .. key, ...) end

-- 車不能選或被略過的原因；有些和單台選單共用同一句
local SHARED = { occupied = "Occupied", animals = "Animals", permission = "NeedPermission", towing = "Towing" }
local function whyText(why)
    if SHARED[why] then return getText("Tooltip_MinidoracatAnyCar_" .. SHARED[why]) end
    return T("Why_" .. why)
end

-- 兩種拖法用不同的顏色、形狀和字（不只靠顏色分）
local SWEEP, FRAME = { r = 0.45, g = 0.78, b = 1 }, { r = 0.80, g = 0.62, b = 1 }

local Layer = ISUIElement:derive("MinidoracatAnyCarSelect")
local Bar = ISUIElement:derive("MinidoracatAnyCarSelectBar")
local S = {} -- layer、bar：開著的那一組；同一時間只有一組
D.Select = S -- E2E 用

-- ===== 車的位置 =====
-- 四個角的世界座標（和引擎算車身範圍同一套：VehiclePoly.java:52-95），只在重找車時算
local function corners(e)
    local script = e.vehicle:getScript()
    local extents, center = script:getExtents(), script:getCenterOfMassOffset()
    local w, l, cx, cz = extents:x() / 2, extents:z() / 2, center:x(), center:z()
    local t = Vector3f.new()
    e.wx, e.wy, e.sx, e.sy = {}, {}, {}, {}
    for i, c in ipairs({ { -w, l }, { w, l }, { w, -l }, { -w, -l } }) do
        e.vehicle:getWorldPos(cx + c[1], 0, cz + c[2], t)
        e.wx[i], e.wy[i] = t:x(), t:y()
    end
    e.mx, e.my, e.z = (e.wx[1] + e.wx[3]) / 2, (e.wy[1] + e.wy[3]) / 2, e.vehicle:getZ()
end

-- 世界到畫面是線性的：每幀只問引擎四個點，其餘車角自己乘。座標都相對這一層的左上角
local function project(self)
    local n, p, N = self.playerNum, self.playerObj, 64
    local ox, oy, oz = floor(p:getX()), floor(p:getY()), floor(p:getZ())
    local x0, y0 = isoToScreenX(n, ox, oy, oz), isoToScreenY(n, ox, oy, oz)
    local ax, ay = (isoToScreenX(n, ox + N, oy, oz) - x0) / N, (isoToScreenY(n, ox + N, oy, oz) - y0) / N
    local bx, by = (isoToScreenX(n, ox, oy + N, oz) - x0) / N, (isoToScreenY(n, ox, oy + N, oz) - y0) / N
    local up = isoToScreenY(n, ox, oy, oz + 1) - y0 -- 往上一層，畫面上移多少
    x0, y0 = x0 - self.x, y0 - self.y
    self.up = up
    self.map = { ox = ox, oy = oy, x0 = x0, y0 = y0, ax = ax, ay = ay, bx = bx, by = by, det = ax * by - ay * bx }
    for _, e in ipairs(self.cars) do
        local x1, x2, y1, y2 = 1e9, -1e9, 1e9, -1e9
        local lift = (e.z - oz) * up
        for i = 1, 4 do
            local dx, dy = e.wx[i] - ox, e.wy[i] - oy
            local x, y = x0 + dx * ax + dy * bx, y0 + dx * ay + dy * by + lift
            e.sx[i], e.sy[i] = x, y
            x1, x2, y1, y2 = min(x1, x), max(x2, x), min(y1, y), max(y2, y)
        end
        e.x1, e.x2, e.y1, e.y2 = x1, x2, y1, y2
        e.gx, e.gy = (e.sx[1] + e.sx[3]) / 2, (e.sy[1] + e.sy[3]) / 2
        e.cx, e.cy = e.gx, e.gy + 0.3 * up -- 看起來的中心：車身中段，不是貼地的中心
    end
end

-- 畫面上的點落在玩家腳下那層地面的哪裡，和反過來
local function toWorld(m, x, y)
    local dx, dy = x - m.x0, y - m.y0
    return m.ox + (dx * m.by - dy * m.bx) / m.det, m.oy + (dy * m.ax - dx * m.ay) / m.det
end
local function toScreen(m, wx, wy)
    local dx, dy = wx - m.ox, wy - m.oy
    return m.x0 + dx * m.ax + dy * m.bx, m.y0 + dx * m.ay + dy * m.by
end

local function inQuad(e, x, y)
    local side
    for i = 1, 4 do
        local j = i % 4 + 1
        local s = (e.sx[j] - e.sx[i]) * (y - e.sy[i]) - (e.sy[j] - e.sy[i]) * (x - e.sx[i])
        if s ~= 0 then
            if side == nil then side = s > 0 elseif side ~= (s > 0) then return false end
        end
    end
    return true
end

-- 編號畫在自己的畫面裡才選得到。走到牆後的車沒有投影，也算不在
function Layer:inView(x, y) return x ~= nil and x >= 0 and x <= self.width and y >= 0 and y <= self.height end

-- 游標在哪台車上：車身比地面高，所以貼地、半高、車頂三層都算；疊到時取中心最近的。k＝只算車身中間的比例。
-- 按下去是掃還是框也看這裡（k＝1）：游標在車身上就是掃，差一點沒碰到車就是框
function Layer:carAt(x, y, k)
    local best, bestD
    if not self:inView(x, y) then return nil end -- 同機分割畫面：游標拖到另一位玩家那邊
    for _, e in ipairs(self.cars) do
        if x >= e.x1 and x <= e.x2 and y <= e.y2 and y >= e.y1 + 0.6 * self.up then
            local u, v = e.gx + (x - e.gx) / k, y - e.gy
            if inQuad(e, u, e.gy + v / k) or inQuad(e, u, e.gy + (v - 0.3 * self.up) / k) or inQuad(e, u, e.gy + (v - 0.6 * self.up) / k) then
                local d = (e.cx - x) ^ 2 + (e.cy - y) ^ 2
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

-- 地面框：兩個對角是世界座標，車中心在裡面就算。地面的矩形在畫面上是菱形，角會超出畫面，那裡的車不算
function Layer:framed(d, x, y)
    local x2, y2 = toWorld(self.map, x, y)
    local x1, y1, out = d.wx, d.wy, {}
    x1, x2, y1, y2 = min(x1, x2), max(x1, x2), min(y1, y2), max(y1, y2)
    for _, e in ipairs(self.cars) do
        if e.mx >= x1 and e.mx <= x2 and e.my >= y1 and e.my <= y2 and self:inView(e.cx, e.cy) then out[#out + 1] = e end
    end
    return out
end

-- ===== 選取 =====
local function indexOf(list, vehicle)
    for i, x in ipairs(list) do if x == vehicle then return i end end
    return nil
end

local function isKey(item) return instanceof(item, "Key") end

-- 重找附近的車。cars 是畫得出來、點得到的：沒看過的、隔著牆的不列，不然畫外框等於透視。
-- 已經選好的走到牆後就只留在 byCar：名單不會掉，但不畫也點不到
function Layer:refresh()
    local p, n, D2 = self.playerObj, self.playerNum, RANGE * RANGE
    -- 背包和鑰匙圈裡的也算；原版 haveThisKeyId 不找背包。Pack & Throw 膠囊裡的也算：只用來避免拖到自己的車，不會拿走
    local keys, held = {}, p:getInventory():getAllEvalRecurse(isKey)
    for i = 0, held:size() - 1 do keys[held:get(i):getKeyId()] = true end
    self.scanAt, self.torches = getTimestampMs(), D.torchCount(p)
    self.cars, self.byCar = {}, {}
    local it = getCell():getVehicles():iterator()
    while it:hasNext() do
        local v = it:next()
        local dx, dy, square = p:getX() - v:getX(), p:getY() - v:getY(), v:getSquare()
        local seen = square and square:isSeen(n) and square:isCouldSee(n)
        if dx * dx + dy * dy <= D2 and abs(p:getZ() - v:getZ()) < 1 and not v:isRemovedFromWorld() and (seen or indexOf(self.picked, v)) then
            local _, items = D.count(v)
            local e = { vehicle = v, items = items, wreck = D.isWreck(v) }
            e.why = D.queueBlocked(p, v, items) or (items > 0 and "full" or nil) -- 有東西的車要從單台選單拆，那裡會列件數再問一次
            e.mine = not e.why and keys[v:getKeyId()] == true -- 身上有鑰匙：拖過不選，要點它才選
            corners(e)
            self.byCar[v] = e
            if seen then self.cars[#self.cars + 1] = e end
        end
    end
    for i = #self.picked, 1, -1 do -- 選了之後開走、被拆、有人上車的，直接拿掉
        local e = self.byCar[self.picked[i]]
        if not e or e.why then
            table.remove(self.picked, i)
            self.confirm = false -- 名單變了，要重新確認
        end
    end
    project(self) -- 滑鼠事件可能比下一次畫面早到
end

function Layer:add(e)
    if e.why or indexOf(self.picked, e.vehicle) then return end
    if #self.picked >= D.QUEUE_MAX then self.overAt = getTimestampMs() return end
    self.picked[#self.picked + 1] = e.vehicle
    self.confirm = false
end

function Layer:remove(e)
    local i = indexOf(self.picked, e.vehicle)
    if not i then return end
    table.remove(self.picked, i)
    self.confirm = false
end

function Layer:toggle(e)
    if indexOf(self.picked, e.vehicle) then self:remove(e) else self:add(e) end
end

-- 框到好幾台時照「下一台離上一台最近」排，少走路。只排真的會加進來的：還沒選、選得上、不是自己有鑰匙的車
function Layer:route(list)
    local x, y = self.playerObj:getX(), self.playerObj:getY()
    local last = #self.picked > 0 and self.byCar[self.picked[#self.picked]]
    if last then x, y = last.mx, last.my end
    local rest, out = {}, {}
    for _, e in ipairs(list) do
        if not e.why and not e.mine and not indexOf(self.picked, e.vehicle) then rest[#rest + 1] = e end
    end
    while #rest > 0 and #self.picked + #out <= D.QUEUE_MAX do -- 多排一台就好：加不進去時才知道超過了
        local best, bestD
        for i, e in ipairs(rest) do
            local d = (e.mx - x) ^ 2 + (e.my - y) ^ 2
            if not bestD or d < bestD then best, bestD = i, d end
        end
        local e = table.remove(rest, best)
        out[#out + 1] = e
        x, y = e.mx, e.my
    end
    return out
end

function Layer:finishDrag(x, y)
    local d = self.drag
    self.drag = nil
    if not d.moved then
        local e = self:carAt(x, y, 1)
        if e then self:toggle(e) end
    elseif not d.sweep then -- 掃過去的已經邊拖邊選了
        local list = self:framed(d, x, y)
        if d.drop then for _, e in ipairs(list) do self:remove(e) end
        else for _, e in ipairs(self:route(list)) do self:add(e) end end
    end
end

-- ===== 滑鼠與按鍵 =====
-- 起點決定是掃還是框，按下就固定到放開；Ctrl 也是看按下那一刻
function Layer:onMouseDown()
    local x, y = getMouseX() - self.x, getMouseY() - self.y
    self.pad = nil
    local e = self:carAt(x, y, 1)
    local d = { x = x, y = y, px = x, py = y, drop = isCtrlKeyDown(), sweep = e ~= nil, start = e and e.vehicle, trail = { x, y } }
    d.wx, d.wy = toWorld(self.map, x, y) -- 起點釘在地上：拖的時候走動也不會跑掉
    self.drag = d
    return true
end
function Layer:onMouseUp() return true end
function Layer:onMouseMove() return true end
-- 右鍵：立刻離開，而且不接走這一下，遊戲照常開始瞄準。提示列和它的按鈕也用（原版元件的右鍵什麼都不回，引擎會當成接走了）
local function onRightDown()
    if S.bar and not S.bar.job then S.close() end
    return false
end
local function onRightUp() return false end
Layer.onRightMouseDown, Layer.onRightMouseUp = onRightDown, onRightUp

function Layer:isKeyConsumed(key) return key == ESC or key == ENTER or key == NUMENTER end
function Layer:onKeyPress(key) if self:isKeyConsumed(key) then self.key = key end end
function Layer:onKeyRelease(key)
    -- 放開才動作：按下就拿掉元件的話，放開那一下會漏給主選單。要在這裡按下的才算：聊天按 Enter 送出後馬上失焦，放開那一下會跑到這裡
    if self.key ~= key then return end
    self.key = nil
    if key == ESC then S.close() else S.go(true) end
end

-- 手把：方向鍵跳到那個方向最近的車，A 加入或拿掉，X 開始，B 離開
function Layer:onJoypadDown(button)
    if button == Joypad.AButton and self.pad and self.byCar[self.pad] then self:toggle(self.byCar[self.pad])
    elseif button == Joypad.XButton then S.go(false)
    elseif button == Joypad.BButton then S.close() end
end
function Layer:jump(dx, dy)
    local from, best, bestD = self.pad and self.byCar[self.pad], nil, nil
    local x, y = from and from.cx or self.width / 2, from and from.cy or self.height / 2
    for _, e in ipairs(self.cars) do
        local along, side = (e.cx - x) * dx + (e.cy - y) * dy, abs((e.cx - x) * dy + (e.cy - y) * dx)
        if e ~= from and along > 0 and side <= along * 2 and self:inView(e.cx, e.cy) then
            local d = along + side
            if not bestD or d < bestD then best, bestD = e, d end
        end
    end
    if best then self.pad = best.vehicle end
end
function Layer:onJoypadDirUp() self:jump(0, -1) end
function Layer:onJoypadDirDown() self:jump(0, 1) end
function Layer:onJoypadDirLeft() self:jump(-1, 0) end
function Layer:onJoypadDirRight() self:jump(1, 0) end
function Layer:onJoypadBeforeDeactivate() S.close() end

-- ===== 畫面 =====
function Layer:line(x1, y1, x2, y2, width, r, g, b, a) self:drawLine(nil, x1, y1, x2, y2, width, a, r, g, b) end

function Layer:outline(e, width, r, g, b, a)
    for i = 1, 4 do
        local j = i % 4 + 1
        self:line(e.sx[i], e.sy[i], e.sx[j], e.sy[j], width, r, g, b, a)
    end
end

function Layer:crossed(e, width, r, g, b, a) -- 外框加打叉：不只靠顏色分
    self:outline(e, width, r, g, b, a)
    self:line(e.sx[1], e.sy[1], e.sx[3], e.sy[3], 2, r, g, b, a)
    self:line(e.sx[2], e.sy[2], e.sx[4], e.sy[4], 2, r, g, b, a)
end

function Layer:label(text, x, y, r, g, b, font)
    self:drawTextCentre(text, x + 1, y + 1, 0, 0, 0, 0.9, font)
    self:drawTextCentre(text, x, y, r, g, b, 1, font)
end

function Layer:drawCar(e, hit, order, hover, drop)
    if e.why then
        self:crossed(e, hit and 3 or 1, 0.95, 0.35, 0.3, hit and 1 or 0.5)
        if hit or hover then self:label(whyText(e.why), e.cx, e.cy - 8, 1, 0.55, 0.5, UIFont.Medium) end
    elseif order and drop and hit then -- 放開就會拿掉
        self:crossed(e, 3, 1, 0.8, 0.2, 1)
    elseif order then -- 不是殘骸的用橘色加驚嘆號
        local r, g, b = 0.35, 1, 0.45
        if not e.wreck then r, g, b = 1, 0.68, 0.25 end
        self:drawPolygon(nil, e.sx[1], e.sy[1], e.sx[2], e.sy[2], e.sx[3], e.sy[3], e.sx[4], e.sy[4], r, g, b, 0.2)
        self:outline(e, hover and 4 or 3, r, g, b, 1)
        self:label(order .. (e.wreck and "" or " !"), e.cx, e.cy - 18, r, g, b, UIFont.Title)
        if self.confirm and not e.wreck then
            self:label(ISVehicleMenu.getVehicleDisplayName(e.vehicle), e.cx, e.cy + 16, 1, 0.85, 0.6, UIFont.Medium)
        end
    elseif hit and not drop then -- 框到了但不會加：有鑰匙的，或超過上限的
        self:outline(e, 3, 0.62, 0.62, 0.62, 0.9)
        self:label(e.mine and T("Why_mine") or T("Max", D.QUEUE_MAX), e.cx, e.cy - 8, 0.85, 0.85, 0.85, UIFont.Medium)
    elseif hover then
        self:outline(e, 4, SWEEP.r, SWEEP.g, SWEEP.b, 1)
        if e.mine then self:label(T("Why_mine"), e.cx, e.cy - 8, 0.85, 0.85, 0.85, UIFont.Medium) end
    else
        self:outline(e, 1, 1, 1, 1, 0.35)
    end
end

function Layer:drawDrag(d, x, y)
    local c = d.sweep and SWEEP or FRAME
    if d.sweep then -- 粗軌跡線，起點畫方塊
        local q = d.trail
        self:drawRect(d.x - 6, d.y - 6, 12, 12, 1, c.r, c.g, c.b)
        for i = 1, #q - 3, 2 do self:line(q[i], q[i + 1], q[i + 2], q[i + 3], 6, c.r, c.g, c.b, 0.8) end
        self:line(q[#q - 1], q[#q], x, y, 6, c.r, c.g, c.b, 0.8)
    else -- 貼地四邊形，起點畫十字
        local m, ex, ey = self.map, toWorld(self.map, x, y)
        local q = { d.wx, d.wy, ex, d.wy, ex, ey, d.wx, ey }
        for i = 1, 7, 2 do q[i], q[i + 1] = toScreen(m, q[i], q[i + 1]) end
        self:drawPolygon(nil, q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8], c.r, c.g, c.b, 0.14)
        for i = 1, 7, 2 do
            local j = (i + 1) % 8 + 1
            self:line(q[i], q[i + 1], q[j], q[j + 1], 2, c.r, c.g, c.b, 0.95)
        end
        self:line(q[1] - 7, q[2], q[1] + 7, q[2], 3, c.r, c.g, c.b, 1)
        self:line(q[1], q[2] - 7, q[1], q[2] + 7, 3, c.r, c.g, c.b, 1)
    end
    local text = T(d.sweep and "Sweep" or "Frame")
    if d.drop then text = text .. " - " .. T("Drop") end
    -- 寫在游標下面；太靠近畫面下緣就寫上面，左右不超出畫面
    local h, half = getTextManager():getFontHeight(UIFont.Medium), getTextManager():MeasureStringX(UIFont.Medium, text) / 2
    self:label(text, max(half, min(x, self.width - half)), y + 22 + h <= self.height and y + 22 or y - 22 - h, c.r, c.g, c.b, UIFont.Medium)
end

function Layer:pass(d, e)
    if e and d.drop then self:remove(e) elseif e and not e.mine then self:add(e) end
end

-- 掃過去：游標一幀可能跳很遠，從上次的位置沿路每 8 像素看一次，到現在的位置為止。
-- 按下去的那台一定算，按在車邊也一樣：按下時它已經亮起來，不選會像沒按到
function Layer:sweep(d, x, y)
    if d.start then
        self:pass(d, self.byCar[d.start])
        d.start = nil
    end
    local steps = max(1, math.ceil(math.sqrt((x - d.px) ^ 2 + (y - d.py) ^ 2) / 8))
    for i = 0, steps do
        self:pass(d, self:carAt(d.px + (x - d.px) * i / steps, d.py + (y - d.py) * i / steps, BRUSH))
    end
    d.px, d.py = x, y
    local q = d.trail
    if abs(x - q[#q - 1]) + abs(y - q[#q]) >= 16 then q[#q + 1], q[#q + 2] = x, y end
    if #q > TRAIL then
        table.remove(q, 1)
        table.remove(q, 1)
    end
end

function Layer:prerender()
    if getTimestampMs() - self.scanAt >= SCAN then self:refresh() end
    project(self)
    local focus = self.pad and self.byCar[self.pad]
    if focus and not self:inView(focus.cx, focus.cy) then self.pad = nil end -- 縮放或走動後離開畫面：按 A 不能選到看不見的車
    local x, y, d = getMouseX() - self.x, getMouseY() - self.y, self.drag
    if d and not d.moved then d.moved = abs(x - d.x) + abs(y - d.y) >= CLICK end
    if d and d.moved and d.sweep then self:sweep(d, x, y) end
    if d and not isMouseButtonDown(0) then
        self:finishDrag(x, y)
        d = nil
    end
    local dragging, hit, order = d and d.moved, {}, {}
    if dragging and not d.sweep then
        local list = self:framed(d, x, y)
        for _, e in ipairs(list) do hit[e] = true end
        if not d.drop then
            for i, e in ipairs(self:route(list)) do
                if #self.picked + i <= D.QUEUE_MAX then order[e] = #self.picked + i end
            end
        end
    end
    local hover = self.pad and self.byCar[self.pad]
    if not dragging and not self.pad and self:isMouseOver() then
        hover = self:carAt(x, y, 1)
        self.wouldSweep = hover ~= nil -- 還沒按：提示列先寫出從這裡拖會是哪一種
    end
    self:setStencilRect(0, 0, self.width, self.height) -- 同機分割畫面：不畫到另一位玩家那邊
    for _, e in ipairs(self.cars) do self:drawCar(e, hit[e], indexOf(self.picked, e.vehicle) or order[e], e == hover, d and d.drop) end
    if d then self:drawDrag(d, x, y) end -- 按下就寫出是哪一種，不等拖動
    self:clearStencilRect()
end

-- ===== 上方提示列 =====
local PADX, KEYPAD = 14, 6
local function mediumH() return getTextManager():getFontHeight(UIFont.Medium) end

-- 一串「按鍵 說明」：回傳總寬，draw 為 true 時畫出來
function Bar:hints(list, x, y, draw)
    local h, start = D.fontHeight(), x
    for _, hint in ipairs(list) do
        local w = D.textWidth(hint[1]) + KEYPAD * 2
        if draw then
            local c = hint[3] or { r = 0.85, g = 0.87, b = 0.88 }
            self:drawRectBorder(x, y - 2, w, h + 4, 1, c.r, c.g, c.b)
            if hint[3] then self:drawRect(x, y - 2, w, h + 4, 0.25, c.r, c.g, c.b) end
            self:drawText(hint[1], x + KEYPAD, y, c.r, c.g, c.b, 1, UIFont.Small)
            self:drawText(hint[2], x + w + 6, y, 0.78, 0.8, 0.82, 1, UIFont.Small)
        end
        x = x + w + 6 + D.textWidth(hint[2]) + 18
    end
    return x - start - 18
end

local function modeName(sweep) return T(sweep and "Sweep" or "Frame") end

function Bar:hintList(sweep, drop)
    if self.layer.pad or self.joypad then
        return { { T("Dpad"), T("DpadHint") }, { "A", T("ClickHint") }, { "X", T("Go") }, { "B", T("Leave") } }
    end
    return { { modeName(sweep), drop and T("Drop") or T(sweep and "SweepHint" or "FrameHint"), sweep and SWEEP or FRAME },
        { T("Click"), T("ClickHint") }, { T("CtrlDrag"), T("Drop") }, { T("Right"), T("Leave") } }
end

local function durationText(seconds) return T("Time", floor(seconds / 60), floor(seconds % 60)) end

-- 現在要寫的兩行；第二行可以是一串按鍵說明（table）。warn：第二行用警告色
function Bar:lines()
    local L, job = self.layer, self.job
    if job and job.ended then
        local why = job.ended ~= "done" and job.ended or (job.skipped[1] and job.skipped[1].result)
        local second = why and whyText(why) or ""
        if job.ended == "done" and why then second = T("SkippedOne", second) end
        return T("Finished", job.done, #job.skipped), second, why ~= nil
    elseif job then
        local total, left = #job.list, 0
        for i = job.index, total do
            local e = job.list[i]
            left = left + (e.seconds or D.carSeconds(e.wreck)) * (1 - (e.part or 0))
        end
        return T("Working", min(job.index, total), total) .. "    " .. durationText(max(0, left)), T("WorkingHint"), false
    end
    local n, torches = #L.picked, L.torches
    local chased = L.playerObj:getStats():getNumChasingZombies() > 0
    if L.confirm then -- 「拆掉就沒了」一定看得到，殭屍只換第二行
        local good = 0
        for _, v in ipairs(L.picked) do if not L.byCar[v].wreck then good = good + 1 end end
        return T("Confirm", n, good), chased and T("Zombies") or T("ConfirmHint", T("Sure")), true
    end
    local seconds = 0
    for _, v in ipairs(L.picked) do seconds = seconds + D.carSeconds(L.byCar[v].wreck) end
    local count = self:countLine(n, torches, seconds)
    if chased then return count, T("Zombies"), true end
    if L.overAt and getTimestampMs() - L.overAt < 2000 then return count, T("Over", D.QUEUE_MAX), true end
    if n > torches then return count, T("FewTorches", torches), true end
    local d = L.drag
    return count, self:hintList(d and d.sweep or (not d and L.wouldSweep), d and d.drop or (not d and isCtrlKeyDown())), false
end

function Bar:countLine(n, torches, seconds)
    return T("Count", n, D.QUEUE_MAX) .. "    " .. T("Torches", torches) .. "    " .. durationText(seconds)
end

-- 畫面太窄時的斷行；同一句只算一次
function Bar:fold(slot, text, font)
    local old = self.folded[slot]
    if not old or old.raw ~= text then
        old = { raw = text, text = D.wrap(text, self.width - PADX * 2, font) }
        self.folded[slot] = old
    end
    return old.text
end

function Bar:prerender()
    local job, h = self.job, D.fontHeight()
    if job and job.ended and getTimestampMs() - self.endedAt >= LINGER then return S.close() end
    local first, second, warn = self:lines()
    local chased = not job and warn and second == T("Zombies")
    local d = self.layer.drag
    if d and warn and not job then first = modeName(d.sweep) .. "    " .. first end -- 第二行是警告時，也看得出這一拖是哪一種
    if self.compact then -- 按鈕自己一排；按鍵說明只留現在是掃還是框，說明放不下就只留名稱
        first = self:fold(1, first, UIFont.Medium)
        if type(second) == "table" then
            second = { second[1] }
            if self:hints(second, 0, 0, false) > self.width - PADX * 2 then second[1][2] = "" end
        else second = self:fold(2, second, UIFont.Small) end
    end
    local lines = type(second) == "string" and D.textLines(second) or 1
    local y = 13 + D.textLines(first) * mediumH()
    self:setHeight(y + lines * h + 9 + (self.compact and self.go.height + 8 or 0))
    if self.compact then
        self.go:setY(self.height - 9 - self.go.height)
        self.off:setY(self.height - 9 - self.off.height)
    end
    self:drawRect(0, 0, self.width, self.height, 0.85, chased and 0.28 or 0.05, 0.06, 0.07)
    self:drawRectBorder(0, 0, self.width, self.height, 1, warn and 1 or 0.4, warn and 0.6 or 0.42, warn and 0.2 or 0.45)
    self:drawText(first, PADX, 8, 1, 1, 1, 1, UIFont.Medium)
    if type(second) == "table" then self:hints(second, PADX, y, true)
    else self:drawText(second, PADX, y, warn and 1 or 0.78, warn and 0.72 or 0.8, warn and 0.3 or 0.82, 1, UIFont.Small) end
    if job and not job.ended then -- 整串的進度
        local entry = job.list[job.index]
        self:drawRect(1, self.height - 4, (self.width - 2) * min(1, (job.index - 1 + (entry and entry.part or 0)) / #job.list), 3, 1, 0.35, 0.8, 0.45)
    end
    self.go:setVisible(not job)
    self.go:setEnabled(#self.layer.picked > 0)
    self.go:setTitle(self.layer.confirm and T("Sure") or T("Go"))
    self.off:setTitle(job and not job.ended and T("Stop") or T("Leave"))
end
function Bar:onMouseDown() return true end
function Bar:onMouseUp() return true end
Bar.onRightMouseDown, Bar.onRightMouseUp = onRightDown, onRightUp

local function newBar(layer)
    local bar = Bar:new(0, 0, 100, 60)
    bar.layer, bar.joypad = layer, JoypadState.players[layer.playerNum + 1] ~= nil
    -- 寬度照這個語言最長的一行算，換狀態時不會一直變寬變窄
    local text = 0
    local function measure(line) return getTextManager():MeasureStringX(UIFont.Medium, line) end
    for _, line in ipairs({ bar:countLine(88, 88, 2000), T("Confirm", 8, 8) }) do
        text = max(text, max(measure(modeName(true)), measure(modeName(false))) + measure("    " .. line))
    end
    text = max(text, max(measure(T("Working", 8, 8) .. "    " .. durationText(2000)), measure(T("Finished", 8, 8))))
    for _, line in ipairs({ T("Zombies"), T("ConfirmHint", T("Sure")), T("Over", 8), T("FewTorches", 8), T("WorkingHint") }) do
        text = max(text, D.textWidth(line))
    end
    for _, sweep in ipairs({ true, false }) do text = max(text, bar:hints(bar:hintList(sweep, false), 0, 0, false)) end
    local goW = max(D.textWidth(T("Go")), D.textWidth(T("Sure"))) + 24
    local offW = max(D.textWidth(T("Stop")), D.textWidth(T("Leave"))) + 24
    local buttons = goW + offW + 8 + PADX * 2
    local width = min(text + PADX + buttons, layer.width - 24)
    bar.compact, bar.folded = width < text + PADX + buttons, {}
    bar:setX(layer.x + floor((layer.width - width) / 2))
    bar:setY(layer.y + max(16, D.fontHeight() + 1) + 8) -- 原版背包與地面視窗的標題列在最上面，放它下面
    bar:setWidth(width)
    bar:initialise()
    bar:instantiate()
    local buttonH = D.fontHeight() + 14
    local y = floor((22 + mediumH() + D.fontHeight() - buttonH) / 2)
    bar.go = D.newButton({ title = T("Go"), x = width - PADX - offW - 8 - goW, y = y, width = goW, height = buttonH,
        target = bar, onClick = function() S.go(false) end, style = "primary" })
    bar.off = D.newButton({ title = T("Leave"), x = width - PADX - offW, y = y, width = offW, height = buttonH,
        target = bar, onClick = function() S.stop() end })
    for _, button in ipairs({ bar.go, bar.off }) do
        button.onRightMouseDown, button.onRightMouseUp = onRightDown, onRightUp
        bar:addChild(button)
    end
    return bar
end

-- ===== 進出 =====
-- 選車時角色不瞄準（Ctrl 是「拿掉」）、右鍵放開不開世界選單；離開時還原
local oldMenu, waitUp -- 進來前的 disableWorldMenu；離開後還要等幾個 tick
local function releaseWorldMenu() -- 右鍵放開之後才還原，不然放開那一下會開出世界選單
    if isMouseButtonDown(1) then waitUp = 2 return end
    waitUp = waitUp - 1
    if waitUp > 0 then return end
    Events.OnTick.Remove(releaseWorldMenu)
    waitUp = nil
    ISWorldObjectContextMenu.disableWorldMenu = oldMenu
end

-- 「切換瞄準」選項：引擎在放開 Ctrl 時才算點了一下（TimedInputHandler.java:43-58）。選車時按過的要清掉，
-- 還按著就等放開後那個 tick 再清，不然角色會自己舉起武器
local function clearToggle(playerObj)
    if not getCore():isToggleToAim() then return end
    playerObj:setForceAim(false)
    if not isCtrlKeyDown() then return end
    local released = false
    local function tick()
        if not released then released = not isCtrlKeyDown() return end
        Events.OnTick.Remove(tick)
        playerObj:setForceAim(false)
    end
    Events.OnTick.Add(tick)
end

-- 武器舉起來了、被打到、上車、死亡、玩家把介面整個隱藏，或看得到的殭屍到了 3 格內（引擎每幀算好的數）：把滑鼠和按鍵都還給玩家。
-- 用 tick 不用 prerender：介面隱藏時 prerender 不會跑
local function guard()
    local p = S.layer.playerObj
    -- 「切換瞄準」：進來前開著的，或選車時點 Ctrl 切到的，馬上清掉
    if p:isForceAim() and not isCtrlKeyDown() then p:setForceAim(false) end
    -- 選車時 isAiming 幾乎都是 false（瞄準輸入關著），所以直接看瞄準鍵；Ctrl 是選車的取消鍵，不算
    local aims = p:isAiming() or (p:isAimControlActive() and not isCtrlKeyDown())
    if aims or not S.layer:getIsVisible() or p:hasHitReaction() or p:isDead() or p:getVehicle() or p:getStats():getNumVeryCloseZombies() > 0
        or (S.bar.joypad and isJoypadLTPressed(p:getJoypadBind())) then S.close() end
end

local function dropLayer(layer)
    if layer.dropped then return end
    layer.dropped = true
    Events.OnTick.Remove(guard)
    layer:removeFromUIManager()
    if getFocusForPlayer(layer.playerNum) == layer then setJoypadFocus(layer.playerNum, nil) end
    layer.playerObj:setIgnoreAimingInput(layer.oldIgnore)
    clearToggle(layer.playerObj)
    if layer.playerNum > 0 then return end
    waitUp = 2
    Events.OnTick.Add(releaseWorldMenu)
end

function S.close()
    local layer, bar = S.layer, S.bar
    if not layer then return end
    S.layer, S.bar = nil, nil
    dropLayer(layer)
    bar:removeFromUIManager()
end

function S.open(playerObj)
    if S.bar and S.bar.job and not S.bar.job.ended then return end -- 還在拆：先讓它做完或按停止
    S.close()
    local n = playerObj:getPlayerNum()
    local layer = Layer:new(getPlayerScreenLeft(n), getPlayerScreenTop(n), getPlayerScreenWidth(n), getPlayerScreenHeight(n))
    layer.playerObj, layer.playerNum, layer.picked, layer.confirm = playerObj, n, {}, false
    layer:refresh()
    layer:initialise()
    layer:instantiate()
    layer:setWantKeyEvents(n == 0) -- 鍵盤和滑鼠是第一位玩家的；同機其他人用手把，不收他的按鍵、也不擋他的右鍵選單
    layer:addToUIManager()
    layer:backMost()
    local bar = newBar(layer)
    bar:addToUIManager()
    S.layer, S.bar = layer, bar
    if n == 0 then
        if waitUp then -- 剛離開又馬上進來：上一次還沒還原，沿用它記下的值
            Events.OnTick.Remove(releaseWorldMenu)
            waitUp = nil
        else
            oldMenu = ISWorldObjectContextMenu.disableWorldMenu
        end
        ISWorldObjectContextMenu.disableWorldMenu = true
    end
    layer.oldIgnore = playerObj:isIgnoringAimingInput()
    playerObj:setIgnoreAimingInput(true)
    Events.OnTick.Add(guard)
    if bar.joypad then
        for _, e in ipairs(layer.cars) do
            if not layer.pad and layer:inView(e.cx, e.cy) then layer.pad = e.vehicle end
        end
        setJoypadFocus(n, layer)
    end
end

-- 開始拆：拿掉選車那層、還原滑鼠，只留上方那條顯示進度。byKey：按 Enter
function S.go(byKey)
    local layer, bar = S.layer, S.bar
    if not layer or layer.drag or bar.job then return end -- 還按著滑鼠拖：放開才算選好，這時開工會照舊名單拆
    layer:refresh()
    local list = {}
    for i, v in ipairs(layer.picked) do
        local e = layer.byCar[v]
        list[i] = { vehicle = v, items = e.items, wreck = e.wreck }
        -- 有一台不是殘骸：第一次按只問，第二次才開工，而且第二次不認鍵盤（連按 Enter 不會拆掉好車）
        if not e.wreck and (byKey or not layer.confirm) then
            layer.confirm = true
            return
        end
    end
    if #list == 0 then return end
    dropLayer(layer)
    bar.job = D.startQueue(layer.playerObj, list, function() bar.endedAt = getTimestampMs() end)
end

function S.stop()
    local job = S.bar and S.bar.job
    if job and not job.ended then D.stopQueue(job) else S.close() end
end

-- ===== 右鍵那一列 =====
function D.fillSelect(menu, playerObj, vehicle)
    if not vehicle or not D.sandbox("MultiDismantle", true) then return end
    local option = menu:addOption(getText("ContextMenu_MinidoracatAnyCar_Select"), playerObj, S.open)
    local tip = ISToolTip:new()
    tip:initialise()
    tip:setVisible(false)
    tip:setName(option.name)
    tip.description = getText("Tooltip_MinidoracatAnyCar_Select", D.QUEUE_MAX)
    option.toolTip = tip
end
