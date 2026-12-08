local Players    = game:GetService("Players")
local Lighting   = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService  = game:GetService("TeleportService")

local Library = (function()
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
    Version       = "2.0.0",
    Folder        = "example",
    Flags         = {},
    Options       = {},
    Animations    = true,
    Notifications = true,
    Scale         = 1,
    MenuKey       = Enum.KeyCode.RightShift,
    Unloaded      = false,
    Windows       = {},
    _conns        = {},
    _onUnload     = {},
    _onTheme      = {},
    _search       = {},
    _binds        = {},
    _deps         = {},
}
env.ExampleUI = Library

-- theme

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local Theme = {
    Accent   = rgb(139, 124, 255),
    Bg       = rgb(12, 13, 18),
    Rail     = rgb(15, 16, 22),
    Panel    = rgb(19, 20, 27),
    Field    = rgb(26, 28, 36),
    FieldHi  = rgb(35, 37, 47),
    Stroke   = rgb(33, 35, 45),
    StrokeHi = rgb(50, 53, 66),
    Text     = rgb(236, 238, 245),
    Sub      = rgb(164, 168, 184),
    Dim      = rgb(104, 108, 124),
    Knob     = rgb(112, 116, 132),
    Good     = rgb(86, 214, 148),
    Warn     = rgb(242, 192, 84),
    Bad      = rgb(242, 98, 106),
}
Library.Theme = Theme

Library.Bases = {
    Midnight = {
        Bg = rgb(12, 13, 18), Rail = rgb(15, 16, 22), Panel = rgb(19, 20, 27), Field = rgb(26, 28, 36),
        FieldHi = rgb(35, 37, 47), Stroke = rgb(33, 35, 45), StrokeHi = rgb(50, 53, 66),
        Text = rgb(236, 238, 245), Sub = rgb(164, 168, 184), Dim = rgb(104, 108, 124), Knob = rgb(112, 116, 132),
    },
    Graphite = {
        Bg = rgb(14, 14, 15), Rail = rgb(17, 17, 18), Panel = rgb(22, 22, 24), Field = rgb(30, 30, 33),
        FieldHi = rgb(40, 40, 44), Stroke = rgb(37, 37, 41), StrokeHi = rgb(56, 56, 61),
        Text = rgb(240, 240, 242), Sub = rgb(170, 170, 176), Dim = rgb(110, 110, 117), Knob = rgb(118, 118, 125),
    },
    Abyss = {
        Bg = rgb(6, 6, 8), Rail = rgb(9, 9, 12), Panel = rgb(13, 13, 17), Field = rgb(20, 20, 26),
        FieldHi = rgb(28, 28, 36), Stroke = rgb(26, 26, 33), StrokeHi = rgb(42, 42, 52),
        Text = rgb(232, 232, 240), Sub = rgb(156, 156, 172), Dim = rgb(96, 96, 112), Knob = rgb(104, 104, 120),
    },
}

Library.Accents = {
    rgb(139, 124, 255),
    rgb(92, 170, 255),
    rgb(72, 210, 162),
    rgb(255, 152, 108),
    rgb(255, 106, 152),
    rgb(240, 200, 80),
    rgb(232, 234, 240),
}

local function derive()
    local a = Theme.Accent
    local lum = 0.299 * a.R + 0.587 * a.G + 0.114 * a.B
    Theme.OnAccent = lum > 0.72 and rgb(18, 18, 22) or rgb(255, 255, 255)
    Theme.AccentSoft = Theme.Panel:Lerp(a, 0.16)
    Theme.AccentHi = a:Lerp(Color3.new(1, 1, 1), 0.12)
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

local function tween(inst, props, t, style, dir)
    if not Library.Animations or t == 0 then
        for k, v in pairs(props) do inst[k] = v end
        return nil
    end
    local tw = TweenService:Create(inst, TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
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
    paint(s, "Color", key or "Stroke")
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
    return pcall(function() writefile(path, HttpService:JSONEncode(data)) end)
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
local function measure(str, size, font)
    font = font or Fonts.Medium
    local key = str .. "|" .. size .. "|" .. font.Weight.Name
    if measured[key] then return measured[key] end
    local ok, v = pcall(function()
        local p = Instance.new("GetTextBoundsParams")
        p.Text, p.Size, p.Font, p.Width = str, size, font, 1e4
        return TextService:GetTextBoundsAsync(p)
    end)
    if not ok then v = TextService:GetTextSize(str, size, Enum.Font.GothamMedium, Vector2.new(1e4, 1e4)) end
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

local function placePopup(pop, anchor, w, h, gap)
    gap = gap or 6
    local a = toUnits(TopGui, anchor.AbsolutePosition)
    local as = anchor.AbsoluteSize / Library.Scale
    local view = viewUnits(TopGui)
    local x, y = a.X, a.Y + as.Y + gap
    if y + h > view.Y - 8 then y = a.Y - gap - h end
    x = math.clamp(x, 8, math.max(8, view.X - w - 8))
    y = math.clamp(y, 8, math.max(8, view.Y - h - 8))
    pop.Position = UDim2.fromOffset(x, y)
end

local function popupShell(w)
    local pop = frame({
        Size = UDim2.fromOffset(w, 0), BackgroundColor3 = Theme.Panel, ClipsDescendants = true,
        ZIndex = 50, Parent = TopGui,
    })
    paint(pop, "BackgroundColor3", "Panel")
    corner(pop, 8)
    stroke(pop, "StrokeHi")
    return pop
end

-- tooltip
local Tip = frame({
    AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = Theme.FieldHi, Visible = false,
    ZIndex = 200, Parent = TopGui,
})
paint(Tip, "BackgroundColor3", "FieldHi")
corner(Tip, 6)
stroke(Tip, "StrokeHi")
pad(Tip, 8, 5, 8, 5)
local TipText = text({
    AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextSize = TS - 1,
    FontFace = Fonts.Regular, ZIndex = 201, Parent = Tip,
})
paint(TipText, "TextColor3", "Sub")
new("UISizeConstraint", { MaxSize = Vector2.new(260, 400), Parent = TipText })
TipText.TextWrapped = true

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
        task.delay(side and 0.05 or 0.45, function()
            if mine ~= token then return end
            local str = type(content) == "function" and content() or content
            if not str or str == "" then return end
            tipOwner = obj
            TipText.Text = str
            Tip.Visible = true
            if side == "right" then
                local a = toUnits(TopGui, obj.AbsolutePosition)
                local s = obj.AbsoluteSize / Library.Scale
                Tip.Position = UDim2.fromOffset(a.X + s.X + 10, a.Y + s.Y / 2 - 12)
            else
                drop(tipFollow)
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

local Icons = {
    crosshair = { { "c", 8, 8, 5.6 }, { "l", 8, 1.2, 8, 4.4 }, { "l", 8, 11.6, 8, 14.8 }, { "l", 1.2, 8, 4.4, 8 }, { "l", 11.6, 8, 14.8, 8 }, { "d", 8, 8, 1.1 } },
    eye       = { { "r", 1.4, 4.2, 13.2, 7.6, 3.8 }, { "c", 8, 8, 2.1 } },
    bolt      = { { "l", 9.4, 1.6, 3.6, 9, 7.9, 9, 6.6, 14.4, 12.4, 7, 8.1, 7, 9.4, 1.6 } },
    folder    = { { "l", 1.6, 13, 1.6, 3.4, 6.1, 3.4, 7.6, 5.4, 14.4, 5.4, 14.4, 13, 1.6, 13 } },
    search    = { { "c", 7, 7, 4.6 }, { "l", 10.5, 10.5, 14.4, 14.4, w = 1.2 } },
    user      = { { "c", 8, 5.2, 3 }, { "a", 8, 15.5, 6, 200, 340 } },
    users     = { { "c", 6, 5.4, 2.6 }, { "a", 6, 15, 5, 200, 340 }, { "a", 11, 5.4, 2.4, -80, 120 }, { "a", 11.5, 14.6, 4.2, 250, 340 } },
    check     = { { "l", 3, 8.4, 6.6, 12, 13, 4.6, w = 1.2 } },
    x         = { { "l", 4, 4, 12, 12 }, { "l", 12, 4, 4, 12 } },
    plus      = { { "l", 8, 3, 8, 13 }, { "l", 3, 8, 13, 8 } },
    minus     = { { "l", 3, 8, 13, 8 } },
    down      = { { "l", 4, 6, 8, 10, 12, 6 } },
    up        = { { "l", 4, 10, 8, 6, 12, 10 } },
    right     = { { "l", 6, 4, 10, 8, 6, 12 } },
    left      = { { "l", 10, 4, 6, 8, 10, 12 } },
    save      = { { "r", 2, 2, 12, 12, 2 }, { "l", 5, 2, 5, 5.6, 10.6, 5.6, 10.6, 2 }, { "r", 5, 9.2, 6, 4.8, 1 } },
    trash     = { { "l", 2.4, 4.4, 13.6, 4.4 }, { "l", 6, 4.4, 6.5, 2.2, 9.5, 2.2, 10, 4.4 }, { "l", 3.8, 4.4, 4.6, 14, 11.4, 14, 12.2, 4.4 }, { "l", 6.7, 7.4, 6.7, 11 }, { "l", 9.3, 7.4, 9.3, 11 } },
    globe     = { { "c", 8, 8, 6.4 }, { "r", 5.2, 1.6, 5.6, 12.8, 2.8 }, { "l", 1.6, 8, 14.4, 8 } },
    layers    = { { "l", 8, 1.6, 14.4, 4.8, 8, 8, 1.6, 4.8, 8, 1.6 }, { "l", 1.6, 8.2, 8, 11.4, 14.4, 8.2 }, { "l", 1.6, 11.4, 8, 14.6, 14.4, 11.4 } },
    palette   = { { "c", 8, 8, 6.4 }, { "d", 5.2, 6.4, 1.1 }, { "d", 8.4, 4.6, 1.1 }, { "d", 11.2, 6.6, 1.1 }, { "d", 9.6, 10.8, 1.5 } },
    bell      = { { "l", 3, 11.8, 4.3, 10.2, 4.3, 7, 5.2, 4.6, 8, 3, 10.8, 4.6, 11.7, 7, 11.7, 10.2, 13, 11.8, 3, 11.8 }, { "l", 6.6, 14, 9.4, 14 } },
    power     = { { "a", 8, 8.8, 5.4, -50, 230 }, { "l", 8, 1.6, 8, 7.6 } },
    refresh   = { { "a", 8, 8, 5.4, -40, 250 }, { "l", 13.6, 1.8, 12.2, 4.6, 9.2, 3.8 } },
    info      = { { "c", 8, 8, 6.4 }, { "l", 8, 7.2, 8, 11.4 }, { "d", 8, 4.9, 0.95 } },
    warn      = { { "l", 8, 1.8, 14.6, 13.6, 1.4, 13.6, 8, 1.8 }, { "l", 8, 6.4, 8, 9.4 }, { "d", 8, 11.5, 0.9 } },
    success   = { { "c", 8, 8, 6.4 }, { "l", 5, 8.2, 7.2, 10.4, 11.2, 6 } },
    error     = { { "c", 8, 8, 6.4 }, { "l", 5.8, 5.8, 10.2, 10.2 }, { "l", 10.2, 5.8, 5.8, 10.2 } },
    home      = { { "l", 1.8, 7.6, 8, 2.4, 14.2, 7.6 }, { "l", 3.6, 6.2, 3.6, 14, 12.4, 14, 12.4, 6.2 } },
    music     = { { "l", 6, 12.4, 6, 3, 13.4, 1.8, 13.4, 11 }, { "d", 4.2, 12.6, 1.9 }, { "d", 11.6, 11, 1.9 } },
    keyboard  = { { "r", 1.4, 4, 13.2, 8.4, 2 }, { "d", 4.4, 6.9, 0.7 }, { "d", 6.8, 6.9, 0.7 }, { "d", 9.2, 6.9, 0.7 }, { "d", 11.6, 6.9, 0.7 }, { "l", 5, 9.8, 11, 9.8 } },
    list      = { { "l", 5.6, 4, 14, 4 }, { "l", 5.6, 8, 14, 8 }, { "l", 5.6, 12, 14, 12 }, { "d", 2.6, 4, 0.9 }, { "d", 2.6, 8, 0.9 }, { "d", 2.6, 12, 0.9 } },
    sliders   = { { "l", 2, 4.6, 14, 4.6 }, { "l", 2, 11.4, 14, 11.4 }, { "d", 10.4, 4.6, 2 }, { "d", 5.6, 11.4, 2 } },
    download  = { { "l", 8, 2, 8, 10.4 }, { "l", 4.6, 7, 8, 10.4, 11.4, 7 }, { "l", 2.4, 14, 13.6, 14 } },
    upload    = { { "l", 8, 10.6, 8, 2.2 }, { "l", 4.6, 5.6, 8, 2.2, 11.4, 5.6 }, { "l", 2.4, 14, 13.6, 14 } },
    copy      = { { "r", 5.2, 5.2, 9.2, 9.2, 2 }, { "l", 2.6, 10.6, 1.6, 10.6, 1.6, 1.6, 10.6, 1.6, 10.6, 2.6 } },
    sparkle   = { { "l", 8, 1.4, 8, 14.6 }, { "l", 1.4, 8, 14.6, 8 }, { "l", 4.4, 4.4, 11.6, 11.6 }, { "l", 11.6, 4.4, 4.4, 11.6 } },
    shield    = { { "l", 8, 1.5, 13.5, 3.8, 13.5, 8, 12, 11.2, 8, 14.5, 4, 11.2, 2.5, 8, 2.5, 3.8, 8, 1.5 } },
    target    = { { "c", 8, 8, 6.4 }, { "c", 8, 8, 3.4 }, { "d", 8, 8, 1 } },
    grid      = { { "r", 2, 2, 5, 5, 1.4 }, { "r", 9, 2, 5, 5, 1.4 }, { "r", 2, 9, 5, 5, 1.4 }, { "r", 9, 9, 5, 5, 1.4 } },
    play      = { { "l", 4.6, 2.6, 13, 8, 4.6, 13.4, 4.6, 2.6 } },
    pause     = { { "l", 5.4, 3, 5.4, 13, w = 1.2 }, { "l", 10.6, 3, 10.6, 13, w = 1.2 } },
    sun       = { { "c", 8, 8, 2.8 } },
    gear      = { { "c", 8, 8, 2.1 }, { "c", 8, 8, 4.6 } },
    dot       = { { "d", 8, 8, 2.6 } },
    command   = { { "r", 1.6, 1.6, 12.8, 12.8, 3.4 }, { "l", 5.2, 10.8, 8, 8, 5.2, 5.2 }, { "l", 8.8, 10.8, 11, 10.8 } },
    link      = { { "r", 1.6, 5.6, 7, 4.8, 2.4 }, { "r", 7.4, 5.6, 7, 4.8, 2.4 } },
}

for k = 0, 7 do
    local a = k * math.pi / 4
    local c, s = math.cos(a), math.sin(a)
    table.insert(Icons.sun, { "l", 8 + c * 4.6, 8 + s * 4.6, 8 + c * 6.6, 8 + s * 6.6 })
    table.insert(Icons.gear, { "l", 8 + c * 4.6, 8 + s * 4.6, 8 + c * 6.7, 8 + s * 6.7, w = 1.5 })
end
Icons.settings, Icons.visuals, Icons.combat, Icons.world = Icons.gear, Icons.eye, Icons.crosshair, Icons.globe
Library.Icons = Icons

local iconParts = setmetatable({}, { __mode = "k" })

local function drawIcon(name, size, color, parent, z)
    size = size or 16
    z = z or 1
    local holder = frame({ Size = UDim2.fromOffset(size, size), ZIndex = z, Parent = parent })
    local parts = {}
    iconParts[holder] = parts

    if type(name) == "string" and (name:find("^rbxasset") or name:find("^rbxthumb") or name:find("^http")) then
        local img = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = name, ImageColor3 = color, ZIndex = z, Parent = holder })
        table.insert(parts, { img, "ImageColor3" })
        return holder
    end

    local def = Icons[name]
    if not def then return holder end
    local u = size / 16

    local function segment(x1, y1, x2, y2, th)
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local seg = frame({
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
            Size = UDim2.fromOffset(len + th, th), Rotation = math.deg(math.atan2(dy, dx)),
            BackgroundColor3 = color, ZIndex = z, Parent = holder,
        })
        corner(seg, FULL)
        table.insert(parts, { seg, "BackgroundColor3" })
    end

    for _, s in ipairs(def) do
        local kind = s[1]
        local th = math.max(1, 1.45 * u * (s.w or 1))
        if kind == "l" then
            for i = 2, #s - 3, 2 do
                segment(s[i] * u, s[i + 1] * u, s[i + 2] * u, s[i + 3] * u, th)
            end
        elseif kind == "a" then
            local cx, cy, r, a0, a1 = s[2] * u, s[3] * u, s[4] * u, math.rad(s[5]), math.rad(s[6])
            local steps = math.max(4, math.floor(math.abs(a1 - a0) / math.rad(22)))
            local px, py = cx + math.cos(a0) * r, cy + math.sin(a0) * r
            for i = 1, steps do
                local a = a0 + (a1 - a0) * i / steps
                local nx, ny = cx + math.cos(a) * r, cy + math.sin(a) * r
                segment(px, py, nx, ny, th)
                px, py = nx, ny
            end
        elseif kind == "c" or kind == "d" then
            local r = s[4] * u
            local dot = frame({
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(s[2] * u, s[3] * u),
                Size = UDim2.fromOffset(r * 2, r * 2), ZIndex = z, Parent = holder,
            })
            corner(dot, FULL)
            if kind == "d" then
                dot.BackgroundTransparency = 0
                dot.BackgroundColor3 = color
                table.insert(parts, { dot, "BackgroundColor3" })
            else
                local st = new("UIStroke", { Color = color, Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = dot })
                table.insert(parts, { st, "Color" })
            end
        elseif kind == "r" or kind == "f" then
            local box = frame({
                Position = UDim2.fromOffset(s[2] * u, s[3] * u), Size = UDim2.fromOffset(s[4] * u, s[5] * u),
                ZIndex = z, Parent = holder,
            })
            corner(box, (s[6] or 0) * u)
            if kind == "f" then
                box.BackgroundTransparency = 0
                box.BackgroundColor3 = color
                table.insert(parts, { box, "BackgroundColor3" })
            else
                local st = new("UIStroke", { Color = color, Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = box })
                table.insert(parts, { st, "Color" })
            end
        end
    end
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
    local holder = drawIcon(name, size, Theme[key], parent, z)
    for _, p in ipairs(iconParts[holder]) do paint(p[1], p[2], key) end
    return holder
