local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TextService      = game:GetService("TextService")
local HttpService      = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

local Library = {
    Flags    = {},
    Options  = {},
    Keybinds = {},
    Windows  = {},
    Unloaded = false,
    Open     = true,
    MenuKey  = Enum.KeyCode.Insert,
    Animations = true,
    AnimSpeed  = 1,
    Tooltips   = true,
    ConfirmScary = true,
}

-- theme

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local Theme = {
    Accent      = rgb(205, 100, 62),
    AccentHi    = rgb(226, 132, 92),
    AccentLo    = rgb(150, 66, 40),
    Outline     = rgb(9, 9, 9),
    Edge        = rgb(62, 62, 62),
    Bevel       = rgb(42, 42, 42),
    Title       = rgb(31, 31, 31),
    TitleHi     = rgb(40, 40, 40),
    Content     = rgb(17, 17, 17),
    Stripe      = rgb(22, 22, 22),
    Group       = rgb(14, 14, 14),
    GroupEdge   = rgb(38, 38, 38),
    Tab         = rgb(20, 20, 20),
    TabHi       = rgb(27, 27, 27),
    Field       = rgb(22, 22, 22),
    FieldEdge   = rgb(34, 34, 34),
    Box         = rgb(20, 20, 20),
    BoxEdge     = rgb(44, 44, 44),
    Button      = rgb(34, 34, 34),
    ButtonLo    = rgb(24, 24, 24),
    Track       = rgb(30, 30, 30),
    Text        = rgb(212, 212, 212),
    TextHi      = rgb(245, 245, 245),
    TextDim     = rgb(130, 130, 130),
    TextOff     = rgb(78, 78, 78),
}
Library.Theme = Theme

-- fonts

local env = getgenv and getgenv() or _G
local function customFont()
    if env.ExampleFontFamily then return env.ExampleFontFamily end
    if not (getcustomasset and writefile and isfile) then return nil end
    local dir = "example-ui/fonts/"
    local ok, family = pcall(function()
        if makefolder and not (isfolder and isfolder("example-ui")) then makefolder("example-ui") end
        if makefolder and not (isfolder and isfolder("example-ui/fonts")) then makefolder("example-ui/fonts") end
        local urls = env.ExampleFontUrls or {}
        for file, url in pairs({ ["tahoma.ttf"] = urls.Regular, ["tahomabd.ttf"] = urls.Bold }) do
            if not isfile(dir .. file) and url then writefile(dir .. file, game:HttpGet(url)) end
        end
        if not (isfile(dir .. "tahoma.ttf") and isfile(dir .. "tahomabd.ttf")) then return nil end
        writefile(dir .. "tahoma.json", HttpService:JSONEncode({
            name = "Tahoma",
            faces = {
                { name = "Regular", weight = 400, style = "normal", assetId = getcustomasset(dir .. "tahoma.ttf") },
                { name = "Bold", weight = 700, style = "normal", assetId = getcustomasset(dir .. "tahomabd.ttf") },
            },
        }))
        return getcustomasset(dir .. "tahoma.json")
    end)
    return ok and family or nil
end

local family = customFont()
local Fonts = {
    Regular = family and Font.new(family, Enum.FontWeight.Regular) or Font.fromEnum(Enum.Font.Arial),
    Bold    = family and Font.new(family, Enum.FontWeight.Bold) or Font.fromEnum(Enum.Font.ArialBold),
    Mono    = Font.fromEnum(Enum.Font.Code),
    Custom  = family ~= nil,
}
Library.Fonts = Fonts

local TEXT  = 13
local TITLE = 13
local ROW   = 17
local PAD   = 7

-- small utils
local Connections = {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(Connections, c)
    return c
end

local function setProp(inst, k, v)
    if k == "Font" and typeof(v) == "Font" then inst.FontFace = v else inst[k] = v end
end
local function setFont(inst, font) inst.FontFace = font end

local function new(class, props, children)
    local inst = Instance.new(class)
    if inst:IsA("GuiObject") then inst.BorderSizePixel = 0 end
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else setProp(inst, k, v) end
    end
    for _, child in ipairs(children or {}) do child.Parent = inst end
    if parent then inst.Parent = parent end
    return inst
end

local measured = {}
local function textSize(text, size, font)
    size, font = size or TEXT, font or Fonts.Regular
    local key = text .. "\0" .. size .. "\0" .. font.Family .. font.Weight.Name
    if measured[key] then return measured[key] end
    local ok, v = pcall(function()
        local p = Instance.new("GetTextBoundsParams")
        p.Text, p.Font, p.Size, p.Width = text, font, size, 1e5
        return TextService:GetTextBoundsAsync(p)
    end)
    if not ok then v = TextService:GetTextSize(text, size, Enum.Font.Arial, Vector2.new(1e5, 1e5)) end
    measured[key] = v
    return v
end

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function round(v, step)
    if not step or step <= 0 then return v end
    return math.floor(v / step + 0.5) * step
end

local function tween(inst, time, props, style, dir)
    if not Library.Animations then time = 0 end
    local t = TweenService:Create(inst, TweenInfo.new(time / Library.AnimSpeed, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

local ScreenGui, Scale
local function mouse()
    local m = UserInputService:GetMouseLocation()
    return ScreenGui and m + ScreenGui.AbsolutePosition or m
end
local function units(v)
    return v / (Scale and Scale.Scale or 1)
end
local function toGui(p)
    return units(p - ScreenGui.AbsolutePosition)
end

local function inside(gui, point)
    local p, s = gui.AbsolutePosition, gui.AbsoluteSize
    return point.X >= p.X and point.X <= p.X + s.X and point.Y >= p.Y and point.Y <= p.Y + s.Y
end

local Painted, Themers = {}, {}
local function paint(inst, prop, key)
    inst[prop] = Theme[key]
    table.insert(Painted, { inst, prop, key })
    return inst
end
local function themed(fn)
    fn(Theme)
    table.insert(Themers, fn)
end

function Library:SetTheme(key, color)
    Theme[key] = color
    for i = #Painted, 1, -1 do
        local p = Painted[i]
        if p[1].Parent then
            if p[3] == key then p[1][p[2]] = color end
        else
            table.remove(Painted, i)
        end
    end
    for _, fn in ipairs(Themers) do fn(Theme) end
end

function Library:SetAccent(color)
    local h, s, v = color:ToHSV()
    self:SetTheme("AccentHi", Color3.fromHSV(h, s * 0.8, math.min(1, v * 1.12)))
    self:SetTheme("AccentLo", Color3.fromHSV(h, s, v * 0.72))
    self:SetTheme("Accent", color)
end

local Renderers = {}
local function onRender(fn)
    Renderers[fn] = true
    return function() Renderers[fn] = nil end
end

local KeyAlias = {
    MouseButton1 = "M1", MouseButton2 = "M2", MouseButton3 = "M3",
    Insert = "INS", Delete = "DEL", CapsLock = "CAPS", Space = "SPACE", Return = "ENTER",
    LeftShift = "LSHIFT", RightShift = "RSHIFT", LeftControl = "LCTRL", RightControl = "RCTRL",
    LeftAlt = "LALT", RightAlt = "RALT", Backspace = "BACK", PageUp = "PGUP", PageDown = "PGDN",
    Escape = "ESC", Tab = "TAB",
}
local function keyName(key)
    if key == nil then return "NONE" end
    if typeof(key) == "string" then return key end
    return KeyAlias[key.Name] or key.Name:upper()
end

local function inputKey(input)
    if input.UserInputType == Enum.UserInputType.Keyboard then return input.KeyCode end
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.MouseButton2
        or input.UserInputType == Enum.UserInputType.MouseButton3 then
        return input.UserInputType
    end
end

-- screen gui
local function guiParent()
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then return hui end
    local core
    ok = pcall(function()
        core = game:GetService("CoreGui")
        local probe = Instance.new("Folder")
        probe.Parent = core
        probe:Destroy()
    end)
    if ok and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

if env.ExampleLibrary and env.ExampleLibrary.Unload then pcall(env.ExampleLibrary.Unload, env.ExampleLibrary) end
env.ExampleLibrary = Library

ScreenGui = new("ScreenGui", {
    Name = "example",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 999,
})
ScreenGui.Parent = guiParent()
Library.Gui = ScreenGui

Scale = new("UIScale", { Scale = 1, Parent = ScreenGui })

local Layer = new("Frame", { Name = "Layer", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1000, Parent = ScreenGui })

local TopZ = 10
local function bringToFront(gui)
    TopZ += 1
    gui.ZIndex = TopZ
end

-- primitives
local function frame(props)
    props = props or {}
    if props.BackgroundColor3 == nil and props.BackgroundTransparency == nil then props.BackgroundTransparency = 1 end
    return new("Frame", props)
end

local function label(props, colorKey)
    local l = new("TextLabel", {
        BackgroundTransparency = 1,
        Font = Fonts.Regular,
        TextSize = TEXT,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        RichText = false,
    })
    for k, v in pairs(props) do if k ~= "Parent" then setProp(l, k, v) end end
    paint(l, "TextColor3", colorKey or "Text")
    l.Parent = props.Parent
    return l
end

local function stroke(gui, key, thickness)
    return paint(new("UIStroke", { Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = gui }), "Color", key)
end

local function vgradient(gui, top, bottom)
    local g = new("UIGradient", { Rotation = 90, Parent = gui })
    themed(function(t) g.Color = ColorSequence.new(t[top], t[bottom]) end)
    return g
end

local function accentFill(gui)
    gui.BackgroundColor3 = Color3.new(1, 1, 1)
    gui.BackgroundTransparency = 0
    return vgradient(gui, "AccentHi", "AccentLo")
end

local function hitbox(parent, z)
    return new("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1), ZIndex = z or 1, Parent = parent,
    })
end

local function list(parent, padding, horizontal)
    return new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, padding or 0),
        FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
        Parent = parent,
    })
end

local function padding(parent, l, t, r, b)
    return new("UIPadding", {
        PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or 0),
        PaddingRight = UDim.new(0, r or l or 0), PaddingBottom = UDim.new(0, b or t or 0),
        Parent = parent,
    })
end

-- effects

local function stripes(parent, z)
    local holder = frame({ Name = "Stripes", Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = z or 1, Parent = parent })
    local made = 0
    local function fill()
        local need = math.ceil(units(holder.AbsoluteSize.X) / 6)
        for i = made, need - 1 do
            local s = frame({ Position = UDim2.fromOffset(i * 6 + 2, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = z or 1, Parent = holder })
            local g = new("UIGradient", { Parent = s })
            themed(function(t) g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, t.Content), ColorSequenceKeypoint.new(0.5, t.Stripe), ColorSequenceKeypoint.new(1, t.Content) }) end)
        end
        made = math.max(made, need)
    end
    holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(fill)
    task.defer(fill)
    return holder
end

local Waves = {}
local function waveText(parent, text, opts)
    opts = opts or {}
    local size, font = opts.TextSize or TITLE, opts.Font or Fonts.Bold
    local holder = frame({ Name = "Wave", Position = opts.Position or UDim2.new(), Size = UDim2.fromOffset(0, size + 4), ZIndex = opts.ZIndex or 1, Parent = parent })

    local letters, x, prefix = {}, 0, ""
    for _, code in utf8.codes(text) do
        local ch = utf8.char(code)
        local w = textSize(ch, size, font).X
        x = prefix == "" and 0 or textSize(prefix, size, font).X
        local l = new("TextLabel", {
            BackgroundTransparency = 1, Text = ch, Font = font, TextSize = size,
            TextXAlignment = Enum.TextXAlignment.Left,
            Position = UDim2.fromOffset(x, 2), Size = UDim2.fromOffset(w, size + 2),
            TextColor3 = Theme[opts.Color or "TextHi"], ZIndex = opts.ZIndex or 1, Parent = holder,
        })
        table.insert(letters, { label = l, x = x })
        prefix = prefix .. ch
    end
    x = textSize(text, size, font).X
    holder.Size = UDim2.fromOffset(x, size + 4)
    Waves[holder] = { letters = letters, color = opts.Color or "TextHi", seed = math.random() * 10 }
    return holder
end

onRender(function()
    local t = os.clock()
    for holder, wave in pairs(Waves) do
        if not holder.Parent then
            Waves[holder] = nil
        elseif holder.Visible then
            local still = holder:GetAttribute("Still")
            local base, hot = Theme[wave.color], Theme.AccentHi
            for i, letter in ipairs(wave.letters) do

                local k = still and 0 or math.max(0, math.sin(t * 5.2 + wave.seed - i * 0.78))
                letter.label.Position = UDim2.fromOffset(letter.x, 2 - math.floor(k * 3 + 0.5))
                letter.label.TextColor3 = base:Lerp(hot, math.min(1, k * 1.4))
            end
        end
    end
end)

-- icons

local function iconPart(parent, kind, a, z)
    local p
    if kind == "rect" then
        p = frame({ Position = UDim2.fromOffset(a[1], a[2]), Size = UDim2.fromOffset(a[3], a[4]), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = z, Parent = parent })
        if a[5] then new("UICorner", { CornerRadius = UDim.new(0, a[5]), Parent = p }) end
    elseif kind == "box" then
        p = frame({ Position = UDim2.fromOffset(a[1], a[2]), Size = UDim2.fromOffset(a[3], a[4]), ZIndex = z, Parent = parent })
        new("UIStroke", { Thickness = 1.5, Color = Color3.new(1, 1, 1), Parent = p })
    elseif kind == "ring" then
        p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(a[1], a[2]), Size = UDim2.fromOffset(a[3] * 2, (a[5] or a[3]) * 2), ZIndex = z, Parent = parent })
        new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = p })
        new("UIStroke", { Thickness = a[4] or 1.5, Color = Color3.new(1, 1, 1), Parent = p })
    elseif kind == "disc" then
        p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(a[1], a[2]), Size = UDim2.fromOffset(a[3] * 2, (a[4] or a[3]) * 2), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = z, Parent = parent })
        new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = p })
    elseif kind == "line" then
        local x1, y1, x2, y2, th = a[1], a[2], a[3], a[4], a[5] or 1.5
        local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        p = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2), Size = UDim2.fromOffset(len, th), Rotation = math.deg(math.atan2(y2 - y1, x2 - x1)), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = z, Parent = parent })
    elseif kind == "text" then
        p = new("TextLabel", { BackgroundTransparency = 1, Text = a[1], Font = Fonts.Bold, TextSize = a[2] or 13, Size = UDim2.fromScale(1, 1), TextColor3 = Color3.new(1, 1, 1), ZIndex = z, Parent = parent })
    end
    return p
end

local IconShapes = {
    user     = { { "disc", { 7, 4.5, 3 } }, { "rect", { 2, 9, 10, 5, 3 } } },
    gear     = (function()
        local g = { { "ring", { 7, 7, 3.4, 2.2 } } }
        for i = 0, 7 do
            local a = i * math.pi / 4
            table.insert(g, { "line", { 7 + math.cos(a) * 4.3, 7 + math.sin(a) * 4.3, 7 + math.cos(a) * 6.4, 7 + math.sin(a) * 6.4, 2.4 } })
        end
        return g
    end)(),
    toggle   = { { "rect", { 1, 4, 12, 7, 4 } }, { "disc", { 9.5, 7.5, 2.3 } } },
    sliders  = { { "line", { 1, 3, 13, 3, 1 } }, { "line", { 1, 7, 13, 7, 1 } }, { "line", { 1, 11, 13, 11, 1 } }, { "rect", { 3, 1.5, 2, 3 } }, { "rect", { 8, 5.5, 2, 3 } }, { "rect", { 5, 9.5, 2, 3 } } },
    pen      = { { "line", { 3, 11, 10, 4, 3 } }, { "line", { 1.5, 12.5, 3, 11, 1.5 } } },
    note     = { { "line", { 5, 2, 12, 1, 2 } }, { "line", { 5, 2, 5, 11, 1.5 } }, { "line", { 12, 1, 12, 10, 1.5 } }, { "disc", { 3.5, 11, 2.2, 1.7 } }, { "disc", { 10.5, 10, 2.2, 1.7 } } },
    bars     = { { "rect", { 1, 10, 2, 3 } }, { "rect", { 4, 8, 2, 5 } }, { "rect", { 7, 5, 2, 8 } }, { "rect", { 10, 2, 2, 11 } } },
    quote    = { { "text", { "66", 15 } } },
    plug     = { { "rect", { 3, 5, 8, 5, 1 } }, { "rect", { 4, 1, 1.5, 4 } }, { "rect", { 8.5, 1, 1.5, 4 } }, { "rect", { 6, 10, 2, 3 } } },
    globe    = { { "ring", { 7, 7, 5.5, 1.3 } }, { "ring", { 7, 7, 2.2, 1.2, 5.5 } }, { "line", { 1.5, 7, 12.5, 7, 1.2 } } },
    eye      = { { "ring", { 7, 7, 6, 1.3, 3.6 } }, { "disc", { 7, 7, 1.8 } } },
    monitor  = { { "rect", { 1, 2, 12, 8, 1 } }, { "rect", { 4, 11.5, 6, 1.5 } } },
    grid     = { { "rect", { 1, 1, 5, 5 } }, { "rect", { 8, 1, 5, 5 } }, { "rect", { 1, 8, 5, 5 } }, { "rect", { 8, 8, 5, 5 } } },
    save     = { { "box", { 1.5, 1.5, 11, 11 } }, { "rect", { 4, 1.5, 6, 3.5 } }, { "rect", { 4, 8, 6, 4.5 } } },
    search   = { { "ring", { 5.5, 5.5, 4, 1.5 } }, { "line", { 8.5, 8.5, 12.5, 12.5, 2 } } },
    chevron  = { { "line", { 3, 5, 7.5, 9.5, 1.4 } }, { "line", { 6.5, 9.5, 11, 5, 1.4 } } },
    right    = { { "line", { 5, 3, 9.5, 7.5, 1.4 } }, { "line", { 9.5, 6.5, 5, 11, 1.4 } } },
    info     = { { "rect", { 6, 2, 2, 2 } }, { "rect", { 6, 5.5, 2, 7 } } },
    folder   = { { "rect", { 1, 4, 12, 8, 1 } }, { "rect", { 1, 2.5, 5, 3, 1 } } },
    shuffle  = { { "line", { 1, 3, 11, 11, 1.5 } }, { "line", { 1, 11, 11, 3, 1.5 } }, { "line", { 9, 2, 12, 3, 1.5 } }, { "line", { 9, 12, 12, 11, 1.5 } } },
    prev     = { { "rect", { 2, 2, 2, 10 } }, { "line", { 11, 2.5, 5, 7, 2 } }, { "line", { 5, 7, 11, 11.5, 2 } } },
    next     = { { "rect", { 10, 2, 2, 10 } }, { "line", { 3, 2.5, 9, 7, 2 } }, { "line", { 9, 7, 3, 11.5, 2 } } },
    pause    = { { "rect", { 3, 2, 3, 10 } }, { "rect", { 8, 2, 3, 10 } } },
    play     = { { "line", { 4, 2, 11, 7, 2.5 } }, { "line", { 11, 7, 4, 12, 2.5 } }, { "rect", { 3, 2, 2, 10 } } },
    loop     = { { "ring", { 7, 7, 4.5, 1.6 } }, { "line", { 10, 1.5, 12, 3.5, 1.5 } } },
    minus    = { { "rect", { 2, 9, 10, 1.5 } } },
    close    = { { "line", { 2.5, 2.5, 11.5, 11.5, 1.5 } }, { "line", { 11.5, 2.5, 2.5, 11.5, 1.5 } } },
}

local MusicIconCache = {}
local MusicIconCrcTable = nil
local MusicIconSet = {
    play = true,
    pause = true,
    prev = true,
    next = true,
    shuffle = true,
    loop = true,
    note = true,
}

local function musicIconPngChunk(kind, data)
    if not MusicIconCrcTable then
        MusicIconCrcTable = table.create(256)
        for i = 0, 255 do
            local c = i
            for _ = 1, 8 do
                local sh = bit32.rshift(c, 1)
                c = bit32.band(c, 1) == 1 and bit32.bxor(sh, 0xEDB88320) or sh
            end
            MusicIconCrcTable[i + 1] = c
        end
    end
    local bytes = kind .. data
    local crc = 0xFFFFFFFF
    for i = 1, #bytes do
        crc = bit32.bxor(bit32.rshift(crc, 8), MusicIconCrcTable[bit32.band(bit32.bxor(crc, string.byte(bytes, i)), 255) + 1])
    end
    return string.pack(">I4", #data) .. bytes .. string.pack(">I4", bit32.bnot(crc))
end

local function encodeMusicIconPng(rows, sz)
    local raw = table.concat(rows)
    local total = #raw
    local blocks = { string.char(0x78, 0x01) }
    local a, b = 1, 0
    for start = 1, total, 65535 do
        local stop = math.min(start + 65534, total)
        local len = stop - start + 1
        local fin = (stop == total) and 1 or 0
        blocks[#blocks + 1] = string.char(
            fin,
            bit32.band(len, 0xFF), bit32.band(bit32.rshift(len, 8), 0xFF),
            bit32.band(65535 - len, 0xFF), bit32.band(bit32.rshift(65535 - len, 8), 0xFF)
        )
        local chunk = raw:sub(start, stop)
        blocks[#blocks + 1] = chunk
        for i = 1, #chunk do
            a = a + string.byte(chunk, i)
            b = b + a
        end
        a, b = a % 65521, b % 65521
    end
    local adler = b * 65536 + a
    blocks[#blocks + 1] = string.char(
        bit32.band(bit32.rshift(adler, 24), 0xFF),
        bit32.band(bit32.rshift(adler, 16), 0xFF),
        bit32.band(bit32.rshift(adler, 8), 0xFF),
        bit32.band(adler, 0xFF)
    )
    local hdr = string.char(0, 0, 0, sz, 0, 0, 0, sz, 8, 6, 0, 0, 0)
    return "\137PNG\r\n\26\n" .. musicIconPngChunk("IHDR", hdr) .. musicIconPngChunk("IDAT", table.concat(blocks)) .. musicIconPngChunk("IEND", "")
end

local function getMusicSvgIcon(name)
    if MusicIconCache[name] then return MusicIconCache[name] end
    if not (getcustomasset and writefile) then return nil end
    local dir = "Fruitgeraeroyams/icons"
    local path = dir .. "/" .. name .. "_v2.png"
    if isfile and isfile(path) then
        local ok, a = pcall(getcustomasset, path)
        if ok and a then MusicIconCache[name] = a; return a end
    end
    local sz = 32
    local sc = sz / 24
    local grid = table.create(sz * sz, 0)
    local function plot(px, py, cov)
        if px >= 0 and px < sz and py >= 0 and py < sz and cov > 0 then
            local idx = py * sz + px + 1
            if cov > grid[idx] then grid[idx] = math.min(cov, 1) end
        end
    end
    local function strokeSeg(x1, y1, x2, y2, w)
        x1, y1, x2, y2 = x1 * sc, y1 * sc, x2 * sc, y2 * sc
        local r = (w or 2.0) * sc * 0.5
        local minX = math.max(0, math.floor(math.min(x1, x2) - r - 1))
        local maxX = math.min(sz - 1, math.ceil(math.max(x1, x2) + r + 1))
        local minY = math.max(0, math.floor(math.min(y1, y2) - r - 1))
        local maxY = math.min(sz - 1, math.ceil(math.max(y1, y2) + r + 1))
        local dx, dy = x2 - x1, y2 - y1
        local len2 = dx * dx + dy * dy
        for py = minY, maxY do
            for px = minX, maxX do
                local cx, cy = px + 0.5, py + 0.5
                local t = len2 > 0 and math.clamp(((cx - x1) * dx + (cy - y1) * dy) / len2, 0, 1) or 0
                local d = math.sqrt((cx - (x1 + t * dx)) ^ 2 + (cy - (y1 + t * dy)) ^ 2)
                plot(px, py, r + 0.65 - d)
            end
        end
    end
    local function fillTri(x1, y1, x2, y2, x3, y3)
        x1, y1, x2, y2, x3, y3 = x1 * sc, y1 * sc, x2 * sc, y2 * sc, x3 * sc, y3 * sc
        local function edge(ax, ay, bx, by, px, py) return (px - ax) * (by - ay) - (py - ay) * (bx - ax) end
        for py = 0, sz - 1 do
            for px = 0, sz - 1 do
                local cx, cy = px + 0.5, py + 0.5
                local e1, e2, e3 = edge(x1, y1, x2, y2, cx, cy), edge(x2, y2, x3, y3, cx, cy), edge(x3, y3, x1, y1, cx, cy)
                if (e1 >= 0 and e2 >= 0 and e3 >= 0) or (e1 <= 0 and e2 <= 0 and e3 <= 0) then
                    plot(px, py, 1)
                end
            end
        end
        strokeSeg(x1 / sc, y1 / sc, x2 / sc, y2 / sc, 1.3)
        strokeSeg(x2 / sc, y2 / sc, x3 / sc, y3 / sc, 1.3)
        strokeSeg(x3 / sc, y3 / sc, x1 / sc, y1 / sc, 1.3)
    end
    local function strokeCircle(cx0, cy0, rad, w)
        local steps = 28
        for i = 0, steps - 1 do
            local a1, a2 = (i / steps) * math.pi * 2, ((i + 1) / steps) * math.pi * 2
            strokeSeg(cx0 + math.cos(a1) * rad, cy0 + math.sin(a1) * rad, cx0 + math.cos(a2) * rad, cy0 + math.sin(a2) * rad, w)
        end
    end

    if name == "play" then
        fillTri(7, 4, 20, 12, 7, 20)
    elseif name == "pause" then
        strokeSeg(8, 5, 8, 19, 3.2)
        strokeSeg(16, 5, 16, 19, 3.2)
    elseif name == "prev" then
        strokeSeg(5.5, 5, 5.5, 19, 2.2)
        fillTri(18.5, 5, 9.5, 12, 18.5, 19)
    elseif name == "next" then
        fillTri(5.5, 5, 14.5, 12, 5.5, 19)
        strokeSeg(18.5, 5, 18.5, 19, 2.2)
    elseif name == "shuffle" then
        strokeSeg(3, 18, 9, 18, 1.9); strokeSeg(9, 18, 15, 6, 1.9); strokeSeg(15, 6, 21, 6, 1.9)
        strokeSeg(3, 6, 9, 6, 1.9); strokeSeg(9, 6, 15, 18, 1.9); strokeSeg(15, 18, 21, 18, 1.9)
        strokeSeg(18, 3, 21, 6, 1.9); strokeSeg(18, 9, 21, 6, 1.9)
        strokeSeg(18, 15, 21, 18, 1.9); strokeSeg(18, 21, 21, 18, 1.9)
    elseif name == "loop" then
        strokeSeg(4, 11, 4, 7, 1.9); strokeSeg(4, 7, 19, 7, 1.9)
        strokeSeg(16, 4, 19, 7, 1.9); strokeSeg(16, 10, 19, 7, 1.9)
        strokeSeg(20, 13, 20, 17, 1.9); strokeSeg(20, 17, 5, 17, 1.9)
        strokeSeg(8, 14, 5, 17, 1.9); strokeSeg(8, 20, 5, 17, 1.9)
    elseif name == "note" then
        strokeSeg(9, 17, 9, 5, 2.0); strokeSeg(9, 5, 19, 3.5, 2.0); strokeSeg(19, 3.5, 19, 15.5, 2.0)
        strokeCircle(6.5, 17.5, 2.5, 2.0); strokeCircle(16.5, 16, 2.5, 2.0)
    end

    local rows = table.create(sz)
    for py = 0, sz - 1 do
        local row = table.create(sz + 1)
        row[1] = "\0"
        local base = py * sz
        for px = 0, sz - 1 do
            local al = math.floor(grid[base + px + 1] * 255 + 0.5)
            row[px + 2] = string.char(255, 255, 255, al)
        end
        rows[py + 1] = table.concat(row)
    end
    pcall(function()
        if makefolder then
            if not isfolder("Fruitgeraeroyams") then makefolder("Fruitgeraeroyams") end
            if not isfolder(dir) then makefolder(dir) end
        end
        writefile(path, encodeMusicIconPng(rows, sz))
    end)
    local ok, asset = pcall(getcustomasset, path)
    if ok and asset then MusicIconCache[name] = asset; return asset end
    return nil
end

local function icon(parent, name, colorKey, props)
    props = props or {}
    local box = frame({ Name = "Icon", Size = UDim2.fromOffset(14, 14), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero, ZIndex = props.ZIndex or 1, Parent = parent })
    local imgAsset = MusicIconSet[name] and getMusicSvgIcon(name) or nil
    local imgObj
    local parts = {}
    if imgAsset then
        imgObj = new("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = imgAsset,
            ZIndex = props.ZIndex or 1,
            Parent = box,
        })
    else
        for _, shape in ipairs(IconShapes[name] or {}) do
            table.insert(parts, iconPart(box, shape[1], shape[2], props.ZIndex or 1))
        end
    end
    local function recolor(c)
        if imgObj then
            imgObj.ImageColor3 = c
            return
        end
        for _, p in ipairs(parts) do
            if p:IsA("TextLabel") then p.TextColor3 = c
            else
                p.BackgroundColor3 = c
                local s = p:FindFirstChildOfClass("UIStroke")
                if s then s.Color = c end
            end
        end
    end
    local key = colorKey or "Text"
    themed(function(t) if box.Parent and not box:GetAttribute("Custom") then recolor(t[key]) end end)
    return box, recolor
end
Library.Icon = icon

-- popups + tooltip
local Popup = nil

local function closePopup()
    if Popup then
        local p = Popup
        Popup = nil
        if p.close then p.close() end
        if p.frame then
            tween(p.frame, 0.1, { GroupTransparency = 1 })
            task.delay(0.1, function() p.frame:Destroy() end)
        end
    end
end

local function fitPopup(root)
    local screen = units(ScreenGui.AbsoluteSize)
    local p, s = root.Position, units(root.AbsoluteSize)
    local x = clamp(p.X.Offset, 4, math.max(4, screen.X - s.X - 4))
    local y = clamp(p.Y.Offset, 4, math.max(4, screen.Y - s.Y - 4))
    root.Position = UDim2.fromOffset(x, y)
end

local function openPopup(owner, position, size, onClose)
    closePopup()
    position = toGui(position)
    local root = new("CanvasGroup", {
        Name = "Popup", Position = UDim2.fromOffset(position.X, position.Y), Size = UDim2.fromOffset(size.X, size.Y),
        BackgroundColor3 = Theme.Outline, GroupTransparency = 1, ZIndex = 1, Parent = Layer,
    })
    local body = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Theme.Box, Parent = root })
    paint(body, "BackgroundColor3", "Box")
    stroke(body, "BoxEdge")
    tween(root, 0.12, { GroupTransparency = 0 })
    fitPopup(root)
    root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() fitPopup(root) end)
    Popup = { frame = root, owner = owner, close = onClose }
    return root, body
