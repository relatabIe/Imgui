-- services
local cloneref = cloneref or function(o) return o end
local function service(name) return cloneref(game:GetService(name)) end

local Players          = service("Players")
local RunService       = service("RunService")
local UserInputService = service("UserInputService")
local TweenService     = service("TweenService")
local TextService      = service("TextService")
local HttpService      = service("HttpService")
local GuiService       = service("GuiService")
local CoreGui          = service("CoreGui")
local Stats            = service("Stats")
local LocalPlayer      = Players.LocalPlayer

local env = (getgenv and getgenv()) or _G
if env.ExampleUI and env.ExampleUI.Unload then
    pcall(function() env.ExampleUI:Unload() end)
end

local Library = {
    Version       = "3.0.0",
    Folder        = "example",
    Flags         = {},
    Options       = {},
    Animations    = true,
    Notifications = true,
    Scale         = 1,
    MenuKey       = Enum.KeyCode.RightShift,
    BaseName      = "Charcoal",
    Unloaded      = false,
    Windows       = {},
    _conns        = {},
    _onUnload     = {},
    _onTheme      = {},
    _search       = {},
    _binds        = {},
    _deps         = {},
    _depFns       = {},
}
env.ExampleUI = Library

-- theme
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local Theme = {
    Accent  = rgb(125, 205, 250),
    Bg      = rgb(14, 14, 16),
    Bar     = rgb(18, 18, 21),
    Panel   = rgb(22, 22, 25),
    Field   = rgb(31, 31, 35),
    FieldHi = rgb(41, 41, 46),
    Line    = rgb(33, 33, 38),
    LineHi  = rgb(50, 50, 56),
    Text    = rgb(240, 240, 243),
    Sub     = rgb(156, 156, 165),
    Dim     = rgb(102, 102, 111),
    Knob    = rgb(124, 124, 133),
    Good    = rgb(94, 214, 150),
    Warn    = rgb(244, 190, 88),
    Bad     = rgb(244, 104, 104),
}
Library.Theme = Theme

Library.Bases = {
    Charcoal = {
        Bg = rgb(14, 14, 16), Bar = rgb(18, 18, 21), Panel = rgb(22, 22, 25), Field = rgb(31, 31, 35),
        FieldHi = rgb(41, 41, 46), Line = rgb(33, 33, 38), LineHi = rgb(50, 50, 56),
        Text = rgb(240, 240, 243), Sub = rgb(156, 156, 165), Dim = rgb(102, 102, 111), Knob = rgb(124, 124, 133),
    },
    Slate = {
        Bg = rgb(12, 14, 19), Bar = rgb(16, 19, 25), Panel = rgb(20, 23, 30), Field = rgb(28, 32, 41),
        FieldHi = rgb(38, 43, 54), Line = rgb(31, 35, 45), LineHi = rgb(48, 54, 68),
        Text = rgb(237, 240, 246), Sub = rgb(150, 158, 176), Dim = rgb(96, 104, 122), Knob = rgb(120, 128, 146),
    },
    Ink = {
        Bg = rgb(6, 6, 7), Bar = rgb(10, 10, 12), Panel = rgb(14, 14, 16), Field = rgb(22, 22, 25),
        FieldHi = rgb(31, 31, 35), Line = rgb(24, 24, 28), LineHi = rgb(40, 40, 45),
        Text = rgb(236, 236, 238), Sub = rgb(148, 148, 156), Dim = rgb(94, 94, 102), Knob = rgb(116, 116, 124),
    },
}

Library.Accents = {
    rgb(125, 205, 250),
    rgb(140, 150, 255),
    rgb(90, 220, 170),
    rgb(250, 190, 90),
    rgb(255, 128, 112),
    rgb(245, 120, 185),
    rgb(232, 232, 236),
}

local function derive()
    local a = Theme.Accent
    local lum = 0.299 * a.R + 0.587 * a.G + 0.114 * a.B
    Theme.OnAccent = lum > 0.6 and rgb(12, 12, 14) or rgb(255, 255, 255)
    Theme.AccentSoft = Theme.Field:Lerp(a, 0.16)
    Theme.AccentHi = a:Lerp(Color3.new(1, 1, 1), 0.14)
end
derive()

local painted = setmetatable({}, { __mode = "k" })

local function paint(inst, prop, key)
    painted[inst] = painted[inst] or {}
    painted[inst][prop] = key
    inst[prop] = type(key) == "function" and key(Theme) or Theme[key]
    return inst
end

function Library:SetTheme(changes)
    for k, v in pairs(changes) do Theme[k] = v end
    derive()
    for inst, props in pairs(painted) do
        for prop, key in pairs(props) do
            pcall(function() inst[prop] = type(key) == "function" and key(Theme) or Theme[key] end)
        end
    end
    for _, fn in ipairs(self._onTheme) do pcall(fn) end
end

function Library:SetAccent(color) self:SetTheme({ Accent = color }) end

function Library:SetBase(name)
    local base = self.Bases[name]
    if not base then return end
    self.BaseName = name
    self:SetTheme(base)
end

function Library:OnTheme(fn) table.insert(self._onTheme, fn) return fn end

-- helpers
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(Library._conns, c)
    return c
end

local temp = {}
local function connectTemp(signal, fn)
    local c = signal:Connect(fn)
    temp[c] = true
    return c
end
local function drop(c)
    if not c then return end
    c:Disconnect()
    temp[c] = nil
end
Library._temp = temp

local function safe(fn, ...)
    if type(fn) ~= "function" then return end
    task.spawn(function(...)
        local ok, err = pcall(fn, ...)
        if not ok then warn("[example] callback error: " .. tostring(err)) end
    end, ...)
end

local Motion = { Fast = 0.12, Base = 0.2, Slow = 0.32 }