end

-- window

local Window = {}
Window.__index = Window
local Page = {}
Page.__index = Page
local Tab = {}
Tab.__index = Tab
local Container = {}
Container.__index = Container
local Element = {}
Element.__index = Element

local RAIL, HEAD, FOOT = 64, 68, 30

local Palette

local function iconButton(parent, icon, size, z)
    local b = button({ Size = UDim2.fromOffset(size or 32, size or 32), BackgroundColor3 = Theme.Field, ZIndex = z or 2, Parent = parent })
    paint(b, "BackgroundColor3", "Field")
    corner(b, 8)
    stroke(b, "Stroke")
    local ic = drawIcon(icon, 15, Theme.Sub, b, (z or 2) + 1)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    b.MouseEnter:Connect(function()
        tween(b, { BackgroundColor3 = Theme.FieldHi }, 0.12)
        iconColor(ic, Theme.Text, 0.12)
    end)
    b.MouseLeave:Connect(function()
        tween(b, { BackgroundColor3 = Theme.Field }, 0.12)
        iconColor(ic, Theme.Sub, 0.12)
    end)
    Library:OnTheme(function() iconColor(ic, Theme.Sub) end)
    return b, ic
end

function Library:CreateWindow(o)
    o = o or {}
    local settings = self:_loadSettings()
    local size = o.Size or Vector2.new(820, 560)
    if typeof(size) == "UDim2" then size = Vector2.new(size.X.Offset, size.Y.Offset) end

    local win = setmetatable({
        Title = o.Title or "example", Subtitle = o.Subtitle or ("v" .. self.Version),
        User = o.User or LocalPlayer.DisplayName, Pages = {}, Visible = true,
        MinSize = o.MinSize or Vector2.new(640, 430), Size = size,
    }, Window)
    table.insert(self.Windows, win)

    local shell = frame({ Name = "Window", Size = UDim2.fromOffset(size.X, size.Y), Parent = MainGui })
    shell.Position = UDim2.new(0.5, -size.X / 2, 0.5, -size.Y / 2)
    local popScale = new("UIScale", { Parent = shell })
    for i = 1, 4 do
        local spread = i * 6
        local sh = frame({
            Position = UDim2.fromOffset(-spread, -spread + 6), Size = UDim2.new(1, spread * 2, 1, spread * 2),
            BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.82 + i * 0.04, Parent = shell,
        })
        corner(sh, 12 + spread)
    end

    local body = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Bg, Parent = shell })
    paint(body, "BackgroundColor3", "Bg")
    corner(body, 12)
    stroke(body, "Stroke")

    local haze = frame({ Position = UDim2.fromOffset(RAIL, 0), Size = UDim2.new(1, -RAIL, 0, 220), BackgroundColor3 = Theme.Accent, Parent = body })
    paint(haze, "BackgroundColor3", "Accent")
    corner(haze, 12)
    new("UIGradient", {
        Rotation = 35,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.86), NumberSequenceKeypoint.new(0.45, 0.97), NumberSequenceKeypoint.new(1, 1),
        }),
        Parent = haze,
    })

    -- rail
    local rail = frame({ Size = UDim2.new(0, RAIL, 1, 0), BackgroundColor3 = Theme.Rail, Parent = body })
    paint(rail, "BackgroundColor3", "Rail")
    corner(rail, 12)
    local railFill = frame({ Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 12, 1, 0), BackgroundColor3 = Theme.Rail, Parent = rail })
    paint(railFill, "BackgroundColor3", "Rail")
    local railEdge = frame({ Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = Theme.Stroke, Parent = rail })
    paint(railEdge, "BackgroundColor3", "Stroke")

    local logo = frame({ Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Theme.Accent, Active = true, Parent = rail })
    paint(logo, "BackgroundColor3", "Accent")
    corner(logo, 12)
    new("UIGradient", { Rotation = 45, Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(165, 165, 170)), Parent = logo })
    local glyph = text({
        Text = o.Logo or win.Title:sub(1, 1):lower(), FontFace = Fonts.Bold, TextSize = 22,
        Position = UDim2.fromOffset(0, -1), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = logo,
    })
    paint(glyph, "TextColor3", "OnAccent")

    local nav = frame({ Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = rail })
    list(nav, false, 6, Enum.HorizontalAlignment.Center)
    local navBottom = frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -62), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = rail })
    list(navBottom, false, 6, Enum.HorizontalAlignment.Center)

    local marker = frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, -40), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = Theme.Accent, ZIndex = 3, Parent = rail })
    paint(marker, "BackgroundColor3", "Accent")
    corner(marker, 2)

    local avatar = new("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(34, 34),
        BackgroundColor3 = Theme.Field, BorderSizePixel = 0,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", Parent = rail,
    })
    paint(avatar, "BackgroundColor3", "Field")
    corner(avatar, FULL)
    stroke(avatar, "StrokeHi")
    local online = frame({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 1, 1, 1), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Theme.Good, Parent = avatar })
    paint(online, "BackgroundColor3", "Good")
    corner(online, FULL)
    stroke(online, "Rail", 0, 2)
    attachTip(avatar, function() return win.User .. "  -  @" .. LocalPlayer.Name end, "right")

    -- header
    local main = frame({ Position = UDim2.fromOffset(RAIL, 0), Size = UDim2.new(1, -RAIL, 1, 0), Parent = body })
    local header = frame({ Size = UDim2.new(1, 0, 0, HEAD), Parent = main })
    local handle = frame({ Size = UDim2.fromScale(1, 1), Active = true, Parent = header })
    local title = text({ Position = UDim2.fromOffset(26, 16), Size = UDim2.new(0.5, 0, 0, 22), FontFace = Fonts.Bold, TextSize = 21, Text = "", Parent = header })
    paint(title, "TextColor3", "Text")
    local subtitle = text({ Position = UDim2.fromOffset(26, 40), Size = UDim2.new(0.5, 0, 0, 16), FontFace = Fonts.Regular, TextSize = TS - 1, Text = "", Parent = header })
    paint(subtitle, "TextColor3", "Dim")

    local tools = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = header })
    list(tools, true, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    local searchBtn = iconButton(tools, "search")
    searchBtn.LayoutOrder = 2
    attachTip(searchBtn, "search every setting  (ctrl + k)")
    searchBtn.MouseButton1Click:Connect(function() if Palette then Palette:Open() end end)
    local hideBtn = iconButton(tools, "x")
    hideBtn.LayoutOrder = 3
    hideBtn.MouseButton1Click:Connect(function()
        win:SetVisible(false)
        Library:Notify({ Title = "menu hidden", Text = "press " .. Library:_keyName(Library.MenuKey) .. " to bring it back", Icon = "keyboard" })
    end)

    -- content + footer
    local content = frame({ Position = UDim2.fromOffset(0, HEAD), Size = UDim2.new(1, 0, 1, -HEAD - FOOT), ClipsDescendants = true, Parent = main })
    local foot = frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, FOOT), Parent = main })
    local footLine = frame({ Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 0, 1), BackgroundColor3 = Theme.Stroke, Parent = foot })
    paint(footLine, "BackgroundColor3", "Stroke")
    local brand = text({ Position = UDim2.fromOffset(26, 0), Size = UDim2.new(0.5, 0, 1, 0), FontFace = Fonts.Regular, TextSize = TS - 2, Parent = foot })
    paint(brand, "TextColor3", "Dim")
    brand.Text = win.Title .. "  /  " .. win.Subtitle .. "  /  " .. win.User
    local hints = text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), FontFace = Fonts.Regular, TextSize = TS - 2, TextXAlignment = Enum.TextXAlignment.Right, Parent = foot })
    paint(hints, "TextColor3", "Dim")

    local grip = button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -5, 1, -5), Size = UDim2.fromOffset(14, 14), ZIndex = 6, Parent = body })
    for _, d in ipairs({ { 10, 10 }, { 6, 10 }, { 10, 6 } }) do
        local dot = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(d[1], d[2]), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.Dim, ZIndex = 6, Parent = grip })
        paint(dot, "BackgroundColor3", "Dim")
        corner(dot, 1)
    end
    grip.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local start, from = pointer(input), shell.Size
        trackDrag(function(p)
            local d = (p - start) / Library.Scale
            local view = viewUnits(MainGui)
            local w = math.clamp(from.X.Offset + d.X, win.MinSize.X, view.X)
            local h = math.clamp(from.Y.Offset + d.Y, win.MinSize.Y, view.Y)
            shell.Size = UDim2.fromOffset(w, h)
            win.Size = Vector2.new(w, h)
        end)
    end)

    draggable(handle, shell)
    draggable(logo, shell)

    win.Shell, win.Body, win._pop = shell, body, popScale
    win._rail, win._nav, win._navBottom, win._marker = rail, nav, navBottom, marker
    win._title, win._subtitle, win._tools, win._content, win._hints = title, subtitle, tools, content, hints
    win:_updateHints()

    if Palette then Palette:Attach(win) end
    if settings.watermark ~= false then Library:SetWatermark(true) end
    if settings.keybinds ~= false then Library:SetKeybindList(true) end

    shell.Visible = true
    popScale.Scale = 0.95
    tween(popScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
    return win
end

function Window:_updateHints()
    self._hints.Text = "ctrl + k  search      " .. Library:_keyName(Library.MenuKey):lower() .. "  hide"
end

function Window:SetVisible(v)
    self.Visible = v
    if v then
        self.Shell.Visible = true
        self._pop.Scale = 0.96
        tween(self._pop, { Scale = 1 }, 0.22, Enum.EasingStyle.Back)
    else
        closeAllPopups()
        hideTip()
        tween(self._pop, { Scale = 0.96 }, 0.12)
        task.delay(Library.Animations and 0.12 or 0, function()
            if not self.Visible then self.Shell.Visible = false end
        end)
    end
end

function Window:Center()
    local s = self.Size
    tween(self.Shell, { Position = UDim2.new(0.5, -s.X / 2, 0.5, -s.Y / 2) }, 0.3)
end

function Library:Toggle()
    for _, w in ipairs(self.Windows) do w:SetVisible(not w.Visible) end
end

-- pages
function Window:AddPage(o)
    o = type(o) == "string" and { Name = o } or (o or {})
    local page = setmetatable({
        Window = self, Name = o.Name or "Page", Icon = o.Icon or "dot",
        Description = o.Description or "", Tabs = {}, _segW = 3,
    }, Page)
    table.insert(self.Pages, page)

    local btn = button({
        Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Theme.Field, BackgroundTransparency = 1,
        LayoutOrder = #self.Pages, ZIndex = 2, Parent = o.Bottom and self._navBottom or self._nav,
    })
    corner(btn, 10)
    local icon = drawIcon(page.Icon, 18, Theme.Dim, btn, 3)
    icon.AnchorPoint = Vector2.new(0.5, 0.5)
    icon.Position = UDim2.fromScale(0.5, 0.5)
    attachTip(btn, page.Name, "right")
    page.Button, page._icon = btn, icon

    btn.MouseEnter:Connect(function() page._hover = true page:_paint() end)
    btn.MouseLeave:Connect(function() page._hover = false page:_paint() end)
    btn.MouseButton1Click:Connect(function() self:SelectPage(page) end)

    btn:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
        if self.Page == page then self:_moveMarker(true) end
    end)

    local seg = frame({ Size = UDim2.fromOffset(6, 32), BackgroundColor3 = Theme.Field, Visible = false, LayoutOrder = 1, ZIndex = 2, Parent = self._tools })
    paint(seg, "BackgroundColor3", "Field")
    corner(seg, 9)
    stroke(seg, "Stroke")
    local segHi = frame({ Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(0, 26), BackgroundColor3 = Theme.FieldHi, ZIndex = 2, Parent = seg })
    paint(segHi, "BackgroundColor3", "FieldHi")
    corner(segHi, 7)
    stroke(segHi, "StrokeHi")
    page.Seg, page.SegHi = seg, segHi

    Library:OnTheme(function() page:_paint(true) end)
    page:_paint(true)
    if not self.Page then self:SelectPage(page) end
    return page
end

function Page:_paint(instant)
    local t = instant and 0 or 0.15
    local active = self.Window.Page == self
    if active then
        tween(self.Button, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.84 }, t)
        iconColor(self._icon, Theme.Accent, t)
    elseif self._hover then
        tween(self.Button, { BackgroundColor3 = Theme.Field, BackgroundTransparency = 0 }, t)
        iconColor(self._icon, Theme.Sub, t)
    else
        tween(self.Button, { BackgroundColor3 = Theme.Field, BackgroundTransparency = 1 }, t)
        iconColor(self._icon, Theme.Dim, t)
    end
end

function Window:_moveMarker(instant)
    local page = self.Page
    if not page then return end
    local y = (page.Button.AbsolutePosition.Y - self._rail.AbsolutePosition.Y + page.Button.AbsoluteSize.Y / 2) / Library.Scale
    tween(self._marker, { Position = UDim2.fromOffset(0, y) }, instant and 0 or 0.28)
end

function Window:SelectPage(page)
    if type(page) == "string" then
        for _, p in ipairs(self.Pages) do if p.Name == page then page = p break end end
    end
    if type(page) ~= "table" or self.Page == page then return end
    local old = self.Page
    self.Page = page
    closeAllPopups()
    if old then
        old.Seg.Visible = false
        if old.Tab then old.Tab.Scroll.Visible = false end
        old:_paint()
    end
    page:_paint()
    task.defer(function() self:_moveMarker(old == nil) end)

    self._title.Text, self._subtitle.Text = page.Name, page.Description
    self._title.TextTransparency, self._subtitle.TextTransparency = 1, 1
    self._title.Position = UDim2.fromOffset(26, 20)
    tween(self._title, { TextTransparency = 0, Position = UDim2.fromOffset(26, 16) }, 0.3)
    tween(self._subtitle, { TextTransparency = 0 }, 0.4)

    page.Seg.Visible = #page.Tabs > 1
    if page.Tab then
        page:_show(page.Tab)
    elseif page.Tabs[1] then
        page:SelectTab(page.Tabs[1])
    end
end