end
Library.ClosePopup = closePopup

local Tooltip = new("Frame", { Name = "Tooltip", Visible = false, BackgroundColor3 = Theme.Box, AutomaticSize = Enum.AutomaticSize.XY, ZIndex = 50, Parent = Layer })
paint(Tooltip, "BackgroundColor3", "Box")
stroke(Tooltip, "BoxEdge")
padding(Tooltip, 6, 3)
local TooltipText = label({ AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), ZIndex = 51, TextWrapped = false, Parent = Tooltip })

local function tooltip(gui, text)
    gui.MouseEnter:Connect(function()
        if not Library.Tooltips then return end
        TooltipText.Text = text
        Tooltip.Visible = true
    end)
    gui.MouseLeave:Connect(function() Tooltip.Visible = false end)
end

onRender(function()
    if Tooltip.Visible then
        local m = toGui(mouse())
        Tooltip.Position = UDim2.fromOffset(m.X + 14, m.Y + 6)
    end
end)

-- shell (panel window)

local Shell = {}
Shell.__index = Shell

local function makeShell(opts)
    local self = setmetatable({}, Shell)
    local size = opts.Size or Vector2.new(300, 200)
    self.Root = new("CanvasGroup", {
        Name = opts.Name or "Panel",
        AnchorPoint = opts.AnchorPoint or Vector2.zero,
        Position = opts.Position or UDim2.fromOffset(100, 100),
        Size = UDim2.fromOffset(size.X, size.Y),
        BackgroundColor3 = Theme.Outline,
        GroupTransparency = 1,
        Parent = ScreenGui,
    })
    paint(self.Root, "BackgroundColor3", "Outline")
    bringToFront(self.Root)

    local bevel = frame({ Name = "Bevel", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Theme.Edge, Parent = self.Root })
    paint(bevel, "BackgroundColor3", "Edge")
    local body = frame({ Name = "Body", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bevel })
    vgradient(body, "TitleHi", "Title").Transparency = NumberSequence.new(0)
    self.Body = body

    local titleH = opts.TitleHeight or 20
    self.TitleH, self.Inset = titleH, opts.Inset or 4
    self.TitleBar = frame({ Name = "TitleBar", Size = UDim2.new(1, 0, 0, titleH), Parent = body })
    self.Title = waveText(self.TitleBar, opts.Title or "example", { Position = UDim2.fromOffset(6, math.floor((titleH - 17) / 2)), TextSize = opts.TitleSize or TITLE })

    if opts.Buttons then
        local close = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 3), Size = UDim2.fromOffset(14, 14), Parent = self.TitleBar })
        icon(close, "close", "TextDim")
        local mini = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 3), Size = UDim2.fromOffset(14, 14), Parent = self.TitleBar })
        icon(mini, "minus", "TextDim")
        close.MouseButton1Click:Connect(function() if self.OnClose then self.OnClose() else self:Hide() end end)
        mini.MouseButton1Click:Connect(function() self:Hide() end)
    end

    local inset = opts.Inset or 4
    local well = frame({ Name = "Well", Position = UDim2.fromOffset(inset, titleH), Size = UDim2.new(1, -inset * 2, 1, -titleH - inset), BackgroundColor3 = Theme.Outline, Parent = body })
    paint(well, "BackgroundColor3", "Outline")
    local content = frame({ Name = "Content", Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Theme.Content, ClipsDescendants = true, Parent = well })
    paint(content, "BackgroundColor3", "Content")
    stroke(content, "Bevel")
    stripes(content, 1)
    self.Well, self.Content = well, content

    if opts.Draggable ~= false then self:_drag(self.TitleBar) end
    self.Root.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then bringToFront(self.Root) end
    end)
    return self
end

function Shell:_drag(handle)
    local dragging, from, start
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, from, start = true, mouse(), self.Root.AbsolutePosition + self.Root.AbsoluteSize * self.Root.AnchorPoint
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local p = toGui(start + (mouse() - from))
            self.Root.Position = UDim2.fromOffset(math.floor(p.X), math.floor(p.Y))
            if self.OnDragMove then self.OnDragMove(mouse()) end
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 and dragging then
            dragging = false
            if self.OnDragEnd then self.OnDragEnd(mouse()) end
        end
    end)
end

function Shell:_grip(minSize)
    local grip = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(12, 12), ZIndex = 30, Parent = self.Root })
    for i = 0, 2 do
        local d = frame({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2 - i * 3, 1, -2), Size = UDim2.fromOffset(1, 1 + i * 3), BackgroundColor3 = Theme.TextOff, ZIndex = 31, Parent = grip })
        paint(d, "BackgroundColor3", "TextOff")
    end
    local resizing, from, start
    grip.MouseButton1Down:Connect(function()

        local tl = toGui(self.Root.AbsolutePosition)
        self.Root.AnchorPoint = Vector2.zero
        self.Root.Position = UDim2.fromOffset(tl.X, tl.Y)
        resizing, from, start = true, mouse(), units(self.Root.AbsoluteSize)
    end)
    connect(UserInputService.InputChanged, function(input)
        if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
            local s = start + units(mouse() - from)
            self.Root.Size = UDim2.fromOffset(math.max(minSize.X, s.X), math.max(minSize.Y, s.Y))
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
    end)
    return grip
end

function Shell:Show(time)
    self.Root.Visible = true
    tween(self.Root, time or 0.18, { GroupTransparency = 0 })
end

function Shell:Hide(time)
    local t = tween(self.Root, time or 0.15, { GroupTransparency = 1 })
    t.Completed:Once(function() if self.Root.GroupTransparency >= 0.99 then self.Root.Visible = false end end)
end

function Shell:Resize(size, time)
    local abs, anchor = self.Root.AbsoluteSize, self.Root.AnchorPoint
    local centre = toGui(self.Root.AbsolutePosition + abs / 2)
    self.Root.AnchorPoint = Vector2.new(0.5, 0.5)
    self.Root.Position = UDim2.fromOffset(centre.X, centre.Y)
    local t = tween(self.Root, time or 0.35, { Size = UDim2.fromOffset(size.X, size.Y) }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
    return t
end

function Shell:Destroy()
    local t = tween(self.Root, 0.15, { GroupTransparency = 1 })
    t.Completed:Once(function() self.Root:Destroy() end)
end

-- elements
local Container = {}
Container.__index = Container

local function newContainer(holder, window)
    return setmetatable({ Holder = holder, Window = window, Order = 0 }, Container)
end

function Container:_next()
    self.Order += 1
    return self.Order
end

function Container:_row(height, name)
    local row = frame({ Name = name or "Row", Size = UDim2.new(1, 0, 0, height or ROW), LayoutOrder = self:_next(), Parent = self.Holder })
    self.LastRow = row
    return row
end

local function element(opts, value)
    local e = { Value = value, Callbacks = {}, Flag = opts.Flag, Text = opts.Text }
    if opts.Callback then table.insert(e.Callbacks, opts.Callback) end
    function e:OnChanged(fn)
        table.insert(self.Callbacks, fn)
        return self
    end
    function e:_fire()
        if self.Flag then Library.Flags[self.Flag] = self.Value end
        for _, fn in ipairs(self.Callbacks) do task.spawn(fn, self.Value) end
    end
    if e.Flag then
        Library.Flags[e.Flag] = value
        Library.Options[e.Flag] = e
    end
    return e
end

local function hoverText(hit, lbl, normal, hot)
    hit.MouseEnter:Connect(function() if lbl:GetAttribute("Disabled") then return end tween(lbl, 0.12, { TextColor3 = Theme[hot or "TextHi"] }) end)
    hit.MouseLeave:Connect(function() if lbl:GetAttribute("Disabled") then return end tween(lbl, 0.12, { TextColor3 = Theme[normal or "Text"] }) end)
end

local function checkbox(parent, x, y)
    local box = frame({ Name = "Check", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Theme.Field, Parent = parent })
    paint(box, "BackgroundColor3", "Field")
    stroke(box, "FieldEdge")
    local fill = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = box })
    accentFill(fill)
    fill.BackgroundTransparency = 1
    return box, function(on, instant)
        if instant then fill.BackgroundTransparency = on and 0 or 1
        else tween(fill, 0.14, { BackgroundTransparency = on and 0 or 1 }) end
    end
end

-- label / paragraph / stat
function Container:AddLabel(opts)
    if typeof(opts) == "string" then opts = { Text = opts } end
    local row = self:_row(ROW, "Label")
    local l = label({ Text = opts.Text or "", Size = UDim2.new(1, 0, 1, 0), TextWrapped = opts.Wrap ~= false, Parent = row }, opts.Color or (opts.Dim and "TextDim" or "Text"))
    if opts.Center then l.TextXAlignment = Enum.TextXAlignment.Center end
    if opts.Wrap ~= false then
        row.AutomaticSize = Enum.AutomaticSize.Y
        row.Size = UDim2.new(1, 0, 0, 0)
        l.Size = UDim2.new(1, 0, 0, 0)
        l.AutomaticSize = Enum.AutomaticSize.Y
        l.TextYAlignment = Enum.TextYAlignment.Top
        l.LineHeight = 1.05
    end
    local obj = { Label = l }
    function obj:Set(text) l.Text = text end
    return obj
end

function Container:AddStat(left, right, opts)
    opts = opts or {}
    local row = self:_row(opts.Height or 15, "Stat")
    local l = label({ Text = left, Size = UDim2.fromScale(0.5, 1), Parent = row }, opts.LeftColor or "TextDim")
    local r = label({ Text = right or "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.75, 1), TextXAlignment = Enum.TextXAlignment.Right, Parent = row }, opts.RightColor or "Text")
    if opts.Bold then setFont(l, Fonts.Bold) setFont(r, Fonts.Bold) end
    local obj = { Left = l, Right = r }
    function obj:Set(text, color) r.Text = text if color then r.TextColor3 = Theme[color] end end
    return obj
end

function Container:AddSpacer(h)
    self:_row(h or 4, "Spacer")
end

function Container:AddDivider()
    local row = self:_row(7, "Divider")
    local line = frame({ Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.GroupEdge, Parent = row })
    paint(line, "BackgroundColor3", "GroupEdge")
end

function Container:AddCustom(height, build)
    local row = self:_row(height, "Custom")
    if build then build(row) end
    return row
end

-- toggle
function Container:AddToggle(opts)
    opts = opts or {}
    local toggle = element(opts, opts.Default == true)
    local row = self:_row(ROW, "Toggle")
    local box, setBox = checkbox(row, 4, math.floor((ROW - 9) / 2))
    local text = label({ Text = opts.Text or "toggle", Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -20, 1, 0), Parent = row })
    local hit = hitbox(row)

    local addons = frame({ Name = "Addons", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = row })
    local addonList = list(addons, 6, true)
    addonList.VerticalAlignment = Enum.VerticalAlignment.Center
    addonList.HorizontalAlignment = Enum.HorizontalAlignment.Right
    toggle.Row, toggle.Addons, toggle.Label = row, addons, text

    if opts.Info then
        local w = textSize(text.Text, TEXT).X
        local i = frame({ Position = UDim2.fromOffset(20 + w + 6, 2), Size = UDim2.fromOffset(14, 14), ZIndex = 2, Parent = row })
        icon(i, "info", "TextOff")
        tooltip(i, opts.Info)
    end

    function toggle:Set(v, silent)
        v = v == true
        self.Value = v
        setBox(v)
        if not silent then self:_fire() end
        if self.OnState then self.OnState(v) end
    end
    function toggle:SetDisabled(d)
        self.Disabled = d
        text:SetAttribute("Disabled", d)
        text.TextColor3 = d and Theme.TextOff or Theme.Text
        box.BackgroundTransparency = d and 0.6 or 0
    end
    function toggle:SetText(t) text.Text = t end

    hit.MouseButton1Click:Connect(function()
        if not toggle.Disabled then toggle:Set(not toggle.Value) end
    end)
    hoverText(hit, text)
    setBox(toggle.Value, true)
    if opts.Disabled then toggle:SetDisabled(true) end

    function toggle:AddKeybind(kopts)
        kopts = kopts or {}
        kopts.Text = kopts.Text or opts.Text
        kopts.Target = self
        return Library:_keybindTag(addons, kopts)
    end

    function toggle:AddColor(copts)
        return Library:_swatch(addons, copts or {})
    end

    function toggle:AddSettings(build)
        local gear = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(14, 14), LayoutOrder = 50, Parent = addons })
        icon(gear, "gear", "TextDim")
        gear.MouseButton1Click:Connect(function()
            local p = gear.AbsolutePosition
            local root, body = openPopup(gear, Vector2.new(p.X + 18, p.Y - 4), Vector2.new(180, 10))
            local holder = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
            padding(holder, 6, 5)
            list(holder, 2)
            build(newContainer(holder))
            task.defer(function() root.Size = UDim2.fromOffset(180, units(holder.AbsoluteSize.Y) + 2) end)
        end)
        return gear
    end

    function toggle:AddStepper(sopts)
        sopts = sopts or {}
        local st = element(sopts, sopts.Default or 0)
        local box2 = frame({ Size = UDim2.fromOffset(70, ROW), LayoutOrder = 60, Parent = addons })
        local minus = label({ Text = "–", Size = UDim2.fromOffset(14, ROW), TextXAlignment = Enum.TextXAlignment.Center, Parent = box2 }, "TextDim")
        local val = label({ Text = tostring(st.Value), Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, Parent = box2 }, "TextDim")
        local plus = label({ Text = "+", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(14, ROW), TextXAlignment = Enum.TextXAlignment.Center, Parent = box2 }, "TextDim")
        function st:Set(v, silent)
            self.Value = clamp(v, sopts.Min or -math.huge, sopts.Max or math.huge)
            val.Text = tostring(self.Value)
            if not silent then self:_fire() end
        end
        for _, b in ipairs({ { minus, -1 }, { plus, 1 } }) do
            local h = hitbox(b[1])
            h.MouseButton1Click:Connect(function() st:Set(st.Value + b[2] * (sopts.Step or 1)) end)
            hoverText(h, b[1], "TextDim")
        end
        return st
    end

    function toggle:AddExtras(eopts)
        eopts = eopts or {}
        return Library:_tree(self._container, row, addons, eopts)
    end

    toggle._container = self
    return toggle
end

function Library:_tree(parentContainer, row, addons, eopts)
    local open = eopts.Open ~= false
    local chev = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(14, 14), LayoutOrder = 99, Parent = addons })
    local chevIcon = icon(chev, open and "chevron" or "right", "TextDim")

    local wrap = frame({ Name = "Children", Size = UDim2.new(1, 0, 0, 0), ClipsDescendants = true, LayoutOrder = parentContainer:_next(), Parent = parentContainer.Holder })
    local holder = frame({ Size = UDim2.new(1, -12, 0, 0), Position = UDim2.fromOffset(12, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = wrap })
    list(holder, 1)
    local line = frame({ Position = UDim2.fromOffset(7, 0), Size = UDim2.new(0, 1, 1, -4), BackgroundColor3 = Theme.GroupEdge, Parent = wrap })
    paint(line, "BackgroundColor3", "GroupEdge")
    local child = newContainer(holder, parentContainer.Window)

    local function fit(animate)
        local h = open and units(holder.AbsoluteSize.Y) + 2 or 0
        if animate then tween(wrap, 0.2, { Size = UDim2.new(1, 0, 0, h) }) else wrap.Size = UDim2.new(1, 0, 0, h) end
    end
    holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() fit(false) end)
    task.defer(fit, false)

    chev.MouseButton1Click:Connect(function()
        open = not open
        chevIcon:Destroy()
        chevIcon = icon(chev, open and "chevron" or "right", "TextDim")
        fit(true)
    end)
    child.Wrap = wrap
    return child
end

function Container:AddSubmenu(opts)
    opts = opts or {}
    local row = self:_row(ROW, "Submenu")
    local text = label({ Text = opts.Text or "more", Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -24, 1, 0), Parent = row })
    local arrow = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(14, 14), Parent = row })
    icon(arrow, "right", "TextDim")
    local hit = hitbox(row)
    hoverText(hit, text)
    hit.MouseButton1Click:Connect(function()
        local p = row.AbsolutePosition
        local w = opts.Width or 190
        local root, body = openPopup(row, Vector2.new(p.X + row.AbsoluteSize.X + 6, p.Y - 4), Vector2.new(w, 10))
        local holder = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
        padding(holder, 6, 5)
        list(holder, 2)
        if opts.Build then opts.Build(newContainer(holder)) end
        task.defer(function() root.Size = UDim2.fromOffset(w, units(holder.AbsoluteSize.Y) + 2) end)
    end)
end

-- slider