local function tween(inst, props, t, style, dir)
    if not Library.Animations or t == 0 then
        for k, v in pairs(props) do inst[k] = v end
        return nil
    end
    local tw = TweenService:Create(inst, TweenInfo.new(t or Motion.Base, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function after(t, fn)
    task.delay(Library.Animations and t or 0, fn)
end

local function new(class, props)
    local inst = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else inst[k] = v end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function frame(props)
    props.BorderSizePixel = 0
    if props.BackgroundColor3 == nil and props.BackgroundTransparency == nil then props.BackgroundTransparency = 1 end
    return new("Frame", props)
end

local Fonts

local function text(props)
    local class = props.Class or "TextLabel"
    props.Class = nil
    local base = {
        BackgroundTransparency = 1, BorderSizePixel = 0,
        FontFace = Fonts.Medium, TextSize = Library.TextSize, TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
    }
    if class == "TextButton" then base.AutoButtonColor = false end
    if class == "TextBox" then base.ClearTextOnFocus = false end
    if props.BackgroundColor3 ~= nil and props.BackgroundTransparency == nil then base.BackgroundTransparency = 0 end
    for k, v in pairs(props) do base[k] = v end
    return new(class, base)
end

local function button(props)
    props.Class = "TextButton"
    if props.Text == nil then props.Text = "" end
    return text(props)
end

local function corner(inst, r)
    return new("UICorner", { CornerRadius = typeof(r) == "UDim" and r or UDim.new(0, r or 6), Parent = inst })
end

local FULL = UDim.new(1, 0)

local function stroke(inst, key, transparency, thickness)
    local s = new("UIStroke", {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Transparency = transparency or 0, Thickness = thickness or 1, Parent = inst,
    })
    paint(s, "Color", key or "Line")
    return s
end

local function pad(inst, l, t, r, b)
    return new("UIPadding", {
        PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or 0),
        PaddingRight = UDim.new(0, r or l or 0), PaddingBottom = UDim.new(0, b or t or 0), Parent = inst,
    })
end

local function list(inst, horizontal, gap, halign, valign)
    return new("UIListLayout", {
        FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
        Padding = UDim.new(0, gap or 0), SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
        VerticalAlignment = valign or Enum.VerticalAlignment.Top, Parent = inst,
    })
end

local function args(flag, opts)
    if type(flag) == "table" then return flag.Flag, flag end
    return flag, opts or {}
end

local function isClick(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function pointer(input)
    if input and input.UserInputType == Enum.UserInputType.Touch then
        return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
    end
    return UserInputService:GetMouseLocation()
end

local function inside(obj, p)
    if not obj or not obj.Parent or not obj.Visible then return false end
    local a, s = obj.AbsolutePosition, obj.AbsoluteSize
    return p.X >= a.X and p.Y >= a.Y and p.X <= a.X + s.X and p.Y <= a.Y + s.Y
end

local function trackDrag(onMove, onEnd)
    local move, stop
    move = connectTemp(UserInputService.InputChanged, function(i)
        if isMove(i) then onMove(pointer(i)) end
    end)
    stop = connectTemp(UserInputService.InputEnded, function(i)
        if isClick(i) then
            drop(move)
            drop(stop)
            if onEnd then onEnd() end
        end
    end)
end

local function draggable(handle, target, onDone)
    handle.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local start, from = pointer(input), target.Position
        trackDrag(function(p)
            local d = (p - start) / Library.Scale
            target.Position = UDim2.new(from.X.Scale, from.X.Offset + d.X, from.Y.Scale, from.Y.Offset + d.Y)
        end, onDone)
    end)
end

local function round(v, step)
    if not step or step <= 0 then return v end
    return math.floor(v / step + 0.5) * step
end

local function decimals(step)
    local s = tostring(step)
    local dot = s:find("%.")
    return dot and (#s - dot) or 0
end

local function hex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function fromHex(s)
    s = tostring(s):gsub("#", "")
    if #s ~= 6 then return nil end
    local r, g, b = tonumber(s:sub(1, 2), 16), tonumber(s:sub(3, 4), 16), tonumber(s:sub(5, 6), 16)
    if not (r and g and b) then return nil end
    return rgb(r, g, b)
end

-- files
local canFile = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function ensureFolder(path)
    if not (canFile and isfolder and makefolder) then return end
    local built = ""
    for part in path:gmatch("[^/]+") do
        built = built == "" and part or (built .. "/" .. part)
        if not isfolder(built) then pcall(makefolder, built) end
    end
end

local function readJson(path)
    if not canFile or not isfile(path) then return nil end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    return ok and data or nil
end

local function writeJson(path, data)
    if not canFile then return false end
    ensureFolder(path:match("^(.*)/[^/]+$") or "")
    return (pcall(function() writefile(path, HttpService:JSONEncode(data)) end))
end

-- fonts
local BUILDER = "rbxasset://fonts/families/BuilderSans.json"

local function fontFamily()
    if type(env.ExampleFont) == "string" then return env.ExampleFont, true end
    if not (canFile and getcustomasset) then return BUILDER, false end
    local ok, family = pcall(function()
        local dir = Library.Folder .. "/fonts"
        local faces = {}
        for _, weight in ipairs({ 400, 500, 600, 700 }) do
            local file = dir .. "/Inter-" .. weight .. ".ttf"
            if isfile(file) then
                table.insert(faces, { name = "w" .. weight, weight = weight, style = "normal", assetId = getcustomasset(file) })
            end
        end
        if #faces == 0 then return nil end
        local json = dir .. "/inter.json"
        writefile(json, HttpService:JSONEncode({ name = "Inter", faces = faces }))
        return getcustomasset(json)
    end)
    if ok and family then return family, true end
    return BUILDER, false
end

local family, custom = fontFamily()
Fonts = {
    Regular  = Font.new(family, Enum.FontWeight.Regular),
    Medium   = Font.new(family, Enum.FontWeight.Medium),
    Semibold = Font.new(family, Enum.FontWeight.SemiBold),
    Bold     = Font.new(family, Enum.FontWeight.Bold),
}
Library.Fonts = Fonts
Library.TextSize = custom and 13 or 14
local TS = Library.TextSize

local measured = {}
local function measure(str, size, font, width)
    font = font or Fonts.Medium
    width = width or 1e4
    local key = str .. "|" .. size .. "|" .. font.Weight.Name .. "|" .. width
    if measured[key] then return measured[key] end
    local ok, v = pcall(function()
        local p = Instance.new("GetTextBoundsParams")
        p.Text, p.Size, p.Font, p.Width = str, size, font, width
        return TextService:GetTextBoundsAsync(p)
    end)
    if not ok then v = TextService:GetTextSize(str, size, Enum.Font.GothamMedium, Vector2.new(width, 1e4)) end
    measured[key] = v
    return v
end

-- screen guis
local function makeGui(name, order)
    local gui = new("ScreenGui", {
        Name = name, ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = order,
    })
    if syn and syn.protect_gui then pcall(syn.protect_gui, gui) end
    local ok = pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
    if not ok or not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
    return gui
end

local MainGui = makeGui("example", 9000)
local TopGui = makeGui("example.top", 9001)
local MainScale = new("UIScale", { Parent = MainGui })
local TopScale = new("UIScale", { Parent = TopGui })
Library.Gui, Library.TopGui = MainGui, TopGui

local function toUnits(gui, p)
    return (p - gui.AbsolutePosition) / Library.Scale
end

local function viewUnits(gui)
    return gui.AbsoluteSize / Library.Scale
end

function Library:SetScale(s)
    s = math.clamp(tonumber(s) or 1, 0.5, 2)
    self.Scale = s
    MainScale.Scale, TopScale.Scale = s, s
end

-- popups
local Popups = {}

local function closePopup(entry)
    if not entry then return end
    for i = #Popups, 1, -1 do
        if Popups[i] == entry then table.remove(Popups, i) break end
    end
    if entry.onClose then pcall(entry.onClose) end
end

local function closeAllPopups()
    for i = #Popups, 1, -1 do closePopup(Popups[i]) end
end

local function openPopup(frameObj, anchor, onClose)
    local entry = { frame = frameObj, anchor = anchor, onClose = onClose }
    table.insert(Popups, entry)
    return entry
end

local function placePopup(pop, anchor, w, h, gap, alignRight)
    gap = gap or 6
    local a = toUnits(TopGui, anchor.AbsolutePosition)
    local as = anchor.AbsoluteSize / Library.Scale
    local view = viewUnits(TopGui)
    local x = alignRight and (a.X + as.X - w) or a.X
    local y = a.Y + as.Y + gap
    if y + h > view.Y - 8 then y = a.Y - gap - h end
    x = math.max(8, math.min(x, view.X - w - 8))
    y = math.max(8, math.min(y, view.Y - h - 8))
    pop.Position = UDim2.fromOffset(x, y)
end

local function popupShell(w)
    local pop = frame({
        Size = UDim2.fromOffset(w, 0), BackgroundColor3 = Theme.Panel, ClipsDescendants = true,
        ZIndex = 50, Parent = TopGui,
    })
    paint(pop, "BackgroundColor3", "Panel")
    corner(pop, 8)
    stroke(pop, "LineHi")
    return pop
end

-- tooltip
local Tip = frame({
    AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = Theme.Field, Visible = false,
    ZIndex = 200, Parent = TopGui,
})
paint(Tip, "BackgroundColor3", "Field")
corner(Tip, 6)
stroke(Tip, "LineHi")
pad(Tip, 8, 5, 8, 5)
local TipText = text({
    AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextSize = TS - 1,
    FontFace = Fonts.Regular, TextWrapped = true, ZIndex = 201, Parent = Tip,
})
paint(TipText, "TextColor3", "Sub")
new("UISizeConstraint", { MaxSize = Vector2.new(260, 400), Parent = TipText })

local tipOwner, tipFollow

local function hideTip(owner)
    if owner and tipOwner ~= owner then return end
    tipOwner = nil
    Tip.Visible = false
    drop(tipFollow)
    tipFollow = nil
end

local function attachTip(obj, content, side)
    local token = 0
    obj.MouseEnter:Connect(function()
        token += 1
        local mine = token
        task.delay(side and 0.25 or 0.45, function()
            if mine ~= token or Library.Unloaded then return end
            local str = type(content) == "function" and content() or content
            if not str or str == "" then return end
            tipOwner = obj
            TipText.Text = str
            Tip.Visible = true
            drop(tipFollow)
            tipFollow = nil
            if side == "below" then
                local function place()
                    local a = toUnits(TopGui, obj.AbsolutePosition)
                    local s = obj.AbsoluteSize / Library.Scale
                    local tw = Tip.AbsoluteSize.X / Library.Scale
                    Tip.Position = UDim2.fromOffset(a.X + s.X / 2 - tw / 2, a.Y + s.Y + 8)
                end
                place()
                task.defer(place)
            else
                tipFollow = connectTemp(RunService.RenderStepped, function()
                    local p = toUnits(TopGui, UserInputService:GetMouseLocation())
                    Tip.Position = UDim2.fromOffset(p.X + 14, p.Y + 18)
                end)
            end
        end)
    end)
    obj.MouseLeave:Connect(function()
        token += 1
        hideTip(obj)
    end)
end

-- icons
local iconParts = setmetatable({}, { __mode = "k" })

local Shape = {}
function Shape.bar(x1, y1, x2, y2) return { "bar", x1, y1, x2, y2 } end
function Shape.poly(...)
    local p, out = { ... }, {}
    for i = 1, #p - 3, 2 do table.insert(out, Shape.bar(p[i], p[i + 1], p[i + 2], p[i + 3])) end
    return out
end
function Shape.ring(cx, cy, r) return { "ring", cx, cy, r } end
function Shape.arc(cx, cy, r, rot) return { "arc", cx, cy, r, rot } end
function Shape.dot(cx, cy, r) return { "dot", cx, cy, r } end
function Shape.box(x, y, w, h, rad) return { "box", x, y, w, h, rad or 2 } end
function Shape.fill(x, y, w, h, rad) return { "fill", x, y, w, h, rad or 1.5 } end
function Shape.rays(cx, cy, r1, r2, n, off)
    local out = {}
    for i = 0, n - 1 do
        local a = math.rad((off or 0) + i * 360 / n)
        table.insert(out, Shape.bar(cx + math.cos(a) * r1, cy + math.sin(a) * r1, cx + math.cos(a) * r2, cy + math.sin(a) * r2))
    end
    return out
end
function Shape.icon(...)
    local out = {}
    for _, s in ipairs({ ... }) do
        if type(s[1]) == "string" then
            table.insert(out, s)
        else
            for _, x in ipairs(s) do table.insert(out, x) end
        end
    end
    return out
end

local Icons
do
    local B, P, R, A, D, O, F, RAYS, I = Shape.bar, Shape.poly, Shape.ring, Shape.arc, Shape.dot, Shape.box, Shape.fill, Shape.rays, Shape.icon
    Icons = {
        crosshair = I(R(8, 8, 5.5), B(8, 1.5, 8, 4.5), B(8, 11.5, 8, 14.5), B(1.5, 8, 4.5, 8), B(11.5, 8, 14.5, 8)),
        target    = I(R(8, 8, 6), R(8, 8, 2.5)),
        eye       = I(O(1.5, 4, 13, 8, 4), D(8, 8, 2)),
        layers    = I(P(8, 2, 14.5, 5.5, 8, 9, 1.5, 5.5, 8, 2), P(1.5, 9.5, 8, 13, 14.5, 9.5)),
        gear      = I(R(8, 8, 2.25), R(8, 8, 5), RAYS(8, 8, 5.5, 7, 8, 0)),
        sun       = I(R(8, 8, 3), RAYS(8, 8, 5.5, 7, 8, 0)),
        search    = I(R(7, 7, 4.5), B(10.5, 10.5, 14, 14)),
        x         = I(B(4, 4, 12, 12), B(12, 4, 4, 12)),
        check     = I(P(3, 8.5, 6.5, 12, 13, 4.5)),
        down      = I(P(4, 6, 8, 10, 12, 6)),
        up        = I(P(4, 10, 8, 6, 12, 10)),
        right     = I(P(6, 4, 10, 8, 6, 12)),
        left      = I(P(10, 4, 6, 8, 10, 12)),
        plus      = I(B(8, 3, 8, 13), B(3, 8, 13, 8)),
        minus     = I(B(3.5, 8, 12.5, 8)),
        info      = I(R(8, 8, 6.5), B(8, 7.5, 8, 11), D(8, 4.8, 1.1)),
        success   = I(R(8, 8, 6.5), P(5.3, 8.2, 7.2, 10, 10.8, 6.2)),
        warn      = I(P(8, 2, 14.5, 13.5, 1.5, 13.5, 8, 2), B(8, 6.5, 8, 9), D(8, 11.3, 1.1)),
        error     = I(R(8, 8, 6.5), B(5.8, 5.8, 10.2, 10.2), B(10.2, 5.8, 5.8, 10.2)),
        bell      = I(A(8, 7.5, 4.5, 90), B(3.5, 7.5, 3.5, 11.5), B(12.5, 7.5, 12.5, 11.5), B(2, 11.5, 14, 11.5), D(8, 14, 1.2)),
        copy      = I(O(5, 5, 9.5, 9.5, 2), P(2.5, 11, 2.5, 2.5, 11, 2.5)),
        refresh   = I(A(8, 8.5, 5.5, 225), A(8, 8.5, 5.5, 315), P(12.4, 1.8, 11.9, 4.6, 9.1, 4.9)),
        user      = I(R(8, 5.5, 3), A(8, 15, 5.5, 90)),
        folder    = I(P(1.5, 4, 6, 4, 7.5, 5.5, 14.5, 5.5, 14.5, 13, 1.5, 13, 1.5, 4)),
        save      = I(O(2, 2, 12, 12, 2), P(5, 2.5, 5, 5.5, 10.5, 5.5, 10.5, 2.5), F(5, 9, 6, 3.5, 1)),
        trash     = I(B(2.5, 4, 13.5, 4), B(6.5, 2, 9.5, 2), P(4, 4, 4.8, 14, 11.2, 14, 12, 4)),
        keyboard  = I(O(1, 3.5, 14, 9, 2), D(4.5, 6.5, 1), D(8, 6.5, 1), D(11.5, 6.5, 1), B(5, 9.8, 11, 9.8)),
        palette   = I(R(8, 8, 6.5), D(5.2, 6.5, 1.1), D(8, 4.6, 1.1), D(10.8, 6.5, 1.1), D(10, 10.2, 1.4)),
        sliders   = I(B(2, 5, 14, 5), B(2, 11, 14, 11), D(10.5, 5, 2.2), D(5.5, 11, 2.2)),
        power     = I(A(8, 8.5, 5.5, 225), A(8, 8.5, 5.5, 315), B(8, 1.5, 8, 7)),
        home      = I(P(1.5, 7.5, 8, 2, 14.5, 7.5), P(3.5, 6, 3.5, 14, 12.5, 14, 12.5, 6)),
        globe     = I(R(8, 8, 6.5), B(1.5, 8, 14.5, 8), O(5, 1.5, 6, 13, 3)),
        sparkle   = I(P(8, 1.5, 9.5, 6.5, 14.5, 8, 9.5, 9.5, 8, 14.5, 6.5, 9.5, 1.5, 8, 6.5, 6.5, 8, 1.5)),
        shield    = I(P(8, 1.5, 13.5, 3.5, 13.5, 8, 8, 14.5, 2.5, 8, 2.5, 3.5, 8, 1.5)),
        grid      = I(F(2, 2, 5, 5, 1.5), F(9, 2, 5, 5, 1.5), F(2, 9, 5, 5, 1.5), F(9, 9, 5, 5, 1.5)),
        play      = I(P(5, 3, 12.5, 8, 5, 13, 5, 3)),
        pause     = I(B(5.5, 3.5, 5.5, 12.5), B(10.5, 3.5, 10.5, 12.5)),
        link      = I(R(5.5, 10.5, 3.5), R(10.5, 5.5, 3.5)),
        dot       = I(D(8, 8, 3)),
        list      = I(B(6, 4, 14, 4), B(6, 8, 14, 8), B(6, 12, 14, 12), D(2.5, 4, 1.2), D(2.5, 8, 1.2), D(2.5, 12, 1.2)),
        download  = I(B(8, 2, 8, 10), P(4.5, 7, 8, 10.5, 11.5, 7), B(2.5, 14, 13.5, 14)),
        upload    = I(B(8, 11, 8, 3), P(4.5, 6, 8, 2.5, 11.5, 6), B(2.5, 14, 13.5, 14)),
        bolt      = I(P(9.5, 1.5, 3.5, 9, 8, 9, 6.5, 14.5, 12.5, 7, 8, 7, 9.5, 1.5)),
        music     = I(P(6, 12, 6, 3, 13, 1.8, 13, 10.5), D(4.3, 12.2, 2), D(11.3, 10.7, 2)),
        clock     = I(R(8, 8, 6.5), P(8, 4.5, 8, 8, 10.5, 9.5)),
    }
    Icons.settings = Icons.gear
    Icons.combat   = Icons.crosshair
    Icons.visuals  = Icons.eye
    Icons.world    = Icons.globe
    Icons.misc     = Icons.layers
    Icons.users    = Icons.user
    Icons.command  = Icons.keyboard
end
Library.Icons = Icons

local HALF = NumberSequence.new({
    NumberSequenceKeypoint.new(0, 0),
    NumberSequenceKeypoint.new(0.5, 0),
    NumberSequenceKeypoint.new(0.501, 1),
    NumberSequenceKeypoint.new(1, 1),
})

local function drawShape(holder, s, u, w, color, z, parts)
    local kind = s[1]
    if kind == "bar" then
        local x1, y1, x2, y2 = s[2] * u, s[3] * u, s[4] * u, s[5] * u
        local dx, dy = x2 - x1, y2 - y1
        local f
        if math.abs(dx) < 0.01 then
            f = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x1, (y1 + y2) / 2), Size = UDim2.fromOffset(w, math.abs(dy) + w), BackgroundColor3 = color, ZIndex = z, Parent = holder })
        elseif math.abs(dy) < 0.01 then
            f = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, y1), Size = UDim2.fromOffset(math.abs(dx) + w, w), BackgroundColor3 = color, ZIndex = z, Parent = holder })
        else
            f = frame({
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
                Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + w, w), Rotation = math.deg(math.atan2(dy, dx)),
                BackgroundColor3 = color, ZIndex = z, Parent = holder,
            })
        end
        corner(f, FULL)
        table.insert(parts, { f, "BackgroundColor3" })
    elseif kind == "ring" or kind == "arc" then
        local d = s[4] * 2 * u - w
        local f = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(s[2] * u, s[3] * u), Size = UDim2.fromOffset(d, d), ZIndex = z, Parent = holder })
        corner(f, FULL)
        local st = new("UIStroke", { Thickness = w, Color = color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
        if kind == "arc" then new("UIGradient", { Rotation = s[5], Transparency = HALF, Parent = st }) end
        table.insert(parts, { st, "Color" })
    elseif kind == "dot" then
        local d = s[4] * 2 * u
        local f = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(s[2] * u, s[3] * u), Size = UDim2.fromOffset(d, d), BackgroundColor3 = color, ZIndex = z, Parent = holder })
        corner(f, FULL)
        table.insert(parts, { f, "BackgroundColor3" })
    elseif kind == "box" then
        local f = frame({ Position = UDim2.fromOffset(s[2] * u + w / 2, s[3] * u + w / 2), Size = UDim2.fromOffset(s[4] * u - w, s[5] * u - w), ZIndex = z, Parent = holder })
        corner(f, math.max(0, s[6] * u - w / 2))
        local st = new("UIStroke", { Thickness = w, Color = color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
        table.insert(parts, { st, "Color" })
    elseif kind == "fill" then
        local f = frame({ Position = UDim2.fromOffset(s[2] * u, s[3] * u), Size = UDim2.fromOffset(s[4] * u, s[5] * u), BackgroundColor3 = color, ZIndex = z, Parent = holder })
        corner(f, s[6] * u)
        table.insert(parts, { f, "BackgroundColor3" })
    end
end

local function drawIcon(name, size, color, parent, z)
    size = size or 16
    z = z or 1
    local holder = frame({ Size = UDim2.fromOffset(size, size), ZIndex = z, Parent = parent })
    local parts = {}
    iconParts[holder] = parts
    if type(name) == "string" and (name:find("^rbx") or name:find("^http")) then
        local thumb = name:find("thumb") ~= nil
        local img = new("ImageLabel", {
            BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = name,
            ImageColor3 = thumb and Color3.new(1, 1, 1) or color, ZIndex = z, Parent = holder,
        })
        if not thumb then table.insert(parts, { img, "ImageColor3" }) end
        return holder
    end
    local def = Icons[name] or Icons.dot
    local u = size / 16
    local w = size < 13 and 1.5 or 2
    for _, s in ipairs(def) do drawShape(holder, s, u, w, color, z, parts) end
    return holder
end

local function iconColor(holder, color, t)
    local parts = iconParts[holder]
    if not parts then return end
    for _, p in ipairs(parts) do
        if t and t > 0 then tween(p[1], { [p[2]] = color }, t) else p[1][p[2]] = color end
    end
end

local function themedIcon(name, size, key, parent, z)
    local h = drawIcon(name, size, Theme[key], parent, z)
    for _, p in ipairs(iconParts[h]) do paint(p[1], p[2], key) end
    return h
end

-- window
local Window, Page, Tab, Container, Element = {}, {}, {}, {}, {}
Window.__index = Window
Page.__index = Page
Tab.__index = Tab
Container.__index = Container
Element.__index = Element

local BAR, SIDE, GAP, ITEM_H = 48, 172, 14, 30
local Search

local function line(parent, key, props)
    props.BackgroundColor3 = Theme[key]
    props.Parent = parent
    local f = frame(props)
    paint(f, "BackgroundColor3", key)
    return f
end

local function iconButton(parent, name, order)
    local b = button({ Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Theme.Field, BackgroundTransparency = 1, LayoutOrder = order or 0, Parent = parent })
    paint(b, "BackgroundColor3", "Field")
    corner(b, 7)
    local ic = drawIcon(name, 16, Theme.Sub, b)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    local state = { hover = false, active = false }
    local function refresh(t)
        t = t or Motion.Fast
        tween(b, { BackgroundTransparency = state.active and 0 or (state.hover and 0.4 or 1) }, t)
        iconColor(ic, state.active and Theme.Accent or (state.hover and Theme.Text or Theme.Sub), t)
    end
    b.MouseEnter:Connect(function() state.hover = true refresh() end)
    b.MouseLeave:Connect(function() state.hover = false refresh() end)
    Library:OnTheme(function() refresh(0) end)
    return b, ic, function(active) state.active = active refresh() end
end

function Library:CreateWindow(o)
    o = o or {}
    local size = o.Size or Vector2.new(780, 520)
    local w = setmetatable({
        Pages = {}, Title = o.Title or "example", User = o.User or LocalPlayer.DisplayName,
        Visible = true, MinSize = o.MinSize or Vector2.new(660, 420), _noDrag = {}, _navW = 0,
    }, Window)
    table.insert(Library.Windows, w)

    local root = new("CanvasGroup", {
        Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = Theme.Bg, BorderSizePixel = 0, Parent = MainGui,
    })
    paint(root, "BackgroundColor3", "Bg")
    corner(root, 10)
    w.Root = root
    w.Pop = new("UIScale", { Parent = root })

    local edge = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), ZIndex = 30, Parent = root })
    corner(edge, 9)
    stroke(edge, "LineHi")

    -- top bar
    local top = frame({ Size = UDim2.new(1, 0, 0, BAR), BackgroundColor3 = Theme.Bar, Parent = root })
    paint(top, "BackgroundColor3", "Bar")
    w.Top = top
    line(top, "Line", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), ZIndex = 4 })

    local logo = frame({ Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Theme.Accent, Parent = top })
    paint(logo, "BackgroundColor3", "Accent")
    corner(logo, 7)
    if o.Logo then
        local ic = themedIcon(o.Logo, 14, "OnAccent", logo)
        ic.AnchorPoint = Vector2.new(0.5, 0.5)
        ic.Position = UDim2.fromScale(0.5, 0.5)
    else
        local g = text({ Size = UDim2.fromScale(1, 1), Text = w.Title:sub(1, 1):lower(), FontFace = Fonts.Bold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, Parent = logo })
        paint(g, "TextColor3", "OnAccent")
    end

    local tw = measure(w.Title, TS + 1, Fonts.Semibold).X
    local title = text({ Position = UDim2.fromOffset(50, 0), Size = UDim2.new(0, tw + 4, 1, 0), Text = w.Title, FontFace = Fonts.Semibold, TextSize = TS + 1, Parent = top })
    paint(title, "TextColor3", "Text")
    if o.Subtitle then
        local sw = measure(o.Subtitle, TS - 3, Fonts.Semibold).X
        local chip = text({
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 50 + tw + 8, 0.5, 0), Size = UDim2.fromOffset(sw + 12, 18),
            BackgroundColor3 = Theme.Field, Text = o.Subtitle, FontFace = Fonts.Semibold, TextSize = TS - 3,
            TextXAlignment = Enum.TextXAlignment.Center, Parent = top,
        })
        paint(chip, "BackgroundColor3", "Field")
        paint(chip, "TextColor3", "Sub")
        corner(chip, 5)
    end

    local nav = frame({ Position = UDim2.fromOffset(SIDE + 4, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = top })
    list(nav, true, 0, nil, Enum.VerticalAlignment.Center)
    w.Nav = nav
    table.insert(w._noDrag, nav)

    local ind = frame({ Position = UDim2.new(0, SIDE + 16, 1, -2), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 1, ZIndex = 5, Parent = top })
    paint(ind, "BackgroundColor3", "Accent")
    corner(ind, FULL)
    w.Indicator = ind

    local tools = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = top })
    list(tools, true, 4, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    w.Tools = tools
    table.insert(w._noDrag, tools)

    local sb = frame({ Size = UDim2.fromOffset(184, 30), BackgroundColor3 = Theme.Field, LayoutOrder = 1, Parent = tools })
    paint(sb, "BackgroundColor3", "Field")
    corner(sb, 7)
    local sIcon = drawIcon("search", 14, Theme.Dim, sb)
    sIcon.Position = UDim2.new(0, 10, 0.5, -7)
    local box = text({
        Class = "TextBox", Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -86, 1, 0), Text = "", PlaceholderText = "Search",
        FontFace = Fonts.Regular, TextSize = TS - 1, ClipsDescendants = true, Parent = sb,
    })
    paint(box, "TextColor3", "Text")
    paint(box, "PlaceholderColor3", "Dim")
    local hint = text({
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(44, 18),
        BackgroundColor3 = Theme.Bar, Text = "ctrl k", TextSize = TS - 3, TextXAlignment = Enum.TextXAlignment.Center, Parent = sb,
    })
    paint(hint, "BackgroundColor3", "Bar")
    paint(hint, "TextColor3", "Dim")
    corner(hint, 5)
    w.SearchBox, w.SearchShell, w.SearchIcon = box, sb, sIcon
    frame({ Size = UDim2.fromOffset(4, 1), LayoutOrder = 2, Parent = tools })

    local hide = iconButton(tools, "minus", 1000)
    attachTip(hide, "Hide", "below")
    hide.MouseButton1Click:Connect(function()
        Library:Toggle(false)
        Library:Notify({ Title = "menu hidden", Text = "press " .. Library:_keyName(Library.MenuKey) .. " to bring it back", Icon = "keyboard" })
    end)

    -- body
    local body = frame({ Position = UDim2.fromOffset(0, BAR), Size = UDim2.new(1, 0, 1, -BAR), Parent = root })
    local side = frame({ Size = UDim2.new(0, SIDE, 1, 0), BackgroundColor3 = Theme.Bar, Parent = body })
    paint(side, "BackgroundColor3", "Bar")
    w.Side = side
    line(root, "Line", { Position = UDim2.fromOffset(SIDE, 0), Size = UDim2.new(0, 1, 1, 0), ZIndex = 4 })

    local content = frame({ Position = UDim2.fromOffset(SIDE + 1, 0), Size = UDim2.new(1, -SIDE - 1, 1, 0), ClipsDescendants = true, Parent = body })
    w.Content = content
    local cover = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Bg, BackgroundTransparency = 1, ZIndex = 10, Parent = content })
    paint(cover, "BackgroundColor3", "Bg")
    w.Cover = cover

    -- user
    local me = frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 58), Parent = side })
    line(me, "Line", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 1) })
    local av = new("ImageLabel", {
        Position = UDim2.fromOffset(14, 15), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Theme.Field, BorderSizePixel = 0,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", Parent = me,
    })
    paint(av, "BackgroundColor3", "Field")
    corner(av, FULL)
    local online = frame({ Position = UDim2.fromOffset(33, 34), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Theme.Good, ZIndex = 2, Parent = me })
    paint(online, "BackgroundColor3", "Good")
    corner(online, FULL)
    stroke(online, "Bar", 0, 2)
    local uname = text({
        Position = UDim2.fromOffset(50, 14), Size = UDim2.new(1, -60, 0, 16), Text = w.User, FontFace = Fonts.Semibold,
        TextSize = TS - 1, TextTruncate = Enum.TextTruncate.AtEnd, Parent = me,
    })
    paint(uname, "TextColor3", "Text")
    local usub = text({ Position = UDim2.fromOffset(50, 30), Size = UDim2.new(1, -60, 0, 14), Text = "v" .. Library.Version, FontFace = Fonts.Regular, TextSize = TS - 2, Parent = me })
    paint(usub, "TextColor3", "Dim")
    w._userLabel = uname

    -- resize
    local grip = button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(14, 14), ZIndex = 31, Parent = root })
    for _, p in ipairs({ { 11, 5 }, { 11, 11 }, { 5, 11 }, { 8, 8 } }) do
        line(grip, "Dim", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(2, 2), ZIndex = 31 })
    end
    grip.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local start, pos = pointer(input), root.Position
        local from = Vector2.new(root.Size.X.Offset, root.Size.Y.Offset)
        trackDrag(function(p)
            local d = (p - start) / Library.Scale
            local view = viewUnits(MainGui)
            local nw = math.max(w.MinSize.X, math.min(from.X + d.X, view.X - 20))
            local nh = math.max(w.MinSize.Y, math.min(from.Y + d.Y, view.Y - 20))
            root.Size = UDim2.fromOffset(nw, nh)
            root.Position = UDim2.new(pos.X.Scale, pos.X.Offset + (nw - from.X) / 2, pos.Y.Scale, pos.Y.Offset + (nh - from.Y) / 2)
        end)
    end)

    -- drag
    top.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local p = pointer(input)
        for _, g in ipairs(w._noDrag) do
            if inside(g, p) then return end
        end
        local from = root.Position
        trackDrag(function(q)
            local d = (q - p) / Library.Scale
            root.Position = UDim2.new(from.X.Scale, from.X.Offset + d.X, from.Y.Scale, from.Y.Offset + d.Y)
        end)
    end)

    Library:OnTheme(function()
        for _, pg in ipairs(w.Pages) do
            pg:_paint(w.CurrentPage == pg)
            for _, t in ipairs(pg.Tabs) do t:_paint(pg.CurrentTab == t) end
        end
    end)

    if Search then Search.Attach(w) end
    root.Visible = false
    w.Visible = false
    w:SetVisible(true)
    return w