-- tabs
function Page:AddTab(name, o)
    o = o or {}
    local tab = setmetatable({ Page = self, Name = name or "General", Cols = {}, Est = {} }, Tab)
    table.insert(self.Tabs, tab)

    local w = math.ceil(measure(tab.Name, TS - 1, Fonts.Medium).X) + 28
    tab._x, tab._w = self._segW, w
    self._segW += w
    self.Seg.Size = UDim2.fromOffset(self._segW + 3, 32)
    local b = button({
        Position = UDim2.fromOffset(tab._x, 3), Size = UDim2.fromOffset(w, 26), Text = tab.Name,
        TextSize = TS - 1, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Dim, ZIndex = 3, Parent = self.Seg,
    })
    b.MouseEnter:Connect(function() if self.Tab ~= tab then tween(b, { TextColor3 = Theme.Sub }, 0.12) end end)
    b.MouseLeave:Connect(function() tab:_paint() end)
    b.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    tab.Button = b

    local scroll = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, Parent = self.Window._content,
    })
    paint(scroll, "ScrollBarImageColor3", "StrokeHi")
    pad(scroll, 18, 4, 18, 18)
    tab.Scroll = scroll

    local n = math.clamp(o.Columns or 2, 1, 3)
    for i = 1, n do
        local col = frame({
            Position = UDim2.new((i - 1) / n, (i - 1) * 12 / n, 0, 0), Size = UDim2.new(1 / n, -12 * (n - 1) / n, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, Parent = scroll,
        })
        list(col, false, 12)
        tab.Cols[i], tab.Est[i] = col, 0
    end

    Library:OnTheme(function() tab:_paint() end)
    tab:_paint()
    if self.Window.Page == self then
        self.Seg.Visible = #self.Tabs > 1
        if not self.Tab then self:SelectTab(tab) end
    end
    return tab
end

function Tab:_paint()
    local active = self.Page.Tab == self
    tween(self.Button, { TextColor3 = active and Theme.Text or Theme.Dim }, 0.15)
end

function Page:_show(tab)
    if self.Window.Page ~= self then return end
    tab.Scroll.Visible = true
    tab.Scroll.Position = UDim2.fromOffset(0, 10)
    tween(tab.Scroll, { Position = UDim2.fromOffset(0, 0) }, 0.3)
end

function Page:SelectTab(tab)
    if type(tab) == "string" then
        for _, t in ipairs(self.Tabs) do if t.Name == tab then tab = t break end end
    end
    if type(tab) ~= "table" or self.Tab == tab then return end
    local old = self.Tab
    self.Tab = tab
    closeAllPopups()
    if old then
        old.Scroll.Visible = false
        old:_paint()
    end
    tab:_paint()
    self:_show(tab)
    tween(self.SegHi, { Position = UDim2.fromOffset(tab._x, 3), Size = UDim2.fromOffset(tab._w, 26) }, old and 0.25 or 0)
end

function Page:AddCard(o)
    self._default = self._default or self.Tabs[1] or self:AddTab("General")
    return self._default:AddCard(o)
end

-- cards
local function newContainer(body, info)
    return setmetatable({
        Body = body, Tab = info.Tab, Title = info.Title, BgKey = info.BgKey or "Panel",
        Column = info.Column, Owner = info.Owner, JumpRow = info.JumpRow, Elements = {}, _n = 0,
    }, Container)
end

function Tab:AddCard(o)
    o = type(o) == "string" and { Title = o } or (o or {})
    local side = o.Side
    if side == "left" then side = 1 elseif side == "right" then side = 2 end
    if type(side) ~= "number" or not self.Cols[side] then
        side = 1
        for i = 2, #self.Cols do if self.Est[i] < self.Est[side] then side = i end end
    end
    local col = self.Cols[side]

    local card = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel, LayoutOrder = #col:GetChildren(), Parent = col })
    paint(card, "BackgroundColor3", "Panel")
    corner(card, 10)
    stroke(card, "Stroke")
    list(card, false, 0)

    local hasDesc = o.Description ~= nil
    local head = frame({ Size = UDim2.new(1, 0, 0, hasDesc and 54 or 44), LayoutOrder = 0, Parent = card })
    local title = text({
        Position = UDim2.fromOffset(16, hasDesc and 13 or 0), Size = UDim2.new(1, -90, 0, hasDesc and 18 or 44),
        Text = o.Title or "", FontFace = Fonts.Semibold, TextSize = TS, Parent = head,
    })
    paint(title, "TextColor3", "Text")
    if hasDesc then
        local d = text({ Position = UDim2.fromOffset(16, 32), Size = UDim2.new(1, -90, 0, 14), Text = o.Description, FontFace = Fonts.Regular, TextSize = TS - 2, TextTruncate = Enum.TextTruncate.AtEnd, Parent = head })
        paint(d, "TextColor3", "Dim")
    end

    local body = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = card })
    pad(body, 16, 0, 16, 12)
    list(body, false, 2)

    local c = newContainer(body, { Tab = self, Title = o.Title, Column = side })
    c.Frame, c.Head, c.TitleLabel = card, head, title
    self.Est[side] += (hasDesc and 54 or 44) + 24

    if o.Toggle then
        local flag = type(o.Toggle) == "string" and o.Toggle or nil
        local holder = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(34, 18), Parent = head })
        c.Master = c:_switch(holder, flag, { Default = o.Default ~= false, Callback = o.Callback })
    end
    return c
end

function Container:SetVisible(v) if self.Frame then self.Frame.Visible = v end end

function Container:_enabled()
    if self.Master and not self.Master.Value then return false end
    if self.Owner then return self.Owner.Enabled ~= false and self.Owner.Container:_enabled() end
    return true
end

function Container:_refreshAll()
    for _, e in ipairs(self.Elements) do
        e:_refresh()
        if e.Panel then e.Panel:_refreshAll() end
    end
end

function Container:_row(h)
    self._n += 1
    local row = frame({ Size = UDim2.new(1, 0, 0, h), LayoutOrder = self._n, Parent = self.Body })
    if self.Tab and self.Column then self.Tab.Est[self.Column] += h + 2 end
    return row
end

-- elements: shared base
local function element(container, kind, flag, o, row, addonOf)
    local e = setmetatable({
        Kind = kind, Flag = flag, Container = container, Row = row, Callback = o.Callback,
        NoSave = o.NoSave, Depends = o.Depends, Enabled = true, _changed = {}, _disabled = o.Disabled == true,
        Addon = addonOf,
    }, Element)
    if flag then
        if Library.Options[flag] then warn("[example] flag used twice: " .. tostring(flag)) end
        Library.Options[flag] = e
    end
    table.insert(container.Elements, e)
    if not addonOf then
        if o.Tooltip then attachTip(row, o.Tooltip) end

        local veil = button({ Size = UDim2.new(1, 8, 1, 0), Position = UDim2.fromOffset(-4, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 9, Parent = row })
        paint(veil, "BackgroundColor3", container.BgKey)
        e.Veil = veil
        local key = type(e.Depends) == "table" and e.Depends[1] or e.Depends
        if type(key) == "string" then
            Library._deps[key] = Library._deps[key] or {}
            table.insert(Library._deps[key], e)
        end
        if e.Depends or e._disabled or not container:_enabled() then task.defer(function() e:_refresh() end) end
    end
    return e
end

function Element:Get() return self.Value end

function Element:OnChanged(fn)
    table.insert(self._changed, fn)
    return self
end

function Element:_call()
    safe(self.Callback, self.Value)
end

function Element:_fire(silent)
    if self.Flag then Library.Flags[self.Flag] = self.Value end
    if not silent then
        self:_call()
        for _, fn in ipairs(self._changed) do safe(fn, self.Value) end
    end
    if self.Flag and Library._deps[self.Flag] then
        for _, d in ipairs(Library._deps[self.Flag]) do d:_refresh() end
    end
    if self.Bind or self.Kind == "Keybind" then Library:_bindsChanged() end
end

function Element:_depOK()
    local d = self.Depends
    if d == nil then return true end
    if type(d) == "function" then
        local ok, v = pcall(d)
        return ok and v and true or false
    end
    local key, want = d, nil
    if type(d) == "table" then key, want = d[1], d[2] end
    local other = Library.Options[key]
    if not other then return true end
    if want == nil then return other.Value ~= nil and other.Value ~= false end
    return other.Value == want
end

function Element:_refresh()
    if not self.Veil then return end
    local on = not self._disabled and self.Container:_enabled() and self:_depOK()
    if on == self.Enabled then return end
    self.Enabled = on
    if on then
        tween(self.Veil, { BackgroundTransparency = 1 }, 0.15)
        task.delay(Library.Animations and 0.15 or 0, function() if self.Enabled then self.Veil.Visible = false end end)
    else
        self.Veil.Visible = true
        tween(self.Veil, { BackgroundTransparency = 0.42 }, 0.15)
    end
    if self.Panel then self.Panel:_refreshAll() end
end

function Element:SetDisabled(d)
    self._disabled = d and true or false
    self:_refresh()
end

function Element:SetVisible(v)
    if self.Row and not self.Addon then self.Row.Visible = v end
end

function Element:SetText(str)
    if self.Label then self.Label.Text = str end
end

function Library:_register(container, e, label)
    local tab = container.Tab
    if not tab or not label then return end
    table.insert(self._search, {
        Text = tostring(label), Element = e, Page = tab.Page, Tab = tab,
        Row = container.JumpRow or e.Row,
        Path = tab.Page.Name .. "  /  " .. tab.Name .. ((container.Title and container.Title ~= "") and ("  /  " .. container.Title) or ""),
    })
end

-- elements

local KEY_NAMES = {
    LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
    LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backspace = "Back", CapsLock = "Caps",
    Insert = "Ins", Delete = "Del", PageUp = "PgUp", PageDown = "PgDn", Escape = "Esc",
    MouseButton1 = "M1", MouseButton2 = "M2", MouseButton3 = "M3",
    LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'", Comma = ",", Period = ".",
    Slash = "/", BackSlash = "\\", Minus = "-", Equals = "=", Backquote = "`",
    Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
}

function Library:_keyName(k)
    if not k then return "none" end
    local n = k.Name
    if KEY_NAMES[n] then return KEY_NAMES[n] end
    if n:sub(1, 6) == "Keypad" then return "Num" .. n:sub(7) end
    return n
end

-- small builders
local function rowLabel(row, str, o, h)
    local hasDesc = o.Description ~= nil
    local lbl = text({
        Text = str or "", Position = UDim2.fromOffset(0, hasDesc and 5 or 0),
        Size = UDim2.new(1, 0, 0, hasDesc and 18 or h), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2, Parent = row,
    })
    paint(lbl, "TextColor3", "Text")
    local desc
    if hasDesc then
        desc = text({
            Text = o.Description, Position = UDim2.fromOffset(0, 23), Size = UDim2.new(1, 0, 0, 14),
            FontFace = Fonts.Regular, TextSize = TS - 2, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2, Parent = row,
        })
        paint(desc, "TextColor3", "Dim")
    end
    return lbl, desc
end

local function rightHolder(row, h)
    local r = frame({
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(0, h),
        AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = row,
    })
    list(r, true, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    return r
end

local function fitLabel(lbl, desc, right)
    local function update()
        local w = right.AbsoluteSize.X / Library.Scale + 10
        lbl.Size = UDim2.new(1, -w, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(1, -w, 0, 14) end
    end
    right:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
    task.defer(update)
end

local function field(parent, size, pos, z)
    local f = button({ Size = size, Position = pos, BackgroundColor3 = Theme.Field, ZIndex = z or 3, Parent = parent })
    paint(f, "BackgroundColor3", "Field")
    corner(f, 6)
    return f, stroke(f, "Stroke")
end

local function buildSwitch(parent, style, z)
    local sw = {}
    if style == "check" then
        local box = button({ Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Theme.Field, ZIndex = z, Parent = parent })
        corner(box, 5)
        local st = new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Theme.StrokeHi, Parent = box })
        local mark = drawIcon("check", 14, Theme.OnAccent, box, z + 1)
        mark.Position = UDim2.fromOffset(2, 2)
        sw.Button = box
        function sw.Draw(on, t)
            tween(box, { BackgroundColor3 = on and Theme.Accent or Theme.Field }, t)
            tween(st, { Color = on and Theme.Accent or Theme.StrokeHi }, t)
            mark.Visible = on
            iconColor(mark, Theme.OnAccent)
        end
    else
        local track = button({ Size = UDim2.fromOffset(34, 18), BackgroundColor3 = Theme.FieldHi, ZIndex = z, Parent = parent })
        corner(track, FULL)
        local knob = frame({
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(12, 12),
            BackgroundColor3 = Theme.Knob, ZIndex = z + 1, Parent = track,
        })
        corner(knob, FULL)
        sw.Button = track
        function sw.Draw(on, t)
            tween(track, { BackgroundColor3 = on and Theme.Accent or Theme.FieldHi }, t)
            tween(knob, { Position = UDim2.new(0, on and 19 or 3, 0.5, 0), BackgroundColor3 = on and Theme.OnAccent or Theme.Knob }, t)
        end
    end
    return sw
end

local function addonSlot(e)
    e._slots = (e._slots or 0) + 1
    return e._slots
end

-- toggle
function Container:AddToggle(flag, o)
    flag, o = args(flag, o)
    local h = o.Description and 40 or 30
    local row = self:_row(h)
    local e = element(self, "Toggle", flag, o, row)
    e.Value = o.Default == true

    local lbl, desc = rowLabel(row, o.Text or flag, o, h)
    local right = rightHolder(row, h)
    fitLabel(lbl, desc, right)
    e.Label, e.Right = lbl, right

    local sw = buildSwitch(right, o.Style, 4)
    sw.Button.LayoutOrder = 100
    local hit = button({ Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = row })

    local function draw(t)
        sw.Draw(e.Value, t)
        tween(lbl, { TextColor3 = e.Value and Theme.Text or Theme.Sub }, t)
    end

    function e:Set(v, silent)
        v = v and true or false
        if v == self.Value then return end
        self.Value = v
        draw(0.18)
        self:_fire(silent)
    end

    sw.Button.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    hit.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    Library:OnTheme(function() draw(0) end)
    draw(0)

    e._save = function() return e.Value end
    e._load = function(_, v) e:Set(v == true) end
    if flag then Library.Flags[flag] = e.Value end
    Library:_register(self, e, o.Text or flag)
    return e
end

function Container:_switch(holder, flag, o)
    local e = element(self, "Toggle", flag, o, holder, self)
    e.Value = o.Default == true
    local sw = buildSwitch(holder, nil, 4)
    function e:Set(v, silent)
        v = v and true or false
        if v == self.Value then return end
        self.Value = v
        sw.Draw(v, 0.18)
        self:_fire(silent)
        self.Container:_refreshAll()
    end
    sw.Button.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    Library:OnTheme(function() sw.Draw(e.Value, 0) end)
    sw.Draw(e.Value, 0)
    e._save = function() return e.Value end
    e._load = function(_, v) e:Set(v == true) end
    if flag then Library.Flags[flag] = e.Value end
    if not e.Value then task.defer(function() self:_refreshAll() end) end
    return e
end

-- slider + range
local function sliderBase(self, flag, o, ranged)
    local h = 44
    local row = self:_row(h)
    local e = element(self, ranged and "Range" or "Slider", flag, o, row)
    local min, max = o.Min or 0, o.Max or 100
    local step = o.Step or ((max - min) <= 1 and 0.01 or 1)
    local places = decimals(step)
    e.Min, e.Max, e.Step = min, max, step

    local lbl = rowLabel(row, o.Text or flag, {}, 20)
    lbl.Size = UDim2.new(1, -90, 0, 20)
    e.Label = lbl

    local function fmt(v)
        if o.Format then return o.Format(v) end
        return string.format("%." .. places .. "f", v) .. (o.Suffix or "")
    end

    local valueBox = text({
        Class = "TextBox", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(90, 20),
        TextXAlignment = Enum.TextXAlignment.Right, TextSize = TS - 1, ZIndex = 3, Parent = row,
    })
    paint(valueBox, "TextColor3", "Sub")

    local track = frame({ Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Theme.FieldHi, ZIndex = 2, Parent = row })
    paint(track, "BackgroundColor3", "FieldHi")
    corner(track, FULL)
    local fill = frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent, ZIndex = 3, Parent = track })
    paint(fill, "BackgroundColor3", "Accent")
    corner(fill, FULL)

    local function knob()
        local k = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = track })
        corner(k, FULL)
        local ks = new("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = k })
        paint(ks, "Color", "Accent")
        return k
    end
    local k1 = knob()
    local k2 = ranged and knob() or nil
    local hit = button({ Position = UDim2.fromOffset(-6, 20), Size = UDim2.new(1, 12, 0, 22), ZIndex = 6, Parent = row })

    local function pct(v) return max == min and 0 or (v - min) / (max - min) end
    local function clampStep(v) return math.clamp(round(v, step), min, max) end

    local function draw(t)
        if ranged then
            local a, b = pct(e.Value[1]), pct(e.Value[2])
            tween(fill, { Position = UDim2.fromScale(a, 0), Size = UDim2.fromScale(b - a, 1) }, t)
            tween(k1, { Position = UDim2.fromScale(a, 0.5) }, t)
            tween(k2, { Position = UDim2.fromScale(b, 0.5) }, t)
            valueBox.Text = fmt(e.Value[1]) .. " - " .. fmt(e.Value[2])
        else
            local a = pct(e.Value)
            tween(fill, { Size = UDim2.fromScale(a, 1) }, t)
            tween(k1, { Position = UDim2.fromScale(a, 0.5) }, t)
            valueBox.Text = fmt(e.Value)
        end
    end

    function e:Set(v, silent)
        if ranged then
            if type(v) ~= "table" then return end
            local a, b = clampStep(tonumber(v[1]) or min), clampStep(tonumber(v[2]) or max)
            if a > b then a, b = b, a end
            if self.Value and self.Value[1] == a and self.Value[2] == b then return end
            self.Value = { a, b }
        else
            v = clampStep(tonumber(v) or min)
            if v == self.Value then return end
            self.Value = v
        end
        draw(self._dragging and 0.06 or 0.18)
        self:_fire(silent)
    end

    if ranged then
        local d = o.Default or { min, max }
        e.Value = { clampStep(d[1]), clampStep(d[2]) }
    else
        e.Value = clampStep(o.Default or min)
    end

    local grab
    local function fromPointer(p)
        local rel = math.clamp((p.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
        local v = min + (max - min) * rel
        if ranged then
            if not grab then
                grab = math.abs(v - e.Value[1]) <= math.abs(v - e.Value[2]) and 1 or 2
                if e.Value[1] == e.Value[2] then grab = v < e.Value[1] and 1 or 2 end
            end
            local nv = { e.Value[1], e.Value[2] }
            nv[grab] = v
            if nv[1] > nv[2] then
                nv[1], nv[2] = nv[2], nv[1]
                grab = grab == 1 and 2 or 1
            end
            e:Set(nv)
        else
            e:Set(v)
        end
    end

    hit.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        e._dragging = true
        grab = nil
        tween(k1, { Size = UDim2.fromOffset(14, 14) }, 0.12)
        if k2 then tween(k2, { Size = UDim2.fromOffset(14, 14) }, 0.12) end
        fromPointer(pointer(input))
        trackDrag(fromPointer, function()
            e._dragging = false
            tween(k1, { Size = UDim2.fromOffset(12, 12) }, 0.12)
            if k2 then tween(k2, { Size = UDim2.fromOffset(12, 12) }, 0.12) end
        end)
    end)

    valueBox.Focused:Connect(function()
        valueBox.Text = ranged and (tostring(e.Value[1]) .. " " .. tostring(e.Value[2])) or tostring(e.Value)
        tween(valueBox, { TextColor3 = Theme.Accent }, 0.12)
    end)
    valueBox.FocusLost:Connect(function()
        tween(valueBox, { TextColor3 = Theme.Sub }, 0.12)
        if ranged then
            local a, b = valueBox.Text:match("(%-?[%d%.]+)[^%d%.%-]+(%-?[%d%.]+)")
            if a and b then e:Set({ tonumber(a), tonumber(b) }) end
        else
            local n = tonumber((valueBox.Text:gsub("[^%d%.%-]", "")))
            if n then e:Set(n) end
        end
        draw(0)
    end)

    draw(0)
    e._save = function() return e.Value end
    e._load = function(_, v) e:Set(v) end
    if flag then Library.Flags[flag] = e.Value end
    Library:_register(self, e, o.Text or flag)
    return e
end

function Container:AddSlider(flag, o)
    flag, o = args(flag, o)
    return sliderBase(self, flag, o, false)
end

function Container:AddRange(flag, o)
    flag, o = args(flag, o)
    return sliderBase(self, flag, o, true)
end

-- dropdown
local function listItem(parent, str, order, z)
    local b = button({ Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.FieldHi, BackgroundTransparency = 1, LayoutOrder = order, ZIndex = z, Parent = parent })
    corner(b, 5)
    local t = text({ Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -34, 1, 0), Text = tostring(str), TextSize = TS - 1, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Theme.Sub, ZIndex = z + 1, Parent = b })
    local mark = drawIcon("check", 12, Theme.Accent, b, z + 1)
    mark.AnchorPoint = Vector2.new(1, 0.5)
    mark.Position = UDim2.new(1, -9, 0.5, 0)
    mark.Visible = false
    b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0 }, 0.1) end)
    b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 1 }, 0.1) end)
    return b, t, mark