function Container:AddSlider(opts)
    opts = opts or {}
    local min, max = opts.Min or 0, opts.Max or 100
    local slider = element(opts, clamp(opts.Default or min, min, max))
    local style = opts.Style or "line"
    local fmt = opts.Format or function(v)
        local d = opts.Decimals or 0
        local s = d > 0 and string.format("%." .. d .. "f", v) or tostring(math.floor(v + 0.5))
        return s:gsub("^%-", "–") .. (opts.Suffix or "")
    end

    local barY = style == "bar" and 15 or 16
    local barH = style == "bar" and 13 or 2
    if opts.Buttons and style ~= "bar" then barY += 6 end
    local h = barY + barH + 3
    if opts.Buttons and style ~= "bar" then h += 3 end
    if opts.Range or opts.Below then h += 13 end
    local row = self:_row(h, "Slider")

    local name = label({ Text = opts.Text or "slider", Size = UDim2.new(1, 0, 0, 14), Parent = row }, opts.Disabled and "TextOff" or "TextDim")
    local value = new("TextBox", {
        BackgroundTransparency = 1, Font = Fonts.Regular, TextSize = TEXT, ClearTextOnFocus = false, TextEditable = false,
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 0, 14),
        TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = row,
    })
    paint(value, "TextColor3", opts.Disabled and "TextOff" or "Text")

    local btnPad = opts.Buttons and 14 or 0
    local track = frame({ Name = "Track", Position = UDim2.fromOffset(btnPad, barY), Size = UDim2.new(1, -btnPad * 2, 0, barH), BackgroundColor3 = Theme.Track, Parent = row })
    paint(track, "BackgroundColor3", style == "bar" and "Group" or "Track")
    if style == "bar" then stroke(track, "FieldEdge") else track.BackgroundTransparency = 0.4 end
    local fill = frame({ Name = "Fill", Size = UDim2.new(0, 0, 1, 0), BackgroundTransparency = opts.Disabled and 0.55 or 0, Parent = track })
    if style == "bar" then
        fill.BackgroundColor3 = Color3.new(1, 1, 1)
        local g = new("UIGradient", { Parent = fill })
        themed(function(t) g.Color = ColorSequence.new(t.AccentLo, t.Accent) end)
    else
        accentFill(fill)
    end

    if style == "bar" then
        value.Visible = false
        local inside = label({ Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3, Parent = track }, opts.Disabled and "TextOff" or "Text")
        value:GetPropertyChangedSignal("Text"):Connect(function() inside.Text = value.Text end)
    elseif opts.Below then
        value.AnchorPoint = Vector2.new(0.5, 0)
        value.Position = UDim2.new(0.5, 0, 0, barY + barH + 1)
        value.TextXAlignment = Enum.TextXAlignment.Center
    end
    if opts.Range then
        label({ Text = fmt(min), Position = UDim2.fromOffset(btnPad, barY + barH + 1), Size = UDim2.new(0.5, 0, 0, 13), Parent = row }, "TextOff")
        label({ Text = fmt(max), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -btnPad, 0, barY + barH + 1), Size = UDim2.new(0.5, 0, 0, 13), TextXAlignment = Enum.TextXAlignment.Right, Parent = row }, "TextOff")
    end
    if opts.Buttons then
        for i, sign in ipairs({ -1, 1 }) do
            local b = new("TextButton", {
                Text = sign < 0 and "–" or "+", Font = Fonts.Regular, TextSize = TEXT, AutoButtonColor = false, BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(i - 1, 0.5), Position = UDim2.new(i - 1, 0, 0, barY + barH / 2),
                Size = UDim2.fromOffset(12, 12), Parent = row,
            })
            paint(b, "TextColor3", "TextDim")
            b.MouseButton1Click:Connect(function()
                if not opts.Disabled then slider:Set(slider.Value + sign * (opts.Step or opts.Increment or 1)) end
            end)
        end
    end

    function slider:Set(v, silent)
        v = clamp(round(v, opts.Increment or (opts.Decimals and opts.Decimals > 0 and 10 ^ -opts.Decimals) or 1), min, max)
        local changed = v ~= self.Value
        self.Value = v
        local a = (v - min) / (max - min)
        if opts.Center and min < 0 then
            local zero = -min / (max - min)
            local lo, hi = math.min(a, zero), math.max(a, zero)
            tween(fill, 0.08, { Position = UDim2.fromScale(lo, 0), Size = UDim2.new(hi - lo, 0, 1, 0) })
        else
            tween(fill, 0.08, { Size = UDim2.new(a, 0, 1, 0) })
        end
        value.Text = fmt(v)
        if changed and not silent then self:_fire() end
    end

    local dragging = false
    local function fromMouse()
        local x = (mouse().X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
        slider:Set(min + clamp(x, 0, 1) * (max - min))
    end
    local hit = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(btnPad, barY - 4), Size = UDim2.new(1, -btnPad * 2, 0, barH + 8), ZIndex = 2, Parent = row })
    hit.MouseButton1Down:Connect(function()
        if opts.Disabled then return end
        dragging = true
        fromMouse()
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then fromMouse() end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
    hit.MouseEnter:Connect(function() if not opts.Disabled then tween(name, 0.12, { TextColor3 = Theme.Text }) end end)
    hit.MouseLeave:Connect(function() tween(name, 0.12, { TextColor3 = Theme[opts.Disabled and "TextOff" or "TextDim"] }) end)

    local valueHit = hitbox(value, 4)
    valueHit.MouseButton1Click:Connect(function()
        if opts.Disabled then return end
        valueHit.Visible = false
        value.TextEditable = true
        value.Text = tostring(slider.Value)
        value:CaptureFocus()
    end)
    value.FocusLost:Connect(function(enter)
        value.TextEditable = false
        valueHit.Visible = true
        local n = enter and tonumber((value.Text:gsub("[^%d%.%-]", "")))
        if n then slider:Set(n) else value.Text = fmt(slider.Value) end
    end)

    slider.Value = nil
    slider:Set(clamp(opts.Default or min, min, max), true)
    if slider.Flag then Library.Flags[slider.Flag] = slider.Value end
    return slider
end

-- dropdown
function Container:AddDropdown(opts)
    opts = opts or {}
    local options = opts.Options or {}
    local multi = opts.Multi == true
    local default = opts.Default
    if multi then
        local set = {}
        for _, v in ipairs(typeof(default) == "table" and default or {}) do set[v] = true end
        default = set
    elseif default == nil then
        default = options[1]
    end
    local dd = element(opts, default)
    local row = self:_row(19, "Dropdown")
    local box = frame({ Position = UDim2.fromOffset(0, 1), Size = UDim2.new(1, 0, 0, 17), BackgroundColor3 = Theme.Field, Parent = row })
    paint(box, "BackgroundColor3", "Field")
    stroke(box, "FieldEdge")
    local name = label({ Text = opts.Text or "", Position = UDim2.fromOffset(6, 0), Size = UDim2.new(0.5, -6, 1, 0), Parent = box }, opts.Disabled and "TextOff" or "TextDim")
    local nameW = opts.Text and textSize(opts.Text, TEXT).X + 14 or 6
    local shown = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 0), Size = UDim2.new(1, -nameW - 18, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, Parent = box }, opts.Disabled and "TextOff" or "Text")

    local arrow = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -9, 0.5, 1), Size = UDim2.fromOffset(5, 3), Parent = box })
    for i = 0, 2 do
        paint(frame({ Position = UDim2.fromOffset(i, i), Size = UDim2.fromOffset(5 - i * 2, 1), BackgroundColor3 = Theme.TextDim, Parent = arrow }), "BackgroundColor3", "TextDim")
    end
    if not opts.Text then shown.TextXAlignment = Enum.TextXAlignment.Left; shown.Position = UDim2.new(0, 6, 0, 0); shown.AnchorPoint = Vector2.zero; shown.Size = UDim2.new(1, -26, 1, 0) end

    local function display()
        if multi then
            local picked = {}
            for _, o in ipairs(options) do if dd.Value[o] then table.insert(picked, o) end end
            return #picked > 0 and table.concat(picked, ", ") or "none"
        end
        return tostring(dd.Value or "none")
    end
    function dd:Set(v, silent)
        self.Value = v
        shown.Text = display()
        if not silent then self:_fire() end
    end
    function dd:SetOptions(list2)
        options = list2
        shown.Text = display()
    end

    local hit = hitbox(box, 2)
    hit.MouseEnter:Connect(function() if not opts.Disabled then tween(box, 0.12, { BackgroundColor3 = Theme.Button }) end end)
    hit.MouseLeave:Connect(function() tween(box, 0.12, { BackgroundColor3 = Theme.Field }) end)
    hit.MouseButton1Click:Connect(function()
        if opts.Disabled then return end
        if Popup and Popup.owner == box then closePopup() return end
        local p, s = box.AbsolutePosition, box.AbsoluteSize
        local itemH, shownN = 16, math.min(#options, opts.MaxVisible or 8)
        local root, body = openPopup(box, Vector2.new(p.X, p.Y + s.Y + 2), Vector2.new(units(s.X), shownN * itemH + 6), function() arrow.Rotation = 0 end)
        arrow.Rotation = 180
        local scroll = new("ScrollingFrame", {
            BackgroundTransparency = 1, Size = UDim2.new(1, -2, 1, -4), Position = UDim2.fromOffset(1, 2),
            CanvasSize = UDim2.fromOffset(0, #options * itemH), ScrollBarThickness = 2, BorderSizePixel = 0,
            ScrollBarImageColor3 = Theme.Accent, Parent = body,
        })
        list(scroll, 0)
        for i, o in ipairs(options) do
            local item = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BackgroundColor3 = Theme.Button, Size = UDim2.new(1, 0, 0, itemH), LayoutOrder = i, Parent = scroll })
            local sel = multi and dd.Value[o] or (not multi and dd.Value == o)
            local t = label({ Text = tostring(o), Position = UDim2.fromOffset(7, 0), Size = UDim2.new(1, -10, 1, 0), Parent = item }, sel and "AccentHi" or "Text")
            item.MouseEnter:Connect(function() item.BackgroundTransparency = 0.2 end)
            item.MouseLeave:Connect(function() item.BackgroundTransparency = 1 end)
            item.MouseButton1Click:Connect(function()
                if multi then
                    dd.Value[o] = not dd.Value[o] or nil
                    t.TextColor3 = dd.Value[o] and Theme.AccentHi or Theme.Text
                    dd:Set(dd.Value)
                else
                    dd:Set(o)
                    closePopup()
                end
            end)
        end
    end)
    dd:Set(dd.Value, true)
    return dd
end

-- buttons
local function styleButton(btn, accent)
    local face = frame({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = btn.ZIndex, Parent = btn })
    local g = new("UIGradient", { Rotation = 90, Parent = face })
    local s = stroke(face, "BoxEdge")
    local hovered = false
    local function refresh()
        if accent then
            g.Color = ColorSequence.new(hovered and Theme.AccentHi or Theme.Accent, Theme.AccentLo)
        else
            g.Color = ColorSequence.new(hovered and Theme.TabHi:Lerp(Color3.new(1, 1, 1), 0.06) or Theme.Button, Theme.ButtonLo)
        end
    end
    themed(refresh)
    btn.MouseEnter:Connect(function() hovered = true refresh() end)
    btn.MouseLeave:Connect(function() hovered = false refresh() end)
    return g, s
end

local function makeButton(parent, opts, size, order)
    local btn = new("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
        Size = size, LayoutOrder = order or 0, Parent = parent,
    })
    local text = label({ Name = "Text", Text = opts.Text or "button", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2, Parent = btn },
        opts.Disabled and "TextOff" or (opts.Accent and "TextHi" or "Text"))
    if opts.Disabled then
        local face = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Group, BackgroundTransparency = 0.3, Parent = btn })
        paint(face, "BackgroundColor3", "Group")
        stroke(face, "FieldEdge")
    else
        styleButton(btn, opts.Accent)
        btn.MouseButton1Down:Connect(function() tween(text, 0.06, { TextTransparency = 0.35 }) end)
        btn.MouseButton1Up:Connect(function() tween(text, 0.12, { TextTransparency = 0 }) end)
        btn.MouseLeave:Connect(function() text.TextTransparency = 0 end)
        btn.MouseButton1Click:Connect(function()
            if opts.Confirm and Library.ConfirmScary and text.Text ~= "sure?" then
                text.Text = "sure?"
                task.delay(2, function() if text.Text == "sure?" then text.Text = opts.Text end end)
                return
            end
            if opts.Confirm then text.Text = opts.Text end
            if opts.Callback then task.spawn(opts.Callback) end
        end)
    end
    btn:SetAttribute("Label", true)
    return btn, text
end

function Container:AddButton(opts)
    if typeof(opts) == "string" then opts = { Text = opts } end
    local row = self:_row(19, "Button")
    local btn = makeButton(row, opts, UDim2.new(1, 0, 0, 17))
    btn.Position = UDim2.fromOffset(0, 1)
    return btn
end

function Container:AddButtons(defs)
    local row = self:_row(19, "Buttons")
    local l = list(row, 6, true)
    l.VerticalAlignment = Enum.VerticalAlignment.Center
    local n = #defs
    local out = {}
    for i, d in ipairs(defs) do
        out[i] = makeButton(row, d, UDim2.new(1 / n, -6 * (n - 1) / n, 0, 17), i)
    end
    return out
end

-- text box
function Container:AddTextbox(opts)
    opts = opts or {}
    local tb = element(opts, opts.Default or "")
    if opts.Text then
        local cap = self:_row(14, "Caption")
        label({ Text = opts.Text, Size = UDim2.fromScale(1, 1), Parent = cap }, opts.Disabled and "TextOff" or "TextDim")
    end
    local row = self:_row(19, "Textbox")
    local box = frame({ Position = UDim2.fromOffset(0, 1), Size = UDim2.new(1, 0, 0, 17), BackgroundColor3 = Theme.Field, Parent = row })
    paint(box, "BackgroundColor3", "Field")
    local edge = stroke(box, "FieldEdge")
    local x = 6
    if opts.Icon then
        icon(box, opts.Icon, "TextOff", { Position = UDim2.fromOffset(5, 2) })
        x = 24
    end
    local input = new("TextBox", {
        BackgroundTransparency = 1, Font = Fonts.Regular, TextSize = TEXT, ClearTextOnFocus = false,
        Text = opts.Default or "", PlaceholderText = opts.Placeholder or "", TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 4, 1, 0), TextEditable = not opts.Disabled,
        ClipsDescendants = true, Parent = box,
    })
    paint(input, "TextColor3", opts.Disabled and "TextOff" or "Text")
    paint(input, "PlaceholderColor3", "TextOff")

    local masking = false
    if opts.Password then
        input:GetPropertyChangedSignal("Text"):Connect(function()
            if masking then return end

            local shownText = input.Text
            local typed = shownText:gsub("•", "")
            local dots = (utf8.len(shownText) or 0) - (utf8.len(typed) or 0)
            local real = tb.Value:sub(1, dots) .. typed
            tb.Value = real
            masking = true
            input.Text = string.rep("•", #real)
            input.CursorPosition = #input.Text + 1
            masking = false
        end)
    end

    input.Focused:Connect(function() tween(edge, 0.12, { Color = Theme.AccentLo }) end)
    input.FocusLost:Connect(function(enter)
        tween(edge, 0.12, { Color = Theme.FieldEdge })
        if not opts.Password then tb.Value = input.Text end
        if opts.Numeric then
            local n = tonumber(input.Text)
            tb.Value = n or 0
            input.Text = tostring(tb.Value)
        end
        tb:_fire()
        if enter and opts.OnEnter then opts.OnEnter(tb.Value) end
    end)
    if opts.Live then
        input:GetPropertyChangedSignal("Text"):Connect(function()
            if not opts.Password then tb.Value = input.Text tb:_fire() end
        end)
    end
    function tb:Set(v)
        self.Value = v
        input.Text = opts.Password and string.rep("•", #v) or tostring(v)
    end
    tb.Input = input
    return tb
end

-- keybinds

local Binding = nil

local function keybindObject(opts)
    local kb = element(opts, opts.Default)
    kb.Mode = opts.Mode or "toggle"
    kb.Active = kb.Mode == "always"
    kb.Name = opts.Text or "keybind"
    kb.Target = opts.Target
    kb.Hidden = opts.Hidden
    table.insert(Library.Keybinds, kb)

    function kb:SetKey(key)
        self.Value = key
        if self.Tag then self.Tag.Text = "[" .. keyName(key) .. "]" end
        self:_fire()
    end
    function kb:SetMode(mode)
        self.Mode = mode
        self:SetActive(mode == "always" or (self.Target and self.Target.Value) or false)
    end
    function kb:SetActive(on)
        self.Active = on
        if self.OnActive then self.OnActive(on) end
        if Library.RefreshKeybindList then Library.RefreshKeybindList() end
    end
    function kb:_press(down)
        if self.Mode == "always" then return end
        if self.Mode == "hold" then
            if self.Target then self.Target:Set(down) end
            self:SetActive(down)
        elseif down then
            if self.Target then
                self.Target:Set(not self.Target.Value)
                self:SetActive(self.Target.Value)
            else
                self:SetActive(not self.Active)
            end
        end
        if down and opts.Pressed then task.spawn(opts.Pressed, self.Active) end
    end
    if kb.Target then
        kb.Active = kb.Target.Value
        kb.Target:OnChanged(function(v) kb.Active = v if Library.RefreshKeybindList then Library.RefreshKeybindList() end end)
    end
    return kb
end

local function bindTag(parent, kb, size)
    local tag = new("TextButton", {
        Text = "[" .. keyName(kb.Value) .. "]", Font = Fonts.Regular, TextSize = TEXT, AutoButtonColor = false,
        BackgroundTransparency = 1, Size = size or UDim2.fromOffset(0, ROW), AutomaticSize = Enum.AutomaticSize.X,
        TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = 40, Parent = parent,
    })
    paint(tag, "TextColor3", "TextDim")
    kb.Tag = tag
    tag.MouseButton1Click:Connect(function()
        Binding = kb
        tag.Text = "[...]"
        tag.TextColor3 = Theme.AccentHi
    end)

    tag.MouseButton2Click:Connect(function()
        local p = tag.AbsolutePosition
        local root, body = openPopup(tag, Vector2.new(p.X, p.Y + 16), Vector2.new(80, 3 * 16 + 6))
        local holder = frame({ Size = UDim2.fromScale(1, 1), Parent = body })
        padding(holder, 0, 3)
        list(holder, 0)
        for i, mode in ipairs({ "hold", "toggle", "always" }) do
            local item = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BackgroundColor3 = Theme.Button, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = i, Parent = holder })
            label({ Text = mode, Position = UDim2.fromOffset(7, 0), Size = UDim2.new(1, -7, 1, 0), Parent = item }, kb.Mode == mode and "AccentHi" or "Text")
            item.MouseEnter:Connect(function() item.BackgroundTransparency = 0.2 end)
            item.MouseLeave:Connect(function() item.BackgroundTransparency = 1 end)
            item.MouseButton1Click:Connect(function() kb:SetMode(mode) closePopup() end)
        end
    end)
    return tag
end

function Library:_keybindTag(parent, opts)
    local kb = keybindObject(opts)
    bindTag(parent, kb)
    return kb
end

function Container:AddKeybind(opts)
    opts = opts or {}
    local row = self:_row(ROW, "Keybind")
    local x = 4
    local setBox
    if opts.Checkbox then
        local _box
        _box, setBox = checkbox(row, 4, math.floor((ROW - 9) / 2))
        x = 20
    end
    local text = label({ Text = opts.Text or "keybind", Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 60, 1, 0), Parent = row })
    local right = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = row })
    list(right, 0, true).HorizontalAlignment = Enum.HorizontalAlignment.Right
    local kb = keybindObject(opts)
    bindTag(right, kb)
    if setBox then
        setBox(kb.Active, true)
        kb.OnActive = function(on) setBox(on) end
    end
    kb.Label = text
    return kb
end

-- colour picker
local function hsvToHex(c)
    return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function openColorPicker(anchor, cp)
    local p = anchor.AbsolutePosition
    local W, H = 244, 224
    local root, body = openPopup(anchor, Vector2.new(p.X - W - 6, p.Y - 2), Vector2.new(W, H))
    local h, s, v = cp.Value:ToHSV()
    local a = cp.Alpha or 1

    local hex = new("TextBox", { BackgroundColor3 = Theme.Field, Font = Fonts.Regular, TextSize = TEXT, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -46, 0, 17), Parent = body })
    paint(hex, "TextColor3", "Text"); stroke(hex, "FieldEdge"); padding(hex, 5, 0)
    local swatch = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(32, 17), BackgroundColor3 = cp.Value, Parent = body })
    stroke(swatch, "FieldEdge")

    local SQ = H - 60
    local sv = frame({ Position = UDim2.fromOffset(6, 29), Size = UDim2.new(1, -54, 0, SQ), BackgroundColor3 = Color3.fromHSV(h, 1, 1), Parent = body })
    local white = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = sv })
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
    local black = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, Parent = sv })
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
    local svCursor = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(7, 7), ZIndex = 3, Parent = sv })
    new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Parent = svCursor })

    local hue = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -26, 0, 29), Size = UDim2.fromOffset(12, SQ), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = body })
    local keys = {}
    for i = 0, 6 do table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 1, 1))) end
    new("UIGradient", { Rotation = 90, Color = ColorSequence.new(keys), Parent = hue })

    local function barCursor(bar)
        local c = frame({ AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3, ZIndex = 3, Parent = bar })
        frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = c })
        frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = c })
        return c
    end
    local hueCursor = barCursor(hue)

    local alpha = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 29), Size = UDim2.fromOffset(12, SQ), BackgroundColor3 = rgb(70, 70, 70), ClipsDescendants = true, Parent = body })
    for y = 0, math.ceil(SQ / 6) - 1 do
        for x = 0, 1 do
            if (x + y) % 2 == 0 then frame({ Position = UDim2.fromOffset(x * 6, y * 6), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = rgb(40, 40, 40), Parent = alpha }) end
        end
    end
    local alphaFill = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 2, Parent = alpha })
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1), Parent = alphaFill })
    local alphaCursor = barCursor(alpha)

    local rgba = new("TextBox", { BackgroundColor3 = Theme.Field, Font = Fonts.Regular, TextSize = TEXT, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 6, 1, -25), Size = UDim2.new(1, -12, 0, 17), Parent = body })
    paint(rgba, "TextColor3", "Text"); stroke(rgba, "FieldEdge"); padding(rgba, 5, 0)

    local function apply(fire)
        local c = Color3.fromHSV(h, s, v)
        sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
        svCursor.Position = UDim2.fromScale(s, 1 - v)
        hueCursor.Position = UDim2.fromScale(0, h)
        alphaCursor.Position = UDim2.fromScale(0, 1 - a)
        alphaFill.BackgroundColor3 = c
        swatch.BackgroundColor3 = c
        hex.Text = hsvToHex(c)
        rgba.Text = string.format("%d,%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), math.floor(a * 255 + 0.5))
        if fire then cp:Set(c, a) end
    end

    local drag = nil
    local function update()
        local m = mouse()
        if drag == sv then
            s = clamp((m.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1)
            v = 1 - clamp((m.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1)
        elseif drag == hue then
            h = clamp((m.Y - hue.AbsolutePosition.Y) / hue.AbsoluteSize.Y, 0, 0.999)
        elseif drag == alpha then
            a = 1 - clamp((m.Y - alpha.AbsolutePosition.Y) / alpha.AbsoluteSize.Y, 0, 1)
        end
        apply(true)
    end
    for _, area in ipairs({ sv, hue, alpha }) do
        local hit = hitbox(area, 4)
        hit.MouseButton1Down:Connect(function() drag = area update() end)
    end
    local moved = UserInputService.InputChanged:Connect(function(input)
        if drag and input.UserInputType == Enum.UserInputType.MouseMovement then update() end
    end)
    local released = UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then drag = nil end
    end)
    Popup.close = function() moved:Disconnect() released:Disconnect() end

    hex.FocusLost:Connect(function()
        local ok, c = pcall(Color3.fromHex, hex.Text)
        if ok and c then h, s, v = c:ToHSV() end
        apply(true)
    end)
    rgba.FocusLost:Connect(function()
        local r, g, b, al = rgba.Text:match("(%d+)%D+(%d+)%D+(%d+)%D*(%d*)")
        if r then
            h, s, v = Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b)):ToHSV()
            if al ~= "" then a = clamp(tonumber(al) / 255, 0, 1) end
        end
        apply(true)
    end)
    apply(false)
end

local Clipboard = nil
function Library:_swatch(parent, opts)
    local cp = element(opts, opts.Default or Color3.new(1, 1, 1))
    cp.Alpha = opts.Alpha or 1
    local sw = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(opts.Width or 26, 9), BackgroundColor3 = cp.Value, LayoutOrder = opts.Order or 30, Parent = parent })
    stroke(sw, "FieldEdge")
    if opts.Disabled then sw.BackgroundTransparency = 0.6 end
    function cp:Set(c, al, silent)
        self.Value = c
        self.Alpha = al or self.Alpha
        sw.BackgroundColor3 = c
        if not silent then self:_fire() end
    end
    sw.MouseButton1Click:Connect(function()
        if opts.Disabled then return end
        if Popup and Popup.owner == sw then closePopup() return end
        openColorPicker(sw, cp)
    end)
    sw.MouseButton2Click:Connect(function()
        local p = sw.AbsolutePosition
        local root, body = openPopup(sw, Vector2.new(p.X, p.Y + 12), Vector2.new(70, 3 * 16 + 6))
        local holder = frame({ Size = UDim2.fromScale(1, 1), Parent = body })
        padding(holder, 0, 3)
        list(holder, 0)
        for i, act in ipairs({ "copy", "paste", "clear" }) do
            local item = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BackgroundColor3 = Theme.Button, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = i, Parent = holder })
            label({ Text = act, Position = UDim2.fromOffset(7, 0), Size = UDim2.new(1, -7, 1, 0), Parent = item })
            item.MouseEnter:Connect(function() item.BackgroundTransparency = 0.2 end)
            item.MouseLeave:Connect(function() item.BackgroundTransparency = 1 end)
            item.MouseButton1Click:Connect(function()
                if act == "copy" then Clipboard = cp.Value
                elseif act == "paste" and Clipboard then cp:Set(Clipboard)
                elseif act == "clear" then cp:Set(opts.Default or Color3.new(1, 1, 1)) end
                closePopup()
            end)
        end
    end)
    return cp
end

function Container:AddColor(opts)
    opts = opts or {}
    local row = self:_row(ROW, "Color")
    local text = label({ Text = opts.Text or "colour", Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -40, 1, 0), Parent = row }, opts.Disabled and "TextOff" or "Text")
    local right = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = row })
    local l = list(right, 5, true)
    l.VerticalAlignment = Enum.VerticalAlignment.Center
    l.HorizontalAlignment = Enum.HorizontalAlignment.Right
    local first
    for i, c in ipairs(opts.Colors or { opts.Default or Color3.new(1, 1, 1) }) do
        local cp = Library:_swatch(right, { Default = c, Disabled = opts.Disabled, Order = i, Flag = opts.Flag and (i == 1 and opts.Flag or opts.Flag .. i), Callback = opts.Callback, Width = opts.Width })
        first = first or cp
    end
    return first, text
end

-- list view

local DefaultColumns = {
    { X = 0, XO = 8, W = 1, WO = -84 },
    { X = 1, XO = -76, W = 0, WO = 68, Align = "Right" },
}
local function cellRect(col)
    return UDim2.new(col.X or 0, col.XO or 8, 0, 0), UDim2.new(col.W or 1, col.WO or -10, 1, 0)
end

function Container:AddList(opts)
    opts = opts or {}
    local lv = element(opts, nil)
    local columns = opts.Columns or DefaultColumns
    local rowH = opts.RowHeight or 15
    local outer = self:_row(opts.Height or 120, "List")
    local box = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Field, Parent = outer })
    paint(box, "BackgroundColor3", "Group")
    stroke(box, "FieldEdge")

    local top = 0
    if opts.Header then
        local head = frame({ Size = UDim2.new(1, 0, 0, rowH + 2), Parent = box })
        for i, col in ipairs(columns) do
            local pos, size = cellRect(col)
            label({ Text = opts.Header[i] or "", Position = pos, Size = size, TextXAlignment = Enum.TextXAlignment[col.Align or "Left"], Parent = head }, "TextOff")
        end
        top = rowH + 2
    end
    local scroll = new("ScrollingFrame", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(1, top + 1), Size = UDim2.new(1, -2, 1, -top - 2),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, BorderSizePixel = 0,
        ScrollBarImageColor3 = Theme.BoxEdge, Parent = box,
    })
    paint(scroll, "ScrollBarImageColor3", "BoxEdge")
    list(scroll, 0)
    lv.Scroll = scroll

    local rows, selected = {}, nil
    local function cellsOf(r) return r.Cells or r end
    function lv:Select(index, silent)
        selected = index
        for i, r in ipairs(rows) do
            local on = i == index
            r.tick.Visible = on
            r.frame.BackgroundTransparency = on and 0.35 or 1
            if r.cells[1] and opts.AccentSelected then
                r.cells[1].TextColor3 = on and Theme.AccentHi or Theme[(self.Rows[i].Colors and self.Rows[i].Colors[1]) or self.Rows[i].Color or "Text"]
            end
        end
        self.Value = index and self.Rows[index]
        if not silent then self:_fire() end
    end
    function lv:SetRows(data)
        for _, r in ipairs(rows) do r.frame:Destroy() end
        rows, self.Rows, selected = {}, data, nil
        for i, r in ipairs(data) do
            local f = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Button, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rowH), LayoutOrder = i, Parent = scroll })
            local tick = frame({ Size = UDim2.new(0, 2, 1, -2), Position = UDim2.fromOffset(0, 1), BackgroundColor3 = Theme.Accent, Visible = false, Parent = f })
            paint(tick, "BackgroundColor3", "Accent")
            local cells = {}
            for c, col in ipairs(columns) do
                local text = cellsOf(r)[c]
                if text ~= nil then
                    local pos, size = cellRect(col)
                    if c == 1 and r.Indent then pos = pos + UDim2.fromOffset(r.Indent * 10, 0) end
                    local color = (r.Colors and r.Colors[c]) or r.Color or (c == 1 and "Text" or "TextDim")
                    local bold = r.Section or (r.Bold and r.Bold[c])
                    cells[c] = label({
                        Text = tostring(text), Position = pos, Size = size, TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment[col.Align or "Left"],
                        Font = bold and Fonts.Bold or (col.Mono and Fonts.Mono or Fonts.Regular), Parent = f,
                    }, color)
                end
            end
            if r.Check ~= nil then
                local cb, set = checkbox(f, 0, math.floor((rowH - 9) / 2))
                cb.Position = UDim2.new(r.CheckAt or 0.62, 0, 0, math.floor((rowH - 9) / 2))
                set(r.Check, true)
            end
            local entry = { frame = f, tick = tick, cells = cells }
            rows[i] = entry
            if not r.Section and opts.Selectable ~= false then
                f.MouseEnter:Connect(function() if selected ~= i then f.BackgroundTransparency = 0.6 end end)
                f.MouseLeave:Connect(function() if selected ~= i then f.BackgroundTransparency = 1 end end)
                f.MouseButton1Click:Connect(function() lv:Select(i) end)
            end
        end
        if opts.OnCount then opts.OnCount(#data) end
    end

    function lv:Filter(text)
        text = (text or ""):lower()
        local shownN = 0
        for i, r in ipairs(rows) do
            local first = tostring(cellsOf(self.Rows[i])[1] or ""):lower()
            local vis = text == "" or first:find(text, 1, true) ~= nil or self.Rows[i].Section
            r.frame.Visible = vis
            if vis and not self.Rows[i].Section then shownN += 1 end
        end
        return shownN
    end
    function lv:Cell(i, c) return rows[i] and rows[i].cells[c] end
    lv:SetRows(opts.Rows or {})
    if opts.Default then lv:Select(opts.Default, true) end
    return lv
end

function Container:AddCode(opts)
    opts = opts or {}
    local outer = self:_row(opts.Height or 140, "Code")
    local box = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Group, Parent = outer })
    paint(box, "BackgroundColor3", "Group")
    stroke(box, "FieldEdge")
    local scroll = new("ScrollingFrame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3, BorderSizePixel = 0, ScrollBarImageColor3 = Theme.BoxEdge, Parent = box })
    list(scroll, 0)
    local marks = {}
    local keywords = { ["local"] = true, ["function"] = true, ["return"] = true, ["end"] = true, ["if"] = true, ["then"] = true, ["for"] = true, ["do"] = true, ["while"] = true, ["else"] = true }
    for i, line in ipairs(opts.Lines or {}) do
        local f = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Theme.Button, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = i, Parent = scroll })
        local tick = frame({ Size = UDim2.new(0, 2, 1, -2), Position = UDim2.fromOffset(1, 1), BackgroundColor3 = Theme.Accent, Visible = false, Parent = f })
        label({ Text = tostring(i), Font = Fonts.Mono, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(18, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = f }, "TextOff")
        local comment = line:match("^%s*%-%-")
        local first = line:match("^%s*(%a+)")
        local l = label({ Text = line, Font = Fonts.Mono, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -32, 1, 0), Parent = f }, comment and "TextOff" or "Text")
        if not comment and first and keywords[first] then l.TextColor3 = Theme.TextHi end
        marks[i] = { f = f, tick = tick }
        f.MouseButton1Click:Connect(function()
            for _, m in ipairs(marks) do m.tick.Visible = false m.f.BackgroundTransparency = 1 end
            tick.Visible = true
            f.BackgroundTransparency = 0.4
        end)
    end
    if opts.Marker and marks[opts.Marker] then marks[opts.Marker].tick.Visible = true marks[opts.Marker].f.BackgroundTransparency = 0.4 end
    return scroll