end

function Window:SetVisible(v)
    v = v and true or false
    self.Visible = v
    self._vt = (self._vt or 0) + 1
    local token = self._vt
    local root = self.Root
    if v then
        if not root.Visible and Library.Animations then
            root.GroupTransparency = 1
            self.Pop.Scale = 0.96
        end
        root.Visible = true
        tween(root, { GroupTransparency = 0 }, Motion.Base)
        tween(self.Pop, { Scale = 1 }, Motion.Slow)
    else
        closeAllPopups()
        hideTip()
        if Search then Search.Close() end
        tween(root, { GroupTransparency = 1 }, Motion.Fast)
        tween(self.Pop, { Scale = 0.97 }, Motion.Base)
        after(Motion.Fast, function()
            if self._vt == token then root.Visible = false end
        end)
    end
end

function Window:Center()
    self.Root.Position = UDim2.fromScale(0.5, 0.5)
end

function Window:SetUser(name)
    self.User = name
    self._userLabel.Text = name
end

function Library:Toggle(v)
    for _, w in ipairs(self.Windows) do
        if v == nil then w:SetVisible(not w.Visible) else w:SetVisible(v) end
    end
end

-- pages
function Window:AddPage(o)
    o = type(o) == "string" and { Name = o } or o or {}
    local p = setmetatable({
        Window = self, Name = o.Name or "Page", Icon = o.Icon or "dot", Description = o.Description,
        Bottom = o.Bottom, Tabs = {},
    }, Page)
    table.insert(self.Pages, p)

    if p.Bottom then
        local b, _, setActive = iconButton(self.Tools, p.Icon, 10 + #self.Pages)
        attachTip(b, p.Name, "below")
        p.Button, p._setActive = b, setActive
        b.MouseButton1Click:Connect(function() self:SelectPage(p) end)
    else
        local tw = measure(p.Name, TS - 1, Fonts.Medium).X
        local bw = math.ceil(tw) + 50
        local b = button({ Size = UDim2.new(0, bw, 1, 0), LayoutOrder = #self.Pages, Parent = self.Nav })
        local ic = drawIcon(p.Icon, 16, Theme.Dim, b)
        ic.Position = UDim2.new(0, 14, 0.5, -8)
        local lbl = text({ Position = UDim2.fromOffset(37, 0), Size = UDim2.new(0, tw + 4, 1, 0), Text = p.Name, TextSize = TS - 1, TextColor3 = Theme.Sub, Parent = b })
        p.Button, p._icon, p._label = b, ic, lbl
        p._navX, p._navW = self._navW, bw
        self._navW += bw
        b.MouseEnter:Connect(function()
            if self.CurrentPage == p then return end
            tween(lbl, { TextColor3 = Theme.Text }, Motion.Fast)
            iconColor(ic, Theme.Sub, Motion.Fast)
        end)
        b.MouseLeave:Connect(function()
            if self.CurrentPage ~= p then p:_paint(false) end
        end)
        b.MouseButton1Click:Connect(function() self:SelectPage(p) end)
    end

    local sf = frame({ Size = UDim2.new(1, 0, 1, -58), Visible = false, Parent = self.Side })
    pad(sf, 10, 18, 10, 10)
    list(sf, false, 0)
    local nm = text({ Size = UDim2.new(1, 0, 0, 20), Text = p.Name, FontFace = Fonts.Semibold, TextSize = TS + 3, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 1, Parent = sf })
    pad(nm, 8, 0, 0, 0)
    paint(nm, "TextColor3", "Text")
    if p.Description then
        local d = text({
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = p.Description,
            FontFace = Fonts.Regular, TextSize = TS - 2, LayoutOrder = 2, Parent = sf,
        })
        pad(d, 8, 3, 4, 0)
        paint(d, "TextColor3", "Dim")
    end
    frame({ Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 3, Parent = sf })
    local holder = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 4, Parent = sf })
    local hl = frame({ Size = UDim2.new(1, 0, 0, ITEM_H), BackgroundColor3 = Theme.Field, Visible = false, Parent = holder })
    paint(hl, "BackgroundColor3", "Field")
    corner(hl, 7)
    corner(line(hl, "Accent", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(3, 14) }), FULL)
    local items = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 2, Parent = holder })
    list(items, false, 2)
    p.SideFrame, p.Items, p.Highlight = sf, items, hl
    return p
end

function Page:_paint(active)
    if self.Bottom then self._setActive(active) return end
    tween(self._label, { TextColor3 = active and Theme.Text or Theme.Sub }, Motion.Base)
    iconColor(self._icon, active and Theme.Accent or Theme.Dim, Motion.Base)
end

function Window:_moveIndicator(instant)
    local p, ind = self.CurrentPage, self.Indicator
    if not p or p.Bottom then
        tween(ind, { BackgroundTransparency = 1 }, Motion.Fast)
        return
    end
    local target = {
        Position = UDim2.new(0, SIDE + 4 + p._navX + 12, 1, -2),
        Size = UDim2.fromOffset(p._navW - 24, 2),
        BackgroundTransparency = 0,
    }
    if instant or ind.BackgroundTransparency > 0.5 then
        ind.Position, ind.Size = target.Position, target.Size
        tween(ind, { BackgroundTransparency = 0 }, Motion.Base)
    else
        tween(ind, target, Motion.Slow)
    end
end

function Window:SelectPage(p)
    if type(p) == "string" then
        for _, x in ipairs(self.Pages) do
            if x.Name == p then p = x break end
        end
    end
    if type(p) ~= "table" or self.CurrentPage == p then return end
    local old = self.CurrentPage
    self.CurrentPage = p
    closeAllPopups()
    if old then
        old.SideFrame.Visible = false
        if old.CurrentTab then old.CurrentTab.Scroll.Visible = false end
    end
    for _, x in ipairs(self.Pages) do x:_paint(x == p) end
    p.SideFrame.Visible = true
    if Library.Animations and old then
        p.SideFrame.Position = UDim2.fromOffset(0, 6)
        tween(p.SideFrame, { Position = UDim2.fromOffset(0, 0) }, Motion.Slow)
    end
    if p.CurrentTab then
        p.CurrentTab:_show()
    elseif p.Tabs[1] then
        p:SelectTab(p.Tabs[1])
    end
    self:_moveIndicator(old == nil)
end

-- tabs
function Page:AddTab(name, o)
    if type(name) == "table" then o, name = name, name.Name end
    o = o or {}
    local w = self.Window
    local t = setmetatable({ Page = self, Window = w, Name = name or "General", Columns = {}, Est = {}, Cards = {} }, Tab)
    table.insert(self.Tabs, t)

    local b = button({ Size = UDim2.new(1, 0, 0, ITEM_H), LayoutOrder = #self.Tabs, Parent = self.Items })
    local lbl = text({
        Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -20, 1, 0), Text = t.Name, TextSize = TS - 1,
        TextColor3 = Theme.Sub, TextTruncate = Enum.TextTruncate.AtEnd, Parent = b,
    })
    t.Button, t._label = b, lbl
    b.MouseEnter:Connect(function()
        if self.CurrentTab ~= t then tween(lbl, { TextColor3 = Theme.Text }, Motion.Fast) end
    end)
    b.MouseLeave:Connect(function()
        if self.CurrentTab ~= t then tween(lbl, { TextColor3 = Theme.Sub }, Motion.Fast) end
    end)
    b.MouseButton1Click:Connect(function() self:SelectTab(t) end)

    local scroll = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
        ScrollBarThickness = 3, ScrollBarImageTransparency = 0.2, CanvasSize = UDim2.new(),
        ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
        TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png", BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
        Parent = w.Content,
    })
    paint(scroll, "ScrollBarImageColor3", "LineHi")
    local holder = frame({ Position = UDim2.fromOffset(16, 16), Size = UDim2.new(1, -32, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = scroll })
    function t._fitCanvas()
        local k = Library.Scale * w.Pop.Scale
        if k > 0 then scroll.CanvasSize = UDim2.fromOffset(0, holder.AbsoluteSize.Y / k + 32) end
    end
    holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(t._fitCanvas)
    local n = o.Columns or 2
    for i = 1, n do
        local col = frame({
            Position = UDim2.new((i - 1) / n, (i - 1) * GAP / n, 0, 0), Size = UDim2.new(1 / n, -GAP * (n - 1) / n, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, Parent = holder,
        })
        list(col, false, 18)
        t.Columns[i], t.Est[i] = col, 0
    end
    t.Scroll, t.Holder = scroll, holder

    table.insert(Library._search, { Text = t.Name, Path = self.Name, Window = w, Page = self, Tab = t })
    if not w.CurrentPage and not self.Bottom then
        w:SelectPage(self)
    elseif w.CurrentPage == self and not self.CurrentTab then
        self:SelectTab(t)
    end
    return t
end

function Tab:_paint(active)
    tween(self._label, { TextColor3 = active and Theme.Text or Theme.Sub }, Motion.Base)
end

function Tab:_show()
    local w = self.Window
    self.Scroll.Visible = true
    task.defer(self._fitCanvas)
    if Library.Animations then
        self.Holder.Position = UDim2.fromOffset(16, 26)
        tween(self.Holder, { Position = UDim2.fromOffset(16, 16) }, Motion.Slow)
        w.Cover.BackgroundTransparency = 0
        tween(w.Cover, { BackgroundTransparency = 1 }, Motion.Base + 0.06, Enum.EasingStyle.Sine)
    end
end

function Page:_moveHighlight(instant)
    local t = self.CurrentTab
    if not t then return end
    local idx = table.find(self.Tabs, t) or 1
    local pos = UDim2.fromOffset(0, (idx - 1) * (ITEM_H + 2))
    local hl = self.Highlight
    if instant or not hl.Visible then
        hl.Visible = true
        hl.Position = pos
    else
        tween(hl, { Position = pos }, Motion.Base)
    end
end

function Page:SelectTab(t)
    if type(t) == "string" then
        for _, x in ipairs(self.Tabs) do
            if x.Name == t then t = x break end
        end
    end
    if type(t) ~= "table" or self.CurrentTab == t then return end
    local old = self.CurrentTab
    self.CurrentTab = t
    closeAllPopups()
    for _, x in ipairs(self.Tabs) do x:_paint(x == t) end
    if self.Window.CurrentPage == self then
        if old then old.Scroll.Visible = false end
        t:_show()
    end
    self:_moveHighlight(old == nil)
end

function Page:AddCard(o)
    if not self._general then self._general = self:AddTab("General") end
    return self._general:AddCard(o)
end

-- groups
local function newContainer(info)
    return setmetatable({
        Tab = info.Tab, Window = info.Window, Title = info.Title or "", Column = info.Column,
        Rows = {}, Elements = {}, Enabled = true, Owner = info.Owner, JumpRow = info.JumpRow,
        _divs = {},
    }, Container)
end

function Tab:AddCard(o)
    o = type(o) == "string" and { Title = o } or o or {}
    local col = o.Side
    if not col or not self.Columns[col] then
        col = 1
        for i = 2, #self.Columns do
            if self.Est[i] < self.Est[col] then col = i end
        end
    end
    local c = newContainer({ Tab = self, Window = self.Window, Title = o.Title, Column = col })
    table.insert(self.Cards, c)

    local outer = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = #self.Cards, Parent = self.Columns[col] })
    list(outer, false, 8)
    c.Frame = outer

    local head = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = outer })
    pad(head, 4, 0, 4, 0)
    local cut = o.Toggle and -44 or 0
    local title = text({ Size = UDim2.new(1, cut, 0, 18), Text = c.Title, FontFace = Fonts.Semibold, TextSize = TS, TextTruncate = Enum.TextTruncate.AtEnd, Parent = head })
    paint(title, "TextColor3", "Text")
    if o.Description then
        local d = text({
            Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, cut, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, Text = o.Description, FontFace = Fonts.Regular, TextSize = TS - 2, Parent = head,
        })
        paint(d, "TextColor3", "Dim")
    end
    c._head, c._title = head, title

    local panel = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel, LayoutOrder = 2, Parent = outer })
    paint(panel, "BackgroundColor3", "Panel")
    corner(panel, 9)
    stroke(panel, "Line")
    list(panel, false, 0)
    pad(panel, 0, 3, 0, 3)
    c.Panel = panel

    self.Est[col] += 38 + (o.Description and 16 or 0)
    if o.Toggle then c:_switch(o) end
    return c