end

function Container:AddDropdown(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(30)
    local e = element(self, "Dropdown", flag, o, row)
    local multi = o.Multi == true
    e.Values, e.Multi = o.Values or {}, multi

    local lbl
    if o.Text then
        lbl = rowLabel(row, o.Text, {}, 30)
        lbl.Size = UDim2.new(0.46, -8, 1, 0)
        e.Label = lbl
    end
    local box, boxStroke = field(row, o.Text and UDim2.new(0.54, 0, 0, 26) or UDim2.new(1, 0, 0, 26), UDim2.new(1, 0, 0.5, 0))
    box.AnchorPoint = Vector2.new(1, 0.5)
    local shown = text({ Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -30, 1, 0), TextSize = TS - 1, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4, Parent = box })
    local chev = drawIcon("down", 12, Theme.Dim, box, 4)
    chev.AnchorPoint = Vector2.new(1, 0.5)
    chev.Position = UDim2.new(1, -9, 0.5, 0)

    local function display()
        local str
        if multi then
            local picked = {}
            for _, v in ipairs(e.Values) do if e.Value[v] then table.insert(picked, tostring(v)) end end
            str = #picked > 0 and table.concat(picked, ", ") or nil
        else
            str = e.Value ~= nil and tostring(e.Value) or nil
        end
        shown.Text = str or (o.Placeholder or "none")
        shown.TextColor3 = str and Theme.Text or Theme.Dim
    end

    if multi then
        e.Value = {}
        for _, v in ipairs(type(o.Default) == "table" and o.Default or {}) do e.Value[v] = true end
    else
        e.Value = o.Default
        if e.Value == nil and not o.AllowNone then e.Value = e.Values[1] end
    end

    local open
    local rebuild

    function e:Set(v, silent)
        if multi then
            local set = {}
            if type(v) == "table" then
                for k, val in pairs(v) do
                    if type(k) == "number" then set[val] = true elseif val then set[k] = true end
                end
            end
            self.Value = set
        else
            if v == self.Value then return end
            self.Value = v
        end
        display()
        if rebuild then rebuild() end
        self:_fire(silent)
    end

    function e:SetValues(values)
        self.Values = values or {}
        if multi then
            local keep = {}
            for _, v in ipairs(self.Values) do if self.Value[v] then keep[v] = true end end
            self.Value = keep
        elseif self.Value ~= nil and not table.find(self.Values, self.Value) then
            self.Value = (not o.AllowNone) and self.Values[1] or nil
        end
        display()
        if rebuild then rebuild() end
        if self.Flag then Library.Flags[self.Flag] = self.Value end
    end

    function e:_call()
        safe(self.Callback, self.Value)
    end

    local function close()
        if open then closePopup(open) end
    end

    local function openList()
        local W = box.AbsoluteSize.X / Library.Scale
        local search = o.Search or #e.Values > 10
        local pop = popupShell(W)
        local top = 4
        local query = ""
        local searchBox
        if search then
            searchBox = text({
                Class = "TextBox", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 26), Text = "",
                PlaceholderText = "search", TextSize = TS - 1, BackgroundColor3 = Theme.Field, BackgroundTransparency = 0, ZIndex = 52, Parent = pop,
            })
            paint(searchBox, "PlaceholderColor3", "Dim")
            corner(searchBox, 5)
            pad(searchBox, 8, 0, 8, 0)
            top = 36
        end
        local scroll = new("ScrollingFrame", {
            Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 51, Parent = pop,
        })
        paint(scroll, "ScrollBarImageColor3", "StrokeHi")
        pad(scroll, 4, 0, 4, 4)
        list(scroll, false, 1)

        local count = 0
        rebuild = function()
            for _, c in ipairs(scroll:GetChildren()) do if c:IsA("GuiButton") then c:Destroy() end end
            count = 0
            for i, v in ipairs(e.Values) do
                if query == "" or tostring(v):lower():find(query, 1, true) then
                    count += 1
                    local b, t, mark = listItem(scroll, v, i, 52)
                    local picked = multi and e.Value[v] or (not multi and e.Value == v)
                    t.TextColor3 = picked and Theme.Text or Theme.Sub
                    mark.Visible = picked and true or false
                    b.MouseButton1Click:Connect(function()
                        if multi then
                            local nv = {}
                            for k in pairs(e.Value) do nv[k] = true end
                            nv[v] = not nv[v] or nil
                            e:Set(nv)
                        else
                            e:Set(v)
                            close()
                        end
                    end)
                end
            end
        end
        rebuild()

        local h = top + math.max(1, math.min(count, 8)) * 27 + 8
        placePopup(pop, box, W, h, 4)
        tween(pop, { Size = UDim2.fromOffset(W, h) }, 0.2)
        tween(chev, { Rotation = 180 }, 0.2)
        boxStroke.Color = Theme.Accent

        if searchBox then
            searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                query = searchBox.Text:lower()
                rebuild()
            end)
            task.defer(function() searchBox:CaptureFocus() end)
        end

        open = openPopup(pop, box, function()
            open, rebuild = nil, nil
            tween(chev, { Rotation = 0 }, 0.2)
            boxStroke.Color = Theme.Stroke
            tween(pop, { Size = UDim2.fromOffset(W, 0) }, 0.15)
            task.delay(Library.Animations and 0.15 or 0, function() pop:Destroy() end)
        end)
    end

    box.MouseButton1Click:Connect(function()
        if open then close() else openList() end
    end)

    Library:OnTheme(display)
    display()
    e._save = function()
        if not multi then return e.Value end
        local out = {}
        for _, v in ipairs(e.Values) do if e.Value[v] then table.insert(out, v) end end
        return out
    end
    e._load = function(_, v) e:Set(v) end
    if flag then Library.Flags[flag] = e.Value end
    Library:_register(self, e, o.Text or flag)
    return e
end

-- segment
function Container:AddSegment(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(30)
    local e = element(self, "Segment", flag, o, row)
    local values = o.Values or {}
    local n = math.max(1, #values)
    e.Value = o.Default or values[1]

    if o.Text then
        local lbl = rowLabel(row, o.Text, {}, 30)
        lbl.Size = UDim2.new(0.4, -8, 1, 0)
        e.Label = lbl
    end
    local holder = frame({
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        Size = o.Text and UDim2.new(0.6, 0, 0, 26) or UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Field, ZIndex = 3, Parent = row,
    })
    paint(holder, "BackgroundColor3", "Field")
    corner(holder, 7)
    stroke(holder, "Stroke")
    local hi = frame({ Position = UDim2.new(0, 2, 0, 2), Size = UDim2.new(1 / n, -4, 1, -4), BackgroundColor3 = Theme.FieldHi, ZIndex = 3, Parent = holder })
    paint(hi, "BackgroundColor3", "FieldHi")
    corner(hi, 5)
    stroke(hi, "StrokeHi")

    local buttons = {}
    for i, v in ipairs(values) do
        local b = button({
            Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.fromScale(1 / n, 1), Text = tostring(v),
            TextSize = TS - 2, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = holder,
        })
        b.MouseButton1Click:Connect(function() e:Set(v) end)
        buttons[i] = b
    end

    local function draw(t)
        local idx = table.find(values, e.Value) or 1
        tween(hi, { Position = UDim2.new((idx - 1) / n, 2, 0, 2) }, t)
        for i, b in ipairs(buttons) do
            tween(b, { TextColor3 = i == idx and Theme.Text or Theme.Dim }, t)
        end
    end

    function e:Set(v, silent)
        if v == self.Value or not table.find(values, v) then return end
        self.Value = v
        draw(0.22)
        self:_fire(silent)
    end

    Library:OnTheme(function() draw(0) end)
    draw(0)
    e._save = function() return e.Value end
    e._load = function(_, v) e:Set(v) end
    if flag then Library.Flags[flag] = e.Value end
    Library:_register(self, e, o.Text or flag)
    return e
end

-- buttons
local function styledButton(parent, o, size, pos)
    local style = o.Style
    local bgKey = style == "primary" and "Accent" or "Field"
    local fgKey = style == "primary" and "OnAccent" or (style == "danger" and "Bad" or "Text")
    local b = button({ Size = size, Position = pos, BackgroundColor3 = Theme[bgKey], ZIndex = 3, Parent = parent })
    paint(b, "BackgroundColor3", bgKey)
    corner(b, 7)
    stroke(b, style == "primary" and "Accent" or (style == "danger" and "Bad" or "Stroke"), style == "danger" and 0.6 or 0)
    local press = new("UIScale", { Parent = b })

    local content = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(),
        AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 4, Parent = b,
    })
    list(content, true, 7, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
    if o.Icon then
        local ic = themedIcon(o.Icon, 14, fgKey, content, 5)
        ic.LayoutOrder = 1
    end
    local label = text({ AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), Text = o.Text or "button", TextSize = TS - 1, ZIndex = 5, LayoutOrder = 2, Parent = content })
    paint(label, "TextColor3", fgKey)

    b.MouseEnter:Connect(function()
        tween(b, { BackgroundColor3 = style == "primary" and Theme.AccentHi or Theme.FieldHi }, 0.12)
    end)
    b.MouseLeave:Connect(function()
        tween(b, { BackgroundColor3 = Theme[bgKey] }, 0.12)
        press.Scale = 1
    end)
    b.MouseButton1Down:Connect(function() tween(press, { Scale = 0.97 }, 0.08) end)
    b.MouseButton1Up:Connect(function() tween(press, { Scale = 1 }, 0.12) end)

    local armed = false
    b.MouseButton1Click:Connect(function()
        if o.Confirm and not armed then
            armed = true
            label.Text = type(o.Confirm) == "string" and o.Confirm or "click again to confirm"
            task.delay(2.5, function()
                if armed then
                    armed = false
                    label.Text = o.Text or "button"
                end
            end)
            return
        end
        armed = false
        label.Text = o.Text or "button"
        safe(o.Callback)
    end)
    return b, label
end

function Container:AddButton(o)
    o = o or {}
    local row = self:_row(34)
    local e = element(self, "Button", nil, o, row)
    local b, label = styledButton(row, o, UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 2))
    e.Button, e.Label = b, label
    function e:SetText(str)
        o.Text = str
        label.Text = str
    end
    Library:_register(self, e, o.Text)
    return e
end

function Container:AddButtons(defs)
    local row = self:_row(34)
    local e = element(self, "Buttons", nil, {}, row)
    local n, gap = #defs, 8
    e.Buttons = {}
    for i, d in ipairs(defs) do
        local b = styledButton(row, d,
            UDim2.new(1 / n, -gap * (n - 1) / n, 0, 30),
            UDim2.new((i - 1) / n, (i - 1) * gap / n, 0, 2))
        e.Buttons[i] = b
        Library:_register(self, e, d.Text)
    end
    return e
end

-- input
function Container:AddInput(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(30)
    local e = element(self, "Input", flag, o, row)
    e.Value = o.Default or ""

    if o.Text then
        local lbl = rowLabel(row, o.Text, {}, 30)
        lbl.Size = UDim2.new(0.42, -8, 1, 0)
        e.Label = lbl
    end
    local holder, st = field(row, o.Text and UDim2.new(0.58, 0, 0, 26) or UDim2.new(1, 0, 0, 26), UDim2.new(1, 0, 0.5, 0))
    holder.AnchorPoint = Vector2.new(1, 0.5)
    local box = text({
        Class = "TextBox", Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -18, 1, 0), Text = tostring(e.Value),
        PlaceholderText = o.Placeholder or "", TextSize = TS - 1, ClipsDescendants = true, ZIndex = 4, Parent = holder,
    })
    paint(box, "PlaceholderColor3", "Dim")
    paint(box, "TextColor3", "Text")
    holder.MouseButton1Click:Connect(function() box:CaptureFocus() end)

    local function clean(str)
        if o.Numeric then str = str:gsub("[^%d%.%-]", "") end
        if o.MaxLength then str = str:sub(1, o.MaxLength) end
        return str
    end

    function e:Set(v, silent)
        v = clean(tostring(v or ""))
        box.Text = v
        if v == self.Value then return end
        self.Value = v
        self:_fire(silent)
    end

    box.Focused:Connect(function() tween(st, { Color = Theme.Accent }, 0.12) end)
    box.FocusLost:Connect(function(enter)
        tween(st, { Color = Theme.Stroke }, 0.12)
        if o.Finished and not enter then box.Text = e.Value return end
        e:Set(box.Text)
    end)
    box:GetPropertyChangedSignal("Text"):Connect(function()
        local c = clean(box.Text)
        if c ~= box.Text then box.Text = c return end
        if not o.Finished and box:IsFocused() then e:Set(c) end
    end)

    e._save = function() return e.Value end
    e._load = function(_, v) e:Set(v) end
    if flag then Library.Flags[flag] = e.Value end
    Library:_register(self, e, o.Text or flag)
    return e
end

-- keybind
local function toKey(v)
    if typeof(v) == "EnumItem" then return v end
    if type(v) == "string" then
        local ok, k = pcall(function() return Enum.KeyCode[v] end)
        if ok and k then return k end
        ok, k = pcall(function() return Enum.UserInputType[v] end)
        if ok and k then return k end
    end
    return nil
end