end

-- progress
function Container:AddProgress(opts)
    opts = opts or {}
    local row = self:_row(22, "Progress")
    local text = label({ Text = opts.Text or "", Size = UDim2.new(1, -40, 0, 14), Parent = row }, "TextDim")
    local pct = label({ Text = "0%", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 40, 0, 14), TextXAlignment = Enum.TextXAlignment.Right, Parent = row }, "TextDim")
    local track = frame({ Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Theme.Group, Parent = row })
    paint(track, "BackgroundColor3", "Group")
    stroke(track, "FieldEdge")
    local fill = frame({ Size = UDim2.new(0, 0, 1, 0), Parent = track })
    accentFill(fill)
    local obj = { Value = 0 }
    function obj:Set(v, txt, time)
        self.Value = clamp(v, 0, 1)
        tween(fill, time or 0.2, { Size = UDim2.new(self.Value, 0, 1, 0) })
        pct.Text = math.floor(self.Value * 100 + 0.5) .. "%"
        if txt then text.Text = txt end
    end
    function obj:SetText(t) text.Text = t end
    return obj
end

function Container:AddHeader(opts)
    opts = opts or {}
    local row = self:_row(36, "Header")
    icon(row, opts.Icon or "user", "AccentHi", { Position = UDim2.fromOffset(4, 6) })
    local t1 = label({ Text = opts.Title or "", Font = Fonts.Bold, Position = UDim2.fromOffset(26, 1), Size = UDim2.new(1, -26, 0, 15), Parent = row }, "TextHi")
    local t2 = label({ Text = opts.Text or "", Position = UDim2.fromOffset(26, 15), Size = UDim2.new(1, -26, 0, 14), Parent = row }, "TextDim")
    local rule = frame({ Position = UDim2.fromOffset(0, 33), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = row })
    local g = new("UIGradient", { Parent = rule })
    themed(function(t)
        g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, t.AccentLo), ColorSequenceKeypoint.new(0.75, t.AccentHi), ColorSequenceKeypoint.new(1, t.AccentLo) })
    end)
    g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 0.6) })
    local obj = {}
    function obj:Set(title, text) if title then t1.Text = title end if text then t2.Text = text end end
    return obj
end

-- groups

local Group = setmetatable({}, { __index = Container })
Group.__index = Group

local function makeGroup(parent, title, opts)
    opts = opts or {}
    local root = frame({ Name = "Group", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
    local head = frame({ Name = "Head", Size = UDim2.new(1, 0, 0, 16), ZIndex = 2, Parent = root })
    local dash = frame({ Position = UDim2.fromOffset(1, 8), Size = UDim2.fromOffset(4, 1), BackgroundColor3 = Theme.Text, Parent = head })
    paint(dash, "BackgroundColor3", "Text")
    local tw = title and textSize(title, TEXT, Fonts.Bold).X or 0
    local titleLabel = label({ Text = title or "", Font = Fonts.Bold, Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(tw, 16), ZIndex = 2, Parent = head }, "TextHi")
    local rule = frame({ Position = UDim2.fromOffset(tw + 14, 8), Size = UDim2.new(1, -tw - 14, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = head })
    local g = new("UIGradient", { Parent = rule })
    themed(function(t) g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, t.Accent), ColorSequenceKeypoint.new(0.55, t.TextDim), ColorSequenceKeypoint.new(1, t.Accent) }) end)
    g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 0.15) })

    local box = frame({ Name = "Box", Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Group, BackgroundTransparency = 0.25, Parent = root })
    paint(box, "BackgroundColor3", "Group")
    local edges = {}
    for _, e in ipairs({ { UDim2.new(0, 0, 0, 0), UDim2.new(0, 1, 1, 0) }, { UDim2.new(1, -1, 0, 0), UDim2.new(0, 1, 1, 0) }, { UDim2.new(0, 0, 1, -1), UDim2.new(1, 0, 0, 1) } }) do
        local edge = frame({ Position = e[1], Size = e[2], BackgroundColor3 = Theme.GroupEdge, ZIndex = 2, Parent = box })
        paint(edge, "BackgroundColor3", "GroupEdge")
        table.insert(edges, edge)
    end
    local holder = frame({ Name = "Holder", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = box })
    local pad = padding(holder, PAD, 12, PAD, 7)
    list(holder, 2)

    local self = setmetatable(newContainer(holder), Group)
    self.Root, self.Head, self.Box, self.TitleLabel, self.Pad, self.Edges = root, head, box, titleLabel, pad, edges

    if opts.MaxHeight then
        holder.Parent = nil
        box.AutomaticSize = Enum.AutomaticSize.None
        box.Size = UDim2.new(1, 0, 0, opts.MaxHeight)
        local scroll = new("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 3, BorderSizePixel = 0, ScrollBarImageColor3 = Theme.BoxEdge, Parent = box })
        holder.Parent = scroll
        local fade = frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 1, 1, -1), Size = UDim2.new(1, -6, 0, 26), BackgroundColor3 = Theme.Group, BackgroundTransparency = 0, ZIndex = 3, Parent = box })
        paint(fade, "BackgroundColor3", "Group")
        new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = fade })
        root.AutomaticSize = Enum.AutomaticSize.None
        root.Size = UDim2.new(1, 0, 0, opts.MaxHeight + 10)
    end
    return self
end

local function makeTabbox(parent, names)
    local root = frame({ Name = "Tabbox", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
    local bar = frame({ Size = UDim2.new(1, 0, 0, 17), ZIndex = 2, Parent = root })
    list(bar, 2, true)
    local box = frame({ Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Group, BackgroundTransparency = 0.25, Parent = root })
    paint(box, "BackgroundColor3", "Group")
    stroke(box, "GroupEdge")
    local obj = { Tabs = {}, Root = root }
    local buttons = {}
    local function select(name)
        for n, b in pairs(buttons) do
            local on = n == name
            setFont(b.btn, on and Fonts.Bold or Fonts.Regular)
            b.btn.TextColor3 = on and Theme.TextHi or Theme.TextOff
            b.btn.BackgroundColor3 = on and Theme.Group or Theme.Tab
            b.line.Visible = on
            obj.Tabs[n].Holder.Visible = on
        end
    end
    for i, name in ipairs(names) do
        local w = textSize(name, TEXT, Fonts.Bold).X + 12
        local btn = new("TextButton", { Text = name, Font = Fonts.Regular, TextSize = TEXT, AutoButtonColor = false, Size = UDim2.fromOffset(w, 17), BackgroundColor3 = Theme.Tab, LayoutOrder = i, Parent = bar })
        stroke(btn, "GroupEdge")
        local line = frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.Accent, Parent = btn })
        paint(line, "BackgroundColor3", "Accent")
        local holder = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = box })
        padding(holder, PAD, 6, PAD, 7)
        list(holder, 2)
        obj.Tabs[name] = newContainer(holder)
        buttons[name] = { btn = btn, line = line }
        btn.MouseButton1Click:Connect(function() select(name) end)
    end
    select(names[1])
    return obj
end

-- window
local Window = setmetatable({}, { __index = Shell })
Window.__index = Window

local Tab = {}
Tab.__index = Tab

local Page = {}
Page.__index = Page

function Library:CreateWindow(opts)
    opts = opts or {}
    local size = opts.Size or Vector2.new(690, 650)
    local self = makeShell({
        Name = "Window", Title = opts.Title or "example", Size = size, TitleHeight = 22, Inset = 5,
        Position = opts.Position or UDim2.new(0.5, -size.X / 2, 0.5, -size.Y / 2),
    })
    setmetatable(self, Window)
    self.Tabs, self.Columns = {}, opts.Columns or "auto"
    table.insert(Library.Windows, self)

    self.Well.Position = UDim2.fromOffset(5, 48)
    self.Well.Size = UDim2.new(1, -10, 1, -53)
    self.TabBar = frame({ Name = "Tabs", Position = UDim2.fromOffset(5, 24), Size = UDim2.new(1, -10, 0, 25), ZIndex = 3, Parent = self.Body })
    list(self.TabBar, 0, true)

    self.SubBar = frame({ Name = "SubTabs", Size = UDim2.new(1, 0, 0, 26), ZIndex = 3, Parent = self.Content })
    self.Pages = frame({ Name = "Pages", Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -26), ZIndex = 2, Parent = self.Content })
    self.DropGlow = stroke(self.Well, "Accent", 1)
    self.DropGlow.Enabled = false

    local card = frame({ Name = "User", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -6), Size = UDim2.fromOffset(160, 34), BackgroundColor3 = Theme.Group, ZIndex = 20, Parent = self.Content })
    paint(card, "BackgroundColor3", "Group")
    stroke(card, "BoxEdge")
    local avatar = new("ImageLabel", { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Theme.Field, ZIndex = 21, Parent = card })
    stroke(avatar, "FieldEdge")
    task.spawn(function()
        local ok, img = pcall(Players.GetUserThumbnailAsync, Players, opts.UserId or LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
        if ok then avatar.Image = img end
    end)
    local userWave = waveText(card, (opts.User or LocalPlayer.Name) .. "@" .. (opts.Title or "example"), { Position = UDim2.fromOffset(36, 1), ZIndex = 21 })
    label({ Text = opts.SubText or "Roblox", Position = UDim2.fromOffset(36, 17), Size = UDim2.fromOffset(120, 14), ZIndex = 21, Parent = card }, "TextDim")
    card.Size = UDim2.fromOffset(math.max(120, userWave.Size.X.Offset + 44), 34)
    self.UserCard = card

    self:_grip(Vector2.new(opts.MinWidth or 420, opts.MinHeight or 360))
    self.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() self:_reflow() end)

    if opts.Visible ~= false then self:Show(0.15) end
    return self
end

function Window:ColumnCount()
    if self.Columns ~= "auto" then return self.Columns end
    return clamp(math.floor((units(self.Root.AbsoluteSize.X) - 20) / 300), 1, 4)
end

function Window:SetColumns(n)
    self.Columns = n
    self:_reflow()
end

function Window:_reflow()
    for _, tab in ipairs(self.Tabs) do
        for _, page in ipairs(tab.Pages) do page:_layout() end
    end
end

function Window:AddTab(name)
    local tab = setmetatable({ Window = self, Name = name, Pages = {}, Index = #self.Tabs + 1 }, Tab)
    local n = #self.Tabs + 1
    for _, t in ipairs(self.Tabs) do t.Button.Size = UDim2.new(1 / n, 0, 1, 0) end
    table.insert(self.Tabs, tab)

    local btn = new("TextButton", { Name = "Tab_" .. name, Text = "", AutoButtonColor = false, Size = UDim2.new(1 / n, 0, 1, 0), BackgroundColor3 = Theme.Outline, LayoutOrder = n, ZIndex = 3, Parent = self.TabBar })
    paint(btn, "BackgroundColor3", "Outline")
    local face = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -1, 1, -1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, ZIndex = 3, Parent = btn })
    local grad = vgradient(face, "TabHi", "Tab")
    local line = frame({ Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Visible = false, ZIndex = 4, Parent = face })
    local lg = new("UIGradient", { Parent = line })
    themed(function(t) lg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, t.AccentLo), ColorSequenceKeypoint.new(0.5, t.AccentHi), ColorSequenceKeypoint.new(1, t.AccentLo) }) end)
    local text = label({ Text = name, Font = Fonts.Bold, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = face }, "TextDim")
    tab.Button, tab.Face, tab.Line, tab.Label, tab.Grad = btn, face, line, text, grad
    tab.SubBar = frame({ Name = name, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3, Parent = self.SubBar })
    list(tab.SubBar, 0, true)

    btn.MouseEnter:Connect(function() if self.Active ~= tab then tween(text, 0.12, { TextColor3 = Theme.Text }) end end)
    btn.MouseLeave:Connect(function() if self.Active ~= tab then tween(text, 0.12, { TextColor3 = Theme.TextDim }) end end)
    btn.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    if n == 1 then task.defer(function() if not self.Active then self:SelectTab(tab, true) end end) end
    return tab
end

local function slideIn(page, instant)
    page.Frame.Visible = true
    if instant or not Library.Animations then
        page.Frame.Position = page.Base
        page.Frame.GroupTransparency = 0
        return
    end
    page.Frame.Position = page.Base + UDim2.fromOffset(0, 14)
    page.Frame.GroupTransparency = 1
    tween(page.Frame, 0.28, { Position = page.Base, GroupTransparency = 0 }, Enum.EasingStyle.Quint)
end

local function slideOut(page)
    if not Library.Animations then page.Frame.Visible = false return end
    local t = tween(page.Frame, 0.14, { Position = page.Base + UDim2.fromOffset(0, -8), GroupTransparency = 1 })
    t.Completed:Once(function()
        if page.Frame.GroupTransparency > 0.98 then page.Frame.Visible = false end
    end)
end

function Window:SelectTab(tab, instant)
    if self.Active == tab then return end
    local old = self.Active
    self.Active = tab
    for _, t in ipairs(self.Tabs) do
        local on = t == tab
        t.Line.Visible = on
        t.Face.Size = on and UDim2.new(1, -1, 1, 1) or UDim2.new(1, -1, 1, -1)
        t.Grad.Color = on and ColorSequence.new(Theme.TabHi, Theme.Content) or ColorSequence.new(Theme.TabHi, Theme.Tab)
        tween(t.Label, 0.15, { TextColor3 = on and Theme.TextHi or Theme.TextDim })
    end
    if old then
        old.SubBar.Visible = false
        if old.Active then slideOut(old.Active) end
    end
    tab.SubBar.Visible = true
    if not instant then
        tab.SubBar.Position = UDim2.fromOffset(0, 6)
        tween(tab.SubBar, 0.22, { Position = UDim2.new() }, Enum.EasingStyle.Quint)
    end
    if tab.Active then slideIn(tab.Active, instant) end
end

function Tab:AddSubTab(name, iconName)
    local window = self.Window
    local page = setmetatable({ Tab = self, Window = window, Name = name, Groups = {}, Base = UDim2.new() }, Page)
    if name == nil then
        page.Base = UDim2.fromOffset(0, -26)
        page.Frame = new("CanvasGroup", { Name = "Page", BackgroundTransparency = 1, Position = page.Base, Size = UDim2.new(1, 0, 1, 26), Visible = false, GroupTransparency = 1, Parent = window.Pages })
        page.Columns = {}
        page.Label = label({ Text = "", Visible = false, Parent = page.Frame })
        table.insert(self.Pages, page)
        self:Select(page, true)
        page:_layout()
        return page
    end
    local n = #self.Pages + 1
    for _, p in ipairs(self.Pages) do p.Button.Size = UDim2.new(1 / n, 0, 1, 0) end
    table.insert(self.Pages, page)

    local btn = new("TextButton", { Name = "Sub_" .. name, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.new(1 / n, 0, 1, 0), LayoutOrder = n, ZIndex = 3, Parent = self.SubBar })
    local inner = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = btn })
    local l = list(inner, 5, true)
    l.VerticalAlignment = Enum.VerticalAlignment.Center
    local recolor
    if iconName then
        local ic
        ic, recolor = icon(inner, iconName, "TextDim", { ZIndex = 4 })
        ic:SetAttribute("Custom", true)
        ic.LayoutOrder = 1
    end
    local text = label({ Text = name, Size = UDim2.fromOffset(textSize(name, TEXT, Fonts.Bold).X, 16), LayoutOrder = 2, ZIndex = 4, Parent = inner }, "TextDim")
    page.Button, page.Label, page.Recolor = btn, text, recolor

    page.Frame = new("CanvasGroup", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, GroupTransparency = 1, Parent = window.Pages })
    page.Columns = {}

    btn.MouseButton1Click:Connect(function() self:Select(page) end)
    btn.MouseEnter:Connect(function() if self.Active ~= page then text.TextColor3 = Theme.Text end end)
    btn.MouseLeave:Connect(function() if self.Active ~= page then text.TextColor3 = Theme.TextDim end end)
    if n == 1 then self:Select(page, true) end
    page:_layout()
    return page
end

function Tab:Select(page, instant)
    local old = self.Active
    if old == page then return end
    self.Active = page
    for _, p in ipairs(self.Pages) do
        local on = p == page
        setFont(p.Label, on and Fonts.Bold or Fonts.Regular)
        p.Label.TextColor3 = on and Theme.TextHi or Theme.TextDim
        if p.Recolor then p.Recolor(on and Theme.TextHi or Theme.TextDim) end
    end
    if self.Window.Active ~= self then
        page.Frame.Visible = false
        return
    end
    if old then slideOut(old) end
    slideIn(page, instant)
end

function Page:_column(i)
    local col = self.Columns[i]
    if col then return col end
    col = new("ScrollingFrame", {
        Name = "Column" .. i, BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3, BorderSizePixel = 0, ScrollBarImageColor3 = Theme.BoxEdge, ScrollingDirection = Enum.ScrollingDirection.Y,
        Parent = self.Frame,
    })
    paint(col, "ScrollBarImageColor3", "BoxEdge")
    list(col, 8)
    padding(col, 0, 2, 4, 48)
    self.Columns[i] = col
    return col
end

function Page:_layout()
    local n = self.Window:ColumnCount()
    local gap, margin = 8, 6
    local shrink = (margin * 2 + gap * (n - 1)) / n
    for i = 1, math.max(n, #self.Columns) do
        local col = self:_column(i)
        col.Visible = i <= n
        col.Position = UDim2.new((i - 1) / n, margin + (i - 1) * (gap - shrink), 0, 0)
        col.Size = UDim2.new(1 / n, -shrink, 1, 0)
    end
    for _, g in ipairs(self.Groups) do
        if not g.Floating then g.Root.Parent = self:_column(math.min(g.Column, n)) end
    end
end

local function cardMode(group, on)
    group.Head.Visible = not on
    group.Box.Position = UDim2.fromOffset(0, on and 0 or 8)
    group.Box.BackgroundTransparency = on and 1 or 0.25
    for _, edge in ipairs(group.Edges) do edge.Visible = not on end
    local p = group.Pad
    p.PaddingLeft, p.PaddingRight = UDim.new(0, on and 0 or PAD), UDim.new(0, on and 0 or PAD)
    p.PaddingTop, p.PaddingBottom = UDim.new(0, on and 0 or 12), UDim.new(0, on and 0 or 7)

    for _, r in ipairs(group.CardRows or {}) do
        r.row.Visible = not on or r.card ~= false
        r.row.Size = (on and r.card) and UDim2.new(1, 0, 0, r.card) or r.docked
        if r.inset then r.pad.PaddingLeft, r.pad.PaddingRight = UDim.new(0, on and r.inset or 0), UDim.new(0, on and r.inset or 0) end
    end
end

function Group:InCard(height, inset)
    self.CardRows = self.CardRows or {}
    local r = { row = self.LastRow, docked = self.LastRow.Size, card = height, inset = inset }
    if inset then r.pad = padding(self.LastRow, 0, 0, 0, 0) end
    table.insert(self.CardRows, r)
    return self
end

function Group:PopOut(at, size)
    local page = self.Page
    if self.Floating or not page then return self.Floating end
    local width = math.floor(units(self.Root.AbsoluteSize.X)) + 22

    at = at or Vector2.new(40, 40)
    if typeof(at) == "Vector2" then at = UDim2.fromOffset(at.X, at.Y) end
    local shell = makeShell({ Name = "Card", Title = self.TitleLabel.Text, Size = size or Vector2.new(width, 80), Position = at })
    local holder = frame({ Name = "Holder", Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 2, Parent = shell.Content })
    padding(holder, 6, 5)
    cardMode(self, true)
    self.Floating = shell
    self.Root.Parent = holder

    if not size then
        task.defer(function()
            local h = math.ceil(units(self.Root.AbsoluteSize.Y)) + 10 + shell.TitleH + shell.Inset + 6
            shell.Root.Size = UDim2.fromOffset(width, math.min(h, 520))
        end)
    end

    local window = page.Window
    local function over(m)
        return window.Root.Visible and window.Root.GroupTransparency < 0.5 and inside(window.Root, m)
    end
    shell.OnDragMove = function(m) window.DropGlow.Enabled = over(m) end
    shell.OnDragEnd = function(m)
        window.DropGlow.Enabled = false
        if over(m) then self:Dock(m) end
    end
    shell:Show(0.15)
    if self.OnFloat then self.OnFloat(true) end
    return shell
end

function Group:Dock(m)
    local shell = self.Floating
    if not shell then return end
    local page = self.Page
    self.Floating = nil
    cardMode(self, false)
    if m then
        for i = 1, page.Window:ColumnCount() do
            local col = page.Columns[i]
            if col and m.X >= col.AbsolutePosition.X and m.X <= col.AbsolutePosition.X + col.AbsoluteSize.X then self.Column = i end
        end

        page.Window:SelectTab(page.Tab)
        page.Tab:Select(page)
    end
    page:_layout()
    shell:Destroy()
    if self.OnFloat then self.OnFloat(false) end
end

local function dragGroup(page, group)
    local dragging, ghost, marker, target
    group.Head.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 or group.Floating then return end
        dragging = true
    end)
    connect(UserInputService.InputChanged, function(input)
        if not dragging or input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
        local m = mouse()
        if not ghost then

            local s = units(group.Root.AbsoluteSize)
            ghost = frame({ Size = UDim2.fromOffset(s.X, math.min(s.Y, 160)), BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.88, Parent = Layer })
            stroke(ghost, "AccentLo")
            marker = frame({ Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Theme.Accent, Parent = Layer })
        end
        local gm = toGui(m)
        ghost.Position = UDim2.fromOffset(gm.X - 30, gm.Y - 8)
        local n = page.Window:ColumnCount()
        target = nil
        marker.Visible = inside(page.Window.Root, m)
        for i = 1, n do
            local col = page.Columns[i]
            if col and m.X >= col.AbsolutePosition.X and m.X <= col.AbsolutePosition.X + col.AbsoluteSize.X then
                local order, y = 1, col.AbsolutePosition.Y
                for _, g in ipairs(page.Groups) do
                    if g ~= group and g.Root.Parent == col and m.Y > g.Root.AbsolutePosition.Y + g.Root.AbsoluteSize.Y / 2 then
                        order = math.max(order, g.Root.LayoutOrder + 1)
                        y = g.Root.AbsolutePosition.Y + g.Root.AbsoluteSize.Y + 3
                    end
                end
                target = { column = i, order = order }
                local at = toGui(Vector2.new(col.AbsolutePosition.X, y))
                marker.Position = UDim2.fromOffset(at.X, at.Y)
                marker.Size = UDim2.fromOffset(units(col.AbsoluteSize.X) - 4, 3)
            end
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not dragging then return end
        dragging = false
        local wasDragged = ghost ~= nil
        if ghost then ghost:Destroy() marker:Destroy() ghost = nil end
        local m = mouse()
        if wasDragged and not group.Floating and not inside(page.Window.Root, m) then

            local s, screen = units(group.Root.AbsoluteSize) + Vector2.new(22, 30), units(ScreenGui.AbsoluteSize)
            local at = toGui(m) - Vector2.new(30, 10)
            at = Vector2.new(math.clamp(at.X, 0, math.max(0, screen.X - s.X)), math.clamp(at.Y, 0, math.max(0, screen.Y - s.Y)))
            group:PopOut(at)
        elseif target and not group.Floating then
            group.Column = target.column
            for _, g in ipairs(page.Groups) do
                if g ~= group and g.Column == target.column and g.Root.LayoutOrder >= target.order then g.Root.LayoutOrder += 1 end
            end
            group.Root.LayoutOrder = target.order
            page:_layout()
        end
    end)
end

function Page:AddGroup(title, column, opts)
    local group = makeGroup(nil, title, opts)
    group.Window, group.Page = self.Window, self
    group.Column = column or 1
    group.Root.LayoutOrder = #self.Groups + 1
    table.insert(self.Groups, group)
    group.Root.Parent = self:_column(math.min(group.Column, self.Window:ColumnCount()))
    dragGroup(self, group)
    return group
end