end
Tab.AddGroup = Tab.AddCard
Page.AddGroup = Page.AddCard

function Container:_row(h)
    local row = frame({ Size = UDim2.new(1, 0, 0, h or 36), LayoutOrder = #self.Rows + 1, Parent = self.Panel })
    local div = line(row, "Line", { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 1), Visible = #self.Rows > 0 })
    self._divs[row] = div
    table.insert(self.Rows, row)
    if self.Tab and self.Column then self.Tab.Est[self.Column] += (h ~= 0 and h or 40) end
    return row
end

function Container:_dividers()
    local first = true
    for _, row in ipairs(self.Rows) do
        if row.Visible then
            self._divs[row].Visible = not first
            first = false
        end
    end
end

function Container:SetVisible(v)
    if self.Frame then self.Frame.Visible = v and true or false end
end

function Container:_refreshAll()
    for _, e in ipairs(self.Elements) do e:_refresh() end
end

-- elements
local function element(c, kind, flag, o, row)
    local e = setmetatable({
        Type = kind, Flag = flag, Options = o, Container = c, Row = row, Text = o.Text,
        Disabled = o.Disabled or false, Visible = o.Visible ~= false, _changed = {},
    }, Element)
    table.insert(c.Elements, e)
    if row then
        local veil = button({ Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4), BackgroundColor3 = Theme.Panel, BackgroundTransparency = 1, Visible = false, ZIndex = 9, Parent = row })
        paint(veil, "BackgroundColor3", "Panel")
        corner(veil, 6)
        e.Veil = veil
        if o.Tooltip then attachTip(row, o.Tooltip) end
        if o.Visible == false then
            row.Visible = false
            c:_dividers()
        end
    end
    if o.Depends ~= nil then
        e.Depends = o.Depends
        if type(o.Depends) == "function" then
            table.insert(Library._depFns, e)
        else
            local key = type(o.Depends) == "table" and o.Depends[1] or o.Depends
            Library._deps[key] = Library._deps[key] or {}
            table.insert(Library._deps[key], e)
        end
    end
    if flag then
        if Library.Options[flag] then warn("[example] duplicate flag: " .. tostring(flag)) end
        Library.Options[flag] = e
    end
    if o.Text and row and not o.Hidden then Library:_register(e, o.Text) end
    return e
end

function Element:Get() return self.Value end

function Element:OnChanged(fn)
    table.insert(self._changed, fn)
    return self
end

function Element:_cbArgs() return self.Value end

function Element:_fire(silent)
    if self.Flag then Library.Flags[self.Flag] = self.Value end
    if not silent then
        safe(self.Options.Callback, self:_cbArgs())
        for _, fn in ipairs(self._changed) do safe(fn, self:_cbArgs()) end
    end
    if self.Flag then Library:_depsChanged(self.Flag) end
end

function Library:_depsChanged(flag)
    local deps = self._deps[flag]
    if deps then
        for _, e in ipairs(deps) do e:_refresh() end
    end
    for _, e in ipairs(self._depFns) do e:_refresh() end
end

function Element:_depOK()
    local d = self.Depends
    if d == nil then return true end
    if type(d) == "function" then
        local ok, r = pcall(d)
        return ok and r and true or false
    end
    if type(d) == "table" then
        local v = Library.Flags[d[1]]
        if type(v) == "table" then
            for _, x in ipairs(v) do
                if x == d[2] then return true end
            end
            return false
        end
        return v == d[2]
    end
    return Library.Flags[d] and true or false
end

function Element:_isEnabled()
    return not self.Disabled and self:_depOK() and self.Container.Enabled ~= false
end

function Element:_refresh(instant)
    local veil = self.Veil
    if not veil then return end
    self._vt = (self._vt or 0) + 1
    local tok = self._vt
    if self:_isEnabled() then
        if instant or not veil.Visible then
            veil.Visible = false
            veil.BackgroundTransparency = 1
            return
        end
        tween(veil, { BackgroundTransparency = 1 }, Motion.Base)
        after(Motion.Base, function()
            if self._vt == tok then veil.Visible = false end
        end)
    else
        veil.Visible = true
        if instant then veil.BackgroundTransparency = 0.35 else tween(veil, { BackgroundTransparency = 0.35 }, Motion.Base) end
    end
end

function Element:SetDisabled(v)
    self.Disabled = v and true or false
    self:_refresh()
end

function Element:SetVisible(v)
    self.Visible = v and true or false
    if self.Row then
        self.Row.Visible = self.Visible
        self.Container:_dividers()
    end
end

function Element:SetText(s)
    self.Text = s
    if self._label then self._label.Text = s end
end

function Element:_save() return self.Value end
function Element:_load(v) if self.Set then self:Set(v) end end

function Element:_nextOrder()
    self._addons = (self._addons or 0) + 1
    return self._addons
end

function Library:_register(e, str)
    local c = e.Container
    local tab = c.Tab
    local page = tab and tab.Page
    local path = (page and page.Name or "") .. "  /  " .. (tab and tab.Name or "") .. (c.Title ~= "" and ("  /  " .. c.Title) or "")
    table.insert(self._search, {
        Text = str, Path = path, Element = e, Window = c.Window, Page = page, Tab = tab, Row = c.JumpRow or e.Row,
    })
end

-- elements
local PADX = 12

local KEY_NAMES = {
    LeftShift = "lshift", RightShift = "rshift", LeftControl = "lctrl", RightControl = "rctrl",
    LeftAlt = "lalt", RightAlt = "ralt", Return = "enter", Backspace = "back", Escape = "esc",
    Space = "space", CapsLock = "caps", Tab = "tab", Delete = "del", Insert = "ins", Home = "home",
    End = "end", PageUp = "pgup", PageDown = "pgdn", MouseButton1 = "m1", MouseButton2 = "m2",
    MouseButton3 = "m3", Up = "up", Down = "down", Left = "left", Right = "right",
    One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
    Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'",
    Comma = ",", Period = ".", Slash = "/", BackSlash = "\\", Backquote = "`",
}

function Library:_keyName(k)
    if k == nil then return "none" end
    local n = typeof(k) == "EnumItem" and k.Name or tostring(k)
    return KEY_NAMES[n] or n:lower()
end

-- row parts
local function labelBlock(row, o, h)
    local lbl = text({ Position = UDim2.fromOffset(PADX, 0), Size = UDim2.new(1, -PADX * 2, 0, h), Text = o.Text or "", TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
    paint(lbl, "TextColor3", "Text")
    local desc
    if o.Description then
        lbl.Position = UDim2.fromOffset(PADX, math.floor(h / 2) - 16)
        lbl.Size = UDim2.new(1, -PADX * 2, 0, 16)
        desc = text({
            Position = UDim2.fromOffset(PADX, math.floor(h / 2) + 1), Size = UDim2.new(1, -PADX * 2, 0, 14), Text = o.Description,
            TextSize = TS - 2, FontFace = Fonts.Regular, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
        })
        paint(desc, "TextColor3", "Dim")
    end
    return lbl, desc
end

local function rightHolder(row)
    local r = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -PADX, 0.5, 0), Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = row })
    list(r, true, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    return r
end

local function fitLabel(lbl, desc, right)
    local function fit()
        local wd = right.AbsoluteSize.X / Library.Scale
        local off = -PADX * 2 - (wd > 0 and wd + 10 or 0)
        lbl.Size = UDim2.new(1, off, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(1, off, 0, 14) end
    end
    right:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    fit()
end

local function buildSwitch(parent, style, order)
    local s = {}
    if style == "check" then
        local box = frame({ Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Theme.Field, LayoutOrder = order, Parent = parent })
        corner(box, 5)
        local st = stroke(box, "LineHi")
        local ic = drawIcon("check", 12, Theme.OnAccent, box)
        ic.AnchorPoint = Vector2.new(0.5, 0.5)
        ic.Position = UDim2.fromScale(0.5, 0.5)
        local sc = new("UIScale", { Scale = 0, Parent = ic })
        function s.set(on, instant)
            local t = instant and 0 or Motion.Base
            tween(box, { BackgroundColor3 = on and Theme.Accent or Theme.Field }, t)
            tween(st, { Color = on and Theme.Accent or Theme.LineHi }, t)
            tween(sc, { Scale = on and 1 or 0 }, t, on and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
            iconColor(ic, Theme.OnAccent)
        end
        s.frame = box
    else
        local pill = frame({ Size = UDim2.fromOffset(32, 18), BackgroundColor3 = Theme.FieldHi, LayoutOrder = order, Parent = parent })
        corner(pill, FULL)
        local knob = frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Theme.Knob, Parent = pill })
        corner(knob, FULL)
        function s.set(on, instant)
            local t = instant and 0 or Motion.Base
            tween(pill, { BackgroundColor3 = on and Theme.Accent or Theme.FieldHi }, t)
            tween(knob, { Position = UDim2.new(0, on and 17 or 3, 0.5, 0), BackgroundColor3 = on and Theme.OnAccent or Theme.Knob }, t)
        end
        s.frame = pill
    end
    return s
end

local function init(e, default)
    e._instant = true
    e:Set(default, true)
    e._instant = false
    e:_refresh(true)
    return e
end

-- toggle
function Container:AddToggle(flag, o)
    flag, o = args(flag, o)
    local h = o.Description and 50 or 36
    local row = self:_row(h)
    local e = element(self, "Toggle", flag, o, row)
    local hit = button({ Size = UDim2.fromScale(1, 1), Parent = row })
    local lbl, desc = labelBlock(row, o, h)
    local right = rightHolder(row)
    fitLabel(lbl, desc, right)
    local sw = buildSwitch(right, o.Style, 100)
    e._label, e._right = lbl, right

    function e:Set(v, silent)
        v = v and true or false
        self.Value = v
        sw.set(v, self._instant)
        self:_fire(silent)
        Library:_bindsChanged()
    end
    hit.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    Library:OnTheme(function() sw.set(e.Value, true) end)
    return init(e, o.Default or false)
end

function Container:_switch(o)
    local holder = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(32, 18), Parent = self._head })
    local sw = buildSwitch(holder, nil, 0)
    local c = self
    local e = element(self, "Toggle", type(o.Toggle) == "string" and o.Toggle or nil, { Callback = o.Callback, Text = o.Title }, nil)
    function e:Set(v, silent)
        v = v and true or false
        self.Value = v
        sw.set(v, self._instant)
        c.Enabled = v
        c:_refreshAll()
        tween(c._title, { TextColor3 = v and Theme.Text or Theme.Sub }, Motion.Base)
        self:_fire(silent)
    end
    holder.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    Library:OnTheme(function()
        sw.set(e.Value, true)
        c._title.TextColor3 = e.Value and Theme.Text or Theme.Sub
    end)
    c.Switch = e
    if o.Default == nil then return init(e, true) end
    return init(e, o.Default)
end

-- slider + range
local function sliderBase(c, kind, flag, o)
    local range = kind == "Range"
    local h = o.Description and 64 or 50
    local row = c:_row(h)
    local e = element(c, kind, flag, o, row)
    local min, max, step = o.Min or 0, o.Max or 100, o.Step or 1
    local places = decimals(step)

    local lbl = text({ Position = UDim2.fromOffset(PADX, 9), Size = UDim2.new(1, -PADX * 2 - 96, 0, 16), Text = o.Text or flag or "", TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
    paint(lbl, "TextColor3", "Text")
    if o.Description then
        local d = text({ Position = UDim2.fromOffset(PADX, 26), Size = UDim2.new(1, -PADX * 2, 0, 14), Text = o.Description, TextSize = TS - 2, FontFace = Fonts.Regular, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
        paint(d, "TextColor3", "Dim")
    end
    local valueBox = text({
        Class = "TextBox", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -PADX, 0, 8), Size = UDim2.fromOffset(96, 18),
        TextXAlignment = Enum.TextXAlignment.Right, TextSize = TS - 1, Text = "", ZIndex = 4, Parent = row,
    })
    paint(valueBox, "TextColor3", "Sub")

    local trackY = h - 15
    local track = frame({ Position = UDim2.new(0, PADX, 0, trackY - 2), Size = UDim2.new(1, -PADX * 2, 0, 4), BackgroundColor3 = Theme.FieldHi, Parent = row })
    paint(track, "BackgroundColor3", "FieldHi")
    corner(track, FULL)
    local fill = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent, Parent = track })
    paint(fill, "BackgroundColor3", "Accent")
    corner(fill, FULL)
    local function knob()
        local k = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Theme.Text, ZIndex = 2, Parent = track })
        paint(k, "BackgroundColor3", "Text")
        corner(k, FULL)
        return k
    end
    local k1 = knob()
    local k2 = range and knob() or nil
    local hit = button({ Position = UDim2.new(0, PADX - 7, 0, trackY - 10), Size = UDim2.new(1, -PADX * 2 + 14, 0, 20), ZIndex = 4, Parent = row })

    local function fmt(v)
        if o.Format then return o.Format(v) end
        return string.format("%." .. places .. "f", v) .. (o.Suffix or "")
    end
    local function clampv(v)
        v = min + round(v - min, step)
        return math.clamp(tonumber(string.format("%." .. places .. "f", v)), min, max)
    end
    local function alpha(v)
        return max == min and 0 or (v - min) / (max - min)
    end

    local dragging = false
    local function draw(instant)
        local t = instant and 0 or (dragging and 0.07 or Motion.Base)
        if range then
            local a, b = alpha(e.Value[1]), alpha(e.Value[2])
            tween(fill, { Position = UDim2.fromScale(a, 0), Size = UDim2.fromScale(b - a, 1) }, t)
            tween(k1, { Position = UDim2.fromScale(a, 0.5) }, t)
            tween(k2, { Position = UDim2.fromScale(b, 0.5) }, t)
            if not valueBox:IsFocused() then valueBox.Text = fmt(e.Value[1]) .. "  -  " .. fmt(e.Value[2]) end
        else
            local a = alpha(e.Value)
            tween(fill, { Size = UDim2.fromScale(a, 1) }, t)
            tween(k1, { Position = UDim2.fromScale(a, 0.5) }, t)
            if not valueBox:IsFocused() then valueBox.Text = fmt(e.Value) end
        end
    end

    function e:Set(v, silent)
        if range then
            v = type(v) == "table" and v or { min, max }
            local a, b = clampv(tonumber(v[1]) or min), clampv(tonumber(v[2]) or max)
            if a > b then a, b = b, a end
            self.Value = { a, b }
        else
            self.Value = clampv(tonumber(v) or min)
        end
        draw(self._instant)
        self:_fire(silent)
    end

    local active = 1
    local function apply(p)
        local rel = math.clamp((p.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
        local v = min + rel * (max - min)
        if range then
            local cur = { e.Value[1], e.Value[2] }
            cur[active] = v
            if cur[1] > cur[2] then
                cur[1], cur[2] = cur[2], cur[1]
                active = 3 - active
            end
            local a, b = clampv(cur[1]), clampv(cur[2])
            if a ~= e.Value[1] or b ~= e.Value[2] then e:Set({ a, b }) end
        else
            local nv = clampv(v)
            if nv ~= e.Value then e:Set(nv) end
        end
    end
    local function grow(on)
        local s = UDim2.fromOffset(on and 16 or 12, on and 16 or 12)
        tween(k1, { Size = s }, Motion.Fast)
        if k2 then tween(k2, { Size = s }, Motion.Fast) end
    end
    hit.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local p = pointer(input)
        if range then
            local x1 = k1.AbsolutePosition.X + k1.AbsoluteSize.X / 2
            local x2 = k2.AbsolutePosition.X + k2.AbsoluteSize.X / 2
            if math.abs(x1 - x2) < 1 then
                active = p.X < x1 and 1 or 2
            else
                active = math.abs(p.X - x1) <= math.abs(p.X - x2) and 1 or 2
            end
        end
        dragging = true
        grow(true)
        apply(p)
        trackDrag(apply, function()
            dragging = false
            grow(false)
        end)
    end)
    hit.MouseEnter:Connect(function() if not dragging then tween(valueBox, { TextColor3 = Theme.Text }, Motion.Fast) end end)
    hit.MouseLeave:Connect(function() tween(valueBox, { TextColor3 = Theme.Sub }, Motion.Fast) end)

    valueBox.Focused:Connect(function()
        valueBox.Text = range and (tostring(e.Value[1]) .. " " .. tostring(e.Value[2])) or tostring(e.Value)
        valueBox.TextColor3 = Theme.Accent
    end)
    valueBox.FocusLost:Connect(function()
        valueBox.TextColor3 = Theme.Sub
        if range then
            local a, b = valueBox.Text:match("(%-?[%d%.]+)[^%d%.%-]+(%-?[%d%.]+)")
            if a and b then e:Set({ tonumber(a), tonumber(b) }) end
        else
            local n = tonumber((valueBox.Text:gsub("[^%d%.%-]", "")))
            if n then e:Set(n) end
        end
        draw(true)
    end)

    e._label = lbl
    local default = o.Default
    if range then default = default or { min, max } end
    return init(e, default == nil and min or default)
end

function Container:AddSlider(flag, o)
    flag, o = args(flag, o)
    return sliderBase(self, "Slider", flag, o)
end

function Container:AddRange(flag, o)
    flag, o = args(flag, o)
    return sliderBase(self, "Range", flag, o)
end

-- dropdown
local function listItem(parent, str, selected, multi)
    local it = button({ Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = Theme.Field, BackgroundTransparency = 1, Parent = parent })
    corner(it, 5)
    local t = text({
        Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -36, 1, 0), Text = str, TextSize = TS - 1,
        TextColor3 = selected and Theme.Text or Theme.Sub, TextTruncate = Enum.TextTruncate.AtEnd, Parent = it,
    })
    local ck = drawIcon("check", 12, Theme.Accent, it)
    ck.Position = UDim2.new(1, -22, 0.5, -6)
    ck.Visible = selected or false
    if multi and not selected then
        ck.Visible = false
    end
    it.MouseEnter:Connect(function()
        tween(it, { BackgroundTransparency = 0 }, Motion.Fast)
        tween(t, { TextColor3 = Theme.Text }, Motion.Fast)
    end)
    it.MouseLeave:Connect(function()
        tween(it, { BackgroundTransparency = 1 }, Motion.Fast)
        tween(t, { TextColor3 = selected and Theme.Text or Theme.Sub }, Motion.Fast)
    end)
    return it