local function makeKeybind(container, holder, flag, o, row, owner)
    local e = element(container, "Keybind", flag, o, row, owner)
    e.Value = toKey(o.Default)
    e.Mode = o.Mode or "Toggle"
    e.Active = e.Mode == "Always"

    e.Owner = (owner and owner.Kind == "Toggle") and owner or nil
    e.Passive = o.Passive
    e.Pressed, e.Changed = o.Pressed, o.Changed
    e.Name = o.Text or (owner and owner.Label and owner.Label.Text) or flag or "bind"
    if e.Owner then e.Owner.Bind = e end

    local chip = button({
        Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Theme.Field,
        Text = Library:_keyName(e.Value), TextSize = TS - 2, TextXAlignment = Enum.TextXAlignment.Center,
        ZIndex = 4, Parent = holder,
    })
    paint(chip, "BackgroundColor3", "Field")
    paint(chip, "TextColor3", "Sub")
    corner(chip, 5)
    local st = stroke(chip, "Stroke")
    pad(chip, 7, 0, 7, 0)
    new("UISizeConstraint", { MinSize = Vector2.new(28, 20), Parent = chip })
    if owner then chip.LayoutOrder = addonSlot(owner) end
    e.Chip, e._chipStroke = chip, st

    function e:Set(key, silent)
        self.Value = toKey(key)
        chip.Text = Library:_keyName(self.Value)
        if self.Flag then Library.Flags[self.Flag] = self.Value end
        if not silent then safe(self.Changed, self.Value) end
        Library:_bindsChanged()
    end

    function e:SetMode(mode)
        self.Mode = mode
        if mode == "Always" then self:_setActive(true) elseif mode == "Hold" then self:_setActive(false) end
        Library:_bindsChanged()
    end

    function e:IsActive()
        if self.Owner then return self.Owner.Value end
        return self.Active
    end

    function e:_setActive(on)
        if self.Owner then
            self.Owner:Set(on)
        elseif on ~= self.Active then
            self.Active = on
            safe(self.Callback, on)
        end
        Library:_bindsChanged()
    end

    function e:_press()
        safe(self.Pressed)
        if self.Mode == "Toggle" then
            self:_setActive(not self:IsActive())
        elseif self.Mode == "Hold" then
            self:_setActive(true)
        end
    end

    function e:_release()
        if self.Mode == "Hold" then self:_setActive(false) end
    end

    chip.MouseButton1Click:Connect(function()
        if os.clock() - (e._stopped or 0) < 0.25 then return end
        Library:_listen(e)
    end)
    if o.Modes ~= false then
        chip.MouseButton2Click:Connect(function() Library:_modeMenu(e) end)
        attachTip(chip, "click to rebind, right click to change how it fires")
    end

    e._save = function()
        local v = e.Value
        return { key = v and v.Name or nil, kind = v and (v.EnumType == Enum.KeyCode and "KeyCode" or "UserInputType") or nil, mode = e.Mode }
    end
    e._load = function(_, v)
        if type(v) ~= "table" then return end
        local key
        if v.key and v.kind then pcall(function() key = Enum[v.kind][v.key] end) end
        e:Set(key, true)
        if v.mode then e:SetMode(v.mode) end
    end
    if flag then Library.Flags[flag] = e.Value end
    table.insert(Library._binds, e)
    Library:_bindsChanged()
    return e
end

function Library:_listen(e)
    if self._listening then self:_stopListen(self._listening) end
    self._listening = e
    e.Chip.Text = "..."
    e._chipStroke.Color = Theme.Accent
end

function Library:_stopListen(e)
    if self._listening ~= e then return end
    self._listening = nil
    e._stopped = os.clock()
    e.Chip.Text = self:_keyName(e.Value)
    e._chipStroke.Color = Theme.Stroke
end

function Library:_modeMenu(e)
    local modes = { "Hold", "Toggle", "Always" }
    local W = 110
    local pop = popupShell(W)
    local holder = frame({ Size = UDim2.fromScale(1, 1), ZIndex = 51, Parent = pop })
    pad(holder, 4, 4, 4, 4)
    list(holder, false, 1)
    local entry
    for i, m in ipairs(modes) do
        local b, t, mark = listItem(holder, m:lower(), i, 52)
        t.TextColor3 = e.Mode == m and Theme.Text or Theme.Sub
        mark.Visible = e.Mode == m
        b.MouseButton1Click:Connect(function()
            e:SetMode(m)
            closePopup(entry)
        end)
    end
    local h = #modes * 27 + 8
    placePopup(pop, e.Chip, W, h, 4)
    tween(pop, { Size = UDim2.fromOffset(W, h) }, 0.18)
    entry = openPopup(pop, e.Chip, function() pop:Destroy() end)
end

function Container:AddKeybind(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(30)
    local lbl = rowLabel(row, o.Text or flag, {}, 30)
    local right = rightHolder(row, 30)
    fitLabel(lbl, nil, right)
    local e = makeKeybind(self, right, flag, o, row, nil)
    e.Label, e.Right = lbl, right
    Library:_register(self, e, o.Text or flag)
    return e
end

function Element:AddKeybind(flag, o)
    flag, o = args(flag, o)
    o.Mode = o.Mode or "Toggle"
    makeKeybind(self.Container, self.Right, flag, o, self.Row, self)
    return self
end

-- color
local Picker = {}

local function makeColor(container, holder, flag, o, row, owner)
    local e = element(container, "Color", flag, o, row, owner)
    e.Value = o.Default or Theme.Accent
    e.Transparency = o.Transparency or 0
    e.HasAlpha = o.Transparency ~= nil
    local sw = button({ Size = UDim2.fromOffset(26, 16), BackgroundColor3 = e.Value, ZIndex = 4, Parent = holder })
    corner(sw, 5)
    stroke(sw, "StrokeHi")
    if owner then sw.LayoutOrder = addonSlot(owner) end
    e.Swatch = sw

    function e:Set(c, transparency, silent)
        if typeof(c) ~= "Color3" then return end
        self.Value = c
        if transparency then self.Transparency = math.clamp(transparency, 0, 1) end
        sw.BackgroundColor3 = c
        sw.BackgroundTransparency = self.Transparency * 0.75
        self:_fire(silent)
    end

    function e:_call()
        safe(self.Callback, self.Value, self.Transparency)
    end

    sw.MouseButton1Click:Connect(function() Picker:Open(e, sw) end)
    sw.BackgroundTransparency = e.Transparency * 0.75
    e._save = function() return { hex = hex(e.Value), t = e.Transparency } end
    e._load = function(_, v)
        if type(v) ~= "table" then return end
        local c = fromHex(v.hex)
        if c then e:Set(c, tonumber(v.t)) end
    end
    if flag then Library.Flags[flag] = e.Value end
    return e
end

function Container:AddColor(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(30)
    local e = element(self, "ColorRow", nil, { Depends = o.Depends, Tooltip = o.Tooltip, Disabled = o.Disabled }, row)
    local lbl = rowLabel(row, o.Text or flag, {}, 30)
    local right = rightHolder(row, 30)
    fitLabel(lbl, nil, right)
    e.Label, e.Right = lbl, right
    local c = makeColor(self, right, flag, o, row, e)
    Library:_register(self, c, o.Text or flag)
    return c
end

function Element:AddColor(flag, o)
    flag, o = args(flag, o)
    makeColor(self.Container, self.Right, flag, o, self.Row, self)
    return self
end

function Picker:Build()
    if self.Frame then return end
    local W, P = 232, 10
    local pop = popupShell(W)
    pop.Visible = false
    self.Frame = pop
    local inner = W - P * 2

    local sv = frame({ Position = UDim2.fromOffset(P, P), Size = UDim2.fromOffset(inner, 140), BackgroundColor3 = Color3.new(1, 0, 0), ZIndex = 51, Parent = pop })
    corner(sv, 6)
    local white = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 52, Parent = sv })
    corner(white, 6)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
    local black = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, ZIndex = 53, Parent = sv })
    corner(black, 6)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
    local cursor = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), ZIndex = 55, Parent = sv })
    corner(cursor, FULL)
    new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, Parent = cursor })
    local svHit = button({ Size = UDim2.fromScale(1, 1), ZIndex = 56, Parent = sv })

    local y = P + 140 + 10
    local hue = frame({ Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, 10), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 51, Parent = pop })
    corner(hue, 3)
    local stops = {}
    for i = 0, 6 do table.insert(stops, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1))) end
    new("UIGradient", { Color = ColorSequence.new(stops), Parent = hue })
    local hueCursor = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(6, 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 53, Parent = hue })
    corner(hueCursor, 3)
    new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Parent = hueCursor })
    local hueHit = button({ Position = UDim2.fromOffset(0, -4), Size = UDim2.new(1, 0, 1, 8), ZIndex = 54, Parent = hue })

    y += 18
    local alpha = frame({ Position = UDim2.fromOffset(P, y), Size = UDim2.fromOffset(inner, 10), BackgroundColor3 = rgb(200, 200, 205), BackgroundTransparency = 0, ClipsDescendants = true, ZIndex = 51, Parent = pop })
    corner(alpha, 3)

    for i = 0, math.ceil(inner / 5) do
        for j = 0, 1 do
            if (i + j) % 2 == 0 then
                frame({ Position = UDim2.fromOffset(i * 5, j * 5), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = rgb(120, 120, 128), ZIndex = 52, Parent = alpha })
            end
        end
    end
    local alphaFill = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 53, Parent = alpha })
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = alphaFill })
    local alphaCursor = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, P, 0, y + 5), Size = UDim2.fromOffset(6, 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 54, Parent = pop })
    corner(alphaCursor, 3)
    new("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Parent = alphaCursor })
    local alphaHit = button({ Position = UDim2.fromOffset(P, y - 4), Size = UDim2.fromOffset(inner, 18), ZIndex = 55, Parent = pop })
    self.AlphaY = y

    local rowY = y + 18
    local hexBox = text({
        Class = "TextBox", Position = UDim2.fromOffset(P, rowY), Size = UDim2.fromOffset(inner - 34, 26),
        BackgroundColor3 = Theme.Field, BackgroundTransparency = 0, TextSize = TS - 1, ZIndex = 52, Parent = pop,
    })
    paint(hexBox, "BackgroundColor3", "Field")
    paint(hexBox, "TextColor3", "Text")
    corner(hexBox, 6)
    pad(hexBox, 9, 0, 9, 0)
    local preview = frame({ Position = UDim2.fromOffset(P + inner - 26, rowY), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 52, Parent = pop })
    corner(preview, 6)
    stroke(preview, "StrokeHi")

    local swY = rowY + 36
    local swatches = frame({ Position = UDim2.fromOffset(P, swY), Size = UDim2.fromOffset(inner, 18), ZIndex = 51, Parent = pop })
    list(swatches, true, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
    for i, c in ipairs(Library.Accents) do
        local d = button({ Size = UDim2.fromOffset(18, 18), BackgroundColor3 = c, LayoutOrder = i, ZIndex = 52, Parent = swatches })
        corner(d, FULL)
        stroke(d, "StrokeHi")
        d.MouseButton1Click:Connect(function()
            self.H, self.S, self.V = c:ToHSV()
            self:Apply()
        end)
    end

    self.Heights = { withAlpha = swY + 18 + P, noAlpha = swY + 18 + P - 18 }
    self.Parts = {
        sv = sv, cursor = cursor, hueCursor = hueCursor, alpha = alpha, alphaFill = alphaFill,
        alphaCursor = alphaCursor, alphaHit = alphaHit, hexBox = hexBox, preview = preview, swatches = swatches,
        hexRowY = rowY, swY = swY,
    }

    local function rel(obj, p)
        local a, s = obj.AbsolutePosition, obj.AbsoluteSize
        return math.clamp((p.X - a.X) / math.max(1, s.X), 0, 1), math.clamp((p.Y - a.Y) / math.max(1, s.Y), 0, 1)
    end
    local function onSV(p)
        self.S, self.V = rel(sv, p)
        self.V = 1 - self.V
        self:Apply()
    end
    local function onHue(p)
        self.H = rel(hue, p)
        self:Apply()
    end
    local function onAlpha(p)
        self.A = rel(alpha, p)
        self:Apply()
    end
    local function bindDrag(hit, fn)
        hit.InputBegan:Connect(function(input)
            if not isClick(input) then return end
            fn(pointer(input))
            trackDrag(fn)
        end)
    end
    bindDrag(svHit, onSV)
    bindDrag(hueHit, onHue)
    bindDrag(alphaHit, onAlpha)

    hexBox.FocusLost:Connect(function()
        local c = fromHex(hexBox.Text)
        if c then self.H, self.S, self.V = c:ToHSV() end
        self:Apply()
    end)
end

function Picker:Apply()
    local p = self.Parts
    local c = Color3.fromHSV(self.H, self.S, self.V)
    p.sv.BackgroundColor3 = Color3.fromHSV(self.H, 1, 1)
    p.cursor.Position = UDim2.fromScale(self.S, 1 - self.V)
    p.hueCursor.Position = UDim2.fromScale(self.H, 0.5)
    p.alphaFill.BackgroundColor3 = c
    p.alphaCursor.Position = UDim2.new(0, 10 + (232 - 20) * self.A, 0, self.AlphaY + 5)
    p.preview.BackgroundColor3 = c
    p.preview.BackgroundTransparency = self.A * 0.75
    if not p.hexBox:IsFocused() then p.hexBox.Text = hex(c) end
    if self.Target then self.Target:Set(c, self.Target.HasAlpha and self.A or nil) end
end

function Picker:Open(target, anchor)
    self:Build()
    if self.Entry then
        local same = self.Target == target
        closePopup(self.Entry)
        if same then return end
    end
    self.Target = nil
    self.H, self.S, self.V = target.Value:ToHSV()
    self.A = target.Transparency or 0
    local p = self.Parts
    local hasAlpha = target.HasAlpha
    p.alpha.Visible, p.alphaCursor.Visible, p.alphaHit.Visible = hasAlpha, hasAlpha, hasAlpha
    local shift = hasAlpha and 0 or -18
    p.hexBox.Position = UDim2.fromOffset(10, p.hexRowY + shift)
    p.preview.Position = UDim2.fromOffset(232 - 10 - 26, p.hexRowY + shift)
    p.swatches.Position = UDim2.fromOffset(10, p.swY + shift)
    local h = hasAlpha and self.Heights.withAlpha or self.Heights.noAlpha
    self:Apply()
    self.Target = target

    local pop = self.Frame
    pop.Size = UDim2.fromOffset(232, 0)
    pop.Visible = true
    placePopup(pop, anchor, 232, h, 6)
    tween(pop, { Size = UDim2.fromOffset(232, h) }, 0.2)
    self.Entry = openPopup(pop, anchor, function()
        self.Entry, self.Target = nil, nil
        pop.Visible = false
    end)
end

-- settings panel
function Element:AddSettings(o)
    o = o or {}
    local gear = button({ Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Theme.FieldHi, BackgroundTransparency = 1, ZIndex = 4, Parent = self.Right })
    gear.LayoutOrder = addonSlot(self)
    corner(gear, 6)
    local ic = drawIcon("gear", 14, Theme.Dim, gear, 5)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    gear.MouseEnter:Connect(function() iconColor(ic, Theme.Text, 0.12) tween(gear, { BackgroundTransparency = 0 }, 0.12) end)
    gear.MouseLeave:Connect(function() iconColor(ic, Theme.Dim, 0.12) tween(gear, { BackgroundTransparency = 1 }, 0.12) end)
    Library:OnTheme(function() iconColor(ic, Theme.Dim) end)

    local W = o.Width or 260
    local pop = frame({ Size = UDim2.fromOffset(W, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 50, Parent = TopGui })
    paint(pop, "BackgroundColor3", "Panel")
    corner(pop, 10)
    stroke(pop, "StrokeHi")
    list(pop, false, 0)
    local head = frame({ Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 0, Parent = pop })
    local title = text({ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), Text = o.Title or ((self.Label and self.Label.Text or "settings")), FontFace = Fonts.Semibold, TextSize = TS - 1, Parent = head })
    paint(title, "TextColor3", "Text")
    local body = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = pop })
    pad(body, 14, 0, 14, 12)
    list(body, false, 2)

    local owner = self
    local panel = newContainer(body, {
        Tab = self.Container.Tab, Title = (self.Container.Title or "") .. "  /  " .. title.Text,
        BgKey = "Panel", Owner = owner, JumpRow = self.Row,
    })
    self.Panel = panel

    local entry
    gear.MouseButton1Click:Connect(function()
        if entry then closePopup(entry) return end
        pop.Visible = true
        placePopup(pop, gear, W, pop.AbsoluteSize.Y / Library.Scale, 6)
        task.defer(function()
            placePopup(pop, gear, W, pop.AbsoluteSize.Y / Library.Scale, 6)
        end)
        entry = openPopup(pop, gear, function()
            entry = nil
            pop.Visible = false
        end)
    end)
    return panel
end

-- list
function Container:AddList(flag, o)
    flag, o = args(flag, o)
    local rows = o.Rows or 5
    local h = rows * 27 + 8
    local row = self:_row(h + 4)
    local e = element(self, "List", flag, o, row)
    e.Values = o.Values or {}
    e.Value = o.Default

    local box = frame({ Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Theme.Field, ZIndex = 2, Parent = row })
    paint(box, "BackgroundColor3", "Field")
    corner(box, 7)
    stroke(box, "Stroke")
    local scroll = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Parent = box,
    })
    paint(scroll, "ScrollBarImageColor3", "StrokeHi")
    pad(scroll, 4, 4, 4, 4)
    list(scroll, false, 1)
    local empty = text({ Size = UDim2.fromScale(1, 1), Text = o.Empty or "nothing here yet", TextXAlignment = Enum.TextXAlignment.Center, FontFace = Fonts.Regular, TextSize = TS - 1, ZIndex = 3, Parent = box })
    paint(empty, "TextColor3", "Dim")

    local function rebuild()
        for _, c in ipairs(scroll:GetChildren()) do if c:IsA("GuiButton") then c:Destroy() end end
        empty.Visible = #e.Values == 0
        for i, v in ipairs(e.Values) do
            local b, t = listItem(scroll, v, i, 4)
            local picked = e.Value == v
            if picked then
                b.BackgroundTransparency = 0
                t.TextColor3 = Theme.Text
                local bar = frame({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(0, 2, 1, -12), BackgroundColor3 = Theme.Accent, ZIndex = 6, Parent = b })
                corner(bar, 1)
                b.MouseLeave:Connect(function() b.BackgroundTransparency = 0 end)
            end
            b.MouseButton1Click:Connect(function() e:Set(v) end)
        end
    end

    function e:Set(v, silent)
        if v ~= nil and not table.find(self.Values, v) then return end
        self.Value = v
        rebuild()
        self:_fire(silent)
    end

    function e:SetValues(values)
        self.Values = values or {}
        if self.Value ~= nil and not table.find(self.Values, self.Value) then self.Value = nil end
        rebuild()
        if self.Flag then Library.Flags[self.Flag] = self.Value end
    end

    Library:OnTheme(rebuild)
    rebuild()
    e._save = function() return e.Value end
    e._load = function(_, v) e:Set(v) end
    if flag then Library.Flags[flag] = e.Value end
    return e