function Page:AddTabbox(names, column)
    local tb = makeTabbox(nil, names)
    local fake = { Root = tb.Root, Column = column or 1, Head = tb.Root }
    tb.Root.LayoutOrder = #self.Groups + 1
    table.insert(self.Groups, fake)
    tb.Root.Parent = self:_column(math.min(fake.Column, self.Window:ColumnCount()))
    return tb
end

-- free panels / dialogs

function Library:CreatePanel(opts)
    opts = opts or {}
    local shell = makeShell(opts)
    local holder = frame({ Name = "Holder", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = shell.Content })
    padding(holder, opts.Padding or 6, opts.Padding or 5)
    list(holder, 2)
    shell.Container = newContainer(holder)
    shell.Holder = holder

    function shell:Clear(time)
        local oldHolder = self.Holder
        local fadeGroup = new("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = self.Content })
        oldHolder.Parent = fadeGroup
        local t = tween(fadeGroup, time or 0.12, { GroupTransparency = 1 })
        t.Completed:Once(function() fadeGroup:Destroy() end)
        local h = frame({ Name = "Holder", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = self.Content })
        padding(h, opts.Padding or 6, opts.Padding or 5)
        list(h, 2)
        self.Holder = h
        self.Container = newContainer(h)
        return self.Container
    end

    function shell:FitHeight()
        local l = self.Holder:FindFirstChildOfClass("UIListLayout")
        local pad = opts.Padding or 6
        return math.ceil(l.AbsoluteContentSize.Y / Scale.Scale) + pad * 2 + self.TitleH + self.Inset + 6
    end
    function shell:FadeIn(time)
        local g = new("CanvasGroup", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), GroupTransparency = 1, ZIndex = 2, Parent = self.Content })
        self.Holder.Parent = g
        local t = tween(g, time or 0.2, { GroupTransparency = 0 })
        t.Completed:Once(function()
            self.Holder.Parent = self.Content
            g:Destroy()
        end)
    end
    if opts.Visible ~= false then shell:Show() end
    return shell
end

function Library:CreateDialog(opts)
    opts = opts or {}
    opts.Buttons = opts.Buttons ~= false
    opts.AnchorPoint = Vector2.new(0.5, 0.5)
    opts.Position = opts.Position or UDim2.fromScale(0.5, 0.5)
    return self:CreatePanel(opts)
end

-- overlays

function Library:Watermark(opts)
    opts = opts or {}
    local root = new("Frame", { Name = "Watermark", AnchorPoint = Vector2.new(1, 0), Position = opts.Position or UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(10, 24), BackgroundColor3 = Theme.Outline, Parent = ScreenGui })
    paint(root, "BackgroundColor3", "Outline")
    local face = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Theme.Edge, Parent = root })
    paint(face, "BackgroundColor3", "Edge")
    local inner = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Theme.Content, Parent = face })
    paint(inner, "BackgroundColor3", "Content")
    icon(inner, "user", "AccentHi", { Position = UDim2.fromOffset(6, 4) })
    local name = label({ Text = opts.Title or "example", Font = Fonts.Bold, Position = UDim2.fromOffset(24, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = inner }, "TextHi")
    local rest = label({ Text = "", Position = UDim2.fromOffset(24, 0), Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = inner }, "TextDim")
    local user = opts.User or LocalPlayer.Name
    local fps, acc, frames = 60, 0, 0
    onRender(function(dt)
        frames += 1
        acc += dt or 0
        if acc >= 0.5 then
            fps = math.floor(frames / acc + 0.5)
            frames, acc = 0, 0
            rest.Text = string.format("  /  %s  /  %d fps  /  %s", user, fps, os.date("%H:%M"))
            rest.Position = UDim2.fromOffset(24 + units(name.AbsoluteSize.X), 0)
            root.Size = UDim2.fromOffset(24 + units(name.AbsoluteSize.X + rest.AbsoluteSize.X) + 12, 24)
        end
    end)
    self._watermark = root
    local obj = { Root = root }
    function obj:SetVisible(v) root.Visible = v end
    return obj
end

function Library:KeybindList(opts)
    opts = opts or {}
    local panel = self:CreatePanel({ Name = "Keybinds", Title = opts.Title or "Keybinds", Size = Vector2.new(opts.Width or 150, 60), Position = opts.Position or UDim2.fromOffset(10, 200), Padding = 5 })
    local function refresh()
        local c = panel:Clear(0)
        local count = 0
        for _, kb in ipairs(Library.Keybinds) do
            if not kb.Hidden and kb.Value ~= nil then
                count += 1
                local row = c:_row(15)
                local live = kb.Active
                label({ Text = kb.Name, Size = UDim2.new(1, -40, 1, 0), Parent = row }, live and "TextHi" or "TextDim")
                local tag = label({ Text = "[" .. keyName(kb.Value) .. "]", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 40, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = row }, live and "TextHi" or "TextDim")
                if live then setFont(tag, Fonts.Bold) end
            end
        end
        panel.Root.Size = UDim2.fromOffset(opts.Width or 150, 20 + 4 + 10 + count * 17)
    end
    self.RefreshKeybindList = refresh
    task.defer(refresh)
    return panel
end

local NotifyHolder = frame({ Name = "Notifications", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(330, 600), ZIndex = 900, Parent = ScreenGui })
do
    local l = list(NotifyHolder, 4)
    l.VerticalAlignment = Enum.VerticalAlignment.Bottom
    l.HorizontalAlignment = Enum.HorizontalAlignment.Right
end
Library.NotifyTime = 3.5
Library.NotifyOn = true

function Library:Notify(opts)
    if typeof(opts) == "string" then opts = { Text = opts } end
    if not self.NotifyOn then return end
    local title = opts.Title or "example"
    local text = opts.Text or ""
    local width = math.min(320, math.max(textSize(title, TEXT, Fonts.Bold).X + 40, textSize(text, TEXT).X + 34))
    local lines = math.ceil(textSize(text, TEXT).X / (width - 34))
    local height = 22 + lines * 15 + 6

    local slot = frame({ Size = UDim2.fromOffset(width, 0), ClipsDescendants = false, LayoutOrder = math.floor(os.clock() * 100) % 2e9, Parent = NotifyHolder })
    local box = new("CanvasGroup", { Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(width, height), BackgroundColor3 = Theme.Outline, GroupTransparency = 1, Parent = slot })
    local face = frame({ Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = Theme.Content, Parent = box })
    paint(face, "BackgroundColor3", "Content")
    stroke(face, "Bevel")
    local top = frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = face })
    local g = new("UIGradient", { Parent = top })
    themed(function(t) g.Color = ColorSequence.new(t.AccentHi, t.AccentLo) end)
    g.Transparency = NumberSequence.new(0, 0.7)
    icon(face, "user", "Accent", { Position = UDim2.fromOffset(6, 5) }).Size = UDim2.fromOffset(14, 14)
    label({ Text = title, Font = Fonts.Bold, Position = UDim2.fromOffset(24, 3), Size = UDim2.new(1, -28, 0, 16), Parent = face }, "TextHi")
    label({ Text = text, Position = UDim2.fromOffset(24, 20), Size = UDim2.new(1, -30, 0, lines * 15), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = face }, "TextDim")
    local timer = frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.AccentLo, Parent = face })

    tween(slot, 0.2, { Size = UDim2.fromOffset(width, height) })
    tween(box, 0.25, { Position = UDim2.new(), GroupTransparency = 0 }, Enum.EasingStyle.Quint)
    local life = opts.Duration or self.NotifyTime
    tween(timer, life, { Size = UDim2.new(0, 0, 0, 1) }, Enum.EasingStyle.Linear)
    task.delay(life, function()
        tween(box, 0.25, { Position = UDim2.fromOffset(40, 0), GroupTransparency = 1 })
        task.wait(0.2)
        tween(slot, 0.2, { Size = UDim2.fromOffset(width, 0) })
        task.wait(0.22)
        slot:Destroy()
    end)
end

-- input
connect(UserInputService.InputBegan, function(input, processed)
    local key = inputKey(input)

    if Binding and key then
        local kb = Binding
        Binding = nil
        if key == Enum.KeyCode.Escape then kb:SetKey(kb.Value)
        elseif key == Enum.KeyCode.Backspace then kb:SetKey(nil)
        else kb:SetKey(key) end
        if kb.Tag then kb.Tag.TextColor3 = Theme.TextDim end
        return
    end

    if Popup and input.UserInputType == Enum.UserInputType.MouseButton1 then
        local m = mouse()
        if not inside(Popup.frame, m) and not (Popup.owner and inside(Popup.owner, m)) then closePopup() end
    end

    if processed or not key then return end
    if key == Library.MenuKey then Library:Toggle() end
    for _, kb in ipairs(Library.Keybinds) do
        if kb.Value == key then kb:_press(true) end
    end
end)

connect(UserInputService.InputEnded, function(input)
    local key = inputKey(input)
    if not key then return end
    for _, kb in ipairs(Library.Keybinds) do
        if kb.Value == key and kb.Mode == "hold" then kb:_press(false) end
    end
end)

connect(RunService.RenderStepped, function(dt)
    for fn in pairs(Renderers) do fn(dt) end
end)

-- library api
function Library:Toggle(state)
    if state == nil then state = not self.Open end
    self.Open = state
    closePopup()
    for _, w in ipairs(self.Windows) do
        if state then w:Show() else w:Hide() end
    end
end

Library.ConfigFolder = "example"
local MemoryConfigs = {}

local function encodeValue(v)
    if typeof(v) == "Color3" then return { __c = v:ToHex() } end
    if typeof(v) == "EnumItem" then return { __e = tostring(v) } end
    return v
end
local function decodeValue(v)
    if typeof(v) == "table" and v.__c then return Color3.fromHex(v.__c) end
    if typeof(v) == "table" and v.__e then
        local enumType, item = v.__e:match("^Enum%.(%w+)%.(%w+)$")
        return enumType and Enum[enumType][item]
    end
    return v
end

function Library:SaveConfig(name)
    local data = {}
    for flag, value in pairs(self.Flags) do data[flag] = encodeValue(value) end
    local json = HttpService:JSONEncode(data)
    if writefile then
        if makefolder and not (isfolder and isfolder(self.ConfigFolder)) then makefolder(self.ConfigFolder) end
        writefile(self.ConfigFolder .. "/" .. name .. ".json", json)
    else
        MemoryConfigs[name] = json
    end
end

function Library:LoadConfig(name)
    local json
    if readfile and isfile and isfile(self.ConfigFolder .. "/" .. name .. ".json") then
        json = readfile(self.ConfigFolder .. "/" .. name .. ".json")
    else
        json = MemoryConfigs[name]
    end
    if not json then return false end
    local data = HttpService:JSONDecode(json)
    for flag, value in pairs(data) do
        local opt = self.Options[flag]
        if opt and opt.Set then pcall(opt.Set, opt, decodeValue(value)) end
    end
    return true
end

function Library:ListConfigs()
    local out = {}
    if listfiles and isfolder and isfolder(self.ConfigFolder) then
        for _, path in ipairs(listfiles(self.ConfigFolder)) do
            local n = path:match("([^/\\]+)%.json$")
            if n then table.insert(out, n) end
        end
    else
        for n in pairs(MemoryConfigs) do table.insert(out, n) end
    end
    table.sort(out)
    return out
end

function Library:DeleteConfig(name)
    if delfile and isfile and isfile(self.ConfigFolder .. "/" .. name .. ".json") then delfile(self.ConfigFolder .. "/" .. name .. ".json") end
    MemoryConfigs[name] = nil
end

function Library:Unload()
    self.Unloaded = true
    if self.YTMusic and self.YTMusic.destroy then pcall(self.YTMusic.destroy) end
    for _, c in ipairs(Connections) do c:Disconnect() end
    table.clear(Renderers)
    ScreenGui:Destroy()
end

local REF_HEIGHT = 1527.4
Library.ScaleMode = 1

local function videoScale()
    if Library.ScaleMode ~= "video" then return end
    local h = ScreenGui.AbsoluteSize.Y
    if h < 100 then return end
    Scale.Scale = clamp(h / REF_HEIGHT, 0.5, 3)
end

function Library:SetScale(s)
    self.ScaleMode = s
    if s == "video" then videoScale() else Scale.Scale = s end
end
connect(ScreenGui:GetPropertyChangedSignal("AbsoluteSize"), videoScale)

function Library:CreateGroup(parent, title, opts)
    local g = makeGroup(nil, title, opts)
    g.Root.Parent = parent
    return g
end

Library.Util = {
    new = new, frame = frame, label = label, stroke = stroke, tween = tween, paint = paint, themed = themed,
    onRender = onRender, textSize = textSize, icon = icon, waveText = waveText, stripes = stripes, clamp = clamp,
    checkbox = checkbox, openPopup = openPopup, list = list, padding = padding, mouse = mouse,
    units = units, toGui = toGui,
}