end

function Container:AddDropdown(flag, o)
    flag, o = args(flag, o)
    local h = o.Description and 50 or 36
    local row = self:_row(h)
    local e = element(self, "Dropdown", flag, o, row)
    e.Values = o.Values or {}
    e.Multi = o.Multi
    local fw = o.Width or 136

    local lbl, desc = labelBlock(row, o, h)
    local field = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -PADX, 0.5, 0), Size = UDim2.fromOffset(fw, 26), BackgroundColor3 = Theme.Field, ZIndex = 3, Parent = row })
    paint(field, "BackgroundColor3", "Field")
    corner(field, 6)
    if o.Text then
        lbl.Size = UDim2.new(1, -PADX * 2 - fw - 10, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(1, -PADX * 2 - fw - 10, 0, 14) end
    else
        field.Size = UDim2.new(1, -PADX * 2, 0, 26)
    end
    local shown = text({ Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -32, 1, 0), TextSize = TS - 1, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = field })
    local chev = drawIcon("down", 12, Theme.Dim, field, 3)
    chev.AnchorPoint = Vector2.new(0.5, 0.5)
    chev.Position = UDim2.new(1, -15, 0.5, 0)
    e._label = lbl

    local function isSel(v)
        if e.Multi then
            for _, x in ipairs(e.Value or {}) do
                if x == v then return true end
            end
            return false
        end
        return e.Value == v
    end
    local function display()
        local str
        if e.Multi then
            local n = #e.Value
            if n > 0 then str = n <= 2 and table.concat(e.Value, ", ") or (n .. " selected") end
        else
            str = e.Value ~= nil and tostring(e.Value) or nil
        end
        shown.Text = str or (o.Placeholder or "None")
        shown.TextColor3 = str and Theme.Text or Theme.Dim
    end

    local open, entry = false, nil
    local useSearch = o.Search or #e.Values > 10
    local popW = math.max(fw, o.PopupWidth or 0)
    local pop = popupShell(popW)
    pop.Visible = false
    local inner = frame({ Size = UDim2.fromScale(1, 1), Parent = pop })
    pad(inner, 4, 4, 4, 4)
    local sbox
    if useSearch then
        local sf = frame({ Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Field, Parent = inner })
        paint(sf, "BackgroundColor3", "Field")
        corner(sf, 5)
        local si = drawIcon("search", 12, Theme.Dim, sf)
        si.Position = UDim2.new(0, 8, 0.5, -6)
        sbox = text({ Class = "TextBox", Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -32, 1, 0), Text = "", PlaceholderText = "Filter", TextSize = TS - 1, FontFace = Fonts.Regular, ClipsDescendants = true, Parent = sf })
        paint(sbox, "TextColor3", "Text")
        paint(sbox, "PlaceholderColor3", "Dim")
    end
    local scroll = new("ScrollingFrame", {
        Position = UDim2.fromOffset(0, useSearch and 30 or 0), Size = UDim2.new(1, 0, 1, useSearch and -30 or 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = inner,
    })
    paint(scroll, "ScrollBarImageColor3", "LineHi")
    list(scroll, false, 2)

    local items = {}
    local function rebuild()
        for _, it in ipairs(items) do it:Destroy() end
        table.clear(items)
        local q = sbox and sbox.Text:lower() or ""
        for _, v in ipairs(e.Values) do
            local s = tostring(v)
            if q == "" or s:lower():find(q, 1, true) then
                local it = listItem(scroll, s, isSel(v), e.Multi)
                it.MouseButton1Click:Connect(function()
                    if e.Multi then
                        local out, found = {}, false
                        for _, x in ipairs(e.Value) do
                            if x == v then found = true else table.insert(out, x) end
                        end
                        if not found then table.insert(out, v) end
                        e:Set(out)
                        rebuild()
                    else
                        if o.AllowNone and e.Value == v then e:Set(nil) else e:Set(v) end
                        closePopup(entry)
                    end
                end)
                table.insert(items, it)
            end
        end
        if #items == 0 then
            local none = text({ Size = UDim2.new(1, 0, 0, 28), Text = "No matches", TextSize = TS - 1, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Dim, Parent = scroll })
            table.insert(items, none)
        end
        local n = math.min(#items, o.MaxVisible or 7)
        return n * 30 - 2 + 8 + (useSearch and 30 or 0)
    end

    local function openList()
        open = true
        if sbox then sbox.Text = "" end
        local target = rebuild()
        pop.Size = UDim2.fromOffset(popW, 0)
        placePopup(pop, field, popW, target, 4, true)
        pop.Visible = true
        tween(pop, { Size = UDim2.fromOffset(popW, target) }, Motion.Base)
        tween(chev, { Rotation = 180 }, Motion.Base)
        tween(field, { BackgroundColor3 = Theme.FieldHi }, Motion.Fast)
        entry = openPopup(pop, field, function()
            open = false
            entry = nil
            tween(chev, { Rotation = 0 }, Motion.Base)
            tween(field, { BackgroundColor3 = Theme.Field }, Motion.Fast)
            tween(pop, { Size = UDim2.fromOffset(popW, 0) }, Motion.Fast)
            after(Motion.Fast, function()
                if not open then pop.Visible = false end
            end)
        end)
        if sbox then sbox:CaptureFocus() end
    end

    if sbox then
        sbox:GetPropertyChangedSignal("Text"):Connect(function()
            if not open then return end
            local target = rebuild()
            tween(pop, { Size = UDim2.fromOffset(popW, target) }, Motion.Fast)
        end)
    end

    field.MouseButton1Click:Connect(function()
        if open then closePopup(entry) else openList() end
    end)
    field.MouseEnter:Connect(function() if not open then tween(field, { BackgroundColor3 = Theme.FieldHi }, Motion.Fast) end end)
    field.MouseLeave:Connect(function() if not open then tween(field, { BackgroundColor3 = Theme.Field }, Motion.Fast) end end)

    function e:Set(v, silent)
        if self.Multi then
            local set = {}
            if type(v) == "table" then
                for _, x in ipairs(v) do set[x] = true end
            elseif v ~= nil then
                set[v] = true
            end
            local out = {}
            for _, x in ipairs(self.Values) do
                if set[x] then table.insert(out, x) end
            end
            self.Value = out
        else
            if type(v) == "table" then v = v[1] end
            local found = nil
            for _, x in ipairs(self.Values) do
                if x == v then found = x end
            end
            if found == nil and not o.AllowNone and v ~= nil then found = self.Values[1] end
            self.Value = found
        end
        display()
        self:_fire(silent)
    end

    function e:SetValues(vals)
        self.Values = vals or {}
        self:Set(self.Value, true)
        if open then
            local target = rebuild()
            tween(pop, { Size = UDim2.fromOffset(popW, target) }, Motion.Fast)
        end
    end

    Library:OnTheme(display)
    local default = o.Default
    if default == nil and not e.Multi and not o.AllowNone then default = e.Values[1] end
    if e.Multi and default == nil then default = {} end
    return init(e, default)
end

-- segment
function Container:AddSegment(flag, o)
    flag, o = args(flag, o)
    local labelled = o.Text ~= nil
    local h = labelled and 68 or 42
    local row = self:_row(h)
    local e = element(self, "Segment", flag, o, row)
    local values = o.Values or {}
    local n = math.max(1, #values)
    if labelled then
        local lbl = text({ Position = UDim2.fromOffset(PADX, 9), Size = UDim2.new(1, -PADX * 2, 0, 16), Text = o.Text, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
        paint(lbl, "TextColor3", "Text")
        e._label = lbl
    end
    local seg = frame({ Position = UDim2.fromOffset(PADX, labelled and 32 or 7), Size = UDim2.new(1, -PADX * 2, 0, 28), BackgroundColor3 = Theme.Field, ZIndex = 3, Parent = row })
    paint(seg, "BackgroundColor3", "Field")
    corner(seg, 7)
    local hl = frame({ Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1 / n, -4, 1, -4), BackgroundColor3 = Theme.FieldHi, Parent = seg })
    paint(hl, "BackgroundColor3", "FieldHi")
    corner(hl, 5)
    local btns = {}
    for i, v in ipairs(values) do
        local b = button({
            Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.fromScale(1 / n, 1), Text = tostring(v), TextSize = TS - 1,
            TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Dim, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2, Parent = seg,
        })
        b.MouseButton1Click:Connect(function() e:Set(v) end)
        b.MouseEnter:Connect(function() if e.Value ~= v then tween(b, { TextColor3 = Theme.Sub }, Motion.Fast) end end)
        b.MouseLeave:Connect(function() if e.Value ~= v then tween(b, { TextColor3 = Theme.Dim }, Motion.Fast) end end)
        btns[i] = b
    end
    local function paintSeg(t)
        for i, b in ipairs(btns) do tween(b, { TextColor3 = values[i] == e.Value and Theme.Text or Theme.Dim }, t) end
    end
    function e:Set(v, silent)
        local idx = 1
        for i, x in ipairs(values) do
            if x == v then idx = i end
        end
        self.Value = values[idx]
        local t = self._instant and 0 or Motion.Base
        tween(hl, { Position = UDim2.new((idx - 1) / n, 2, 0, 2) }, t)
        paintSeg(t)
        self:_fire(silent)
    end
    Library:OnTheme(function() paintSeg(0) end)
    return init(e, o.Default == nil and values[1] or o.Default)
end

-- buttons
local function styledButton(parent, def, onClick)
    local style = def.Style or "default"
    local b = button({ BackgroundColor3 = Theme.Field, ZIndex = 3, Parent = parent })
    corner(b, 7)
    local inner = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = b })
    list(inner, true, 7, nil, Enum.VerticalAlignment.Center)
    local ic
    if def.Icon then
        ic = drawIcon(def.Icon, 14, Theme.Text, inner, 3)
        ic.LayoutOrder = 1
    end
    local label = def.Text or "Button"
    local lbl = text({ Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, Text = label, TextSize = TS - 1, LayoutOrder = 2, ZIndex = 3, Parent = inner })
    local sc = new("UIScale", { Parent = b })
    local hover, armed, token = false, false, 0

    local function colors()
        if armed then return Theme.Field:Lerp(Theme.Warn, 0.2), Theme.Warn end
        if style == "primary" then return hover and Theme.AccentHi or Theme.Accent, Theme.OnAccent end
        if style == "danger" then return Theme.Field:Lerp(Theme.Bad, hover and 0.28 or 0.16), Theme.Bad end
        return hover and Theme.FieldHi or Theme.Field, Theme.Text
    end
    local function paintB(t)
        local bg, fg = colors()
        tween(b, { BackgroundColor3 = bg }, t)
        tween(lbl, { TextColor3 = fg }, t)
        if ic then iconColor(ic, fg, t) end
    end
    paintB(0)
    Library:OnTheme(function() paintB(0) end)

    b.MouseEnter:Connect(function() hover = true paintB(Motion.Fast) end)
    b.MouseLeave:Connect(function()
        hover = false
        paintB(Motion.Fast)
        tween(sc, { Scale = 1 }, Motion.Fast)
    end)
    b.MouseButton1Down:Connect(function() tween(sc, { Scale = 0.97 }, 0.08) end)
    b.MouseButton1Up:Connect(function() tween(sc, { Scale = 1 }, Motion.Base, Enum.EasingStyle.Back) end)
    b.MouseButton1Click:Connect(function()
        if def.Confirm then
            if not armed then
                armed = true
                token += 1
                local mine = token
                lbl.Text = "Click again to confirm"
                paintB(Motion.Fast)
                task.delay(2.5, function()
                    if token == mine and armed then
                        armed = false
                        lbl.Text = label
                        paintB(Motion.Base)
                    end
                end)
                return
            end
            armed = false
            lbl.Text = label
            paintB(Motion.Fast)
        end
        onClick()
    end)
    return b, lbl
end

function Container:AddButton(o, cb)
    if type(o) == "string" then o = { Text = o, Callback = cb } end
    o = o or {}
    local row = self:_row(42)
    local e = element(self, "Button", nil, o, row)
    local b, lbl = styledButton(row, o, function() safe(o.Callback) end)
    b.Position = UDim2.fromOffset(PADX, 7)
    b.Size = UDim2.new(1, -PADX * 2, 0, 28)
    e._label = lbl
    e:_refresh(true)
    return e
end

function Container:AddButtons(defs)
    local row = self:_row(42)
    local e = element(self, "Buttons", nil, {}, row)
    local n = #defs
    local shrink = (PADX * 2 + 8 * (n - 1)) / n
    for i, d in ipairs(defs) do
        local b = styledButton(row, d, function() safe(d.Callback) end)
        b.Position = UDim2.new((i - 1) / n, PADX + (i - 1) * (8 - shrink), 0, 7)
        b.Size = UDim2.new(1 / n, -shrink, 0, 28)
        if d.Text then Library:_register(e, d.Text) end
    end
    e:_refresh(true)
    return e
end

-- input
function Container:AddInput(flag, o)
    flag, o = args(flag, o)
    local labelled = o.Text ~= nil
    local h = labelled and (o.Description and 50 or 38) or 42
    local row = self:_row(h)
    local e = element(self, "Input", flag, o, row)
    local field = frame({ BackgroundColor3 = Theme.Field, ZIndex = 3, Parent = row })
    paint(field, "BackgroundColor3", "Field")
    corner(field, 6)
    local ring = stroke(field, "Accent", 1)
    if labelled then
        local lbl, desc = labelBlock(row, o, h)
        lbl.Size = UDim2.new(0.45, -PADX, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(0.45, -PADX, 0, 14) end
        field.AnchorPoint = Vector2.new(1, 0.5)
        field.Position = UDim2.new(1, -PADX, 0.5, 0)
        field.Size = UDim2.new(0.55, -PADX - 8, 0, 26)
        e._label = lbl
    else
        field.Position = UDim2.fromOffset(PADX, 7)
        field.Size = UDim2.new(1, -PADX * 2, 0, 28)
    end
    local box = text({
        Class = "TextBox", Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -18, 1, 0), Text = "",
        PlaceholderText = o.Placeholder or "", TextSize = TS - 1, FontFace = Fonts.Regular, ClipsDescendants = true, ZIndex = 3, Parent = field,
    })
    paint(box, "TextColor3", "Text")
    paint(box, "PlaceholderColor3", "Dim")

    local busy = false
    function e:Set(v, silent)
        v = tostring(v == nil and "" or v)
        self.Value = v
        if box.Text ~= v then
            busy = true
            box.Text = v
            busy = false
        end
        self:_fire(silent)
    end
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if busy then return end
        local str = box.Text
        if o.Numeric then str = str:gsub("[^%d%.%-]", "") end
        if o.MaxLength then str = str:sub(1, o.MaxLength) end
        if str ~= box.Text then
            busy = true
            box.Text = str
            busy = false
        end
        if not o.Finished then e:Set(str) end
    end)
    box.Focused:Connect(function()
        tween(ring, { Transparency = 0.35 }, Motion.Fast)
        tween(field, { BackgroundColor3 = Theme.FieldHi }, Motion.Fast)
    end)
    box.FocusLost:Connect(function()
        tween(ring, { Transparency = 1 }, Motion.Fast)
        tween(field, { BackgroundColor3 = Theme.Field }, Motion.Fast)
        if o.Finished then e:Set(box.Text) end
    end)
    return init(e, o.Default or "")
end

-- keybind
local MODES = { "Hold", "Toggle", "Always" }

local function toKey(v)
    if typeof(v) == "EnumItem" then return v end
    if type(v) == "string" and v ~= "" and v ~= "None" then
        local ok, k = pcall(function() return Enum.KeyCode[v] end)
        if ok and k then return k end
        ok, k = pcall(function() return Enum.UserInputType[v] end)
        if ok and k then return k end
    end
    return nil
end

local function makeKeybind(c, parent, flag, o, owner, row, order)
    local e = element(c, "Keybind", flag, o, row)
    e.Owner = owner and owner.Type == "Toggle" and owner or nil
    e.Parent = owner
    e.Mode = o.Mode or "Toggle"
    e.Active = e.Mode == "Always"
    e.Text = o.Text or (owner and owner.Options.Text) or flag
    e.Passive = o.Passive

    local chip = button({
        Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Theme.Field, TextSize = TS - 3,
        FontFace = Fonts.Semibold, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = order or 50, ZIndex = 3, Parent = parent,
    })
    paint(chip, "BackgroundColor3", "Field")
    paint(chip, "TextColor3", "Sub")
    corner(chip, 5)
    pad(chip, 8, 0, 8, 0)
    new("UISizeConstraint", { MinSize = Vector2.new(30, 22), Parent = chip })
    e.Chip = chip

    function e._show()
        if Library._listening == e then
            chip.Text = "..."
        else
            chip.Text = e.Value and Library:_keyName(e.Value):upper() or "NONE"
        end
    end

    function e:Set(k, silent)
        self.Value = toKey(k)
        self._show()
        if self.Flag then Library.Flags[self.Flag] = self.Value end
        if not silent then safe(o.Changed, self.Value) end
        Library:_bindsChanged()
    end

    function e:_canFire()
        if self.Passive or Library.Unloaded then return false end
        local base = self.Parent or self
        return base:_isEnabled()
    end

    function e:_setActive(v)
        v = v and true or false
        if self.Active == v then return end
        self.Active = v
        safe(o.Callback, v)
        Library:_bindsChanged()
    end

    function e:_press()
        safe(o.Pressed)
        if self.Mode == "Toggle" then
            if self.Owner then
                self.Owner:Set(not self.Owner.Value)
                safe(o.Callback, self.Owner.Value)
            else
                self:_setActive(not self.Active)
            end
        elseif self.Mode == "Hold" then
            self._held = true
            self:_setActive(true)
        end
    end

    function e:_release()
        if self.Mode == "Hold" and self._held then
            self._held = false
            self:_setActive(false)
        end
    end

    function e:IsActive()
        if self.Mode == "Always" then return true end
        if self.Mode == "Toggle" and self.Owner then return self.Owner.Value end
        return self.Active
    end

    function e:SetMode(m)
        if not table.find(MODES, m) then return end
        self.Mode = m
        self._held = false
        self.Active = m == "Always"
        Library:_bindsChanged()
    end

    function e:_save() return { Key = self.Value and self.Value.Name or "None", Mode = self.Mode } end
    function e:_load(v)
        if type(v) == "table" then
            self:Set(v.Key)
            if v.Mode then self:SetMode(v.Mode) end
        else
            self:Set(v)
        end
    end

    chip.MouseButton1Click:Connect(function() Library:_listen(e) end)
    chip.MouseButton2Click:Connect(function()
        if o.Modes ~= false and not e.Passive then Library:_modeMenu(e, chip) end
    end)
    chip.MouseEnter:Connect(function()
        if Library._listening ~= e then tween(chip, { BackgroundColor3 = Theme.FieldHi }, Motion.Fast) end
    end)
    chip.MouseLeave:Connect(function()
        if Library._listening ~= e then tween(chip, { BackgroundColor3 = Theme.Field }, Motion.Fast) end
    end)

    table.insert(Library._binds, e)
    e:Set(o.Default, true)
    return e
end

function Library:_listen(e)
    local cur = self._listening
    if cur then
        self:_stopListen()
        if cur == e then return end
    end
    self._listening = e
    e._show()
    tween(e.Chip, { BackgroundColor3 = Theme.AccentSoft, TextColor3 = Theme.Accent }, Motion.Fast)
end

function Library:_stopListen()
    local e = self._listening
    if not e then return end
    self._listening = nil
    e._show()
    tween(e.Chip, { BackgroundColor3 = Theme.Field, TextColor3 = Theme.Sub }, Motion.Fast)
end

function Library:_modeMenu(e, anchor)
    if self._modeEntry then closePopup(self._modeEntry) end
    local W = 124
    local pop = popupShell(W)
    pad(pop, 4, 4, 4, 4)
    list(pop, false, 2)
    for _, m in ipairs(MODES) do
        local it = listItem(pop, m, e.Mode == m)
        it.MouseButton1Click:Connect(function()
            e:SetMode(m)
            closePopup(self._modeEntry)
        end)
    end
    local h = #MODES * 30 - 2 + 8
    placePopup(pop, anchor, W, h, 4, true)
    tween(pop, { Size = UDim2.fromOffset(W, h) }, Motion.Base)
    local entry
    entry = openPopup(pop, anchor, function()
        if self._modeEntry == entry then self._modeEntry = nil end
        pop:Destroy()
    end)
    self._modeEntry = entry
end

function Container:AddKeybind(flag, o)
    flag, o = args(flag, o)
    local h = o.Description and 50 or 36
    local row = self:_row(h)
    local lbl, desc = labelBlock(row, o, h)
    local right = rightHolder(row)
    fitLabel(lbl, desc, right)
    local e = makeKeybind(self, right, flag, o, nil, row, 100)
    e._label, e._right = lbl, right
    e:_refresh(true)
    return e
end

function Element:AddKeybind(flag, o)
    flag, o = args(flag, o)
    if not self._right then return self end
    o.Hidden = true
    local e = makeKeybind(self.Container, self._right, flag, o, self, nil, self:_nextOrder())
    self.Bind = e
    return self
end

-- color
local Picker = {}

local HUES
do
    local kp = {}
    for i = 0, 6 do table.insert(kp, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))) end
    HUES = ColorSequence.new(kp)