end

-- swatches
function Container:AddSwatches(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(30)
    local e = element(self, "Swatches", flag, o, row)
    local values = o.Values or Library.Accents
    e.Value = o.Default or values[1]

    if o.Text then
        local lbl = rowLabel(row, o.Text, {}, 30)
        lbl.Size = UDim2.new(0.35, 0, 1, 0)
        e.Label = lbl
    end
    local holder = frame({
        AnchorPoint = Vector2.new(o.Text and 1 or 0, 0.5), Position = UDim2.new(o.Text and 1 or 0, 0, 0.5, 0),
        Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = row,
    })
    list(holder, true, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

    local rings = {}
    for i, c in ipairs(values) do
        local slot = button({ Size = UDim2.fromOffset(22, 22), LayoutOrder = i, ZIndex = 4, Parent = holder })
        local ring = frame({ Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = slot })
        corner(ring, FULL)
        local rs = new("UIStroke", { Thickness = 1.5, Transparency = 1, Parent = ring })
        paint(rs, "Color", "Text")
        local dot = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = c, ZIndex = 5, Parent = slot })
        corner(dot, FULL)
        slot.MouseButton1Click:Connect(function() e:Set(c) end)
        rings[i] = { stroke = rs, color = c }
    end

    local function draw(t)
        for _, r in ipairs(rings) do
            tween(r.stroke, { Transparency = hex(r.color) == hex(e.Value) and 0 or 1 }, t)
        end
    end

    function e:Set(c, silent)
        if typeof(c) ~= "Color3" then return end
        self.Value = c
        draw(0.15)
        self:_fire(silent)
    end

    draw(0)
    e._save = function() return hex(e.Value) end
    e._load = function(_, v) local c = fromHex(v) if c then e:Set(c) end end
    if flag then Library.Flags[flag] = e.Value end
    Library:_register(self, e, o.Text or flag)
    return e
end

-- text bits
function Container:AddLabel(str, o)
    o = o or {}
    if o.Wrap then
        local row = self:_row(0)
        row.AutomaticSize = Enum.AutomaticSize.Y
        local e = element(self, "Label", nil, o, row)
        local lbl = text({
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = str or "", TextWrapped = true,
            FontFace = Fonts.Regular, TextSize = TS - 1, ZIndex = 2, Parent = row,
        })
        pad(lbl, 0, 5, 0, 5)
        paint(lbl, "TextColor3", o.Dim and "Dim" or "Sub")
        e.Label = lbl
        return e
    end
    local row = self:_row(28)
    local e = element(self, "Label", nil, o, row)
    local lbl = rowLabel(row, str, {}, 28)
    paint(lbl, "TextColor3", o.Dim and "Dim" or "Text")
    local right = rightHolder(row, 28)
    fitLabel(lbl, nil, right)
    e.Label, e.Right = lbl, right
    return e
end

function Container:AddParagraph(o)
    o = type(o) == "string" and { Text = o } or (o or {})
    local row = self:_row(0)
    row.AutomaticSize = Enum.AutomaticSize.Y
    local e = element(self, "Paragraph", nil, o, row)
    local holder = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 2, Parent = row })
    pad(holder, 0, 6, 0, 6)
    list(holder, false, 3)
    if o.Title then
        local t = text({ Size = UDim2.new(1, 0, 0, 18), Text = o.Title, ZIndex = 2, LayoutOrder = 1, Parent = holder })
        paint(t, "TextColor3", "Text")
        e.TitleLabel = t
    end
    local b = text({
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = o.Text or "", TextWrapped = true,
        FontFace = Fonts.Regular, TextSize = TS - 1, LineHeight = 1.1, ZIndex = 2, LayoutOrder = 2, Parent = holder,
    })
    paint(b, "TextColor3", "Sub")
    e.Label = b
    if self.Tab and self.Column then self.Tab.Est[self.Column] += 40 end
    return e
end

function Container:AddDivider(str)
    local row = self:_row(str and 26 or 12)
    local line = frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, Parent = row })
    paint(line, "BackgroundColor3", "Stroke")
    if str then
        local cap = text({
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromOffset(0, 16), Text = str, TextSize = TS - 2, BackgroundTransparency = 0, ZIndex = 2, Parent = row,
        })
        paint(cap, "BackgroundColor3", self.BgKey)
        paint(cap, "TextColor3", "Dim")
        pad(cap, 8, 0, 8, 0)
    end
    return row
end

-- overlays

-- toasts
local ToastHolder = frame({
    AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.new(0, 310, 1, -36),
    ZIndex = 100, Parent = TopGui,
})
list(ToastHolder, false, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)

local TOAST_ICONS = { info = "info", success = "success", warn = "warn", error = "error" }
local TOAST_KEYS = { info = "Accent", success = "Good", warn = "Warn", error = "Bad" }
local toastCount = 0

function Library:Notify(o)
    if type(o) == "string" then o = { Title = o } end
    o = o or {}
    if not self.Notifications and not o.Force then return end
    local kind = TOAST_KEYS[o.Type or "info"] and (o.Type or "info") or "info"
    local key = TOAST_KEYS[kind]
    local duration = o.Duration or 4
    toastCount += 1

    local slot = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = toastCount, ZIndex = 100, Parent = ToastHolder })
    local card = frame({
        Position = UDim2.fromOffset(330, 0), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Panel, ZIndex = 101, Parent = slot,
    })
    paint(card, "BackgroundColor3", "Panel")
    corner(card, 10)
    stroke(card, "StrokeHi")
    pad(card, 12, 12, 14, 14)

    local badge = frame({ Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Theme[key], BackgroundTransparency = 0.84, ZIndex = 102, Parent = card })
    paint(badge, "BackgroundColor3", key)
    corner(badge, 8)
    local ic = themedIcon(o.Icon or TOAST_ICONS[kind], 16, key, badge, 103)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)

    local words = frame({ Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -42, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 102, Parent = card })
    list(words, false, 2)
    local title = text({ Size = UDim2.new(1, 0, 0, 17), Text = o.Title or "notice", FontFace = Fonts.Semibold, TextSize = TS, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 103, LayoutOrder = 1, Parent = words })
    paint(title, "TextColor3", "Text")
    if o.Text and o.Text ~= "" then
        local body = text({
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = o.Text, TextWrapped = true,
            FontFace = Fonts.Regular, TextSize = TS - 1, ZIndex = 103, LayoutOrder = 2, Parent = words,
        })
        paint(body, "TextColor3", "Sub")
    end

    local barBg = frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 10), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.FieldHi, ZIndex = 102, Parent = card })
    paint(barBg, "BackgroundColor3", "FieldHi")
    corner(barBg, 1)
    local bar = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme[key], ZIndex = 103, Parent = barBg })
    paint(bar, "BackgroundColor3", key)
    corner(bar, 1)

    tween(card, { Position = UDim2.fromOffset(0, 0) }, 0.35)

    local gone = false
    local function dismiss()
        if gone then return end
        gone = true
        tween(card, { Position = UDim2.fromOffset(330, 0) }, 0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        task.delay(Library.Animations and 0.25 or 0, function()
            local h = slot.AbsoluteSize.Y / Library.Scale
            slot.AutomaticSize = Enum.AutomaticSize.None
            slot.Size = UDim2.new(1, 0, 0, h)
            card.Visible = false
            tween(slot, { Size = UDim2.new(1, 0, 0, 0) }, 0.2)
            task.delay(Library.Animations and 0.2 or 0, function() slot:Destroy() end)
        end)
    end

    local timer = TweenService:Create(bar, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
    timer.Completed:Connect(function(state)
        if state == Enum.PlaybackState.Completed then dismiss() end
    end)
    timer:Play()
    local hit = button({ Size = UDim2.fromScale(1, 1), ZIndex = 110, Parent = card })
    hit.MouseEnter:Connect(function() timer:Pause() end)
    hit.MouseLeave:Connect(function() if not gone then timer:Play() end end)
    hit.MouseButton1Click:Connect(dismiss)
    return { Dismiss = dismiss }
end

-- watermark
local Watermark = frame({
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 18), Size = UDim2.fromOffset(0, 32),
    AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Theme.Panel, Visible = false, Active = true, Parent = MainGui,
})
paint(Watermark, "BackgroundColor3", "Panel")
corner(Watermark, 9)
stroke(Watermark, "Stroke")
pad(Watermark, 7, 0, 12, 0)
list(Watermark, true, 9, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
draggable(Watermark, Watermark)

local wmLogo = frame({ Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Theme.Accent, LayoutOrder = 1, Parent = Watermark })
paint(wmLogo, "BackgroundColor3", "Accent")
corner(wmLogo, 6)
local wmGlyph = text({ Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, -1), Text = "e", FontFace = Fonts.Bold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Parent = wmLogo })
paint(wmGlyph, "TextColor3", "OnAccent")

local wmParts = {}
local function wmPart(order, key, font)
    if order > 2 then
        local sep = frame({ Size = UDim2.fromOffset(1, 12), BackgroundColor3 = Theme.Stroke, LayoutOrder = order * 2 - 1, Parent = Watermark })
        paint(sep, "BackgroundColor3", "StrokeHi")
    end
    local t = text({ Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, TextSize = TS - 1, FontFace = font or Fonts.Medium, LayoutOrder = order * 2, Parent = Watermark })
    paint(t, "TextColor3", key)
    table.insert(wmParts, t)
    return t
end
local wmName = wmPart(2, "Text", Fonts.Semibold)
local wmUser = wmPart(3, "Sub")
local wmFps = wmPart(4, "Sub")
local wmPing = wmPart(5, "Sub")
local wmTime = wmPart(6, "Sub")
wmName.Text = "example"
wmUser.Text = LocalPlayer.DisplayName

function Library:SetWatermark(visible) Watermark.Visible = visible and true or false end
function Library:SetWatermarkText(str) wmName.Text = str end
function Library:SetWatermarkUser(str) wmUser.Text = str end

do
    local frames, acc = 0, 0
    connect(RunService.RenderStepped, function(dt)
        frames += 1
        acc += dt
        if acc < 0.5 then return end
        if Watermark.Visible then
            wmFps.Text = math.floor(frames / acc + 0.5) .. " fps"
            local ok, ping = pcall(function() return LocalPlayer:GetNetworkPing() * 1000 end)
            if not ok then
                ok, ping = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
            end
            wmPing.Text = (ok and math.floor(ping + 0.5) or 0) .. " ms"
            wmTime.Text = os.date("%H:%M")
        end
        frames, acc = 0, 0
    end)
end

-- keybind list
local Binds = frame({
    Position = UDim2.new(0, 18, 0.5, -80), Size = UDim2.fromOffset(210, 0), AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundColor3 = Theme.Panel, Visible = false, Active = true, Parent = MainGui,
})
paint(Binds, "BackgroundColor3", "Panel")
corner(Binds, 10)
stroke(Binds, "Stroke")
list(Binds, false, 0)
draggable(Binds, Binds)

local bindsHead = frame({ Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 0, Parent = Binds })
local bindsIcon = themedIcon("keyboard", 15, "Accent", bindsHead, 2)
bindsIcon.Position = UDim2.fromOffset(13, 10)
local bindsTitle = text({ Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -46, 1, 0), Text = "keybinds", FontFace = Fonts.Semibold, TextSize = TS - 1, Parent = bindsHead })
paint(bindsTitle, "TextColor3", "Text")
local bindsLine = frame({ Position = UDim2.new(0, 12, 1, -1), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = Theme.Stroke, Parent = bindsHead })
paint(bindsLine, "BackgroundColor3", "Stroke")
local bindsBody = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = Binds })
pad(bindsBody, 12, 6, 12, 8)
list(bindsBody, false, 0)

function Library:SetKeybindList(visible) Binds.Visible = visible and true or false end

local bindsQueued = false
function Library:_bindsChanged()
    if bindsQueued then return end
    bindsQueued = true
    task.defer(function()
        bindsQueued = false
        for _, c in ipairs(bindsBody:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
        local shown = 0
        for _, b in ipairs(Library._binds) do
            if b.Value and not b.Passive then
                shown += 1
                local active = b:IsActive()
                local r = frame({ Size = UDim2.new(1, 0, 0, 24), LayoutOrder = shown, Parent = bindsBody })
                text({ Size = UDim2.new(1, -90, 1, 0), Text = b.Name, TextSize = TS - 1, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = active and Theme.Text or Theme.Dim, Parent = r })
                text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 0), Size = UDim2.fromOffset(44, 24), Text = b.Mode:lower(), FontFace = Fonts.Regular, TextSize = TS - 3, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.Dim, Parent = r })
                local chip = text({
                    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X,
                    Text = Library:_keyName(b.Value), TextSize = TS - 3, TextXAlignment = Enum.TextXAlignment.Center,
                    BackgroundTransparency = 0, BackgroundColor3 = active and Theme.Accent or Theme.Field, TextColor3 = active and Theme.OnAccent or Theme.Sub, Parent = r,
                })
                corner(chip, 5)
                pad(chip, 6, 0, 6, 0)
                new("UISizeConstraint", { MinSize = Vector2.new(24, 18), Parent = chip })
            end
        end
        if shown == 0 then
            local r = frame({ Size = UDim2.new(1, 0, 0, 24), Parent = bindsBody })
            text({ Size = UDim2.fromScale(1, 1), Text = "no binds set", FontFace = Fonts.Regular, TextSize = TS - 1, TextColor3 = Theme.Dim, Parent = r })
        end
    end)
end
Library:OnTheme(function() Library:_bindsChanged() end)

-- command palette

Palette = { Rows = {}, Results = {}, Index = 1, IsOpen = false }

local paletteBack = button({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 150, Parent = TopGui })
local paletteBox = frame({
    AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 130), Size = UDim2.fromOffset(500, 0),
    AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel, Visible = false, ZIndex = 151, Parent = TopGui,
})
paint(paletteBox, "BackgroundColor3", "Panel")
corner(paletteBox, 12)
stroke(paletteBox, "StrokeHi")
list(paletteBox, false, 0)
local paletteScale = new("UIScale", { Parent = paletteBox })

local pTop = frame({ Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 1, ZIndex = 152, Parent = paletteBox })
local pIcon = themedIcon("search", 17, "Dim", pTop, 153)
pIcon.Position = UDim2.fromOffset(18, 17)
local pInput = text({
    Class = "TextBox", Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -64, 1, 0), Text = "",
    PlaceholderText = "search every setting...", TextSize = TS + 1, ZIndex = 153, Parent = pTop,
})
paint(pInput, "TextColor3", "Text")
paint(pInput, "PlaceholderColor3", "Dim")
local pLine = frame({ Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, ZIndex = 152, Parent = pTop })
paint(pLine, "BackgroundColor3", "Stroke")

local pList = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, ZIndex = 152, Parent = paletteBox })
pad(pList, 8, 8, 8, 8)
list(pList, false, 2)

local pFoot = frame({ Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 3, ZIndex = 152, Parent = paletteBox })
local pFootLine = frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Stroke, ZIndex = 152, Parent = pFoot })
paint(pFootLine, "BackgroundColor3", "Stroke")
local pHints = text({ Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 1, 0), Text = "enter  open      up / down  move      esc  close", FontFace = Fonts.Regular, TextSize = TS - 2, ZIndex = 153, Parent = pFoot })
paint(pHints, "TextColor3", "Dim")
local pCount = text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.new(0.4, 0, 1, 0), FontFace = Fonts.Regular, TextSize = TS - 2, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 153, Parent = pFoot })
paint(pCount, "TextColor3", "Dim")

local function fuzzy(query, str)
    str = str:lower()
    if query == "" then return 1 end
    local at = str:find(query, 1, true)
    if at then return 1000 - at * 4 - #str * 0.1 end
    local pos, gaps = 0, 0
    for i = 1, #query do
        local found = str:find(query:sub(i, i), pos + 1, true)
        if not found then return nil end
        if pos > 0 then gaps += found - pos - 1 end
        pos = found
    end
    return 400 - gaps * 6 - #str * 0.1
end

function Palette:Paint()
    for i, r in ipairs(self.Rows) do
        local on = i == self.Index
        tween(r.Frame, { BackgroundTransparency = on and 0 or 1 }, 0.1)
        r.Bar.Visible = on
        r.Title.TextColor3 = on and Theme.Text or Theme.Sub
    end