-- ytmusic
do
	local SoundService = game:GetService("SoundService")
	
	local YM = {
		authFile = "Fruitgeraeroyams/ytmusic_browser.json",
		cacheDir = "Fruitgeraeroyams/ytm_cache",
		origin = "https://music.youtube.com",
		clientVersion = "1.20241118.01.00",
		headers = nil,
		visitorData = nil,
		baseJs = nil,
		sigTs = nil,
		searchQuery = "",
		searchResults = {},
		selectedResult = nil,
		queue = {},
		queueIndex = 0,
		decodedSpectrum = {},
		selectedQueueIdx = 0,
		browseTarget = "",
		browseResults = {},
		selectedBrowse = nil,
		newPlaylistName = "",
		authInput = "",
		currentTrack = nil,
		isPlaying = false,
		isPaused = false,
		sound = nil,
		hud = nil,
		lyricsGui = nil,
		conns = {},
	}
	Library.YTMusic = YM
	YM.Settings = { Volume = 80, Country = "US", SearchFilter = "Songs", LoopMode = "Off", Shuffle = false, AutoRadio = true, ProxyUrl = "", Mute = false }
	YM.listeners = {}
	function YM.onChange(fn) table.insert(YM.listeners, fn) end
	local function emitChange(kind) for _, fn in ipairs(YM.listeners) do task.spawn(fn, kind) end end

	local uiState = {
		statusText = "idle",
		selectedResultIdx = 0,
		thumbCache = {},
		visBars = {},
		visSens = 1.4,
		bindingMute = false,
		refreshUI = function() end,
		refreshQueue = function() end,
		refreshResults = function() end,
		setLyricsText = function() end,
	}
	local resolveThumbAsset

	local function sha1Hex(msg)
		local band, bor, bxor, bnot = bit32.band, bit32.bor, bit32.bxor, bit32.bnot
		local lrot, rshift = bit32.lrotate, bit32.rshift
		local len = #msg
		local bytes = {string.byte(msg, 1, len)}
		bytes[len + 1] = 0x80
		local paddedLen = len + 1
		while (paddedLen % 64) ~= 56 do
			paddedLen = paddedLen + 1
			bytes[paddedLen] = 0
		end
		local bitLen = len * 8
		local hi = math.floor(bitLen / 4294967296)
		local lo = bitLen % 4294967296
		for i = 24, 0, -8 do
			paddedLen = paddedLen + 1
			bytes[paddedLen] = band(rshift(hi, i), 0xFF)
		end
		for i = 24, 0, -8 do
			paddedLen = paddedLen + 1
			bytes[paddedLen] = band(rshift(lo, i), 0xFF)
		end
		local h0, h1, h2, h3, h4 = 0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0
		local w = {}
		for chunk = 1, paddedLen, 64 do
			for i = 0, 15 do
				local j = chunk + i * 4
				w[i] = bor(
					bit32.lshift(bytes[j], 24),
					bit32.lshift(bytes[j + 1], 16),
					bit32.lshift(bytes[j + 2], 8),
					bytes[j + 3]
				)
			end
			for i = 16, 79 do
				w[i] = lrot(bxor(w[i - 3], w[i - 8], w[i - 14], w[i - 16]), 1)
			end
			local a, b, c, d, e = h0, h1, h2, h3, h4
			for i = 0, 79 do
				local f, k
				if i < 20 then
					f = bor(band(b, c), band(bnot(b), d))
					k = 0x5A827999
				elseif i < 40 then
					f = bxor(b, c, d)
					k = 0x6ED9EBA1
				elseif i < 60 then
					f = bor(band(b, c), band(b, d), band(c, d))
					k = 0x8F1BBCDC
				else
					f = bxor(b, c, d)
					k = 0xCA62C1D6
				end
				local temp = (lrot(a, 5) + f + e + k + w[i]) % 4294967296
				e = d
				d = c
				c = lrot(b, 30)
				b = a
				a = temp
			end
			h0 = (h0 + a) % 4294967296
			h1 = (h1 + b) % 4294967296
			h2 = (h2 + c) % 4294967296
			h3 = (h3 + d) % 4294967296
			h4 = (h4 + e) % 4294967296
		end
		return string.format("%08x%08x%08x%08x%08x", h0, h1, h2, h3, h4)
	end

	local function getHttpFunc()
		return request or http_request or (syn and syn.request) or (http and http.request)
	end

	local function ymHttp(opts)
		local reqFn = getHttpFunc()
		if not reqFn then
			return nil, "Executor HTTP request() unavailable"
		end
		local ok, res = pcall(reqFn, opts)
		if not ok or type(res) ~= "table" then
			return nil, tostring(res or "Request failed")
		end
		local code = tonumber(res.StatusCode or res.status_code or 0) or 0
		if code >= 400 or code == 0 then
			return nil, "HTTP " .. tostring(code)
		end
		return res.Body or res.body or "", nil
	end

	local function sapisidFromCookie(cookie)
		if type(cookie) ~= "string" then return nil end
		return cookie:match("__Secure%-3PAPISID=([^;%s]+)") or cookie:match("SAPISID=([^;%s]+)")
	end

	local function getAuthHeader(cookie, origin)
		local sapisid = sapisidFromCookie(cookie)
		if not sapisid then return nil end
		local ts = tostring(os.time())
		local digest = sha1Hex(ts .. " " .. sapisid .. " " .. (origin or YM.origin))
		return "SAPISIDHASH " .. ts .. "_" .. digest
	end

	function YM.parseAuthInput(raw)
		if type(raw) ~= "string" or raw:match("^%s*$") then
			return nil, "Empty auth input"
		end
		local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
		local parsed = {}
		if ok and type(decoded) == "table" then
			for k, v in pairs(decoded) do
				parsed[tostring(k):lower()] = tostring(v)
			end
		else
			for line in raw:gmatch("[^\r\n]+") do
				local k, v = line:match("^%s*([^:%s]+)%s*:%s*(.+)%s*$")
				if k and v then
					parsed[k:lower()] = v
				end
			end
		end
		if not parsed["cookie"] then
			return nil, "Missing Cookie header"
		end
		return {
			Cookie = parsed["cookie"],
			Authorization = parsed["authorization"],
			["X-Goog-AuthUser"] = parsed["x-goog-authuser"] or "0",
			["x-origin"] = parsed["x-origin"] or parsed["origin"] or YM.origin,
		}, nil
	end

	function YM.loadAuth()
		if not (isfile and readfile and isfile(YM.authFile)) then return false end
		local ok, data = pcall(function() return HttpService:JSONDecode(readfile(YM.authFile)) end)
		if ok and type(data) == "table" and data.Cookie then
			YM.headers = data
			return true
		end
		return false
	end

	function YM.setupBrowser(raw)
		local auth, err = YM.parseAuthInput(raw)
		if not auth then
			return false, err
		end
		YM.headers = auth
		if writefile then
			pcall(function()
				if makefolder and not isfolder("Fruitgeraeroyams") then makefolder("Fruitgeraeroyams") end
				writefile(YM.authFile, HttpService:JSONEncode(auth))
			end)
		end
		return true, nil
	end

	function YM.clearAuth()
		YM.headers = nil
		if delfile and isfile and isfile(YM.authFile) then
			pcall(delfile, YM.authFile)
		end
	end

	function YM.isAuthenticated()
		return type(YM.headers) == "table" and type(YM.headers.Cookie) == "string" and YM.headers.Cookie ~= ""
	end

	local function ymCall(endpoint, body, requireAuth)
		if requireAuth and not YM.isAuthenticated() then
			return nil, "Provide browser authentication first"
		end
		local payload = type(body) == "table" and body or {}
		payload.context = payload.context or {
			client = {
				clientName = "WEB_REMIX",
				clientVersion = YM.clientVersion,
				hl = "en",
				gl = YM.Settings.Country or "US",
				visitorData = YM.visitorData,
			},
			user = { lockedSafetyMode = false },
		}
		local hdrs = {
			["Content-Type"] = "application/json",
			["Accept"] = "*/*",
			["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
			["Origin"] = YM.origin,
			["Referer"] = YM.origin .. "/",
			["X-YouTube-Client-Name"] = "67",
			["X-YouTube-Client-Version"] = YM.clientVersion,
		}
		if YM.isAuthenticated() then
			hdrs["Cookie"] = YM.headers.Cookie
			hdrs["X-Goog-AuthUser"] = YM.headers["X-Goog-AuthUser"] or "0"
			hdrs["x-origin"] = YM.headers["x-origin"] or YM.origin
			local authHdr = getAuthHeader(YM.headers.Cookie, hdrs["x-origin"]) or YM.headers.Authorization
			if authHdr then
				hdrs["Authorization"] = authHdr
			end
		end
		local rawBody, err = ymHttp({
			Url = YM.origin .. "/youtubei/v1/" .. endpoint .. "?prettyPrint=false",
			Method = "POST",
			Headers = hdrs,
			Body = HttpService:JSONEncode(payload),
		})
		if not rawBody then return nil, err end
		local ok, data = pcall(function() return HttpService:JSONDecode(rawBody) end)
		if not ok or type(data) ~= "table" then
			return nil, "Failed to decode InnerTube JSON"
		end
		if data.error then
			return nil, tostring(data.error.message or "InnerTube error")
		end
		if type(data.responseContext) == "table" and type(data.responseContext.visitorData) == "string" and data.responseContext.visitorData ~= "" then
			YM.visitorData = data.responseContext.visitorData
		end
		return data, nil
	end

	local function runsText(runs)
		if type(runs) ~= "table" then return "" end
		local parts = {}
		for _, r in ipairs(runs) do
			if type(r) == "table" and r.text then
				table.insert(parts, tostring(r.text))
			end
		end
		return table.concat(parts, "")
	end

	local function collectKey(tbl, targetKey, out, depth)
		depth = depth or 0
		if type(tbl) ~= "table" or depth > 18 then return end
		if tbl[targetKey] ~= nil then
			table.insert(out, tbl[targetKey])
		end
		for _, v in pairs(tbl) do
			if type(v) == "table" then
				collectKey(v, targetKey, out, depth + 1)
			end
		end
	end

	local function parseMRLIR(item)
		if type(item) ~= "table" then return nil end
		local cols = item.flexColumns
		if type(cols) ~= "table" then return nil end
		local title = ""
		if cols[1] and cols[1].musicResponsiveListItemFlexColumnRenderer and cols[1].musicResponsiveListItemFlexColumnRenderer.text then
			title = runsText(cols[1].musicResponsiveListItemFlexColumnRenderer.text.runs)
		end
		local sub = ""
		if cols[2] and cols[2].musicResponsiveListItemFlexColumnRenderer and cols[2].musicResponsiveListItemFlexColumnRenderer.text then
			sub = runsText(cols[2].musicResponsiveListItemFlexColumnRenderer.text.runs)
		end
		local videoId = item.playlistItemData and item.playlistItemData.videoId
		local browseId = item.navigationEndpoint and item.navigationEndpoint.browseEndpoint and item.navigationEndpoint.browseEndpoint.browseId
		if not videoId and item.overlay then
			local ov = item.overlay.musicItemThumbnailOverlayRenderer
			local pe = ov and ov.content and ov.content.musicPlayButtonRenderer and ov.content.musicPlayButtonRenderer.playNavigationEndpoint
			videoId = pe and pe.watchEndpoint and pe.watchEndpoint.videoId
		end
		if not videoId and cols[1] then
			local r1 = cols[1].musicResponsiveListItemFlexColumnRenderer
			local runs = r1 and r1.text and r1.text.runs
			local ep = runs and runs[1] and runs[1].navigationEndpoint
			videoId = ep and ep.watchEndpoint and ep.watchEndpoint.videoId
			if not browseId then
				browseId = ep and ep.browseEndpoint and ep.browseEndpoint.browseId
			end
		end
		local duration = ""
		if item.fixedColumns and item.fixedColumns[1] and item.fixedColumns[1].musicResponsiveListItemFixedColumnRenderer then
			local fc = item.fixedColumns[1].musicResponsiveListItemFixedColumnRenderer
			if fc.text and fc.text.runs then duration = runsText(fc.text.runs) end
		end
		local thumbs = item.thumbnail and item.thumbnail.musicThumbnailRenderer and item.thumbnail.musicThumbnailRenderer.thumbnail and item.thumbnail.musicThumbnailRenderer.thumbnail.thumbnails
		local thumbUrl = type(thumbs) == "table" and thumbs[#thumbs] and thumbs[#thumbs].url or nil
		local artist = sub:match("^([^•]+)") or sub
		artist = artist:gsub("^%s+", ""):gsub("%s+$", "")
		if title == "" and not videoId and not browseId then return nil end
		return {
			title = title ~= "" and title or "Unknown",
			artist = artist ~= "" and artist or "YouTube Music",
			subtitle = sub,
			duration = duration,
			videoId = videoId,
			browseId = browseId,
			thumbUrl = thumbUrl,
			setVideoId = item.playlistItemData and item.playlistItemData.playlistSetVideoId,
		}
	end

	local function parseTwoRow(item)
		if type(item) ~= "table" then return nil end
		local title = item.title and runsText(item.title.runs) or ""
		local sub = item.subtitle and runsText(item.subtitle.runs) or ""
		local nav = item.navigationEndpoint or {}
		local videoId = nav.watchEndpoint and nav.watchEndpoint.videoId
		local playlistId = nav.watchPlaylistEndpoint and nav.watchPlaylistEndpoint.playlistId
		local browseId = nav.browseEndpoint and nav.browseEndpoint.browseId
		if title == "" then return nil end
		return {
			title = title,
			artist = sub ~= "" and sub or "YouTube Music",
			subtitle = sub,
			duration = "",
			videoId = videoId,
			browseId = browseId or (playlistId and ("VL" .. playlistId)),
		}
	end

	local SEARCH_PARAMS = {
		All = nil,
		Songs = "EgWKAQIIAWoKEAMQBBAJEAoQBQ%3D%3D",
		Videos = "EgWKAQIQAWoKEAMQBBAJEAoQBQ%3D%3D",
		Albums = "EgWKAQIYAWoKEAMQBBAJEAoQBQ%3D%3D",
		Artists = "EgWKAQIgAWoKEAMQBBAJEAoQBQ%3D%3D",
		Playlists = "EgWKAQIoAWoKEAMQBBAJEAoQBQ%3D%3D",
	}

	function YM.search(query, filter)
		if type(query) ~= "string" or query:match("^%s*$") then
			return nil, "Enter a search query"
		end
		local body = { query = query }
		local p = SEARCH_PARAMS[filter or YM.Settings.SearchFilter or "Songs"]
		if p then body.params = p end
		local data, err = ymCall("search", body, false)
		if not data then return nil, err end
		local rawItems, results = {}, {}
		collectKey(data, "musicResponsiveListItemRenderer", rawItems)
		for _, item in ipairs(rawItems) do
			local parsed = parseMRLIR(item)
			if parsed then table.insert(results, parsed) end
			if #results >= 25 then break end
		end
		return results, nil
	end

	function YM.get_search_suggestions(query)
		if type(query) ~= "string" or query:match("^%s*$") then return {}, nil end
		local data, err = ymCall("music/get_search_suggestions", { input = query }, false)
		if not data then return nil, err end
		local raw, out = {}, {}
		collectKey(data, "searchSuggestionRenderer", raw)
		for _, r in ipairs(raw) do
			if r.suggestion and r.suggestion.runs then
				table.insert(out, runsText(r.suggestion.runs))
			end
		end
		return out, nil
	end

	function YM.get_watch_playlist(videoId, playlistId)
		if not videoId and not playlistId then return nil, "Missing videoId or playlistId" end
		local body = { enablePersistentPlaylistPanel = true, isAudioOnly = true }
		if videoId then body.videoId = videoId end
		if playlistId then
			body.playlistId = playlistId
		elseif videoId then
			body.playlistId = "RDAMVM" .. videoId
		end
		local data, err = ymCall("next", body, false)
		if not data then return nil, err end
		local tracks, rawItems = {}, {}
		collectKey(data, "playlistPanelVideoRenderer", rawItems)
		for _, r in ipairs(rawItems) do
			local title = r.title and runsText(r.title.runs) or "Unknown"
			local artist = r.shortBylineText and runsText(r.shortBylineText.runs) or "YouTube Music"
			local dur = r.lengthText and runsText(r.lengthText.runs) or ""
			if r.videoId then
				table.insert(tracks, {
					title = title,
					artist = artist:match("^([^•]+)") or artist,
					duration = dur,
					videoId = r.videoId,
				})
			end
		end
		local tabs, lyricsBrowseId = {}, nil
		collectKey(data, "tabRenderer", tabs)
		for _, t in ipairs(tabs) do
			local ep = t.endpoint and t.endpoint.browseEndpoint
			local cfg = ep and ep.browseEndpointContextSupportedConfigs and ep.browseEndpointContextSupportedConfigs.browseEndpointContextMusicConfig
			if cfg and cfg.pageType == "MUSIC_PAGE_TYPE_TRACK_LYRICS" then
				lyricsBrowseId = ep.browseId
				break
			end
		end
		return { tracks = tracks, lyricsBrowseId = lyricsBrowseId }, nil
	end

	function YM.get_lyrics(videoId)
		local wp, err = YM.get_watch_playlist(videoId)
		if not wp then return nil, err end
		if not wp.lyricsBrowseId then return nil, "Lyrics unavailable for this track" end
		local data, bErr = ymCall("browse", {
			browseId = wp.lyricsBrowseId,
			context = {
				client = {
					clientName = "ANDROID_MUSIC",
					clientVersion = "6.42.52",
					androidSdkVersion = 33,
					hl = "en",
					gl = YM.Settings.Country or "US",
				},
				user = { lockedSafetyMode = false },
			},
		}, false)
		if data then
			local timed = {}
			collectKey(data, "timedLyricsData", timed)
			if type(timed[1]) == "table" and #timed[1] > 0 then
				local lines = {}
				local hasTs = true
				for _, entry in ipairs(timed[1]) do
					if type(entry) == "table" and entry.lyricLine then
						local cue = entry.cueRange
						if not (cue and cue.startTimeMilliseconds) then hasTs = false end
						table.insert(lines, {
							text = tostring(entry.lyricLine),
							startMs = cue and tonumber(cue.startTimeMilliseconds) or 0,
							endMs = cue and tonumber(cue.endTimeMilliseconds) or 0,
						})
					end
				end
				local srcTbl = {}
				collectKey(data, "sourceMessage", srcTbl)
				local src = tostring(srcTbl[1] or "YouTube Music"):gsub("^Source:%s*", "")
				if #lines > 0 then
					return { lines = lines, source = src, hasTimestamps = hasTs }, nil
				end
			end
		end
		local webData, wErr = ymCall("browse", { browseId = wp.lyricsBrowseId }, false)
		if not webData then return nil, wErr or bErr end
		local shelves = {}
		collectKey(webData, "musicDescriptionShelfRenderer", shelves)
		if shelves[1] then
			local lyr = shelves[1].description and runsText(shelves[1].description.runs) or ""
			local src = (shelves[1].footer and runsText(shelves[1].footer.runs) or ""):gsub("^Source:%s*", "")
			if lyr ~= "" then
				local lines = {}
				for ln in (lyr .. "\n"):gmatch("([^\n]*)\n") do
					table.insert(lines, { text = ln, startMs = 0, endMs = 0 })
				end
				return { lines = lines, lyrics = lyr, source = src, hasTimestamps = false }, nil
			end
		end
		return nil, "No lyrics found"
	end

	function YM.browse(browseId)
		if type(browseId) ~= "string" or browseId == "" then return nil, "Missing browseId" end
		local data, err = ymCall("browse", { browseId = browseId }, false)
		if not data then return nil, err end
		local results, rawM, rawT = {}, {}, {}
		collectKey(data, "musicResponsiveListItemRenderer", rawM)
		for _, item in ipairs(rawM) do
			local parsed = parseMRLIR(item)
			if parsed then table.insert(results, parsed) end
			if #results >= 35 then break end
		end
		if #results == 0 then
			collectKey(data, "musicTwoRowItemRenderer", rawT)
			for _, item in ipairs(rawT) do
				local parsed = parseTwoRow(item)
				if parsed then table.insert(results, parsed) end
				if #results >= 35 then break end
			end
		end
		return results, nil
	end

	function YM.get_playlist(playlistId)
		local id = tostring(playlistId or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if id == "" then return nil, "Enter a playlist ID" end
		if not id:match("^VL") then id = "VL" .. id end
		return YM.browse(id)
	end

	function YM.get_charts()
		return YM.browse("FEmusic_charts")
	end

	function YM.get_home()
		return YM.browse("FEmusic_home")
	end

	function YM.get_liked_songs()
		local data, err = ymCall("browse", { browseId = "FEmusic_liked_videos" }, true)
		if not data then return nil, err end
		local results, rawM = {}, {}
		collectKey(data, "musicResponsiveListItemRenderer", rawM)
		for _, item in ipairs(rawM) do
			local parsed = parseMRLIR(item)
			if parsed then table.insert(results, parsed) end
			if #results >= 35 then break end
		end
		return results, nil
	end

	function YM.get_library_playlists()
		local data, err = ymCall("browse", { browseId = "FEmusic_liked_playlists" }, true)
		if not data then return nil, err end
		local results, rawT = {}, {}
		collectKey(data, "musicTwoRowItemRenderer", rawT)
		for _, item in ipairs(rawT) do
			local parsed = parseTwoRow(item)
			if parsed then table.insert(results, parsed) end
		end
		return results, nil
	end

	function YM.get_history()
		local data, err = ymCall("browse", { browseId = "FEmusic_history" }, true)
		if not data then return nil, err end
		local results, rawM = {}, {}
		collectKey(data, "musicResponsiveListItemRenderer", rawM)
		for _, item in ipairs(rawM) do
			local parsed = parseMRLIR(item)
			if parsed then table.insert(results, parsed) end
			if #results >= 35 then break end
		end
		return results, nil
	end

	function YM.create_playlist(title, description)
		if type(title) ~= "string" or title == "" then return nil, "Enter a playlist title" end
		local data, err = ymCall("playlist/create", {
			title = title,
			description = description or "",
			privacyStatus = "PRIVATE",
		}, true)
		if not data then return nil, err end
		return data.playlistId, nil
	end

	function YM.rate_song(videoId, rating)
		if not videoId then return nil, "No track selected" end
		local ep = rating == "LIKE" and "like/like" or (rating == "DISLIKE" and "like/dislike" or "like/removelike")
		return ymCall(ep, { target = { videoId = videoId } }, true)
	end

	local function trackLabel(t)
		if not t then return "None" end
		local lbl = string.format("%s - %s", tostring(t.title or "?"), tostring(t.artist or "?"))
		if t.duration and t.duration ~= "" then lbl = lbl .. " [" .. t.duration .. "]" end
		return lbl
	end

	local function ensureSound()
		if YM.sound and YM.sound.Parent then return YM.sound end
		local s = Instance.new("Sound")
		s.Name = "FruitgeraeroyamsYTMusicSound"
		s.Volume = (YM.Settings.Volume or 80) / 100
		s.Looped = YM.Settings.LoopMode == "Track"
		s.Parent = SoundService
		table.insert(YM.conns, s.Ended:Connect(function()
			if not Library.Unloaded and YM.isPlaying and YM.Settings.LoopMode ~= "Track" then
				task.spawn(YM.nextTrack)
			end
		end))
		YM.sound = s
		return s
	end

	local function resolveAudioAsset(track)
		if not track then return nil, "No track" end
		if track.assetId and tostring(track.assetId) ~= "" then
			return tostring(track.assetId), nil
		end
		local vid = track.videoId
		if not vid or vid == "" then return nil, "No videoId" end
		if not (getcustomasset and writefile and isfile) then
			return nil, "Executor missing getcustomasset/writefile"
		end
		for _, ext in ipairs({".mp3", ".m4a", ".ogg", ".webm"}) do
			local cachePath = YM.cacheDir .. "/" .. vid .. ext
			if isfile(cachePath) then
				local ok, asset = pcall(getcustomasset, cachePath)
				if ok and asset then return asset, nil end
			end
		end
		local proxy = tostring(YM.Settings.ProxyUrl or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if proxy == "" then
			proxy = "http://127.0.0.1:8765/audio?id={id}"
		end
		local bytes, dlErr
		if proxy:find("{id}", 1, true) then
			bytes, dlErr = ymHttp({ Url = proxy:gsub("{id}", vid), Method = "GET" })
		elseif proxy:find("cobalt", 1, true) or proxy:find(":9000", 1, true) then
			local resBody, pErr = ymHttp({
				Url = proxy,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json", ["Accept"] = "application/json" },
				Body = HttpService:JSONEncode({
					url = "https://music.youtube.com/watch?v=" .. vid,
					downloadMode = "audio",
					audioFormat = "mp3",
				}),
			})
			if resBody then
				local ok, j = pcall(function() return HttpService:JSONDecode(resBody) end)
				if ok and type(j) == "table" and j.url then
					bytes, dlErr = ymHttp({ Url = j.url, Method = "GET" })
				else
					dlErr = "Invalid Cobalt response"
				end
			else
				dlErr = pErr
			end
		else
			local sep = proxy:find("?", 1, true) and "&" or "?"
			bytes, dlErr = ymHttp({ Url = proxy .. sep .. "id=" .. vid, Method = "GET" })
		end
		if not bytes or #bytes < 256 then
			return nil, dlErr or "Failed to fetch audio bytes"
		end
		local cachePath = YM.cacheDir .. "/" .. vid .. ".mp3"
		pcall(function()
			if makefolder then
				if not isfolder("Fruitgeraeroyams") then makefolder("Fruitgeraeroyams") end
				if not isfolder(YM.cacheDir) then makefolder(YM.cacheDir) end
			end
			writefile(cachePath, bytes)
		end)
		local ok, asset = pcall(getcustomasset, cachePath)
		if ok and asset then return asset, nil end
		return nil, "getcustomasset failed"
	end

	local CHROME_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
	local VISIONOS_UA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"

	local decodeM4AToWav
	do
		local SF_HUFF_STR = "18:3ffe8;18:3ffe6;18:3ffe7;18:3ffe5;19:7fff5;19:7fff1;19:7ffed;19:7fff6;19:7ffee;19:7ffef;19:7fff0;19:7fffc;19:7fffd;19:7ffff;19:7fffe;19:7fff7;19:7fff8;19:7fffb;19:7fff9;18:3ffe4;19:7fffa;18:3ffe3;17:1ffef;17:1fff0;16:fff5;17:1ffee;16:fff2;16:fff3;16:fff4;16:fff1;15:7ff6;15:7ff7;14:3ff9;14:3ff5;14:3ff7;14:3ff3;14:3ff6;14:3ff2;13:1ff7;13:1ff5;12:ff9;12:ff7;12:ff6;11:7f9;12:ff4;11:7f8;10:3f9;10:3f7;10:3f5;9:1f8;9:1f7;8:fa;8:f8;8:f6;7:79;6:3a;6:38;5:1a;4:b;3:4;1:0;4:a;4:c;5:1b;6:39;6:3b;7:78;7:7a;8:f7;8:f9;9:1f6;9:1f9;10:3f4;10:3f6;10:3f8;11:7f5;11:7f4;11:7f6;11:7f7;12:ff5;12:ff8;13:1ff4;13:1ff6;13:1ff8;14:3ff8;14:3ff4;16:fff0;15:7ff4;16:fff6;15:7ff5;18:3ffe2;19:7ffd9;19:7ffda;19:7ffdb;19:7ffdc;19:7ffdd;19:7ffde;19:7ffd8;19:7ffd2;19:7ffd3;19:7ffd4;19:7ffd5;19:7ffd6;19:7fff2;19:7ffdf;19:7ffe7;19:7ffe8;19:7ffe9;19:7ffea;19:7ffeb;19:7ffe6;19:7ffe0;19:7ffe1;19:7ffe2;19:7ffe3;19:7ffe4;19:7ffe5;19:7ffd7;19:7ffec;19:7fff4;19:7fff3"
		local SPEC_HUFF_STRS = {
			"11:7f8;9:1f1;11:7fd;10:3f5;7:68;10:3f0;11:7f7;9:1ec;11:7f5;10:3f1;7:72;10:3f4;7:74;5:11;7:76;9:1eb;7:6c;10:3f6;11:7fc;9:1e1;11:7f1;9:1f0;7:61;9:1f6;11:7f2;9:1ea;11:7fb;9:1f2;7:69;9:1ed;7:77;5:17;7:6f;9:1e6;7:64;9:1e5;7:67;5:15;7:62;5:12;1:0;5:14;7:65;5:16;7:6d;9:1e9;7:63;9:1e4;7:6b;5:13;7:71;9:1e3;7:70;9:1f3;11:7fe;9:1e7;11:7f3;9:1ef;7:60;9:1ee;11:7f0;9:1e2;11:7fa;10:3f3;7:6a;9:1e8;7:75;5:10;7:73;9:1f4;7:6e;10:3f7;11:7f6;9:1e0;11:7f9;10:3f2;7:66;9:1f5;11:7ff;9:1f7;11:7f4",
			"9:1f3;7:6f;9:1fd;8:eb;6:23;8:ea;9:1f7;8:e8;9:1fa;8:f2;6:2d;7:70;6:20;5:6;6:2b;7:6e;6:28;8:e9;9:1f9;7:66;8:f8;8:e7;6:1b;8:f1;9:1f4;7:6b;9:1f5;8:ec;6:2a;7:6c;6:2c;5:a;6:27;7:67;6:1a;8:f5;6:24;5:8;6:1f;5:9;3:0;5:7;6:1d;5:b;6:30;8:ef;6:1c;7:64;6:1e;5:c;6:29;8:f3;6:2f;8:f0;9:1fc;7:71;9:1f2;8:f4;6:21;8:e6;8:f7;7:68;9:1f8;8:ee;6:22;7:65;6:31;4:2;6:26;8:ed;6:25;7:6a;9:1fb;7:72;9:1fe;7:69;6:2e;8:f6;9:1ff;7:6d;9:1f6",
			"1:0;4:9;8:ef;4:b;5:19;8:f0;9:1eb;9:1e6;10:3f2;4:a;6:35;9:1ef;6:34;6:37;9:1e9;9:1ed;9:1e7;10:3f3;9:1ee;10:3ed;13:1ffa;9:1ec;9:1f2;11:7f9;11:7f8;10:3f8;12:ff8;4:8;6:38;10:3f6;6:36;7:75;10:3f1;10:3eb;10:3ec;12:ff4;5:18;7:76;11:7f4;6:39;7:74;10:3ef;9:1f3;9:1f4;11:7f6;9:1e8;10:3ea;13:1ffc;8:f2;9:1f1;12:ffb;10:3f5;11:7f3;12:ffc;8:ee;10:3f7;15:7ffe;9:1f0;11:7f5;15:7ffd;13:1ffb;14:3ffa;16:ffff;8:f1;10:3f0;14:3ffc;9:1ea;10:3ee;14:3ffb;12:ff6;12:ffa;15:7ffc;11:7f2;12:ff5;16:fffe;10:3f4;11:7f7;15:7ffb;12:ff7;12:ff9;15:7ffa",
			"4:7;5:16;8:f6;5:18;4:8;8:ef;9:1ef;8:f3;11:7f8;5:19;5:17;8:ed;5:15;4:1;8:e2;8:f0;7:70;10:3f0;9:1ee;8:f1;11:7fa;8:ee;8:e4;10:3f2;11:7f6;10:3ef;11:7fd;4:5;5:14;8:f2;4:9;4:4;8:e5;8:f4;8:e8;10:3f4;4:6;4:2;8:e7;4:3;4:0;7:6b;8:e3;7:69;9:1f3;8:eb;8:e6;10:3f6;7:6e;7:6a;9:1f4;10:3ec;9:1f0;10:3f9;8:f5;8:ec;11:7fb;8:ea;7:6f;10:3f7;11:7f9;10:3f3;12:fff;8:e9;7:6d;10:3f8;7:6c;7:68;9:1f5;10:3ee;9:1f2;11:7f4;11:7f7;10:3f1;12:ffe;10:3ed;9:1f1;11:7f5;11:7fe;10:3f5;11:7fc",
			"13:1fff;12:ff7;11:7f4;11:7e8;10:3f1;11:7ee;11:7f9;12:ff8;13:1ffd;12:ffd;11:7f1;10:3e8;9:1e8;8:f0;9:1ec;10:3ee;11:7f2;12:ffa;12:ff4;10:3ef;9:1f2;8:e8;7:70;8:ec;9:1f0;10:3ea;11:7f3;11:7eb;9:1eb;8:ea;5:1a;4:8;5:19;8:ee;9:1ef;11:7ed;10:3f0;8:f2;7:73;4:b;1:0;4:a;7:71;8:f3;11:7e9;11:7ef;9:1ee;8:ef;5:18;4:9;5:1b;8:eb;9:1e9;11:7ec;11:7f6;10:3eb;9:1f3;8:ed;7:72;8:e9;9:1f1;10:3ed;11:7f7;12:ff6;11:7f0;10:3e9;9:1ed;8:f1;9:1ea;10:3ec;11:7f8;12:ff9;13:1ffc;12:ffc;12:ff5;11:7ea;10:3f3;10:3f2;11:7f5;12:ffb;13:1ffe",
			"11:7fe;10:3fd;9:1f1;9:1eb;9:1f4;9:1ea;9:1f0;10:3fc;11:7fd;10:3f6;9:1e5;8:ea;7:6c;7:71;7:68;8:f0;9:1e6;10:3f7;9:1f3;8:ef;6:32;6:27;6:28;6:26;6:31;8:eb;9:1f7;9:1e8;7:6f;6:2e;4:8;4:4;4:6;6:29;7:6b;9:1ee;9:1ef;7:72;6:2d;4:2;4:0;4:3;6:2f;7:73;9:1fa;9:1e7;7:6e;6:2b;4:7;4:1;4:5;6:2c;7:6d;9:1ec;9:1f9;8:ee;6:30;6:24;6:2a;6:25;6:33;8:ec;9:1f2;10:3f8;9:1e4;8:ed;7:6a;7:70;7:69;7:74;8:f1;10:3fa;11:7ff;10:3f9;9:1f6;9:1ed;9:1f8;9:1e9;9:1f5;10:3fb;11:7fc",
			"1:0;3:5;6:37;7:74;8:f2;9:1eb;10:3ed;11:7f7;3:4;4:c;6:35;7:71;8:ec;8:ee;9:1ee;9:1f5;6:36;6:34;7:72;8:ea;8:f1;9:1e9;9:1f3;10:3f5;7:73;7:70;8:eb;8:f0;9:1f1;9:1f0;10:3ec;10:3fa;8:f3;8:ed;9:1e8;9:1ef;10:3ef;10:3f1;10:3f9;11:7fb;9:1ed;8:ef;9:1ea;9:1f2;10:3f3;10:3f8;11:7f9;11:7fc;10:3ee;9:1ec;9:1f4;10:3f4;10:3f7;11:7f8;12:ffd;12:ffe;11:7f6;10:3f0;10:3f2;10:3f6;11:7fa;11:7fd;12:ffc;12:fff",
			"5:e;4:5;5:10;6:30;7:6f;8:f1;9:1fa;10:3fe;4:3;3:0;4:4;5:12;6:2c;7:6a;7:75;8:f8;5:f;4:2;4:6;5:14;6:2e;7:69;7:72;8:f5;6:2f;5:11;5:13;6:2a;6:32;7:6c;8:ec;8:fa;7:71;6:2b;6:2d;6:31;7:6d;7:70;8:f2;9:1f9;8:ef;7:68;6:33;7:6b;7:6e;8:ee;8:f9;10:3fc;9:1f8;7:74;7:73;8:ed;8:f0;8:f6;9:1f6;9:1fd;10:3fd;8:f3;8:f4;8:f7;9:1f7;9:1fb;9:1fc;10:3ff",
			"1:0;3:5;6:37;8:e7;9:1de;10:3ce;10:3d9;11:7c8;11:7cd;12:fc8;12:fdd;13:1fe4;13:1fec;3:4;4:c;6:35;7:72;8:ea;8:ed;9:1e2;10:3d1;10:3d3;10:3e0;11:7d8;12:fcf;12:fd5;6:36;6:34;7:71;8:e8;8:ec;9:1e1;10:3cf;10:3dd;10:3db;11:7d0;12:fc7;12:fd4;12:fe4;8:e6;7:70;8:e9;9:1dd;9:1e3;10:3d2;10:3dc;11:7cc;11:7ca;11:7de;12:fd8;12:fea;13:1fdb;9:1df;8:eb;9:1dc;9:1e6;10:3d5;10:3de;11:7cb;11:7dd;11:7dc;12:fcd;12:fe2;12:fe7;13:1fe1;10:3d0;9:1e0;9:1e4;10:3d6;11:7c5;11:7d1;11:7db;12:fd2;11:7e0;12:fd9;12:feb;13:1fe3;13:1fe9;11:7c4;9:1e5;10:3d7;11:7c6;11:7cf;11:7da;12:fcb;12:fda;12:fe3;12:fe9;13:1fe6;13:1ff3;13:1ff7;11:7d3;10:3d8;10:3e1;11:7d4;11:7d9;12:fd3;12:fde;13:1fdd;13:1fd9;13:1fe2;13:1fea;13:1ff1;13:1ff6;11:7d2;10:3d4;10:3da;11:7c7;11:7d7;11:7e2;12:fce;12:fdb;13:1fd8;13:1fee;14:3ff0;13:1ff4;14:3ff2;11:7e1;10:3df;11:7c9;11:7d6;12:fca;12:fd0;12:fe5;12:fe6;13:1feb;13:1fef;14:3ff3;14:3ff4;14:3ff5;12:fe0;11:7ce;11:7d5;12:fc6;12:fd1;12:fe1;13:1fe0;13:1fe8;13:1ff0;14:3ff1;14:3ff8;14:3ff6;15:7ffc;12:fe8;11:7df;12:fc9;12:fd7;12:fdc;13:1fdc;13:1fdf;13:1fed;13:1ff5;14:3ff9;14:3ffb;15:7ffd;15:7ffe;13:1fe7;12:fcc;12:fd6;12:fdf;13:1fde;13:1fda;13:1fe5;13:1ff2;14:3ffa;14:3ff7;14:3ffc;14:3ffd;15:7fff",
			"6:22;5:8;6:1d;6:26;7:5f;8:d3;9:1cf;10:3d0;10:3d7;10:3ed;11:7f0;11:7f6;12:ffd;5:7;4:0;4:1;5:9;6:20;7:54;7:60;8:d5;8:dc;9:1d4;10:3cd;10:3de;11:7e7;6:1c;4:2;5:6;5:c;6:1e;6:28;7:5b;8:cd;8:d9;9:1ce;9:1dc;10:3d9;10:3f1;6:25;5:b;5:a;5:d;6:24;7:57;7:61;8:cc;8:dd;9:1cc;9:1de;10:3d3;10:3e7;7:5d;6:21;6:1f;6:23;6:27;7:59;7:64;8:d8;8:df;9:1d2;9:1e2;10:3dd;10:3ee;8:d1;7:55;6:29;7:56;7:58;7:62;8:ce;8:e0;8:e2;9:1da;10:3d4;10:3e3;11:7eb;9:1c9;7:5e;7:5a;7:5c;7:63;8:ca;8:da;9:1c7;9:1ca;9:1e0;10:3db;10:3e8;11:7ec;9:1e3;8:d2;8:cb;8:d0;8:d7;8:db;9:1c6;9:1d5;9:1d8;10:3ca;10:3da;11:7ea;11:7f1;9:1e1;8:d4;8:cf;8:d6;8:de;8:e1;9:1d0;9:1d6;10:3d1;10:3d5;10:3f2;11:7ee;11:7fb;10:3e9;9:1cd;9:1c8;9:1cb;9:1d1;9:1d7;9:1df;10:3cf;10:3e0;10:3ef;11:7e6;11:7f8;12:ffa;10:3eb;9:1dd;9:1d3;9:1d9;9:1db;10:3d2;10:3cc;10:3dc;10:3ea;11:7ed;11:7f3;11:7f9;12:ff9;11:7f2;10:3ce;9:1e4;10:3cb;10:3d8;10:3d6;10:3e2;10:3e5;11:7e8;11:7f4;11:7f5;11:7f7;12:ffb;11:7fa;10:3ec;10:3df;10:3e1;10:3e4;10:3e6;10:3f0;11:7e9;11:7ef;12:ff8;12:ffe;12:ffc;12:fff",
			"4:0;5:6;6:19;7:3d;8:9c;8:c6;9:1a7;10:390;10:3c2;10:3df;11:7e6;11:7f3;12:ffb;11:7ec;12:ffa;12:ffe;10:38e;5:5;4:1;5:8;6:14;7:37;7:42;8:92;8:af;9:191;9:1a5;9:1b5;10:39e;10:3c0;10:3a2;10:3cd;11:7d6;8:ae;6:17;5:7;5:9;6:18;7:39;7:40;8:8e;8:a3;8:b8;9:199;9:1ac;9:1c1;10:3b1;10:396;10:3be;10:3ca;8:9d;7:3c;6:15;6:16;6:1a;7:3b;7:44;8:91;8:a5;8:be;9:196;9:1ae;9:1b9;10:3a1;10:391;10:3a5;10:3d5;8:94;8:9a;7:36;7:38;7:3a;7:41;8:8c;8:9b;8:b0;8:c3;9:19e;9:1ab;9:1bc;10:39f;10:38f;10:3a9;10:3cf;8:93;8:bf;7:3e;7:3f;7:43;7:45;8:9e;8:a7;8:b9;9:194;9:1a2;9:1ba;9:1c3;10:3a6;10:3a7;10:3bb;10:3d4;8:9f;9:1a0;8:8f;8:8d;8:90;8:98;8:a6;8:b6;8:c4;9:19f;9:1af;9:1bf;10:399;10:3bf;10:3b4;10:3c9;10:3e7;8:a8;9:1b6;8:ab;8:a4;8:aa;8:b2;8:c2;8:c5;9:198;9:1a4;9:1b8;10:38c;10:3a4;10:3c4;10:3c6;10:3dd;10:3e8;8:ad;10:3af;9:192;8:bd;8:bc;9:18e;9:197;9:19a;9:1a3;9:1b1;10:38d;10:398;10:3b7;10:3d3;10:3d1;10:3db;11:7dd;8:b4;10:3de;9:1a9;9:19b;9:19c;9:1a1;9:1aa;9:1ad;9:1b3;10:38b;10:3b2;10:3b8;10:3ce;10:3e1;10:3e0;11:7d2;11:7e5;8:b7;11:7e3;9:1bb;9:1a8;9:1a6;9:1b0;9:1b2;9:1b7;10:39b;10:39a;10:3ba;10:3b5;10:3d6;11:7d7;10:3e4;11:7d8;11:7ea;8:ba;11:7e8;10:3a0;9:1bd;9:1b4;10:38a;9:1c4;10:392;10:3aa;10:3b0;10:3bc;10:3d7;11:7d4;11:7dc;11:7db;11:7d5;11:7f0;8:c1;11:7fb;10:3c8;10:3a3;10:395;10:39d;10:3ac;10:3ae;10:3c5;10:3d8;10:3e2;10:3e6;11:7e4;11:7e7;11:7e0;11:7e9;11:7f7;9:190;11:7f2;10:393;9:1be;9:1c0;10:394;10:397;10:3ad;10:3c3;10:3c1;10:3d2;11:7da;11:7d9;11:7df;11:7eb;11:7f4;11:7fa;9:195;11:7f8;10:3bd;10:39c;10:3ab;10:3a8;10:3b3;10:3b9;10:3d0;10:3e3;10:3e5;11:7e2;11:7de;11:7ed;11:7f1;11:7f9;11:7fc;9:193;12:ffd;10:3dc;10:3b6;10:3c7;10:3cc;10:3cb;10:3d9;10:3da;11:7d3;11:7e1;11:7ee;11:7ef;11:7f5;11:7f6;12:ffc;12:fff;9:19d;9:1c2;8:b5;8:a1;8:96;8:97;8:95;8:99;8:a0;8:a2;8:ac;8:a9;8:b1;8:b3;8:bb;8:c0;9:18f;5:4",
		}
		local SWB_1024_48 = {0,4,8,12,16,20,24,28,32,36,40,48,56,64,72,80,88,96,108,120,132,144,160,176,196,216,240,264,292,320,352,384,416,448,480,512,544,576,608,640,672,704,736,768,800,832,864,896,928,1024}
		local SWB_1024_32 = {0,4,8,12,16,20,24,28,32,36,40,48,56,64,72,80,88,96,108,120,132,144,160,176,196,216,240,264,292,320,352,384,416,448,480,512,544,576,608,640,672,704,736,768,800,832,864,896,928,960,992,1024}
		local SWB_1024_24 = {0,4,8,12,16,20,24,28,32,36,40,44,52,60,68,76,84,92,100,108,116,124,136,148,160,172,188,204,220,240,260,284,308,336,364,396,432,468,508,552,600,652,704,768,832,896,960,1024}
		local SWB_128_48 = {0,4,8,12,16,20,28,36,44,56,68,80,96,112,128}
		local SWB_128_24 = {0,4,8,12,16,24,28,36,44,52,64,76,92,108,128}
		local SR_MAP = {96000,88200,64000,48000,44100,32000,24000,22050,16000,12000,11025,8000,7350}

		local tablesReady = false
		local sfTree, specTrees, winTabs, iqTab, twLong, twShort, pow2Quarter

		local function buildHuffTree(str)
			local root = {}
			local idx = 0
			for bStr, cStr in str:gmatch("(%d+):([%da-fA-F]+)") do
				local bits = tonumber(bStr)
				local code = tonumber(cStr, 16)
				local node = root
				for s = bits - 1, 0, -1 do
					local bit = bit32.band(bit32.rshift(code, s), 1)
					if s == 0 then
						node[bit] = idx
					else
						local nxt = node[bit]
						if not nxt then
							nxt = {}
							node[bit] = nxt
						end
						node = nxt
					end
				end
				idx = idx + 1
			end
			return root
		end

		local function besselI0(x)
			local s, t, k = 1, 1, 1
			while t > 1e-12 * s do
				local r = (x * 0.5) / k
				t = t * r * r
				s = s + t
				k = k + 1
			end
			return s
		end

		local function makeKBD(N, alpha)
			local M = N / 2
			local denom = besselI0(math.pi * alpha)
			local w = table.create(M + 1)
			local acc = 0
			for n = 0, M do
				local x = 4 * n / N - 1
				local arg = math.max(0, 1 - x * x)
				acc = acc + besselI0(math.pi * alpha * math.sqrt(arg)) / denom
				w[n + 1] = acc
			end
			local out = table.create(N)
			local tot = w[M + 1]
			for n = 0, M - 1 do
				local v = math.sqrt(w[n + 1] / tot)
				out[n + 1] = v
				out[N - n] = v
			end
			return out
		end

		local function makeSine(N)
			local out = table.create(N)
			for n = 0, N - 1 do
				out[n + 1] = math.sin((n + 0.5) * math.pi / N)
			end
			return out
		end

		local function makeTwiddles(N)
			local N4 = N / 4
			local cs, sn = table.create(N4), table.create(N4)
			for k = 0, N4 - 1 do
				local a = 2 * math.pi * (k + 0.125) / N
				cs[k + 1] = math.cos(a)
				sn[k + 1] = math.sin(a)
			end
			return cs, sn
		end

		local function ensureTables()
			if tablesReady then return end
			tablesReady = true
			sfTree = buildHuffTree(SF_HUFF_STR)
			specTrees = {}
			for i = 1, 11 do
				specTrees[i] = buildHuffTree(SPEC_HUFF_STRS[i])
			end
			winTabs = {
				s2048 = makeSine(2048),
				k2048 = makeKBD(2048, 4),
				s256 = makeSine(256),
				k256 = makeKBD(256, 6),
			}
			iqTab = table.create(8192)
			for i = 0, 8191 do
				iqTab[i + 1] = i ^ (4 / 3)
			end
			pow2Quarter = {}
			for sf = -100, 355 do
				pow2Quarter[sf] = 2 ^ (0.25 * (sf - 100))
			end
			local cL, sL = makeTwiddles(2048)
			local cS, sS = makeTwiddles(256)
			twLong = {cL, sL}
			twShort = {cS, sS}
		end

		local function fftInplace(re, im, n)
			local j = 0
			for i = 1, n - 1 do
				local bit = bit32.rshift(n, 1)
				while bit32.band(j, bit) ~= 0 do
					j = bit32.bxor(j, bit)
					bit = bit32.rshift(bit, 1)
				end
				j = bit32.bxor(j, bit)
				if i < j then
					local ii, jj = i + 1, j + 1
					re[ii], re[jj] = re[jj], re[ii]
					im[ii], im[jj] = im[jj], im[ii]
				end
			end
			local len = 2
			while len <= n do
				local ang = -2 * math.pi / len
				local wlenR, wlenI = math.cos(ang), math.sin(ang)
				local half = len / 2
				for i = 1, n, len do
					local wr, wi = 1, 0
					for k = 0, half - 1 do
						local idx1 = i + k
						local idx2 = idx1 + half
						local ur, ui = re[idx1], im[idx1]
						local vr = re[idx2] * wr - im[idx2] * wi
						local vi = re[idx2] * wi + im[idx2] * wr
						re[idx1] = ur + vr
						im[idx1] = ui + vi
						re[idx2] = ur - vr
						im[idx2] = ui - vi
						local nwr = wr * wlenR - wi * wlenI
						wi = wr * wlenI + wi * wlenR
						wr = nwr
					end
				end
				len = len * 2
			end
		end

		local function imdct(X, isShort)
			local N = isShort and 256 or 2048
			local N2, N4 = N / 2, N / 4
			local tw = isShort and twShort or twLong
			local cs, sn = tw[1], tw[2]
			local re, im = table.create(N4), table.create(N4)
			for k = 0, N4 - 1 do
				local c, s = cs[k + 1], sn[k + 1]
				local xr, xi = X[2 * k + 1], X[N2 - 2 * k]
				re[k + 1] = xr * c + xi * s
				im[k + 1] = xi * c - xr * s
			end
			fftInplace(re, im, N4)
			local out = table.create(N, 0)
			local scale = 2 / N
			for n = 0, N4 - 1 do
				local c, s = cs[n + 1], sn[n + 1]
				local yr = (re[n + 1] * c + im[n + 1] * s) * scale
				local yi = (im[n + 1] * c - re[n + 1] * s) * scale
				out[N4 + 2 * n + 1] = yi
				out[3 * N4 - 2 * n] = -yr
			end
			for n = 0, N4 - 1 do
				out[n + 1] = -out[N2 - n]
				out[3 * N4 + n + 1] = out[3 * N4 - n]
			end
			return out
		end

		local function invQuant(q)
			local aq = math.abs(q)
			local v = aq < 8192 and iqTab[aq + 1] or (aq ^ (4 / 3))
			return q < 0 and -v or v
		end

		local function newBitReader(str, startIdx, endIdx)
			local br = {
				str = str,
				byteIdx = startIdx,
				endIdx = endIdx,
				curByte = string.byte(str, startIdx) or 0,
				bitLeft = 8,
			}
			function br:read(n)
				local v = 0
				while n > 0 do
					if self.bitLeft == 0 then
						self.byteIdx = self.byteIdx + 1
						self.curByte = self.byteIdx <= self.endIdx and (string.byte(self.str, self.byteIdx) or 0) or 0
						self.bitLeft = 8
					end
					local take = n < self.bitLeft and n or self.bitLeft
					local shift = self.bitLeft - take
					local mask = bit32.lshift(1, take) - 1
					v = bit32.bor(bit32.lshift(v, take), bit32.band(bit32.rshift(self.curByte, shift), mask))
					self.bitLeft = shift
					n = n - take
				end
				return v
			end
			function br:readHuff(tree)
				local node = tree
				while type(node) == "table" do
					if self.bitLeft == 0 then
						self.byteIdx = self.byteIdx + 1
						self.curByte = self.byteIdx <= self.endIdx and (string.byte(self.str, self.byteIdx) or 0) or 0
						self.bitLeft = 8
					end
					self.bitLeft = self.bitLeft - 1
					local bit = bit32.band(bit32.rshift(self.curByte, self.bitLeft), 1)
					node = node[bit]
				end
				return node
			end
			return br
		end

		local function decodeHcbTuple(br, cb, outSpec, baseIdx)
			local idx = br:readHuff(specTrees[cb])
			if cb <= 2 then
				outSpec[baseIdx] = invQuant(math.floor(idx / 27) - 1)
				outSpec[baseIdx + 1] = invQuant((math.floor(idx / 9) % 3) - 1)
				outSpec[baseIdx + 2] = invQuant((math.floor(idx / 3) % 3) - 1)
				outSpec[baseIdx + 3] = invQuant((idx % 3) - 1)
			elseif cb <= 4 then
				local v0, v1, v2, v3 = math.floor(idx / 27), math.floor(idx / 9) % 3, math.floor(idx / 3) % 3, idx % 3
				if v0 ~= 0 and br:read(1) == 1 then v0 = -v0 end
				if v1 ~= 0 and br:read(1) == 1 then v1 = -v1 end
				if v2 ~= 0 and br:read(1) == 1 then v2 = -v2 end
				if v3 ~= 0 and br:read(1) == 1 then v3 = -v3 end
				outSpec[baseIdx] = invQuant(v0)
				outSpec[baseIdx + 1] = invQuant(v1)
				outSpec[baseIdx + 2] = invQuant(v2)
				outSpec[baseIdx + 3] = invQuant(v3)
			elseif cb <= 6 then
				outSpec[baseIdx] = invQuant(math.floor(idx / 9) - 4)
				outSpec[baseIdx + 1] = invQuant((idx % 9) - 4)
			elseif cb <= 8 then
				local v0, v1 = math.floor(idx / 8), idx % 8
				if v0 ~= 0 and br:read(1) == 1 then v0 = -v0 end
				if v1 ~= 0 and br:read(1) == 1 then v1 = -v1 end
				outSpec[baseIdx] = invQuant(v0)
				outSpec[baseIdx + 1] = invQuant(v1)
			elseif cb <= 10 then
				local v0, v1 = math.floor(idx / 13), idx % 13
				if v0 ~= 0 and br:read(1) == 1 then v0 = -v0 end
				if v1 ~= 0 and br:read(1) == 1 then v1 = -v1 end
				outSpec[baseIdx] = invQuant(v0)
				outSpec[baseIdx + 1] = invQuant(v1)
			else
				local v0, v1 = math.floor(idx / 17), idx % 17
				local s0 = v0 ~= 0 and br:read(1) or 0
				local s1 = v1 ~= 0 and br:read(1) or 0
				if v0 == 16 then
					local n = 4
					while br:read(1) == 1 do n = n + 1 end
					v0 = bit32.lshift(1, n) + br:read(n)
				end
				if v1 == 16 then
					local n = 4
					while br:read(1) == 1 do n = n + 1 end
					v1 = bit32.lshift(1, n) + br:read(n)
				end
				outSpec[baseIdx] = invQuant(s0 == 1 and -v0 or v0)
				outSpec[baseIdx + 1] = invQuant(s1 == 1 and -v1 or v1)
			end
		end

		local function readIcsInfo(br)
			br:read(1)
			local ws = br:read(2)
			local sh = br:read(1)
			local maxSfb, groups
			if ws == 2 then
				maxSfb = br:read(4)
				local grp = br:read(7)
				groups = {}
				local cur = 1
				for g = 6, 0, -1 do
					if bit32.band(bit32.rshift(grp, g), 1) == 1 then
						cur = cur + 1
					else
						groups[#groups + 1] = cur
						cur = 1
					end
				end
				groups[#groups + 1] = cur
			else
				maxSfb = br:read(6)
				br:read(1)
				groups = {1}
			end
			return ws, sh, maxSfb, groups
		end

		local function readIcs(br, commonWin, ws, sh, maxSfb, groups, swbLong, swbShort)
			local globalGain = br:read(8)
			if not commonWin then
				ws, sh, maxSfb, groups = readIcsInfo(br)
			end
			local numG = #groups
			local sectBits = ws == 2 and 3 or 5
			local sectEsc = bit32.lshift(1, sectBits) - 1
			local sfbCb = table.create(numG)
			for g = 1, numG do
				local row = table.create(maxSfb, 0)
				local k = 1
				while k <= maxSfb do
					local cb = br:read(4)
					local sl = 0
					while true do
						local incr = br:read(sectBits)
						sl = sl + incr
						if incr ~= sectEsc then break end
					end
					for i = k, math.min(k + sl - 1, maxSfb) do
						row[i] = cb
					end
					k = k + sl
				end
				sfbCb[g] = row
			end
			local sf, isPos, noiseE, noisePcm = globalGain, 0, globalGain - 90, true
			local sfVals = table.create(numG)
			for g = 1, numG do
				local row = table.create(maxSfb, 0)
				for sfb = 1, maxSfb do
					local cb = sfbCb[g][sfb]
					if cb == 14 or cb == 15 then
						isPos = isPos + (br:readHuff(sfTree) - 60)
						row[sfb] = isPos
					elseif cb == 13 then
						if noisePcm then
							noisePcm = false
							noiseE = noiseE + (br:read(9) - 256)
						else
							noiseE = noiseE + (br:readHuff(sfTree) - 60)
						end
						row[sfb] = noiseE
					elseif cb ~= 0 then
						sf = sf + (br:readHuff(sfTree) - 60)
						row[sfb] = sf
					end
				end
				sfVals[g] = row
			end
			if br:read(1) == 1 then
				local np = br:read(2) + 1
				br:read(6)
				for _ = 1, np do br:read(9) end
			end
			local tns = nil
			if br:read(1) == 1 then
				tns = {}
				local nfBits = ws == 2 and 1 or 2
				local lenBits = ws == 2 and 4 or 6
				local ordBits = ws == 2 and 3 or 5
				local nw = ws == 2 and 8 or 1
				for w = 1, nw do
					local nf = br:read(nfBits)
					local filts = {}
					if nf > 0 then
						local cres = br:read(1)
						for _ = 1, nf do
							local flen = br:read(lenBits)
							local ord = br:read(ordBits)
							if ord > 0 then
								local dir = br:read(1)
								local comp = br:read(1)
								local cbits = (cres == 1 and 4 or 3) - comp
								local coefs = table.create(ord)
								for c = 1, ord do coefs[c] = br:read(cbits) end
								filts[#filts + 1] = {flen, ord, dir, cres, comp, coefs}
							else
								filts[#filts + 1] = {flen, 0}
							end
						end
					end
					tns[w] = filts
				end
			end
			br:read(1) -- gain_control
			local swb = ws == 2 and swbShort or swbLong
			local spec = table.create(1024, 0)
			local winStart = 0
			for g = 1, numG do
				local glen = groups[g]
				local cbRow = sfbCb[g]
				if ws == 2 then
					for sfb = 1, maxSfb do
						local cb = cbRow[sfb]
						if cb > 0 and cb < 13 then
							local s0, s1 = swb[sfb], swb[sfb + 1]
							local step = cb <= 4 and 4 or 2
							for w = 0, glen - 1 do
								local base = (winStart + w) * 128
								for k = s0, s1 - 1, step do
									decodeHcbTuple(br, cb, spec, base + k + 1)
								end
							end
						end
					end
				else
					for sfb = 1, maxSfb do
						local cb = cbRow[sfb]
						if cb > 0 and cb < 13 then
							local s0, s1 = swb[sfb], swb[sfb + 1]
							local step = cb <= 4 and 4 or 2
							for k = s0, s1 - 1, step do
								decodeHcbTuple(br, cb, spec, k + 1)
							end
						end
					end
				end
				winStart = winStart + glen
			end
			winStart = 0
			for g = 1, numG do
				local glen = groups[g]
				local cbRow, sfRow = sfbCb[g], sfVals[g]
				for sfb = 1, maxSfb do
					local cb = cbRow[sfb]
					if cb > 0 and cb < 13 then
						local sfv = sfRow[sfb]
						local gain = pow2Quarter[sfv] or (2 ^ (0.25 * (sfv - 100)))
						local s0, s1 = swb[sfb], swb[sfb + 1]
						for w = 0, glen - 1 do
							local base = ws == 2 and ((winStart + w) * 128) or 0
							for k = base + s0 + 1, base + s1 do
								spec[k] = spec[k] * gain
							end
						end
					end
				end
				winStart = winStart + glen
			end
			return {
				ws = ws, sh = sh, maxSfb = maxSfb, groups = groups,
				sfbCb = sfbCb, sfVals = sfVals, spec = spec, tns = tns
			}
		end

		local function applyTns(ics, swbLong, swbShort)
			local tns = ics.tns
			if not tns then return end
			local ws = ics.ws
			local swb = ws == 2 and swbShort or swbLong
			local maxBands = ws == 2 and (#swbShort - 1) or (#swbLong - 1)
			local nw = ws == 2 and 8 or 1
			local spec = ics.spec
			for w = 1, nw do
				local base = ws == 2 and ((w - 1) * 128) or 0
				local bottom = math.min(maxBands, ics.maxSfb)
				for _, f in ipairs(tns[w]) do
					local flen, ord = f[1], f[2]
					local top = bottom
					bottom = math.max(0, top - flen)
					if ord > 0 and top > bottom then
						local dir, cres, comp, coefs = f[3], f[4], f[5], f[6]
						local bits = (cres == 1 and 4 or 3) - comp
						local sMask = bit32.lshift(1, bits - 1)
						local rBits = cres == 1 and 4 or 3
						local iqfac = (bit32.lshift(1, rBits - 1) - 0.5) / (math.pi * 0.5)
						local iqfacM = (bit32.lshift(1, rBits - 1) + 0.5) / (math.pi * 0.5)
						local lpc = table.create(ord + 1, 0)
						lpc[1] = 1
						for m = 1, ord do
							local c = coefs[m]
							if bit32.band(c, sMask) ~= 0 then
								c = c - bit32.lshift(sMask, 1)
							end
							local k = math.sin(c / (c >= 0 and iqfac or iqfacM))
							local bArr = {}
							for i = 1, m - 1 do
								bArr[i] = lpc[i + 1] + k * lpc[m - i + 1]
							end
							for i = 1, m - 1 do
								lpc[i + 1] = bArr[i]
							end
							lpc[m + 1] = k
						end
						local s0, s1 = swb[bottom + 1], swb[top + 1]
						local step = dir == 1 and -1 or 1
						local pos = dir == 1 and s1 or (s0 + 1)
						local state = table.create(ord, 0)
						for _ = 1, (s1 - s0) do
							local y = spec[base + pos]
							for i = 1, ord do
								y = y - lpc[i + 1] * state[i]
							end
							spec[base + pos] = y
							for i = ord, 2, -1 do
								state[i] = state[i - 1]
							end
							state[1] = y
							pos = pos + step
						end
					end
				end
			end
		end

		local function parseMp4Frames(m4a)
			local len = #m4a
			local sampleRate, channels = 44100, 2
			local frames = {}
			local stszSizes, stcoOffsets, stscEntries = nil, nil, nil

			local function u32(p)
				return string.unpack(">I4", m4a, p)
			end
			local function parseEsds(p, endP)
				local sub = m4a:sub(p, endP)
				local idx = sub:find("\x05", 1, true)
				if idx and idx + 2 <= #sub then
					local b0, b1 = string.byte(sub, idx + 2, idx + 3)
					if b0 and b1 then
						local srIdx = bit32.bor(bit32.lshift(bit32.band(b0, 7), 1), bit32.rshift(b1, 7))
						local ch = bit32.band(bit32.rshift(b1, 3), 15)
						if SR_MAP[srIdx + 1] then sampleRate = SR_MAP[srIdx + 1] end
						if ch > 0 then channels = ch end
					end
				end
			end
			local function walk(pos, endPos, moofBase, tfhdDefSz)
				while pos + 8 <= endPos do
					local sz = u32(pos)
					local typ = m4a:sub(pos + 4, pos + 7)
					local hdr = 8
					if sz == 1 and pos + 16 <= endPos then
						sz = string.unpack(">I8", m4a, pos + 8)
						hdr = 16
					elseif sz == 0 then
						sz = endPos - pos + 1
					end
					if sz < 8 or pos + sz - 1 > endPos then break end
					local body = pos + hdr
					local boxEnd = pos + sz - 1
					if typ == "moov" or typ == "trak" or typ == "mdia" or typ == "minf" or typ == "stbl" or typ == "traf" then
						walk(body, boxEnd, moofBase, tfhdDefSz)
					elseif typ == "moof" then
						walk(body, boxEnd, pos, tfhdDefSz)
					elseif typ == "mdhd" and body + 20 <= boxEnd then
						local ver = string.byte(m4a, body)
						local tsOff = ver == 1 and (body + 20) or (body + 12)
						if tsOff + 3 <= boxEnd then
							local ts = u32(tsOff)
							if ts >= 8000 and ts <= 96000 then sampleRate = ts end
						end
					elseif typ == "stsd" and body + 16 <= boxEnd then
						local mp4aPos = m4a:find("mp4a", body, true)
						if mp4aPos and mp4aPos < boxEnd then
							local esdsPos = m4a:find("esds", mp4aPos, true)
							if esdsPos and esdsPos + 8 < boxEnd then
								parseEsds(esdsPos + 4, math.min(boxEnd, esdsPos + 64))
							end
						end
					elseif typ == "stsz" and body + 11 <= boxEnd then
						local defSz = u32(body + 4)
						local cnt = u32(body + 8)
						stszSizes = table.create(cnt)
						if defSz > 0 then
							for i = 1, cnt do stszSizes[i] = defSz end
						else
							local p = body + 12
							for i = 1, cnt do
								if p + 3 > boxEnd then break end
								stszSizes[i] = u32(p)
								p = p + 4
							end
						end
					elseif typ == "stco" and body + 7 <= boxEnd then
						local cnt = u32(body + 4)
						stcoOffsets = table.create(cnt)
						local p = body + 8
						for i = 1, cnt do
							if p + 3 > boxEnd then break end
							stcoOffsets[i] = u32(p) + 1
							p = p + 4
						end
					elseif typ == "stsc" and body + 7 <= boxEnd then
						local cnt = u32(body + 4)
						stscEntries = table.create(cnt)
						local p = body + 8
						for i = 1, cnt do
							if p + 11 > boxEnd then break end
							stscEntries[i] = { firstChunk = u32(p), samplesPerChunk = u32(p + 4) }
							p = p + 12
						end
					elseif typ == "tfhd" and body + 7 <= boxEnd then
						local flags = bit32.band(u32(body), 0xFFFFFF)
						local p = body + 8
						if bit32.band(flags, 0x01) ~= 0 then p = p + 8 end
						if bit32.band(flags, 0x02) ~= 0 then p = p + 4 end
						if bit32.band(flags, 0x08) ~= 0 then p = p + 4 end
						if bit32.band(flags, 0x10) ~= 0 and p + 3 <= boxEnd then
							tfhdDefSz = u32(p)
						end
					elseif typ == "trun" and body + 7 <= boxEnd then
						local flags = bit32.band(u32(body), 0xFFFFFF)
						local cnt = u32(body + 4)
						local p = body + 8
						local dataOff = 0
						if bit32.band(flags, 0x01) ~= 0 and p + 3 <= boxEnd then
							dataOff = string.unpack(">i4", m4a, p)
							p = p + 4
						end
						if bit32.band(flags, 0x04) ~= 0 then p = p + 4 end
						local curOff = (moofBase or 1) + dataOff
						local hasDur = bit32.band(flags, 0x100) ~= 0
						local hasSz = bit32.band(flags, 0x200) ~= 0
						local hasFlg = bit32.band(flags, 0x400) ~= 0
						local hasCts = bit32.band(flags, 0x800) ~= 0
						for _ = 1, cnt do
							if hasDur then p = p + 4 end
							local ssz = tfhdDefSz or 0
							if hasSz and p + 3 <= boxEnd then
								ssz = u32(p)
								p = p + 4
							end
							if hasFlg then p = p + 4 end
							if hasCts then p = p + 4 end
							if ssz > 0 and curOff + ssz - 1 <= len then
								frames[#frames + 1] = { curOff, curOff + ssz - 1 }
								curOff = curOff + ssz
							end
						end
					end
					pos = pos + sz
				end
			end
			walk(1, len, nil, 0)
			if #frames == 0 and stszSizes and stcoOffsets and #stszSizes > 0 and #stcoOffsets > 0 then
				local sIdx = 1
				local scIdx = 1
				local spc = (stscEntries and stscEntries[1] and stscEntries[1].samplesPerChunk) or 1
				for cIdx = 1, #stcoOffsets do
					if stscEntries and stscEntries[scIdx + 1] and cIdx >= stscEntries[scIdx + 1].firstChunk then
						scIdx = scIdx + 1
						spc = stscEntries[scIdx].samplesPerChunk
					end
					local off = stcoOffsets[cIdx]
					for _ = 1, spc do
						local ssz = stszSizes[sIdx]
						if not ssz then break end
						if off + ssz - 1 <= len then
							frames[#frames + 1] = { off, off + ssz - 1 }
						end
						off = off + ssz
						sIdx = sIdx + 1
					end
				end
			end
			return frames, sampleRate, channels
		end

		decodeM4AToWav = function(m4a, onProgress)
			ensureTables()
			local frames, sampleRate, _channels = parseMp4Frames(m4a)
			if #frames == 0 then return nil, nil, sampleRate, "No AAC frames in MP4" end
			local swbLong = sampleRate >= 44100 and SWB_1024_48 or (sampleRate >= 32000 and SWB_1024_32 or SWB_1024_24)
			local swbShort = sampleRate >= 32000 and SWB_128_48 or SWB_128_24

			local overlapL, overlapR = table.create(1024, 0), table.create(1024, 0)
			local prevShapeL, prevShapeR = 0, 0

			local function windowAndOla(ics, ov, prevSh)
				local ws, sh = ics.ws, ics.sh
				local out = table.create(1024, 0)
				if ws == 2 then
					local wp = prevSh == 1 and winTabs.k256 or winTabs.s256
					local wc = sh == 1 and winTabs.k256 or winTabs.s256
					local buf = table.create(2048, 0)
					local spec = ics.spec
					for g = 0, 7 do
						local sub = table.create(128)
						local base = g * 128
						for i = 1, 128 do sub[i] = spec[base + i] end
						local td = imdct(sub, true)
						local off = 448 + base
						local wLeft = g == 0 and wp or wc
						for n = 1, 128 do
							buf[off + n] = buf[off + n] + td[n] * wLeft[n]
							buf[off + 128 + n] = buf[off + 128 + n] + td[128 + n] * wc[128 + n]
						end
					end
					for n = 1, 1024 do
						out[n] = ov[n] + buf[n]
						ov[n] = buf[1024 + n]
					end
				else
					local td = imdct(ics.spec, false)
					local wlp = prevSh == 1 and winTabs.k2048 or winTabs.s2048
					local wlc = sh == 1 and winTabs.k2048 or winTabs.s2048
					local wsp = prevSh == 1 and winTabs.k256 or winTabs.s256
					local wsc = sh == 1 and winTabs.k256 or winTabs.s256
					if ws == 3 then
						for n = 1, 448 do out[n] = ov[n] end
						for n = 1, 128 do out[448 + n] = ov[448 + n] + td[448 + n] * wsp[n] end
						for n = 577, 1024 do out[n] = ov[n] + td[n] end
					else
						for n = 1, 1024 do out[n] = ov[n] + td[n] * wlp[n] end
					end
					if ws == 1 then
						for n = 1, 448 do ov[n] = td[1024 + n] end
						for n = 1, 128 do ov[448 + n] = td[1472 + n] * wsc[128 + n] end
						for n = 577, 1024 do ov[n] = 0 end
					else
						for n = 1, 1024 do ov[n] = td[1024 + n] * wlc[1024 + n] end
					end
				end
				return out, sh
			end

			local pcmChunks = table.create(#frames + 1)
			local specFrames = table.create(#frames)
			local packFmt = string.rep("<i2i2", 1024)
			local totalFrames = #frames
			local lastYield = os.clock()
			local lastProg = 0
			for fIdx = 1, totalFrames do
				local fr = frames[fIdx]
				local br = newBitReader(m4a, fr[1], fr[2])
				local L, R
				while true do
					local elem = br:read(3)
					if elem == 7 then break end
					if elem == 6 then
						local cnt = br:read(4)
						if cnt == 15 then cnt = cnt + br:read(8) - 1 end
						for _ = 1, cnt do br:read(8) end
					elseif elem == 0 then
						br:read(4)
						local ics = readIcs(br, false, nil, nil, nil, nil, swbLong, swbShort)
						applyTns(ics, swbLong, swbShort)
						L, prevShapeL = windowAndOla(ics, overlapL, prevShapeL)
						R = L
					elseif elem == 1 then
						br:read(4)
						local cw = br:read(1) == 1
						local msP, msUsed, ws, sh, maxSfb, groups = 0, nil, nil, nil, nil, nil
						if cw then
							ws, sh, maxSfb, groups = readIcsInfo(br)
							msP = br:read(2)
							if msP == 1 then
								msUsed = table.create(#groups)
								for g = 1, #groups do
									local row = table.create(maxSfb)
									for sfb = 1, maxSfb do row[sfb] = br:read(1) end
									msUsed[g] = row
								end
							end
						end
						local ics0 = readIcs(br, cw, ws, sh, maxSfb, groups, swbLong, swbShort)
						local ics1 = readIcs(br, cw, ws, sh, maxSfb, groups, swbLong, swbShort)
						if cw then
							local swb = ics0.ws == 2 and swbShort or swbLong
							local winStart = 0
							for g = 1, #ics0.groups do
								local glen = ics0.groups[g]
								for sfb = 1, ics0.maxSfb do
									local cb0, cb1 = ics0.sfbCb[g][sfb], ics1.sfbCb[g][sfb]
									local s0, s1 = swb[sfb], swb[sfb + 1]
									if cb1 == 14 or cb1 == 15 then
										local dirS = cb1 == 15 and 1 or -1
										if msP == 1 and msUsed[g][sfb] == 1 then dirS = -dirS end
										local scIs = dirS * (0.5 ^ (0.25 * ics1.sfVals[g][sfb]))
										for w = 0, glen - 1 do
											local base = ics0.ws == 2 and ((winStart + w) * 128) or 0
											for k = base + s0 + 1, base + s1 do
												ics1.spec[k] = ics0.spec[k] * scIs
											end
										end
									elseif (msP == 2 or (msP == 1 and msUsed[g][sfb] == 1)) and cb0 ~= 13 and cb1 ~= 13 then
										for w = 0, glen - 1 do
											local base = ics0.ws == 2 and ((winStart + w) * 128) or 0
											for k = base + s0 + 1, base + s1 do
												local l, r = ics0.spec[k], ics1.spec[k]
												ics0.spec[k] = l + r
												ics1.spec[k] = l - r
											end
										end
									end
								end
								winStart = winStart + glen
							end
						end
						applyTns(ics0, swbLong, swbShort)
						applyTns(ics1, swbLong, swbShort)
						local bChars = table.create(64)
						local s0, s1 = ics0.spec, ics1.spec
						for b = 1, 64 do
							local k0 = math.floor(((b - 1) / 64) ^ 1.7 * 512) + 1
							local k1 = math.max(k0, math.floor((b / 64) ^ 1.7 * 512))
							local acc = 0
							for k = k0, k1 do
								local mag = math.abs(s0[k]) + math.abs(s1[k])
								if mag > acc then acc = mag end
							end
							local q = math.clamp(math.floor(math.log(1 + acc * 0.0025) * 48), 0, 255)
							bChars[b] = string.char(q)
						end
						specFrames[fIdx] = table.concat(bChars)
						L, prevShapeL = windowAndOla(ics0, overlapL, prevShapeL)
						R, prevShapeR = windowAndOla(ics1, overlapR, prevShapeR)
						break
					else
						break
					end
				end
				if L and R then
					local flat = table.create(2048)
					local fi = 1
					for n = 1, 1024 do
						local lv = math.clamp(math.floor(L[n] + 0.5), -32768, 32767)
						local rv = math.clamp(math.floor(R[n] + 0.5), -32768, 32767)
						flat[fi] = lv
						flat[fi + 1] = rv
						fi = fi + 2
					end
					pcmChunks[#pcmChunks + 1] = string.pack(packFmt, table.unpack(flat))
				end
				local now = os.clock()
				if now - lastYield >= 0.004 then
					if onProgress and (fIdx - lastProg >= 80 or fIdx == totalFrames) then
						lastProg = fIdx
						onProgress(fIdx, totalFrames)
					end
					task.wait()
					lastYield = os.clock()
				end
			end
			local dataSize = (#pcmChunks) * 4096
			local byteRate = sampleRate * 4
			local hdr = "RIFF"
				.. string.pack("<I4", 36 + dataSize)
				.. "WAVEfmt "
				.. string.pack("<I4I2I2I4I4I2I2", 16, 1, 2, sampleRate, byteRate, 4, 16)
				.. "data"
				.. string.pack("<I4", dataSize)
			return hdr .. table.concat(pcmChunks), specFrames, sampleRate, nil
		end
	end

	local function downloadInChunks(url, contentLen, ua, onProgress)
		local clen = tonumber(contentLen)
		if clen and clen > 0 then
			local chunks = {}
			local pos = 0
			local step = 524288
			while pos < clen do
				local stop = math.min(pos + step - 1, clen - 1)
				local part, err = ymHttp({
					Url = url,
					Method = "GET",
					Headers = {
						["User-Agent"] = ua or VISIONOS_UA,
						["Range"] = "bytes=" .. tostring(pos) .. "-" .. tostring(stop),
					},
				})
				if not part or #part == 0 then
					return nil, err or "Chunk download failed"
				end
				chunks[#chunks + 1] = part
				pos = pos + #part
				if onProgress then onProgress(pos, clen) end
			end
			return table.concat(chunks), nil
		end
		return ymHttp({ Url = url, Method = "GET", Headers = { ["User-Agent"] = ua or VISIONOS_UA } })
	end

	function YM.ensureVisitorData(videoId)
		if type(YM.visitorData) == "string" and YM.visitorData ~= "" then
			return YM.visitorData
		end
		local targetUrl = videoId and ("https://www.youtube.com/watch?v=" .. tostring(videoId)) or (YM.origin .. "/")
		local html = ymHttp({ Url = targetUrl, Method = "GET", Headers = { ["User-Agent"] = CHROME_UA } })
		if not html and videoId then
			html = ymHttp({ Url = YM.origin .. "/", Method = "GET", Headers = { ["User-Agent"] = CHROME_UA } })
		end
		if type(html) == "string" then
			local vis = html:match('"visitorData":"([^"]+)"')
			if vis and vis ~= "" then
				YM.visitorData = vis
			end
			if not YM.baseJs then
				local jsPath = html:match('(/s/player/[^"\']+base%.js)')
				if jsPath then
					local js = ymHttp({ Url = "https://www.youtube.com" .. jsPath, Method = "GET", Headers = { ["User-Agent"] = CHROME_UA } })
					if js then
						YM.baseJs = js
						YM.sigTs = tonumber(js:match("signatureTimestamp[:=](%d+)"))
					end
				end
			end
		end
		return YM.visitorData
	end

	function YM.get_signatureTimestamp()
		if YM.sigTs then return YM.sigTs end
		YM.ensureVisitorData()
		return YM.sigTs
	end

	local function urlDecode(s)
		return (tostring(s or ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16) or 32) end):gsub("+", " "))
	end

	local function parseQueryMap(q)
		local out = {}
		for pair in tostring(q or ""):gmatch("[^&]+") do
			local k, v = pair:match("^([^=]+)=(.*)$")
			if k then out[urlDecode(k)] = urlDecode(v) end
		end
		return out
	end

	local function decipherSig(s, js)
		if type(s) ~= "string" or type(js) ~= "string" then return nil end
		local body = js:match('function%([%w_$]+%){[%w_$]+=[%w_$]+%.split%(""%);(.-);return [%w_$]+%.join%(""%)')
			or js:match('[%w_$]+=function%([%w_$]+%){[%w_$]+=[%w_$]+%.split%(""%);(.-);return [%w_$]+%.join%(""%)')
		if not body then return nil end
		local objName = body:match("([%w_$]+)%.[%w_$]+%(")
		if not objName then return nil end
		local objBody = js:match("var%s+" .. objName:gsub("%$", "%%$") .. "%s*=%s*(%b{})")
		if not objBody then return nil end
		local ops = {}
		for fn, def in objBody:gmatch("([%w_$]+)%s*:%s*function%([^)]*%)%s*(%b{})") do
			if def:find("reverse%(%)", 1, false) then
				ops[fn] = "rev"
			elseif def:find("splice%(", 1, false) then
				ops[fn] = "spl"
			else
				ops[fn] = "swp"
			end
		end
		local chars = {}
		for i = 1, #s do chars[i] = s:sub(i, i) end
		for fn, arg in body:gmatch("[%w_$]+%.([%w_$]+)%([^,]+,(%d+)%)") do
			local op, n = ops[fn], tonumber(arg) or 0
			if op == "rev" then
				local i, j = 1, #chars
				while i < j do
					chars[i], chars[j] = chars[j], chars[i]
					i = i + 1; j = j - 1
				end
			elseif op == "spl" and n > 0 then
				for _ = 1, n do table.remove(chars, 1) end
			elseif op == "swp" then
				local idx = (n % #chars) + 1
				chars[1], chars[idx] = chars[idx], chars[1]
			end
		end
		return table.concat(chars)
	end

	function YM.get_song(videoId)
		local vis = YM.ensureVisitorData(videoId)
		local vBody = {
			context = {
				client = {
					clientName = "VISIONOS",
					clientVersion = "1.02",
					deviceMake = "Apple",
					deviceModel = "RealityDevice17,1",
					hl = "en",
					osName = "visionOS",
					osVersion = "26.5.23O471",
					userAgent = VISIONOS_UA,
					visitorData = vis,
				},
				user = { lockedSafetyMode = false },
			},
			videoId = videoId,
			contentCheckOk = true,
			racyCheckOk = true,
		}
		local vHeaders = {
			["Content-Type"] = "application/json",
			["User-Agent"] = VISIONOS_UA,
			["Origin"] = "https://www.youtube.com",
			["X-YouTube-Client-Name"] = "101",
			["X-YouTube-Client-Version"] = "1.02",
		}
		if vis and vis ~= "" then
			vHeaders["X-Goog-Visitor-Id"] = vis
		end
		local raw, _err = ymHttp({
			Url = "https://www.youtube.com/youtubei/v1/player?prettyPrint=false",
			Method = "POST",
			Headers = vHeaders,
			Body = HttpService:JSONEncode(vBody),
		})
		if raw then
			local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
			if ok and type(data) == "table" and data.streamingData and data.streamingData.adaptiveFormats then
				return data, nil
			end
		end
		local sts = YM.get_signatureTimestamp()
		local body = { videoId = videoId }
		if sts then
			body.playbackContext = { contentPlaybackContext = { signatureTimestamp = sts } }
		end
		return ymCall("player", body, false)
	end

	local origResolveAudio = resolveAudioAsset
	resolveAudioAsset = function(track)
		if not track then return nil, "No track" end
		if track.assetId and tostring(track.assetId) ~= "" then
			return tostring(track.assetId), nil
		end
		local vid = track.videoId
		if not vid or vid == "" then return nil, "No videoId" end
		if not (getcustomasset and writefile and isfile) then
			return nil, "Executor missing getcustomasset/writefile"
		end
		for _, ext in ipairs({".wav", ".mp3", ".ogg"}) do
			local cachePath = YM.cacheDir .. "/" .. vid .. ext
			if isfile(cachePath) then
				local ok, asset = pcall(getcustomasset, cachePath)
				if ok and asset then return asset, nil end
			end
		end
		local proxy = tostring(YM.Settings.ProxyUrl or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if proxy ~= "" and not proxy:find("127.0.0.1:8765", 1, true) then
			local asset, pErr = origResolveAudio(track)
			if asset then return asset, nil end
			local _ = pErr
		end
		local song, songErr = YM.get_song(vid)
		local fmts = song and song.streamingData and song.streamingData.adaptiveFormats
		if type(fmts) == "table" then
			table.sort(fmts, function(a, b)
				local sa = (a.itag == 140 and 3) or (a.itag == 139 and 2) or (type(a.mimeType) == "string" and a.mimeType:find("mp4", 1, true) and 1 or 0)
				local sb = (b.itag == 140 and 3) or (b.itag == 139 and 2) or (type(b.mimeType) == "string" and b.mimeType:find("mp4", 1, true) and 1 or 0)
				return sa > sb
			end)
			local lastDlErr
			for _, f in ipairs(fmts) do
				if type(f.mimeType) == "string" and f.mimeType:find("audio/mp4", 1, true) then
					local streamUrl = f.url
					if not streamUrl and f.signatureCipher and YM.baseJs then
						local q = parseQueryMap(f.signatureCipher)
						local dec = q.s and decipherSig(q.s, YM.baseJs)
						if dec and q.url then
							streamUrl = q.url .. "&" .. (q.sp or "signature") .. "=" .. HttpService:UrlEncode(dec)
						end
					end
					if streamUrl then
						local m4aBytes, dlErr = downloadInChunks(streamUrl, f.contentLength, VISIONOS_UA, function(got, tot)
							if YM.currentTrack == track then
								uiState.statusText = "downloading... " .. tostring(math.floor((got / tot) * 100)) .. "%"
								uiState.refreshUI()
							end
						end)
						if m4aBytes and #m4aBytes > 1024 then
							if YM.currentTrack == track then
								uiState.statusText = "decoding wav..."
								uiState.refreshUI()
							end
							local wavBytes, specFrames, sr, decErr = decodeM4AToWav(m4aBytes, function(curF, totF)
								if YM.currentTrack == track then
									uiState.statusText = "decoding wav... " .. tostring(math.floor((curF / totF) * 100)) .. "%"
									uiState.refreshUI()
								end
							end)
							if wavBytes then
								if specFrames then
									YM.decodedSpectrum[vid] = { frames = specFrames, fps = sr / 1024 }
								end
								local p = YM.cacheDir .. "/" .. vid .. ".wav"
								pcall(function()
									if makefolder then
										if not isfolder("Fruitgeraeroyams") then makefolder("Fruitgeraeroyams") end
										if not isfolder(YM.cacheDir) then makefolder(YM.cacheDir) end
									end
									writefile(p, wavBytes)
								end)
								local ok, ca = pcall(getcustomasset, p)
								if ok and ca then return ca, nil end
							else
								lastDlErr = decErr
							end
						else
							lastDlErr = dlErr
						end
					end
				end
			end
			if lastDlErr then songErr = lastDlErr end
		elseif song and song.playabilityStatus and song.playabilityStatus.reason then
			songErr = tostring(song.playabilityStatus.reason)
		end
		if proxy:find("127.0.0.1:8765", 1, true) then
			local asset, bErr = origResolveAudio(track)
			if asset then return asset, nil end
			local _ = bErr
		end
		return nil, songErr or "Failed to fetch audio stream"
	end
	resolveThumbAsset = function(track)
		if not (track and track.thumbUrl and getcustomasset and writefile and isfile) then return nil end
		local key = track.videoId or tostring(track.title)
		if uiState.thumbCache[key] then return uiState.thumbCache[key] end
		local path = YM.cacheDir .. "/thumb_" .. key:gsub("[^%w_-]", "") .. ".jpg"
		if not isfile(path) then
			local bytes = ymHttp({ Url = track.thumbUrl, Method = "GET" })
			if not bytes or #bytes < 128 then return nil end
			pcall(function()
				if makefolder then
					if not isfolder("Fruitgeraeroyams") then makefolder("Fruitgeraeroyams") end
					if not isfolder(YM.cacheDir) then makefolder(YM.cacheDir) end
				end
				writefile(path, bytes)
			end)
		end
		local ok, asset = pcall(getcustomasset, path)
		if ok and asset then
			uiState.thumbCache[key] = asset
			return asset
		end
		return nil
	end

	local function effectiveVolume()
		if YM.Settings.Mute then return 0 end
		return (YM.Settings.Volume or 80) / 100
	end

	function YM.playTrack(track)
		if not track then return end
		YM.currentTrack = track
		YM.isPlaying = true
		YM.isPaused = false
		uiState.statusText = "downloading..."
		uiState.refreshUI()
		local s = ensureSound()
		s:Stop()
		local asset, err = resolveAudioAsset(track)
		if YM.currentTrack ~= track then return end
		if asset then
			s.SoundId = asset
			s.Volume = effectiveVolume()
			s.Looped = YM.Settings.LoopMode == "Track"
			s:Play()
			uiState.statusText = "playing"
		else
			local hint = tostring(err)
			uiState.statusText = "error: " .. hint
			Library:Notify({ Title = "YouTube Music", Text = trackLabel(track) .. " (" .. hint .. ")" })
		end
		uiState.refreshUI()
		emitChange("state")
	end

	function YM.togglePause()
		if not YM.sound then return end
		if YM.isPaused then
			YM.isPaused = false
			YM.isPlaying = true
			uiState.statusText = "playing"
			pcall(function() YM.sound:Resume() end)
		elseif YM.isPlaying then
			YM.isPaused = true
			uiState.statusText = "paused"
			pcall(function() YM.sound:Pause() end)
		elseif YM.queue[YM.queueIndex] then
			YM.playTrack(YM.queue[YM.queueIndex])
			return
		end
		uiState.refreshUI()
		emitChange("state")
	end

	function YM.stop()
		YM.isPlaying = false
		YM.isPaused = false
		uiState.statusText = "idle"
		if YM.sound then pcall(function() YM.sound:Stop() end) end
		uiState.refreshUI()
		emitChange("state")
	end

	function YM.nextTrack()
		if #YM.queue == 0 then return end
		if YM.Settings.Shuffle and #YM.queue > 1 then
			YM.queueIndex = math.random(1, #YM.queue)
		elseif YM.queueIndex < #YM.queue then
			YM.queueIndex = YM.queueIndex + 1
		elseif YM.Settings.LoopMode == "Queue" then
			YM.queueIndex = 1
		elseif YM.Settings.AutoRadio and YM.currentTrack and YM.currentTrack.videoId then
			local wp = YM.get_watch_playlist(YM.currentTrack.videoId)
			if wp and wp.tracks and #wp.tracks > 1 then
				for i = 2, math.min(#wp.tracks, 12) do
					table.insert(YM.queue, wp.tracks[i])
				end
				YM.queueIndex = YM.queueIndex + 1
			else
				YM.stop()
				return
			end
		else
			YM.stop()
			return
		end
		uiState.refreshQueue()
		YM.playTrack(YM.queue[YM.queueIndex])
	end

	function YM.prevTrack()
		if #YM.queue == 0 then return end
		YM.queueIndex = math.max(1, YM.queueIndex - 1)
		uiState.refreshQueue()
		YM.playTrack(YM.queue[YM.queueIndex])
	end

	function YM.enqueue(track, playNow)
		if not track then return end
		table.insert(YM.queue, track)
		if playNow or YM.queueIndex == 0 then
			YM.queueIndex = #YM.queue
			uiState.refreshQueue()
			YM.playTrack(track)
		else
			uiState.refreshQueue()
		end
	end

	function YM.destroy()
		YM.stop()
		for _, c in ipairs(YM.conns) do
			pcall(function() c:Disconnect() end)
		end
		table.clear(YM.conns)
		if YM.sound then pcall(function() YM.sound:Destroy() end); YM.sound = nil end
		if YM.hud and YM.hud.gui then pcall(function() YM.hud.gui:Destroy() end); YM.hud = nil end
		if YM.lyricsGui then pcall(function() YM.lyricsGui:Destroy() end); YM.lyricsGui = nil end
	end

	function YM.setVolume(v)
		YM.Settings.Volume = clamp(tonumber(v) or 80, 0, 100)
		if YM.sound then YM.sound.Volume = effectiveVolume() end
	end
	YM.resolveThumb = resolveThumbAsset
	YM.uiState = uiState
end

return Library