end

function Picker:Build()
    if self.Frame then return end
    local W = 236
    local pop = popupShell(W)
    pop.Visible = false
    self.Frame, self.W = pop, W

    local sv = frame({ Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 136), BackgroundColor3 = Color3.new(1, 0, 0), Parent = pop })
    corner(sv, 6)
    local white = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1, Parent = sv })
    corner(white, 6)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
    local black = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2, Parent = sv })
    corner(black, 6)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
    local svKnob = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), ZIndex = 3, Parent = sv })
    corner(svKnob, FULL)
    new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = svKnob })

    local hue = frame({ Position = UDim2.fromOffset(10, 156), Size = UDim2.new(1, -20, 0, 10), BackgroundColor3 = Color3.new(1, 1, 1), Parent = pop })
    corner(hue, FULL)
    new("UIGradient", { Color = HUES, Parent = hue })
    local hueKnob = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = hue })
    corner(hueKnob, FULL)
    new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1, Parent = hueKnob })

    local alpha = frame({ Position = UDim2.fromOffset(10, 176), Size = UDim2.new(1, -20, 0, 10), BackgroundColor3 = Theme.FieldHi, Parent = pop })
    paint(alpha, "BackgroundColor3", "FieldHi")
    corner(alpha, FULL)
    local alphaFill = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = alpha })
    corner(alphaFill, FULL)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = alphaFill })
    local alphaKnob = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = alpha })
    corner(alphaKnob, FULL)
    new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1, Parent = alphaKnob })

    local bottom = frame({ Position = UDim2.fromOffset(10, 196), Size = UDim2.new(1, -20, 0, 24), Parent = pop })
    local hexField = frame({ Size = UDim2.fromOffset(84, 24), BackgroundColor3 = Theme.Field, Parent = bottom })
    paint(hexField, "BackgroundColor3", "Field")
    corner(hexField, 6)
    local hexBox = text({ Class = "TextBox", Size = UDim2.fromScale(1, 1), Text = "", TextSize = TS - 2, FontFace = Fonts.Medium, TextXAlignment = Enum.TextXAlignment.Center, Parent = hexField })
    paint(hexBox, "TextColor3", "Text")
    local preview = frame({ Position = UDim2.fromOffset(90, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bottom })
    corner(preview, 6)
    stroke(preview, "LineHi", 0.3)
    local presets = { Library.Accents[1], Library.Accents[2], Library.Accents[3], Library.Accents[5], Color3.new(1, 1, 1) }
    for i, col in ipairs(presets) do
        local p = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(5 - i) * 18, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = col, Parent = bottom })
        corner(p, FULL)
        p.MouseButton1Click:Connect(function()
            self.H, self.S, self.V = col:ToHSV()
            self:Apply()
        end)
    end

    self.SV, self.SVKnob, self.Hue, self.HueKnob = sv, svKnob, hue, hueKnob
    self.Alpha, self.AlphaFill, self.AlphaKnob = alpha, alphaFill, alphaKnob
    self.Bottom, self.Hex, self.Preview = bottom, hexBox, preview

    local function dragOn(obj, fn)
        local hit = button({ Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8), ZIndex = 5, Parent = obj })
        hit.InputBegan:Connect(function(input)
            if not isClick(input) then return end
            fn(pointer(input))
            trackDrag(fn)
        end)
    end
    dragOn(sv, function(p)
        local r = (p - sv.AbsolutePosition) / sv.AbsoluteSize
        self.S = math.clamp(r.X, 0, 1)
        self.V = 1 - math.clamp(r.Y, 0, 1)
        self:Apply()
    end)
    dragOn(hue, function(p)
        self.H = math.clamp((p.X - hue.AbsolutePosition.X) / hue.AbsoluteSize.X, 0, 0.999)
        self:Apply()
    end)
    dragOn(alpha, function(p)
        self.A = math.clamp((p.X - alpha.AbsolutePosition.X) / alpha.AbsoluteSize.X, 0, 1)
        self:Apply()
    end)
    hexBox.FocusLost:Connect(function()
        local col = fromHex(hexBox.Text)
        if col then
            self.H, self.S, self.V = col:ToHSV()
            self:Apply()
        else
            self:Paint()
        end
    end)
end

function Picker:Paint()
    local col = Color3.fromHSV(self.H, self.S, self.V)
    self.SV.BackgroundColor3 = Color3.fromHSV(self.H, 1, 1)
    self.SVKnob.Position = UDim2.fromScale(self.S, 1 - self.V)
    self.SVKnob.BackgroundColor3 = col
    self.HueKnob.Position = UDim2.fromScale(self.H, 0.5)
    self.HueKnob.BackgroundColor3 = Color3.fromHSV(self.H, 1, 1)
    self.AlphaFill.BackgroundColor3 = col
    self.AlphaKnob.Position = UDim2.fromScale(self.A, 0.5)
    self.Preview.BackgroundColor3 = col
    self.Preview.BackgroundTransparency = self.A
    if not self.Hex:IsFocused() then self.Hex.Text = hex(col) end
end

function Picker:Apply()
    self:Paint()
    if self.Target then self.Target:Set(Color3.fromHSV(self.H, self.S, self.V), self.A) end
end

function Picker:Open(e, anchor)
    self:Build()
    if self.Entry then
        local same = self.Target == e
        closePopup(self.Entry)
        if same then return end
    end
    self.Target = e
    self.H, self.S, self.V = e.Value:ToHSV()
    self.A = e.Transparency or 0
    self.Alpha.Visible = e.HasAlpha
    local y = e.HasAlpha and 196 or 176
    self.Bottom.Position = UDim2.fromOffset(10, y)
    local h = y + 34
    self:Paint()
    local pop = self.Frame
    pop.Size = UDim2.fromOffset(self.W, 0)
    placePopup(pop, anchor, self.W, h, 6, true)
    pop.Visible = true
    tween(pop, { Size = UDim2.fromOffset(self.W, h) }, Motion.Base)
    self.Entry = openPopup(pop, anchor, function()
        self.Entry, self.Target = nil, nil
        pop.Visible = false
    end)
end

local function makeColor(c, parent, flag, o, row, order)
    local e = element(c, "Color", flag, o, row)
    e.Transparency = o.Transparency or 0
    e.HasAlpha = o.Transparency ~= nil
    local sw = button({ Size = UDim2.fromOffset(28, 18), BackgroundColor3 = Theme.FieldHi, LayoutOrder = order or 60, ZIndex = 3, Parent = parent })
    paint(sw, "BackgroundColor3", "FieldHi")
    corner(sw, 5)
    stroke(sw, "LineHi", 0.2)
    local fillc = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = sw })
    corner(fillc, 5)
    e.Swatch = sw

    function e:Set(col, a, silent)
        if type(a) == "boolean" then silent, a = a, nil end
        if type(col) == "string" then col = fromHex(col) end
        if typeof(col) ~= "Color3" then col = self.Value or Color3.new(1, 1, 1) end
        self.Value = col
        if type(a) == "number" then self.Transparency = math.clamp(a, 0, 1) end
        fillc.BackgroundColor3 = col
        fillc.BackgroundTransparency = self.Transparency
        self:_fire(silent)
    end
    function e:_cbArgs() return self.Value, self.Transparency end
    function e:_save() return { hex(self.Value), self.Transparency } end
    function e:_load(v)
        if type(v) == "table" then
            self:Set(fromHex(v[1]) or self.Value, tonumber(v[2]))
        elseif type(v) == "string" then
            self:Set(fromHex(v) or self.Value)
        end
    end
    function e:SetValue(col, a) self:Set(col, a) end

    sw.MouseButton1Click:Connect(function() Picker:Open(e, sw) end)
    e._instant = true
    e:Set(o.Default or Color3.new(1, 1, 1), true)
    e._instant = false
    return e
end

function Container:AddColor(flag, o)
    flag, o = args(flag, o)
    local h = o.Description and 50 or 36
    local row = self:_row(h)
    local lbl, desc = labelBlock(row, o, h)
    local right = rightHolder(row)
    fitLabel(lbl, desc, right)
    local e = makeColor(self, right, flag, o, row, 100)
    e._label, e._right = lbl, right
    e:_refresh(true)
    return e
end

function Element:AddColor(flag, o)
    flag, o = args(flag, o)
    if not self._right then return self end
    o.Hidden = true
    o.Depends = o.Depends or self.Depends
    self.Color = makeColor(self.Container, self._right, flag, o, nil, self:_nextOrder())
    return self
end

-- settings popover
function Element:AddSettings(o)
    o = o or {}
    if not self._right then return nil end
    local gear = button({ Size = UDim2.fromOffset(20, 20), LayoutOrder = self:_nextOrder(), ZIndex = 3, Parent = self._right })
    local ic = drawIcon("gear", 14, Theme.Dim, gear, 3)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    gear.MouseEnter:Connect(function() iconColor(ic, Theme.Text, Motion.Fast) end)
    gear.MouseLeave:Connect(function() iconColor(ic, Theme.Dim, Motion.Fast) end)
    Library:OnTheme(function() iconColor(ic, Theme.Dim) end)

    local W = o.Width or 260
    local pop = popupShell(W)
    pop.Visible = false
    pop.ClipsDescendants = false
    pop.AutomaticSize = Enum.AutomaticSize.Y
    local title = o.Title or ((self.Options.Text or "") .. " settings")
    local head = text({ Size = UDim2.new(1, 0, 0, 36), Text = title, FontFace = Fonts.Semibold, TextSize = TS - 1, Parent = pop })
    pad(head, PADX, 0, PADX, 0)
    paint(head, "TextColor3", "Text")
    line(pop, "Line", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 1) })
    local body = frame({ Position = UDim2.fromOffset(0, 37), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = pop })
    list(body, false, 0)
    pad(body, 0, 2, 0, 4)

    local c = newContainer({ Tab = self.Container.Tab, Window = self.Container.Window, Title = title, Owner = self, JumpRow = self.Row })
    c.Panel = body

    local entry
    gear.MouseButton1Click:Connect(function()
        if entry then closePopup(entry) return end
        pop.Visible = true
        placePopup(pop, gear, W, pop.AbsoluteSize.Y / Library.Scale, 6, true)
        task.defer(function()
            if entry then placePopup(pop, gear, W, pop.AbsoluteSize.Y / Library.Scale, 6, true) end
        end)
        tween(ic, { Rotation = 60 }, Motion.Slow)
        entry = openPopup(pop, gear, function()
            entry = nil
            pop.Visible = false
            tween(ic, { Rotation = 0 }, Motion.Slow)
        end)
    end)
    return c
end