end

function Palette:Search(q)
    q = (q or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local hits = {}
    for _, entry in ipairs(Library._search) do
        local a = fuzzy(q, entry.Text)
        local b = fuzzy(q, entry.Path)
        local score = math.max(a or -1, b and (b - 200) or -1)
        if q == "" or a or b then table.insert(hits, { entry = entry, score = score }) end
    end
    table.sort(hits, function(x, y)
        if x.score ~= y.score then return x.score > y.score end
        return x.entry.Text < y.entry.Text
    end)

    for _, r in ipairs(self.Rows) do r.Frame:Destroy() end
    self.Rows, self.Results, self.Index = {}, {}, 1
    for i = 1, math.min(8, #hits) do
        local entry = hits[i].entry
        local f = button({ Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = Theme.Field, BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 153, Parent = pList })
        corner(f, 8)
        local bar = frame({ Position = UDim2.fromOffset(0, 10), Size = UDim2.new(0, 3, 1, -20), BackgroundColor3 = Theme.Accent, Visible = false, ZIndex = 154, Parent = f })
        corner(bar, 2)
        local t = text({ Position = UDim2.fromOffset(14, 5), Size = UDim2.new(1, -28, 0, 18), Text = entry.Text, TextSize = TS, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 154, Parent = f })
        local p = text({ Position = UDim2.fromOffset(14, 22), Size = UDim2.new(1, -28, 0, 15), Text = entry.Path, FontFace = Fonts.Regular, TextSize = TS - 2, TextColor3 = Theme.Dim, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 154, Parent = f })
        local kind = text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, 80, 1, 0), Text = (entry.Element and entry.Element.Kind or ""):lower(), FontFace = Fonts.Regular, TextSize = TS - 3, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.Dim, ZIndex = 154, Parent = f })
        local idx = i
        f.MouseEnter:Connect(function() self.Index = idx self:Paint() end)
        f.MouseButton1Click:Connect(function() self:Go(entry) end)
        table.insert(self.Rows, { Frame = f, Bar = bar, Title = t, Path = p, Kind = kind })
        table.insert(self.Results, entry)
    end
    if self.Empty then self.Empty:Destroy() self.Empty = nil end
    if #hits == 0 then
        self.Empty = frame({ Size = UDim2.new(1, 0, 0, 42), ZIndex = 153, Parent = pList })
        text({ Size = UDim2.fromScale(1, 1), Text = "nothing matches", TextXAlignment = Enum.TextXAlignment.Center, FontFace = Fonts.Regular, TextSize = TS - 1, TextColor3 = Theme.Dim, ZIndex = 154, Parent = self.Empty })
    end
    pCount.Text = #hits .. (#hits == 1 and " result" or " results")
    self:Paint()
end

function Palette:Open()
    if self.IsOpen then return end
    self.IsOpen = true
    closeAllPopups()
    for _, w in ipairs(Library.Windows) do if not w.Visible then w:SetVisible(true) end end
    paletteBack.Visible, paletteBox.Visible = true, true
    tween(paletteBack, { BackgroundTransparency = 0.45 }, 0.2)
    paletteScale.Scale = 0.96
    tween(paletteScale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
    pInput.Text = ""
    self:Search("")
    task.defer(function() pInput:CaptureFocus() end)
end

function Palette:Close()
    if not self.IsOpen then return end
    self.IsOpen = false
    pInput:ReleaseFocus()
    tween(paletteBack, { BackgroundTransparency = 1 }, 0.15)
    paletteBox.Visible = false
    task.delay(Library.Animations and 0.15 or 0, function() if not self.IsOpen then paletteBack.Visible = false end end)
end

function Palette:Toggle() if self.IsOpen then self:Close() else self:Open() end end

function Palette:Move(d)
    if #self.Results == 0 then return end
    self.Index = (self.Index - 1 + d) % #self.Results + 1
    self:Paint()
end

function Palette:Go(entry)
    self:Close()
    if not entry then return end
    local win = entry.Page.Window
    win:SetVisible(true)
    win:SelectPage(entry.Page)
    entry.Page:SelectTab(entry.Tab)
    task.wait()
    task.wait()
    local scroll = entry.Tab.Scroll
    local row = entry.Row
    if not (row and row.Parent) then return end
    local y = (row.AbsolutePosition.Y - scroll.AbsolutePosition.Y) / Library.Scale + scroll.CanvasPosition.Y
    local target = math.max(0, y - scroll.AbsoluteSize.Y / Library.Scale / 3)
    tween(scroll, { CanvasPosition = Vector2.new(0, target) }, 0.35)
    local flash = frame({ Size = UDim2.new(1, 12, 1, 4), Position = UDim2.fromOffset(-6, -2), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.8, ZIndex = 10, Parent = row })
    corner(flash, 6)
    local fs = new("UIStroke", { Color = Theme.Accent, Transparency = 0.2, Parent = flash })
    task.delay(0.5, function()
        tween(flash, { BackgroundTransparency = 1 }, 0.9)
        tween(fs, { Transparency = 1 }, 0.9)
        task.delay(0.95, function() flash:Destroy() end)
    end)
end

function Palette:Attach() end

paletteBack.MouseButton1Click:Connect(function() Palette:Close() end)
pInput:GetPropertyChangedSignal("Text"):Connect(function()
    if Palette.IsOpen then Palette:Search(pInput.Text) end
end)
pInput.FocusLost:Connect(function(enter)
    if enter and Palette.IsOpen then Palette:Go(Palette.Results[Palette.Index]) end
end)
Library.Palette = Palette

-- input
local function bindMatches(b, input)
    local v = b.Value
    if not v then return false end
    if v.EnumType == Enum.KeyCode then return input.KeyCode == v end
    return input.UserInputType == v
end

local function bindLive(b)
    if b.Passive then return false end
    if b.Owner then return b.Owner.Enabled ~= false and b.Owner.Container:_enabled() end
    return b.Enabled ~= false and b.Container:_enabled()
end

connect(UserInputService.InputBegan, function(input, processed)
    if Library.Unloaded then return end
    local kind = input.UserInputType

    if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.Touch then
        if #Popups > 0 then
            local p = pointer(input)
            for i = #Popups, 1, -1 do
                local entry = Popups[i]
                if inside(entry.frame, p) or (entry.anchor and inside(entry.anchor, p)) then break end
                closePopup(entry)
            end
        end
    end

    local listening = Library._listening
    if listening then
        if kind == Enum.UserInputType.Keyboard then
            local key = input.KeyCode
            if key == Enum.KeyCode.Escape then
                Library:_stopListen(listening)
            elseif key == Enum.KeyCode.Backspace or key == Enum.KeyCode.Delete then
                listening:Set(nil)
                Library:_stopListen(listening)
            else
                listening:Set(key)
                Library:_stopListen(listening)
            end
            return
        elseif kind == Enum.UserInputType.MouseButton2 or kind == Enum.UserInputType.MouseButton3 then
            listening:Set(kind)
            Library:_stopListen(listening)
            return
        elseif kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
            Library:_stopListen(listening)
            return
        end
    end

    if kind == Enum.UserInputType.Keyboard then
        local key = input.KeyCode
        if Palette.IsOpen then
            if key == Enum.KeyCode.Escape then Palette:Close() return end
            if key == Enum.KeyCode.Down then Palette:Move(1) return end
            if key == Enum.KeyCode.Up then Palette:Move(-1) return end
        end
        if key == Enum.KeyCode.Escape and #Popups > 0 then
            closePopup(Popups[#Popups])
            return
        end
        if UserInputService:GetFocusedTextBox() then return end
        if key == Library.MenuKey then
            Library:Toggle()
            return
        end
        if key == Enum.KeyCode.K and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
            Palette:Toggle()
            return
        end
    end

    if processed or UserInputService:GetFocusedTextBox() then return end
    for _, b in ipairs(Library._binds) do
        if bindMatches(b, input) and bindLive(b) then b:_press() end
    end
end)

connect(UserInputService.InputEnded, function(input)
    if Library.Unloaded then return end
    for _, b in ipairs(Library._binds) do
        if b.Mode == "Hold" and bindMatches(b, input) then b:_release() end
    end
end)

if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
    local mobile = button({
        Position = UDim2.new(0, 14, 0.4, 0), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Theme.Accent,
        Text = "e", FontFace = Fonts.Bold, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Parent = MainGui,
    })
    paint(mobile, "BackgroundColor3", "Accent")
    paint(mobile, "TextColor3", "OnAccent")
    corner(mobile, 14)
    local moved = false
    mobile.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local start, from = pointer(input), mobile.Position
        moved = false
        trackDrag(function(p)
            local d = (p - start) / Library.Scale
            if d.Magnitude > 6 then moved = true end
            mobile.Position = UDim2.new(from.X.Scale, from.X.Offset + d.X, from.Y.Scale, from.Y.Offset + d.Y)
        end)
    end)
    mobile.MouseButton1Click:Connect(function() if not moved then Library:Toggle() end end)
end

-- settings, configs, unload

function Library:_loadSettings()
    if self._settings then return self._settings end
    local s = readJson(self.Folder .. "/settings.json") or {}
    self._settings = s
    if s.base and self.Bases[s.base] then
        for k, v in pairs(self.Bases[s.base]) do Theme[k] = v end
    end
    if s.accent then Theme.Accent = fromHex(s.accent) or Theme.Accent end
    self:SetTheme({})
    if s.scale then self:SetScale(s.scale) end
    if s.menuKey then pcall(function() self.MenuKey = Enum.KeyCode[s.menuKey] end) end
    if s.animations == false then self.Animations = false end
    if s.notifications == false then self.Notifications = false end
    return s
end

function Library:_setSetting(key, value)
    self:_loadSettings()[key] = value
    writeJson(self.Folder .. "/settings.json", self._settings)
end

-- configs
local function configName(name)
    name = tostring(name or ""):gsub("[^%w%s%-_%.]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return name
end

local function configPath(name)
    return Library.Folder .. "/configs/" .. name .. ".json"
end

function Library:SaveConfig(name)
    name = configName(name)
    if name == "" then return false, "give the config a name" end
    if not canFile then return false, "this executor can't write files" end
    local flags = {}
    for flag, e in pairs(self.Options) do
        if not e.NoSave and e._save then
            local ok, v = pcall(e._save, e)
            if ok and v ~= nil then flags[flag] = v end
        end
    end
    local ok = writeJson(configPath(name), { version = 1, saved = os.time(), flags = flags })
    return ok, ok and nil or "couldn't write the file"
end

function Library:LoadConfig(name)
    name = configName(name)
    local data = readJson(configPath(name))
    if type(data) ~= "table" or type(data.flags) ~= "table" then return false, "no config called " .. name end
    for flag, v in pairs(data.flags) do
        local e = self.Options[flag]
        if e and e._load and not e.NoSave then
            local ok, err = pcall(e._load, e, v)
            if not ok then warn("[example] couldn't load " .. flag .. ": " .. tostring(err)) end
        end
    end
    return true
end

function Library:DeleteConfig(name)
    name = configName(name)
    local path = configPath(name)
    if not (canFile and delfile and isfile(path)) then return false end
    return (pcall(delfile, path))
end

function Library:ListConfigs()
    if not (canFile and listfiles) then return {} end
    ensureFolder(self.Folder .. "/configs")
    local out = {}
    local ok, files = pcall(listfiles, self.Folder .. "/configs")
    if not ok then return out end
    for _, f in ipairs(files) do
        local n = tostring(f):match("([^/\\]+)%.json$")
        if n then table.insert(out, n) end
    end
    table.sort(out)
    return out
end

function Library:SetAutoload(name)
    self:_setSetting("autoload", name and configName(name) or nil)
end

function Library:LoadAutoload()
    local name = self:_loadSettings().autoload
    if not name then return false end
    local ok = self:LoadConfig(name)
    if ok then self:Notify({ Title = "config loaded", Text = name .. " loaded on start", Type = "success" }) end
    return ok
end

-- settings page
function Window:AddSettings(o)
    o = o or {}
    local s = Library:_loadSettings()
    local page = self:AddPage({ Name = o.Name or "Settings", Icon = "gear", Description = "interface, theme and configs", Bottom = true })
    local ui = page:AddTab("Interface")
    local cfg = page:AddTab("Configs")

    local iface = ui:AddCard({ Title = "Interface", Description = "how the menu looks and behaves", Side = 1 })
    iface:AddKeybind("ui_menu_key", {
        Text = "Menu key", Default = Library.MenuKey, Modes = false, Passive = true, NoSave = true,
        Changed = function(k)
            if k and k.EnumType == Enum.KeyCode then
                Library.MenuKey = k
                Library:_setSetting("menuKey", k.Name)
                for _, w in ipairs(Library.Windows) do w:_updateHints() end
            end
        end,
    })
    local pct = math.floor(Library.Scale * 100 + 0.5) .. "%"
    iface:AddDropdown("ui_scale", {
        Text = "Scale", Values = { "75%", "90%", "100%", "110%", "125%", "150%" }, Default = pct, NoSave = true,
        Callback = function(v)
            local n = tonumber((tostring(v):gsub("%%", "")))
            if n then
                Library:SetScale(n / 100)
                Library:_setSetting("scale", n / 100)
            end
        end,
    })
    iface:AddToggle("ui_watermark", {
        Text = "Watermark", Default = s.watermark ~= false, NoSave = true,
        Callback = function(v) Library:SetWatermark(v) Library:_setSetting("watermark", v) end,
    })
    iface:AddToggle("ui_keybinds", {
        Text = "Keybind list", Default = s.keybinds ~= false, NoSave = true,
        Callback = function(v) Library:SetKeybindList(v) Library:_setSetting("keybinds", v) end,
    })
    iface:AddToggle("ui_notifications", {
        Text = "Notifications", Default = Library.Notifications, NoSave = true,
        Callback = function(v) Library.Notifications = v Library:_setSetting("notifications", v) end,
    })
    iface:AddToggle("ui_animations", {
        Text = "Animations", Default = Library.Animations, NoSave = true,
        Callback = function(v) Library.Animations = v Library:_setSetting("animations", v) end,
    })
    iface:AddButton({ Text = "Center the window", Icon = "home", Callback = function() self:Center() end })

    local theme = ui:AddCard({ Title = "Theme", Side = 2 })
    local accentPick
    theme:AddSwatches("ui_accent_preset", {
        Text = "Accent", Values = Library.Accents, Default = Theme.Accent, NoSave = true,
        Callback = function(c)
            Library:SetAccent(c)
            Library:_setSetting("accent", hex(c))
            if accentPick then accentPick:Set(c, nil, true) end
        end,
    })
    accentPick = theme:AddColor("ui_accent", {
        Text = "Custom accent", Default = Theme.Accent, NoSave = true,
        Callback = function(c)
            Library:SetAccent(c)
            Library:_setSetting("accent", hex(c))
        end,
    })
    local baseNames = {}
    for n in pairs(Library.Bases) do table.insert(baseNames, n) end
    table.sort(baseNames)
    theme:AddDropdown("ui_base", {
        Text = "Base", Values = baseNames, Default = s.base or "Midnight", NoSave = true,
        Callback = function(v)
            if Library.Bases[v] then
                Library:SetTheme(Library.Bases[v])
                Library:_setSetting("base", v)
            end
        end,
    })

    local about = ui:AddCard({ Title = "About", Side = 2 })
    about:AddParagraph({
        Title = "example  v" .. Library.Version,
        Text = "made by yari. ctrl + k searches every setting, right click any keybind to pick hold, toggle or always.",
    })
    about:AddButton({ Text = "Unload", Icon = "power", Style = "danger", Confirm = "click again to unload", Callback = function() Library:Unload() end })

    -- configs tab
    local manage = cfg:AddCard({ Title = "Configs", Description = "every flagged setting, saved by name", Side = 1 })
    local nameBox
    local listE = manage:AddList("ui_config_list", {
        Values = Library:ListConfigs(), Rows = 6, NoSave = true, Empty = "no configs saved yet",
        Callback = function(v) if v and nameBox then nameBox:Set(v, true) end end,
    })
    nameBox = manage:AddInput("ui_config_name", { Text = "Name", Placeholder = "my config", NoSave = true, MaxLength = 40 })

    local function refresh() listE:SetValues(Library:ListConfigs()) end
    local function picked() return configName(nameBox.Value ~= "" and nameBox.Value or listE.Value) end

    manage:AddButtons({
        { Text = "Save", Icon = "save", Style = "primary", Callback = function()
            local name = picked()
            local ok, err = Library:SaveConfig(name)
            refresh()
            if ok then listE:Set(name, true) end
            Library:Notify(ok and { Title = "config saved", Text = name, Type = "success", Icon = "save" } or { Title = "couldn't save", Text = err, Type = "error" })
        end },
        { Text = "Load", Icon = "download", Callback = function()
            local name = picked()
            local ok, err = Library:LoadConfig(name)
            Library:Notify(ok and { Title = "config loaded", Text = name, Type = "success", Icon = "download" } or { Title = "couldn't load", Text = err, Type = "error" })
        end },
    })
    manage:AddButtons({
        { Text = "Delete", Icon = "trash", Style = "danger", Callback = function()
            local name = picked()
            local ok = Library:DeleteConfig(name)
            refresh()
            nameBox:Set("", true)
            Library:Notify(ok and { Title = "config deleted", Text = name, Type = "warn", Icon = "trash" } or { Title = "nothing to delete", Text = name ~= "" and name or "pick a config first", Type = "error" })
        end },
        { Text = "Refresh", Icon = "refresh", Callback = refresh },
    })

    local auto = cfg:AddCard({ Title = "Autoload", Side = 2 })
    local current = auto:AddLabel("loads on start: " .. (s.autoload or "nothing"), { Dim = true })
    auto:AddButtons({
        { Text = "Use selected", Icon = "check", Callback = function()
            local name = picked()
            if name == "" then return Library:Notify({ Title = "pick a config first", Type = "warn" }) end
            Library:SetAutoload(name)
            current:SetText("loads on start: " .. name)
            Library:Notify({ Title = "autoload set", Text = name, Type = "success" })
        end },
        { Text = "Clear", Icon = "x", Callback = function()
            Library:SetAutoload(nil)
            current:SetText("loads on start: nothing")
        end },
    })
    auto:AddLabel(canFile and ("files live in workspace/" .. Library.Folder .. "/configs")
        or "this executor has no file functions, so configs can't be saved here", { Wrap = true, Dim = true })

    return page
end

-- unload
function Library:OnUnload(fn) table.insert(self._onUnload, fn) end

function Library:Unload()
    if self.Unloaded then return end
    self.Unloaded = true
    for _, fn in ipairs(self._onUnload) do pcall(fn) end
    closeAllPopups()
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    for c in pairs(self._temp) do pcall(function() c:Disconnect() end) end
    pcall(function() MainGui:Destroy() end)
    pcall(function() TopGui:Destroy() end)
    if env.ExampleUI == self then env.ExampleUI = nil end
end

Library.Util = {
    new = new, frame = frame, text = text, button = button, corner = corner, stroke = stroke, pad = pad,
    list = list, tween = tween, paint = paint, icon = drawIcon, iconColor = iconColor, measure = measure,
    connect = connect, hex = hex, fromHex = fromHex,
}

return Library
end)()

local U = Library.Util
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local NAME = "yari"

local Window = Library:CreateWindow({ Title = "example", Subtitle = "v2", User = NAME })
Library:SetWatermarkUser(NAME)

local overlay = Instance.new("ScreenGui")
overlay.Name = "example.overlay"
overlay.IgnoreGuiInset = true
overlay.ResetOnSpawn = false
overlay.DisplayOrder = 8999
overlay.Parent = Library.Gui.Parent
Library:OnUnload(function() overlay:Destroy() end)

local ring = U.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(240, 240), Visible = false, Parent = overlay })
U.corner(ring, UDim.new(1, 0))
local ringStroke = U.new("UIStroke", { Thickness = 1.5, Color = Color3.new(1, 1, 1), Parent = ring })

