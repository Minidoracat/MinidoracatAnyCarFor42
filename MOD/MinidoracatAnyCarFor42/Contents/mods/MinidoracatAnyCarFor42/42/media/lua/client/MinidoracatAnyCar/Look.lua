-- 選車提示列用的按鈕、量字與斷行。
require "ISUI/ISButton"
require "MinidoracatAnyCar/Repair"

local D = MinidoracatAnyCar

local function rgba(r, g, b, a) return { r = r, g = g, b = b, a = a } end
local COLORS = {
    well = rgba(0, 0, 0, 0.5), border = rgba(0.4, 0.4, 0.4, 1), text = rgba(1, 1, 1, 1), textDisabled = rgba(0.40, 0.40, 0.40, 1),
    accent = rgba(1, 0.85, 0.4, 1), onAccent = rgba(0.1, 0.08, 0.02, 1), hover = rgba(1, 1, 1, 0.06), selected = rgba(1, 1, 1, 0.12),
}

local function plainFill(el, x, y, w, h, c) el:drawRect(x, y, w, h, c.a, c.r, c.g, c.b) end

function D.textWidth(text) return getTextManager():MeasureStringX(UIFont.Small, text) end
function D.fontHeight() return getTextManager():getFontHeight(UIFont.Small) end
function D.textLines(text)
    local _, breaks = string.gsub(text, "\n", "")
    return breaks + 1
end

-- 不能放在行首的字：、。」』】！），：；？・ー 和小寫假名
local STAY = {}
for _, code in ipairs({ 12289, 12290, 12301, 12303, 12305, 65281, 65289, 65292, 65306, 65307, 65311, 12539, 12540,
    12387, 12419, 12421, 12423, 12483, 12515, 12517, 12519 }) do STAY[code] = true end
local OPEN = { [12300] = true, [12302] = true, [12304] = true, [65288] = true } -- 不能留在行尾的字：「『【（

-- 斷行。原版的 WrapText 只在空格斷：中日文沒有空格，會留下很短的一行，或從中間切開再加「-」。
-- 這裡中日文的字與字之間也能斷；韓文照空格。一個字就比一行寬時從中間切開，不會超出去
function D.wrap(text, width, font)
    local out, line, cut, last = {}, "", 0, 0 -- cut：這一行最後一個可以斷的位置；last：前一個字
    for i = 1, #text do
        local c = string.sub(text, i, i)
        local code = string.byte(c)
        if c == "\n" then
            out[#out + 1] = line
            line, cut = "", 0
        else
            if c == " " or (code >= 11904 and not STAY[code] and not OPEN[last] and (code < 44032 or code > 55203)) then cut = #line end
            line = line .. c
            if #line > 1 and getTextManager():MeasureStringX(font, line) > width then
                if cut == 0 then cut = #line - 1 end
                out[#out + 1] = string.sub(line, 1, cut)
                line = string.sub(line, cut + 1)
                if string.sub(line, 1, 1) == " " then line = string.sub(line, 2) end
                cut = 0
            end
        end
        last = code
    end
    out[#out + 1] = line
    return table.concat(out, "\n")
end

local Button = ISButton:derive("MinidoracatAnyCarButton")

function Button:prerender()
    local c, w, h = COLORS, self.width, self.height
    local text = c.text
    if self.style == "primary" and self.enable then
        plainFill(self, 0, 0, w, h, c.accent)
        text = c.onAccent
    else
        plainFill(self, 0, 0, w, h, c.well)
        self:drawRectBorder(0, 0, w, h, c.border.a, c.border.r, c.border.g, c.border.b)
    end
    if self.enable and self:isMouseOver() then plainFill(self, 0, 0, w, h, self.pressed and c.selected or c.hover) end
    if not self.enable then text = c.textDisabled end
    self:drawTextCentre(self.title, w / 2, (h - D.fontHeight()) / 2, text.r, text.g, text.b, text.a, UIFont.Small)
end
function Button:render() end
function Button:setEnabled(on) self.enable = on end -- 原版 setEnable 會改它自己的顏色

-- opts：title、x、y、width、height、target、onClick、style（primary 是主要按鈕，不寫是一般）
function D.newButton(opts)
    local b = ISButton.new(Button, opts.x, opts.y, opts.width, opts.height, opts.title, opts.target, opts.onClick)
    b.width = opts.width -- 原版會把窄的按鈕撐到標題寬加 10
    b.style = opts.style
    b:initialise()
    return b
end