-- list
function Container:AddList(flag, o)
    flag, o = args(flag, o)
    local rows = o.Rows or 5
    local row = self:_row(rows * 28 + 20)
    local e = element(self, "List", flag, o, row)
    e.Values = o.Values or {}
    local box = frame({ Position = UDim2.fromOffset(PADX, 8), Size = UDim2.new(1, -PADX * 2, 1, -16), BackgroundColor3 = Theme.Bg, ZIndex = 3, Parent = row })
    paint(box, "BackgroundColor3", "Bg")
    corner(box, 7)
    local scroll = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3, Parent = box,
    })
    paint(scroll, "ScrollBarImageColor3", "LineHi")
    pad(scroll, 3, 3, 3, 3)
    list(scroll, false, 2)
    local empty = text({ Size = UDim2.fromScale(1, 1), Text = o.Empty or "Nothing here", TextSize = TS - 1, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = box })
    paint(empty, "TextColor3", "Dim")

    local items = {}
    local function rebuild()
        for _, it in ipairs(items) do it:Destroy() end
        table.clear(items)
        for _, v in ipairs(e.Values) do
            local sel = e.Value == v
            local it = button({ Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Field, BackgroundTransparency = sel and 0 or 1, ZIndex = 3, Parent = scroll })
            paint(it, "BackgroundColor3", "Field")
            corner(it, 5)
            local t = text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -18, 1, 0), Text = tostring(v), TextSize = TS - 1, TextColor3 = sel and Theme.Text or Theme.Sub, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = it })
            if sel then
                corner(line(it, "Accent", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(3, 12), ZIndex = 3 }), FULL)
            end
            it.MouseEnter:Connect(function()
                if e.Value ~= v then tween(it, { BackgroundTransparency = 0.5 }, Motion.Fast) tween(t, { TextColor3 = Theme.Text }, Motion.Fast) end
            end)
            it.MouseLeave:Connect(function()
                if e.Value ~= v then tween(it, { BackgroundTransparency = 1 }, Motion.Fast) tween(t, { TextColor3 = Theme.Sub }, Motion.Fast) end
            end)
            it.MouseButton1Click:Connect(function() e:Set(v) end)
            table.insert(items, it)
        end
        empty.Visible = #e.Values == 0
    end

    function e:Set(v, silent)
        local found = nil
        for _, x in ipairs(self.Values) do
            if x == v then found = x end
        end
        self.Value = found
        rebuild()
        self:_fire(silent)
    end
    function e:SetValues(vals)
        self.Values = vals or {}
        self:Set(self.Value, true)
    end
    return init(e, o.Default)
end

-- swatches
function Container:AddSwatches(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(o.Text and 40 or 36)
    local e = element(self, "Swatches", flag, o, row)
    local values = o.Values or Library.Accents
    if o.Text then
        local lbl = labelBlock(row, o, 40)
        lbl.Size = UDim2.new(1, -PADX * 2 - #values * 24, 0, 40)
        e._label = lbl
    end
    local holder = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -PADX, 0.5, 0), Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = row })
    list(holder, true, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    if not o.Text then
        holder.AnchorPoint = Vector2.new(0, 0.5)
        holder.Position = UDim2.new(0, PADX, 0.5, 0)
    end
    local rings = {}
    for i, col in ipairs(values) do
        local b = button({ Size = UDim2.fromOffset(18, 18), BackgroundColor3 = col, LayoutOrder = i, ZIndex = 3, Parent = holder })
        corner(b, FULL)
        local r = stroke(b, "Text", 1, 2)
        rings[i] = r
        b.MouseButton1Click:Connect(function() e:Set(col) end)
    end
    function e:Set(v, silent)
        if type(v) == "string" then v = fromHex(v) end
        if typeof(v) ~= "Color3" then v = values[1] end
        self.Value = v
        for i, col in ipairs(values) do
            local same = hex(col) == hex(v)
            tween(rings[i], { Transparency = same and 0 or 1 }, self._instant and 0 or Motion.Fast)
        end
        self:_fire(silent)
    end
    function e:_save() return hex(self.Value) end
    return init(e, o.Default or values[1])
end

-- text
function Container:AddLabel(str, o)
    o = o or {}
    local e
    if o.Wrap then
        local row = self:_row(0)
        row.AutomaticSize = Enum.AutomaticSize.Y
        local lbl = text({
            Position = UDim2.fromOffset(PADX, 0), Size = UDim2.new(1, -PADX * 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, Text = str, TextSize = TS - 1, FontFace = Fonts.Regular, Parent = row,
        })
        pad(lbl, 0, 9, 0, 9)
        paint(lbl, "TextColor3", o.Dim and "Sub" or "Text")
        e = element(self, "Label", nil, {}, row)
        e._label = lbl
    else
        local row = self:_row(34)
        e = element(self, "Label", nil, { Text = str, Tooltip = o.Tooltip }, row)
        local lbl = labelBlock(row, { Text = str }, 34)
        paint(lbl, "TextColor3", o.Dim and "Sub" or "Text")
        local right = rightHolder(row)
        fitLabel(lbl, nil, right)
        e._label, e._right = lbl, right
    end
    e.Value = str
    e:_refresh(true)
    return e
end

function Container:AddParagraph(o)
    if type(o) == "string" then o = { Text = o } end
    o = o or {}
    local row = self:_row(0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    local inner = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = row })
    pad(inner, PADX, 10, PADX, 11)
    list(inner, false, 3)
    local e = element(self, "Paragraph", nil, {}, row)
    if o.Title then
        local t = text({ Size = UDim2.new(1, 0, 0, 16), Text = o.Title, FontFace = Fonts.Semibold, TextSize = TS - 1, LayoutOrder = 1, Parent = inner })
        paint(t, "TextColor3", "Text")
        e._title = t
    end
    local body = text({
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = o.Text or "",
        TextSize = TS - 2, FontFace = Fonts.Regular, LineHeight = 1.1, LayoutOrder = 2, Parent = inner,
    })
    paint(body, "TextColor3", "Sub")
    e._label = body
    e:_refresh(true)
    return e
end

function Container:AddDivider(str)
    local row = self:_row(str and 30 or 10)
    local e = element(self, "Divider", nil, {}, row)
    if str then
        local t = text({ Position = UDim2.fromOffset(PADX, 12), Size = UDim2.new(1, -PADX * 2, 0, 14), Text = tostring(str):upper(), FontFace = Fonts.Semibold, TextSize = TS - 4, Parent = row })
        paint(t, "TextColor3", "Dim")
        e._label = t
    end
    return e
end

-- overlays
local Overlay = {}

-- toasts
Overlay.Toasts = frame({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.new(0, 300, 1, -32), Parent = TopGui })
list(Overlay.Toasts, false, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
Overlay.ToastOrder = 0

local TOAST = {
    info    = { "info", "Accent" },
    success = { "success", "Good" },
    warn    = { "warn", "Warn" },
    error   = { "error", "Bad" },
}

function Library:Notify(o)
    if type(o) == "string" then o = { Text = o } end
    o = o or {}
    if self.Unloaded or (not self.Notifications and not o.Force) then return end
    local kind = TOAST[o.Type or "info"] or TOAST.info
    local color = Theme[kind[2]]
    local duration = o.Duration or 4
    local W = 300
    local textW = W - 56 - 16
    local th = o.Text and math.ceil(measure(o.Text, TS - 1, Fonts.Regular, textW).Y) or 0
    local H = 13 + 17 + (o.Text and (th + 3) or 0) + 15

    Overlay.ToastOrder += 1
    local slot = frame({ Size = UDim2.new(1, 0, 0, 0), LayoutOrder = Overlay.ToastOrder, Parent = Overlay.Toasts })
    local card = new("CanvasGroup", {
        Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, 0, 0, H), BackgroundColor3 = Theme.Panel,
        GroupTransparency = 1, BorderSizePixel = 0, Parent = slot,
    })
    corner(card, 9)
    local edge = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), ZIndex = 5, Parent = card })
    corner(edge, 8)
    stroke(edge, "LineHi")

    local bubble = frame({ Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Theme.Panel:Lerp(color, 0.16), Parent = card })
    corner(bubble, FULL)
    local ic = drawIcon(o.Icon or kind[1], 16, color, bubble)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)

    local title = text({ Position = UDim2.fromOffset(56, 13), Size = UDim2.new(1, -72, 0, 17), Text = o.Title or "notice", FontFace = Fonts.Semibold, TextSize = TS, TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
    paint(title, "TextColor3", "Text")
    if o.Text then
        local body = text({ Position = UDim2.fromOffset(56, 33), Size = UDim2.fromOffset(textW, th), Text = o.Text, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, FontFace = Fonts.Regular, TextSize = TS - 1, Parent = card })
        paint(body, "TextColor3", "Sub")
    end
    local bar = frame({ Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = color, BackgroundTransparency = 0.25, Parent = card })

    tween(slot, { Size = UDim2.new(1, 0, 0, H) }, Motion.Slow)
    tween(card, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, Motion.Slow)

    local gone = false
    local function dismiss()
        if gone then return end
        gone = true
        tween(card, { Position = UDim2.fromOffset(28, 0), GroupTransparency = 1 }, Motion.Base)
        tween(slot, { Size = UDim2.new(1, 0, 0, 0) }, Motion.Slow)
        task.delay(Library.Animations and Motion.Slow + 0.05 or 0, function() slot:Destroy() end)
    end
    local timer = TweenService:Create(bar, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) })
    timer.Completed:Connect(function(state)
        if state == Enum.PlaybackState.Completed then dismiss() end
    end)
    timer:Play()
    card.MouseEnter:Connect(function() if not gone then timer:Pause() end end)
    card.MouseLeave:Connect(function() if not gone then timer:Play() end end)
    card.InputBegan:Connect(function(input)
        if isClick(input) then dismiss() end
    end)
    return { Dismiss = dismiss }
end

-- watermark
do
    local wm = frame({ Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Theme.Panel, Visible = false, Parent = TopGui })
    paint(wm, "BackgroundColor3", "Panel")
    corner(wm, 8)
    stroke(wm, "Line")
    pad(wm, 11, 0, 12, 0)
    list(wm, true, 8, nil, Enum.VerticalAlignment.Center)
    local mark = frame({ Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Theme.Accent, LayoutOrder = 1, Parent = wm })
    paint(mark, "BackgroundColor3", "Accent")
    corner(mark, FULL)
    local name = text({ Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Text = "example", FontFace = Fonts.Semibold, TextSize = TS - 1, LayoutOrder = 2, Parent = wm })
    paint(name, "TextColor3", "Text")
    local rest = text({ Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = Fonts.Regular, TextSize = TS - 1, LayoutOrder = 3, Parent = wm })
    paint(rest, "TextColor3", "Sub")
    draggable(wm, wm)
    Overlay.Watermark = { Frame = wm, Name = name, Rest = rest, User = LocalPlayer.Name }

    local frames, clock, fps = 0, 0, 60
    connect(RunService.RenderStepped, function(dt)
        frames += 1
        clock += dt
        if clock < 0.5 then return end
        fps = math.floor(frames / clock + 0.5)
        frames, clock = 0, 0
        if not wm.Visible then return end
        local ping = 0
        pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
        rest.Text = string.format("%s   %d fps   %d ms   %s", Overlay.Watermark.User, fps, ping, os.date("%H:%M"))
    end)
end

function Library:SetWatermark(v)
    Overlay.Watermark.Frame.Visible = v and true or false
end

function Library:SetWatermarkText(s)
    Overlay.Watermark.Name.Text = tostring(s or "example")
end

function Library:SetWatermarkUser(s)
    Overlay.Watermark.User = tostring(s or LocalPlayer.Name)
end

-- keybind list
do
    local kb = frame({ Position = UDim2.new(0, 16, 0.5, -80), Size = UDim2.fromOffset(200, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel, Visible = false, Parent = TopGui })
    paint(kb, "BackgroundColor3", "Panel")
    corner(kb, 9)
    stroke(kb, "Line")
    local head = frame({ Size = UDim2.new(1, 0, 0, 34), Parent = kb })
    local ic = themedIcon("keyboard", 14, "Accent", head)
    ic.Position = UDim2.new(0, 12, 0.5, -7)
    local t = text({ Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -40, 1, 0), Text = "Keybinds", FontFace = Fonts.Semibold, TextSize = TS - 1, Parent = head })
    paint(t, "TextColor3", "Text")
    line(kb, "Line", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 1) })
    local body = frame({ Position = UDim2.fromOffset(0, 35), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = kb })
    pad(body, 0, 4, 0, 6)
    list(body, false, 0)
    draggable(head, kb)
    Overlay.Binds = { Frame = kb, Body = body, Pending = false }
end

function Library:SetKeybindList(v)
    Overlay.Binds.Frame.Visible = v and true or false
end

function Library:_bindsChanged()
    local kb = Overlay.Binds
    if kb.Pending or self.Unloaded then return end
    kb.Pending = true
    task.defer(function()
        kb.Pending = false
        for _, ch in ipairs(kb.Body:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end
        local n = 0
        for _, e in ipairs(self._binds) do
            local shown = e.Value ~= nil and not e.Passive and (not e.Owner or e.Owner.Value)
            if shown then
                n += 1
                local on = e:IsActive()
                local r = frame({ Size = UDim2.new(1, 0, 0, 24), LayoutOrder = n, Parent = kb.Body })
                text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -100, 1, 0), Text = tostring(e.Text or "bind"), TextSize = TS - 1, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = on and Theme.Text or Theme.Dim, Parent = r })
                text({
                    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(84, 18),
                    Text = self:_keyName(e.Value):upper() .. "  " .. e.Mode:lower(), TextSize = TS - 3, FontFace = Fonts.Semibold,
                    TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = on and Theme.Accent or Theme.Dim, Parent = r,
                })
            end
        end
        if n == 0 then
            text({ Size = UDim2.new(1, 0, 0, 24), Text = "no binds yet", TextSize = TS - 1, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Dim, Parent = kb.Body })
        end
    end)
end

-- search
Search = { Results = {}, Rows = {}, Index = 1, Open = false }
do
    local pop = popupShell(330)
    pop.Visible = false
    pad(pop, 4, 4, 4, 4)
    list(pop, false, 2)
    Search.Frame = pop
end

local function fuzzy(q, s)
    local i = s:find(q, 1, true)
    if i then return 200 - i * 2 - #s * 0.2 + (i == 1 and 60 or 0) end
    local j, score = 1, 0
    for ch in q:gmatch(".") do
        local k = s:find(ch, j, true)
        if not k then return nil end
        score += (k == j) and 4 or 1
        j = k + 1
    end
    return score - #s * 0.2
end

function Search.Attach(w)
    Search.Window = w
    local box, shell, icon = w.SearchBox, w.SearchShell, w.SearchIcon
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if box:IsFocused() then Search.Run(box.Text) end
    end)
    box.Focused:Connect(function()
        tween(shell, { BackgroundColor3 = Theme.FieldHi }, Motion.Fast)
        iconColor(icon, Theme.Accent, Motion.Fast)
        Search.Run(box.Text)
    end)
    box.FocusLost:Connect(function(enter)
        tween(shell, { BackgroundColor3 = Theme.Field }, Motion.Fast)
        iconColor(icon, Theme.Dim, Motion.Fast)
        if enter and Search.Open then
            Search.Go(Search.Results[Search.Index])
            return
        end
        task.delay(0.2, function()
            if not box:IsFocused() then Search.Close() end
        end)
    end)
end

function Search.Close()
    Search.Open = false
    Search.Frame.Visible = false
end

function Search.Paint()
    for i, r in ipairs(Search.Rows) do
        local sel = i == Search.Index
        tween(r.Button, { BackgroundTransparency = sel and 0 or 1 }, Motion.Fast)
        tween(r.Title, { TextColor3 = sel and Theme.Text or Theme.Sub }, Motion.Fast)
    end
end

function Search.Move(d)
    local n = #Search.Results
    if n == 0 then return end
    Search.Index = (Search.Index - 1 + d) % n + 1
    Search.Paint()
end