local cross = U.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1, 1), Visible = false, Parent = overlay })
local crossArms = {}
for i = 1, 4 do
    crossArms[i] = U.frame({ AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = cross })
end
local function layoutCross(size, gap)
    local thick = 2
    crossArms[1].Size, crossArms[1].Position = UDim2.fromOffset(thick, size), UDim2.fromOffset(0, -(gap + size / 2))
    crossArms[2].Size, crossArms[2].Position = UDim2.fromOffset(thick, size), UDim2.fromOffset(0, gap + size / 2)
    crossArms[3].Size, crossArms[3].Position = UDim2.fromOffset(size, thick), UDim2.fromOffset(-(gap + size / 2), 0)
    crossArms[4].Size, crossArms[4].Position = UDim2.fromOffset(size, thick), UDim2.fromOffset(gap + size / 2, 0)
end
layoutCross(8, 4)

-- combat
local Combat = Window:AddPage({ Name = "Combat", Icon = "crosshair", Description = "aim assist, triggers and the fov ring" })
local AimTab = Combat:AddTab("Aim assist")
local TrigTab = Combat:AddTab("Trigger")

local aim = AimTab:AddCard({ Title = "Aim assist", Side = 1 })
aim:AddToggle("aim_enabled", { Text = "Enabled", Default = true, Tooltip = "showcase only, nothing aims for you" })
    :AddKeybind("aim_key", { Default = Enum.UserInputType.MouseButton2, Mode = "Hold" })
aim:AddToggle("aim_visible", { Text = "Visible only", Default = true, Depends = "aim_enabled" })
aim:AddToggle("aim_team", { Text = "Ignore teammates", Default = true, Depends = "aim_enabled" })
aim:AddToggle("aim_knocked", { Text = "Ignore knocked", Style = "check", Depends = "aim_enabled" })
aim:AddDropdown("aim_part", { Text = "Hitbox", Values = { "Head", "Torso", "Closest" }, Default = "Head", Depends = "aim_enabled" })
aim:AddSegment("aim_priority", { Text = "Priority", Values = { "Mouse", "Distance", "Health" }, Depends = "aim_enabled" })

local smooth = AimTab:AddCard({ Title = "Smoothing", Side = 2 })
smooth:AddSlider("aim_smooth", { Text = "Smoothness", Min = 0, Max = 100, Default = 35, Suffix = "%" })
smooth:AddDropdown("aim_curve", { Text = "Curve", Values = { "Linear", "Ease out", "Ease in out", "Spring" }, Default = "Ease out" })
smooth:AddRange("aim_hit", { Text = "Hit chance", Min = 0, Max = 100, Default = { 40, 85 }, Suffix = "%" })
smooth:AddSlider("aim_dist", { Text = "Max distance", Min = 10, Max = 1000, Step = 10, Default = 250, Suffix = " m" })

local fov = AimTab:AddCard({ Title = "Field of view", Side = 1 })
fov:AddToggle("fov_draw", { Text = "Draw circle", Default = true })
    :AddColor("fov_color", { Default = Color3.fromRGB(255, 255, 255), Transparency = 0.25 })
fov:AddSlider("fov_radius", { Text = "Radius", Min = 20, Max = 400, Default = 120, Suffix = " px" })
fov:AddToggle("fov_follow", { Text = "Follow mouse", Default = true, Description = "off pins it to the screen centre", Depends = "fov_draw" })

local pred = AimTab:AddCard({ Title = "Prediction", Description = "the switch up here turns the whole card off", Side = 2, Toggle = "pred_enabled", Default = false })
local predict = pred:AddToggle("pred_move", { Text = "Predict movement", Default = true })
local tuning = predict:AddSettings({ Title = "Prediction tuning" })
tuning:AddSlider("pred_strength", { Text = "Strength", Min = 0, Max = 2, Step = 0.05, Default = 1, Suffix = "x" })
tuning:AddSlider("pred_ping", { Text = "Ping offset", Min = 0, Max = 200, Default = 40, Suffix = " ms" })
tuning:AddToggle("pred_gravity", { Text = "Account for gravity" })
pred:AddSlider("pred_scale", { Text = "Velocity scale", Min = 0.5, Max = 2, Step = 0.05, Default = 1, Suffix = "x" })

local trig = TrigTab:AddCard({ Title = "Triggerbot", Side = 1 })
trig:AddToggle("trig_enabled", { Text = "Enabled" })
    :AddKeybind("trig_key", { Default = Enum.KeyCode.LeftAlt, Mode = "Hold" })
trig:AddSlider("trig_delay", { Text = "Reaction delay", Min = 0, Max = 300, Default = 60, Suffix = " ms", Depends = "trig_enabled" })
trig:AddDropdown("trig_parts", { Text = "Fire on", Values = { "Head", "Torso", "Arms", "Legs" }, Default = { "Head", "Torso" }, Multi = true, Depends = "trig_enabled" })

local burst = TrigTab:AddCard({ Title = "Fire mode", Side = 2 })
burst:AddSegment("trig_mode", { Values = { "Single", "Burst", "Auto" }, Default = "Burst" })
burst:AddSlider("trig_shots", { Text = "Shots per burst", Min = 2, Max = 8, Default = 3, Depends = { "trig_mode", "Burst" } })
burst:AddParagraph({ Title = "heads up", Text = "nothing on this page fires or aims. it is here to show off the elements." })

U.connect(RunService.RenderStepped, function()
    local on = Library.Flags.fov_draw
    ring.Visible = on
    if not on then return end
    local r = Library.Flags.fov_radius or 120
    ring.Size = UDim2.fromOffset(r * 2, r * 2)
    local color = Library.Options.fov_color
    ringStroke.Color = color.Value
    ringStroke.Transparency = color.Transparency
    if Library.Flags.fov_follow then
        local m = UserInputService:GetMouseLocation()
        ring.Position = UDim2.fromOffset(m.X, m.Y)
    else
        ring.Position = UDim2.fromScale(0.5, 0.5)
    end
end)

-- visuals
local Visuals = Window:AddPage({ Name = "Visuals", Icon = "eye", Description = "esp style, lighting and the camera" })
local EspTab = Visuals:AddTab("Players")
local WorldTab = Visuals:AddTab("World")

local esp = EspTab:AddCard({ Title = "ESP", Side = 1 })
esp:AddToggle("esp_boxes", { Text = "Boxes", Default = true }):AddColor("esp_box_color", { Default = Color3.fromRGB(139, 124, 255) })
esp:AddDropdown("esp_box_style", { Text = "Box style", Values = { "Full", "Corners", "3D" }, Default = "Corners", Depends = "esp_boxes" })
esp:AddToggle("esp_names", { Text = "Names", Default = true }):AddColor("esp_name_color", { Default = Color3.fromRGB(240, 240, 245) })
esp:AddToggle("esp_health", { Text = "Health bar", Default = true })
esp:AddToggle("esp_distance", { Text = "Distance" })
esp:AddDropdown("esp_targets", { Text = "Show on", Values = { "Enemies", "Teammates", "NPCs" }, Default = { "Enemies" }, Multi = true })

local espMore = EspTab:AddCard({ Title = "Range", Side = 2 })
espMore:AddSlider("esp_range", { Text = "Max distance", Min = 50, Max = 2000, Step = 50, Default = 750, Suffix = " m" })
espMore:AddSlider("esp_fade", { Text = "Fade with distance", Min = 0, Max = 100, Default = 40, Suffix = "%" })
espMore:AddToggle("esp_chams", { Text = "Chams", Description = "see-through highlight on bodies" })
    :AddColor("esp_chams_color", { Default = Color3.fromRGB(255, 106, 152), Transparency = 0.5 })

local savedLighting = {}
local function remember(prop)
    if savedLighting[prop] == nil then savedLighting[prop] = Lighting[prop] end
end
Library:OnUnload(function()
    for prop, v in pairs(savedLighting) do pcall(function() Lighting[prop] = v end) end
end)

local world = WorldTab:AddCard({ Title = "Lighting", Side = 1 })
world:AddToggle("world_fullbright", {
    Text = "Fullbright", Description = "no shadows, flat bright ambient",
    Callback = function(on)
        remember("Brightness") remember("GlobalShadows") remember("Ambient") remember("OutdoorAmbient")
        if on then
            Lighting.Brightness = 2
            Lighting.GlobalShadows = false
            Lighting.Ambient = Color3.fromRGB(180, 180, 180)
            Lighting.OutdoorAmbient = Color3.fromRGB(180, 180, 180)
        else
            for _, p in ipairs({ "Brightness", "GlobalShadows", "Ambient", "OutdoorAmbient" }) do Lighting[p] = savedLighting[p] end
        end
    end,
})
world:AddSlider("world_time", {
    Text = "Time of day", Min = 0, Max = 24, Step = 0.25, Default = math.floor(Lighting.ClockTime * 4 + 0.5) / 4,
    Format = function(v) return string.format("%02d:%02d", math.floor(v) % 24, math.floor((v % 1) * 60 + 0.5)) end,
    Callback = function(v) remember("ClockTime") Lighting.ClockTime = v end,
})
world:AddToggle("world_nofog", {
    Text = "Remove fog",
    Callback = function(on)
        remember("FogEnd")
        Lighting.FogEnd = on and 1e6 or savedLighting.FogEnd
    end,
})
world:AddColor("world_tint", {
    Text = "Ambient tint", Default = Lighting.Ambient,
    Callback = function(c) remember("Ambient") Lighting.Ambient = c end,
})

local cam = WorldTab:AddCard({ Title = "Camera", Side = 2 })
local baseFov = Camera.FieldOfView
Library:OnUnload(function() Camera.FieldOfView = baseFov end)
cam:AddSlider("cam_fov", {
    Text = "Field of view", Min = 30, Max = 120, Default = math.floor(baseFov + 0.5), Suffix = "°",
    Callback = function(v) Camera.FieldOfView = v end,
})
cam:AddToggle("cam_cross", {
    Text = "Crosshair",
    Callback = function(on) cross.Visible = on end,
}):AddColor("cam_cross_color", {
    Default = Color3.fromRGB(255, 255, 255),
    Callback = function(c) for _, a in ipairs(crossArms) do a.BackgroundColor3 = c end end,
})
cam:AddSlider("cam_cross_size", { Text = "Crosshair size", Min = 4, Max = 20, Default = 8, Suffix = " px", Depends = "cam_cross",
    Callback = function(v) layoutCross(v, Library.Flags.cam_cross_gap or 4) end })
cam:AddSlider("cam_cross_gap", { Text = "Crosshair gap", Min = 0, Max = 12, Default = 4, Suffix = " px", Depends = "cam_cross",
    Callback = function(v) layoutCross(Library.Flags.cam_cross_size or 8, v) end })

-- misc
local Misc = Window:AddPage({ Name = "Misc", Icon = "layers", Description = "server tools and the rest of the elements" })

local server = Misc:AddCard({ Title = "Server", Side = 1 })
server:AddLabel("place " .. game.PlaceId, { Dim = true })
server:AddButton({ Text = "Rejoin", Icon = "refresh", Style = "primary", Confirm = true, Callback = function()
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end })
server:AddButtons({
    { Text = "Copy job id", Icon = "copy", Callback = function()
        if setclipboard then setclipboard(game.JobId) end
        Library:Notify({ Title = "copied", Text = "job id is on your clipboard", Type = "success", Icon = "copy" })
    end },
    { Text = "Copy place id", Icon = "copy", Callback = function()
        if setclipboard then setclipboard(tostring(game.PlaceId)) end
        Library:Notify({ Title = "copied", Text = "place id is on your clipboard", Type = "success", Icon = "copy" })
    end },
})
server:AddDivider("panic")
server:AddKeybind("panic_key", {
    Text = "Unload everything", Default = Enum.KeyCode.End, Modes = false,
    Pressed = function() Library:Unload() end,
})

local toasts = Misc:AddCard({ Title = "Notifications", Side = 2 })
toasts:AddButtons({
    { Text = "Info", Icon = "info", Callback = function() Library:Notify({ Title = "heads up", Text = "this is what an info toast looks like", Type = "info" }) end },
    { Text = "Success", Icon = "success", Callback = function() Library:Notify({ Title = "all good", Text = "something worked first try", Type = "success" }) end },
})
toasts:AddButtons({
    { Text = "Warning", Icon = "warn", Callback = function() Library:Notify({ Title = "careful", Text = "a warning toast sticks around a bit longer", Type = "warn", Duration = 6 }) end },
    { Text = "Error", Icon = "error", Callback = function() Library:Notify({ Title = "that broke", Text = "hover a toast to pause it, click to close it", Type = "error" }) end },
})

local brand = Misc:AddCard({ Title = "Branding", Side = 2 })
brand:AddInput("brand_name", {
    Text = "Watermark", Placeholder = "example", Default = "example", MaxLength = 24,
    Callback = function(v) Library:SetWatermarkText(v ~= "" and v or "example") end,
})
brand:AddInput("brand_user", {
    Text = "Shown name", Placeholder = NAME, Default = NAME, MaxLength = 24,
    Callback = function(v) Library:SetWatermarkUser(v ~= "" and v or NAME) end,
})

local bits = Misc:AddCard({ Title = "Everything else", Side = 1 })
bits:AddLabel("a label can carry a colour too"):AddColor("misc_label_color", { Default = Color3.fromRGB(72, 210, 162) })
bits:AddLabel("and a keybind"):AddKeybind("misc_label_key", { Default = Enum.KeyCode.G, Mode = "Toggle",
    Callback = function(on) Library:Notify({ Title = "bind fired", Text = on and "toggled on" or "toggled off" }) end })
bits:AddInput("misc_number", { Text = "Numbers only", Placeholder = "0", Numeric = true, Finished = true })
bits:AddLabel("longer labels wrap onto as many lines as they need, which is handy for notes and short explanations next to a setting.", { Wrap = true, Dim = true })

-- settings + start
Window:AddSettings()
Library:LoadAutoload()
Library:Notify({
    Title = "example loaded",
    Text = "press " .. Library:_keyName(Library.MenuKey):lower() .. " to hide the menu, ctrl + k to search it",
    Type = "success",
})