function Search.Run(q)
    local w = Search.Window
    q = q:lower():gsub("^%s+", ""):gsub("%s+$", "")
    if q == "" or not w then Search.Close() return end
    local scored = {}
    for _, en in ipairs(Library._search) do
        if en.Window == w then
            local s = fuzzy(q, en.Text:lower())
            if s then table.insert(scored, { s, en }) end
        end
    end
    table.sort(scored, function(a, b) return a[1] > b[1] end)
    Search.Results = {}
    for i = 1, math.min(#scored, 7) do Search.Results[i] = scored[i][2] end
    Search.Index = 1

    local pop = Search.Frame
    for _, ch in ipairs(pop:GetChildren()) do
        if ch:IsA("GuiObject") then ch:Destroy() end
    end
    Search.Rows = {}
    if #Search.Results == 0 then
        text({ Size = UDim2.new(1, 0, 0, 34), Text = "nothing matches \"" .. q .. "\"", TextSize = TS - 1, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Dim, Parent = pop })
    end
    for i, en in ipairs(Search.Results) do
        local b = button({ Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Field, BackgroundTransparency = 1, LayoutOrder = i, Parent = pop })
        corner(b, 6)
        local ic = drawIcon(en.Element and "right" or "list", 12, Theme.Dim, b)
        ic.Position = UDim2.new(0, 10, 0.5, -6)
        local t = text({ Position = UDim2.fromOffset(30, 5), Size = UDim2.new(1, -38, 0, 16), Text = en.Text, TextSize = TS - 1, TextColor3 = Theme.Sub, TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
        text({ Position = UDim2.fromOffset(30, 21), Size = UDim2.new(1, -38, 0, 14), Text = en.Path or "", TextSize = TS - 3, FontFace = Fonts.Regular, TextColor3 = Theme.Dim, TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
        b.MouseEnter:Connect(function()
            Search.Index = i
            Search.Paint()
        end)
        b.MouseButton1Down:Connect(function() Search.Go(en) end)
        Search.Rows[i] = { Button = b, Title = t }
    end
    local h = math.max(1, #Search.Results) * 42 - 2 + 8
    if #Search.Results == 0 then h = 42 end
    pop.Size = UDim2.fromOffset(330, h)
    placePopup(pop, w.SearchShell, 330, h, 6, true)
    pop.Visible = true
    Search.Open = true
    Search.Paint()
end

function Search.Go(en)
    if not en then return end
    local w = Search.Window
    Search.Close()
    if w then
        local box = w.SearchBox
        if box:IsFocused() then box:ReleaseFocus() end
        box.Text = ""
    end
    w = en.Window or w
    if not w then return end
    if not w.Visible then w:SetVisible(true) end
    if en.Page then w:SelectPage(en.Page) end
    if en.Page and en.Tab then en.Page:SelectTab(en.Tab) end
    local row, tab = en.Row, en.Tab
    if not (row and tab) then return end
    task.spawn(function()
        RunService.RenderStepped:Wait()
        RunService.RenderStepped:Wait()
        if not row.Parent then return end
        local s = tab.Scroll
        local k = Library.Scale * w.Pop.Scale
        local y = (row.AbsolutePosition.Y - s.AbsolutePosition.Y) / k + s.CanvasPosition.Y - 60
        local maxY = math.max(0, (s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y) / k)
        tween(s, { CanvasPosition = Vector2.new(0, math.clamp(y, 0, maxY)) }, Motion.Slow)
        local flash = frame({ Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.8, ZIndex = 8, Parent = row })
        corner(flash, 6)
        task.wait(Library.Animations and 0.35 or 0.6)
        tween(flash, { BackgroundTransparency = 1 }, 0.9, Enum.EasingStyle.Sine)
        task.delay(1, function() flash:Destroy() end)
    end)
end

function Search.Focus()
    local w = Search.Window
    if not w then return end
    if not w.Visible then w:SetVisible(true) end
    task.defer(function() w.SearchBox:CaptureFocus() end)
end

-- input
local function bindMatches(k, input)
    if k.EnumType == Enum.KeyCode then return input.KeyCode == k end
    return input.UserInputType == k
end

connect(UserInputService.InputBegan, function(input, gp)
    if Library.Unloaded then return end
    local t = input.UserInputType
    local KB = Enum.UserInputType.Keyboard

    local e = Library._listening
    if e then
        if t == KB then
            local kc = input.KeyCode
            if kc == Enum.KeyCode.Escape then
                Library:_stopListen()
            elseif kc == Enum.KeyCode.Backspace or kc == Enum.KeyCode.Delete then
                e:Set(nil)
                Library:_stopListen()
            elseif kc ~= Enum.KeyCode.Unknown then
                e:Set(kc)
                Library:_stopListen()
            end
            return
        elseif t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3 then
            e:Set(t)
            Library:_stopListen()
            return
        elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
            if not inside(e.Chip, pointer(input)) then Library:_stopListen() end
            return
        end
        return
    end

    if isClick(input) or t == Enum.UserInputType.MouseButton2 then
        local p = pointer(input)
        for i = #Popups, 1, -1 do
            local en = Popups[i]
            if inside(en.frame, p) or (en.anchor and inside(en.anchor, p)) then break end
            closePopup(en)
        end
    end

    if t == KB then
        local kc = input.KeyCode
        local focused = UserInputService:GetFocusedTextBox()
        if Search.Open and Search.Window and focused == Search.Window.SearchBox then
            if kc == Enum.KeyCode.Down then Search.Move(1)
            elseif kc == Enum.KeyCode.Up then Search.Move(-1)
            elseif kc == Enum.KeyCode.Escape then
                focused:ReleaseFocus()
                Search.Close()
            end
            return
        end
        if focused then return end
        if kc == Enum.KeyCode.Escape and #Popups > 0 then
            closePopup(Popups[#Popups])
            return
        end
        if kc == Library.MenuKey then
            Library:Toggle()
            return
        end
        local ctrl = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
        if ctrl and kc == Enum.KeyCode.K then
            Search.Focus()
            return
        end
    elseif gp and t ~= Enum.UserInputType.MouseButton2 and t ~= Enum.UserInputType.MouseButton3 then
        return
    end

    for _, b in ipairs(Library._binds) do
        if b.Value and bindMatches(b.Value, input) and b:_canFire() then b:_press() end
    end
end)

connect(UserInputService.InputEnded, function(input)
    if Library.Unloaded then return end
    for _, b in ipairs(Library._binds) do
        if b.Value and bindMatches(b.Value, input) then b:_release() end
    end
end)

-- mobile
if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
    local mb = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 72), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Theme.Panel, Parent = TopGui })
    paint(mb, "BackgroundColor3", "Panel")
    corner(mb, FULL)
    stroke(mb, "LineHi")
    local g = text({ Size = UDim2.fromScale(1, 1), Text = "e", FontFace = Fonts.Bold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Parent = mb })
    paint(g, "TextColor3", "Accent")
    local moved = false
    mb.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        moved = false
        local start, from = pointer(input), mb.Position
        trackDrag(function(p)
            local d = (p - start) / Library.Scale
            if d.Magnitude > 6 then moved = true end
            mb.Position = UDim2.new(from.X.Scale, from.X.Offset + d.X, from.Y.Scale, from.Y.Offset + d.Y)
        end)
    end)
    mb.MouseButton1Click:Connect(function()
        if not moved then Library:Toggle() end
    end)
end

-- settings
local SETTINGS_FILE = Library.Folder .. "/settings.json"
Library.Prefs = { watermark = true, keybinds = false }

function Library:_setSetting(k, v)
    self.Prefs[k] = v
    writeJson(SETTINGS_FILE, self.Prefs)
end

function Library:_loadSettings()
    local s = readJson(SETTINGS_FILE)
    if type(s) == "table" then
        for k, v in pairs(s) do self.Prefs[k] = v end
    end
    local p = self.Prefs
    if type(p.base) == "string" and self.Bases[p.base] then self:SetBase(p.base) end
    if type(p.accent) == "string" then
        local c = fromHex(p.accent)
        if c then self:SetAccent(c) end
    end
    if type(p.scale) == "number" then self:SetScale(p.scale) end
    if type(p.menuKey) == "string" then
        local k = toKey(p.menuKey)
        if k then self.MenuKey = k end
    end
    if p.animations ~= nil then self.Animations = p.animations and true or false end
    if p.notifications ~= nil then self.Notifications = p.notifications and true or false end
    self:SetWatermark(p.watermark ~= false)
    self:SetKeybindList(p.keybinds == true)
end

-- configs
local function configName(n)
    n = tostring(n or ""):gsub("[^%w%-_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return n ~= "" and n or nil
end

local function configPath(n)
    return Library.Folder .. "/configs/" .. n .. ".json"
end

function Library:ListConfigs()
    local out = {}
    local dir = self.Folder .. "/configs"
    if not (canFile and listfiles and isfolder) or not isfolder(dir) then return out end
    local ok, files = pcall(listfiles, dir)
    if not ok then return out end
    for _, f in ipairs(files) do
        local n = tostring(f):match("([^/\\]+)%.json$")
        if n then table.insert(out, n) end
    end
    table.sort(out)
    return out
end

function Library:SaveConfig(name)
    name = configName(name)
    if not name then return false, "pick a name first" end
    if not canFile then return false, "this executor can't write files" end
    local flags = {}
    for flag, e in pairs(self.Options) do
        if not e.Options.NoSave and e._save then
            local ok, v = pcall(e._save, e)
            if ok and v ~= nil then flags[flag] = v end
        end
    end
    local ok = writeJson(configPath(name), { version = self.Version, saved = os.time(), flags = flags })
    return ok, ok and nil or "write failed"
end

function Library:LoadConfig(name)
    name = configName(name)
    if not name then return false, "pick a config first" end
    local data = readJson(configPath(name))
    if type(data) ~= "table" or type(data.flags) ~= "table" then return false, "couldn't read " .. name end
    for flag, v in pairs(data.flags) do
        local e = self.Options[flag]
        if e and not e.Options.NoSave and e._load then pcall(e._load, e, v) end
    end
    return true
end

function Library:DeleteConfig(name)
    name = configName(name)
    if not name or not (canFile and delfile) then return false end
    local path = configPath(name)
    if not isfile(path) then return false end
    return (pcall(delfile, path))
end

function Library:SetAutoload(name)
    self:_setSetting("autoload", name and configName(name) or nil)
end

function Library:LoadAutoload()
    local n = self.Prefs.autoload
    if type(n) ~= "string" then return false end
    local ok = self:LoadConfig(n)
    if ok then self:Notify({ Title = "config loaded", Text = "autoloaded " .. n, Type = "success", Icon = "folder" }) end
    return ok
end

-- settings page
function Window:AddSettings()
    local L = Library
    local page = self:AddPage({ Name = "Settings", Icon = "gear", Description = "interface, theme and your saved configs", Bottom = true })
    local ui = page:AddTab("Interface")
    local cfgTab = page:AddTab("Configs")

    local general = ui:AddCard({ Title = "Interface", Side = 1 })
    general:AddKeybind("ui_menu_key", {
        Text = "Menu key", Default = L.MenuKey, Passive = true, Modes = false, NoSave = true,
        Changed = function(k)
            if k then
                L.MenuKey = k
                L:_setSetting("menuKey", k.Name)
            end
        end,
    })
    local scales = { "80%", "90%", "100%", "110%", "125%" }
    general:AddDropdown("ui_scale", {
        Text = "Scale", Values = scales, Default = math.floor(L.Scale * 100 + 0.5) .. "%", NoSave = true, Width = 96,
        Callback = function(v)
            local s = (tonumber((tostring(v):gsub("%%", ""))) or 100) / 100
            L:SetScale(s)
            L:_setSetting("scale", s)
        end,
    })
    general:AddToggle("ui_watermark", {
        Text = "Watermark", Default = L.Prefs.watermark ~= false, NoSave = true,
        Callback = function(v) L:SetWatermark(v) L:_setSetting("watermark", v) end,
    })
    general:AddToggle("ui_keybinds", {
        Text = "Keybind list", Default = L.Prefs.keybinds == true, NoSave = true,
        Callback = function(v) L:SetKeybindList(v) L:_setSetting("keybinds", v) end,
    })
    general:AddToggle("ui_notifications", {
        Text = "Notifications", Default = L.Notifications, NoSave = true,
        Callback = function(v) L.Notifications = v L:_setSetting("notifications", v) end,
    })
    general:AddToggle("ui_animations", {
        Text = "Animations", Default = L.Animations, NoSave = true,
        Callback = function(v) L.Animations = v L:_setSetting("animations", v) end,
    })
    general:AddButton({ Text = "Center window", Icon = "target", Callback = function() self:Center() end })

    local theme = ui:AddCard({ Title = "Theme", Side = 2 })
    local custom
    local swatches = theme:AddSwatches("ui_accent_preset", {
        Text = "Accent", Values = L.Accents, Default = Theme.Accent, NoSave = true,
        Callback = function(c)
            L:SetAccent(c)
            L:_setSetting("accent", hex(c))
            if custom then custom:Set(c, true) end
        end,
    })
    custom = theme:AddColor("ui_accent", {
        Text = "Custom accent", Default = Theme.Accent, NoSave = true,
        Callback = function(c)
            L:SetAccent(c)
            L:_setSetting("accent", hex(c))
            swatches:Set(c, true)
        end,
    })
    local bases = {}
    for name in pairs(L.Bases) do table.insert(bases, name) end
    table.sort(bases)
    theme:AddDropdown("ui_base", {
        Text = "Base", Values = bases, Default = L.BaseName, NoSave = true, Width = 110,
        Callback = function(v)
            L:SetBase(v)
            L:_setSetting("base", v)
        end,
    })

    local about = ui:AddCard({ Title = "About", Side = 2 })
    about:AddParagraph({ Title = "example " .. L.Version, Text = "made by yari. settings save to " .. L.Folder .. "/settings.json and configs to " .. L.Folder .. "/configs." })
    about:AddButton({ Text = "Unload", Icon = "power", Style = "danger", Confirm = true, Callback = function() L:Unload() end })

    -- configs tab
    local cfg = cfgTab:AddCard({ Title = "Configs", Side = 1 })
    local list_ = cfg:AddList("ui_config_list", { Rows = 5, Values = L:ListConfigs(), Empty = "no configs saved yet", NoSave = true })
    local nameBox = cfg:AddInput("ui_config_name", { Placeholder = "config name", NoSave = true, MaxLength = 32 })
    list_:OnChanged(function(v) if v then nameBox:Set(v, true) end end)
    local function refresh() list_:SetValues(L:ListConfigs()) end
    local function picked() return configName(nameBox.Value) or list_.Value end
    cfg:AddButtons({
        { Text = "Save", Icon = "save", Style = "primary", Callback = function()
            local n = picked()
            local ok, err = L:SaveConfig(n)
            refresh()
            if ok then list_:Set(configName(n), true) end
            L:Notify({ Title = ok and "saved" or "couldn't save", Text = ok and ("saved " .. configName(n)) or err, Type = ok and "success" or "error", Icon = "save" })
        end },
        { Text = "Load", Icon = "download", Callback = function()
            local n = picked()
            local ok, err = L:LoadConfig(n)
            L:Notify({ Title = ok and "loaded" or "couldn't load", Text = ok and ("loaded " .. tostring(configName(n))) or err, Type = ok and "success" or "error", Icon = "folder" })
        end },
    })
    cfg:AddButtons({
        { Text = "Delete", Icon = "trash", Style = "danger", Confirm = true, Callback = function()
            local n = picked()
            local ok = L:DeleteConfig(n)
            refresh()
            L:Notify({ Title = ok and "deleted" or "nothing deleted", Text = ok and ("removed " .. tostring(configName(n))) or "that config doesn't exist", Type = ok and "warn" or "error", Icon = "trash" })
        end },
        { Text = "Refresh", Icon = "refresh", Callback = refresh },
    })

    local auto = cfgTab:AddCard({ Title = "Autoload", Description = "loads a config the moment the script starts", Side = 2 })
    local status = auto:AddLabel("", { Dim = true })
    local function showAuto()
        local n = L.Prefs.autoload
        status:SetText(type(n) == "string" and ("current: " .. n) or "nothing set")
    end
    showAuto()
    auto:AddButtons({
        { Text = "Use selected", Icon = "check", Callback = function()
            local n = picked()
            if not configName(n) then
                L:Notify({ Title = "pick a config", Text = "select one from the list first", Type = "warn" })
                return
            end
            L:SetAutoload(n)
            showAuto()
        end },
        { Text = "Clear", Icon = "x", Callback = function()
            L:SetAutoload(nil)
            showAuto()
        end },
    })
    auto:AddParagraph({ Text = "configs keep every setting except the ones on this page. the interface options above are remembered on their own." })
    return page
end

-- unload
function Library:OnUnload(fn)
    table.insert(self._onUnload, fn)
    return fn
end

function Library:Unload()
    if self.Unloaded then return end
    for _, w in ipairs(self.Windows) do pcall(function() w:SetVisible(false) end) end
    self.Unloaded = true
    self:_stopListen()
    for _, b in ipairs(self._binds) do
        if b.Active and b.Mode == "Hold" then pcall(function() b:_setActive(false) end) end
    end
    for _, fn in ipairs(self._onUnload) do pcall(fn) end
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    for c in pairs(self._temp) do pcall(function() c:Disconnect() end) end
    task.delay(self.Animations and Motion.Base or 0, function()
        pcall(function() MainGui:Destroy() end)
        pcall(function() TopGui:Destroy() end)
    end)
    if env.ExampleUI == self then env.ExampleUI = nil end
end

Library.Util = {
    new = new, frame = frame, text = text, button = button, corner = corner, stroke = stroke, pad = pad,
    list = list, tween = tween, connect = connect, paint = paint, drawIcon = drawIcon, iconColor = iconColor,
    hex = hex, fromHex = fromHex, Theme = Theme, Fonts = Fonts, Motion = Motion,
}

Library:_loadSettings()
return Library
