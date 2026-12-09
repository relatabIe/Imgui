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
for _, key in ipairs({ "ScrapbookUI", "ExampleUI" }) do
    local old = env[key]
    if old and old.Unload then pcall(function() old:Unload() end) end
end

local Library = {
    Version       = "4.0.0",
    Folder        = "scrapbook",
    Flags         = {},
    Options       = {},
    Animations    = true,
    Notifications = true,
    Scale         = 1,
    MenuKey       = Enum.KeyCode.RightShift,
    BaseName      = "Graph paper",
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
env.ScrapbookUI = Library

-- theme
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local Theme = {
    Pen      = rgb(229, 56, 59),
    Mark     = rgb(255, 224, 102),
    Paper    = rgb(243, 238, 226),
    Grid     = rgb(226, 218, 200),
    Ink      = rgb(27, 26, 23),
    Muted    = rgb(139, 131, 112),
    Faint    = rgb(176, 168, 150),
    Card     = rgb(255, 255, 255),
    CardAlt  = rgb(238, 246, 255),
    Shadow   = rgb(27, 26, 23),
    Ruled    = rgb(219, 229, 241),
    Tape     = rgb(236, 220, 170),
    Washi1   = rgb(255, 163, 194),
    Washi2   = rgb(159, 216, 255),
    Clip     = rgb(132, 138, 150),
    Stain    = rgb(176, 132, 90),
    NoteInk  = rgb(27, 26, 23),
    Good     = rgb(183, 240, 160),
    Warn     = rgb(255, 192, 120),
    Bad      = rgb(255, 163, 194),
    Info     = rgb(255, 224, 102),
}
Library.Theme = Theme

Library.Notes = {
    rgb(255, 224, 102),
    rgb(255, 163, 194),
    rgb(159, 216, 255),
    rgb(183, 240, 160),
    rgb(255, 192, 120),
    rgb(205, 180, 255),
}

Library.Bases = {
    ["Graph paper"] = {
        Paper = rgb(243, 238, 226), Grid = rgb(226, 218, 200), Ink = rgb(27, 26, 23), Muted = rgb(139, 131, 112),
        Faint = rgb(176, 168, 150), Card = rgb(255, 255, 255), CardAlt = rgb(238, 246, 255), Shadow = rgb(27, 26, 23),
        Ruled = rgb(219, 229, 241),
    },
    Kraft = {
        Paper = rgb(214, 190, 150), Grid = rgb(200, 175, 133), Ink = rgb(36, 28, 20), Muted = rgb(110, 90, 66),
        Faint = rgb(150, 128, 98), Card = rgb(250, 244, 230), CardAlt = rgb(240, 230, 208), Shadow = rgb(36, 28, 20),
        Ruled = rgb(226, 214, 190),
    },
    Chalkboard = {
        Paper = rgb(36, 41, 38), Grid = rgb(45, 51, 47), Ink = rgb(236, 233, 222), Muted = rgb(150, 156, 148),
        Faint = rgb(98, 106, 100), Card = rgb(44, 50, 46), CardAlt = rgb(40, 47, 54), Shadow = rgb(14, 16, 15),
        Ruled = rgb(58, 66, 62),
    },
}

Library.Pens = {
    rgb(229, 56, 59),
    rgb(38, 99, 235),
    rgb(22, 150, 90),
    rgb(124, 58, 237),
    rgb(234, 120, 20),
    rgb(27, 26, 23),
}
Library.Accents = Library.Pens

local function derive()
    Theme.PenSoft = Theme.Card:Lerp(Theme.Pen, 0.2)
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

function Library:SetAccent(color) self:SetTheme({ Pen = color }) end
function Library:SetHighlighter(color) self:SetTheme({ Mark = color }) end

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
        if not ok then warn("[scrapbook] callback error: " .. tostring(err)) end
    end, ...)
end

local Motion = { Fast = 0.12, Base = 0.22, Slow = 0.34 }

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

local wobbleSeed = 0
local function wobble(max)
    wobbleSeed += 1
    local s = math.sin(wobbleSeed * 12.9898 + 4.1414) * 43758.5453
    return ((s - math.floor(s)) * 2 - 1) * max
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
        FontFace = Fonts.Hand, TextSize = Library.TextSize, TextColor3 = Theme.Ink,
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
    return new("UICorner", { CornerRadius = typeof(r) == "UDim" and r or UDim.new(0, r or 4), Parent = inst })
end

local FULL = UDim.new(1, 0)

local function stroke(inst, key, thickness, transparency)
    local s = new("UIStroke", {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Transparency = transparency or 0, Thickness = thickness or 2, Parent = inst,
    })
    paint(s, "Color", key or "Ink")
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

local function line(parent, key, props)
    props.BackgroundColor3 = Theme[key]
    props.Parent = parent
    local f = frame(props)
    paint(f, "BackgroundColor3", key)
    return f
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
local function family(name) return "rbxasset://fonts/families/" .. name .. ".json" end
Fonts = {
    Hand     = Font.new(family("PatrickHand")),
    Marker   = Font.new(family("PermanentMarker")),
    Type     = Font.new(family("SpecialElite")),
    Note     = Font.new(family("Kalam")),
    NoteBold = Font.new(family("Kalam"), Enum.FontWeight.Bold),
    Chunky   = Font.new(family("FredokaOne")),
}
Library.Fonts = Fonts
Library.TextSize = 17
local TS = Library.TextSize

local measured = {}
local function measure(str, size, font, width)
    font = font or Fonts.Hand
    width = width or 1e4
    local key = str .. "|" .. size .. "|" .. font.Family .. "|" .. font.Weight.Name .. "|" .. width
    if measured[key] then return measured[key] end
    local ok, v = pcall(function()
        local p = Instance.new("GetTextBoundsParams")
        p.Text, p.Size, p.Font, p.Width = str, size, font, width
        return TextService:GetTextBoundsAsync(p)
    end)
    if not ok then v = TextService:GetTextSize(str, size, Enum.Font.PatrickHand, Vector2.new(width, 1e4)) end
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

local MainGui = makeGui("scrapbook", 9000)
local TopGui = makeGui("scrapbook.top", 9001)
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

-- paper bits
local function shadowed(parent, props, offset, faceKey)
    offset = offset or 4
    local wrap = frame(props)
    wrap.Parent = parent
    local sh = frame({ Position = UDim2.fromOffset(offset, offset), Size = UDim2.new(1, -offset, 1, -offset), BackgroundColor3 = Theme.Shadow, ZIndex = 1, Parent = wrap })
    paint(sh, "BackgroundColor3", "Shadow")
    local custom = typeof(faceKey) == "Color3"
    local face = frame({ Size = UDim2.new(1, -offset, 1, -offset), BackgroundColor3 = custom and faceKey or Theme[faceKey or "Card"], ZIndex = 2, Parent = wrap })
    if not custom then paint(face, "BackgroundColor3", faceKey or "Card") end
    return wrap, face, sh
end

local STRIPES
do
    local kp = {}
    for i = 0, 12 do
        local v = i % 2 == 0 and 1 or 0.84
        table.insert(kp, ColorSequenceKeypoint.new(i / 12, Color3.new(v, v, v)))
    end
    STRIPES = ColorSequence.new(kp)
end

local TAPES = { "Tape", "Washi1", "Tape", "Washi2" }

local function tape(parent, x, y, w, rot, z, kind)
    kind = kind or TAPES[math.floor((wobble(1) + 1) * 2) % #TAPES + 1]
    local t = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, wobble(10), 0, y), Size = UDim2.fromOffset(w or 64, 18),
        Rotation = rot or wobble(4), BackgroundColor3 = Theme[kind], BackgroundTransparency = 0.2, ZIndex = z or 8, Parent = parent,
    })
    paint(t, "BackgroundColor3", kind)
    if kind ~= "Tape" then new("UIGradient", { Color = STRIPES, Rotation = 35, Parent = t }) end
    return t
end

local function paperclip(parent, pos, rot, z)
    local c = frame({ Position = pos, Size = UDim2.fromOffset(13, 34), Rotation = rot or wobble(10), ZIndex = z or 8, Parent = parent })
    corner(c, FULL)
    stroke(c, "Clip", 2)
    local inner = frame({ Position = UDim2.fromOffset(3, 7), Size = UDim2.fromOffset(7, 23), ZIndex = z or 8, Parent = c })
    corner(inner, FULL)
    stroke(inner, "Clip", 2)
    return c
end

local function marker(swipe)
    local pass = frame({
        Position = UDim2.new(0.05, 0, 0, -4), Size = UDim2.new(0.88, 0, 0, 7), BackgroundColor3 = Theme.Mark,
        BackgroundTransparency = 0.35, Rotation = 1.2, ZIndex = swipe.ZIndex, Parent = swipe,
    })
    paint(pass, "BackgroundColor3", "Mark")
    corner(pass, 3)
    return pass
end

local function penLoop(circle)
    local over = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 3, 0.5, -1), Size = UDim2.new(1, -2, 1, 3),
        Rotation = 7, ZIndex = circle.ZIndex, Parent = circle,
    })
    corner(over, FULL)
    local st = stroke(over, "Pen", 1.5, 0.45)
    return over, st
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

local function popupShell(w, faceKey)
    local wrap = frame({ Size = UDim2.fromOffset(w, 0), ZIndex = 50, Visible = false, ClipsDescendants = true, Parent = TopGui })
    local sh = frame({ Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -5, 1, -5), BackgroundColor3 = Theme.Shadow, ZIndex = 50, Parent = wrap })
    paint(sh, "BackgroundColor3", "Shadow")
    corner(sh, 4)
    local face = frame({
        Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -7, 1, -7), BackgroundColor3 = Theme[faceKey or "Card"],
        ZIndex = 51, ClipsDescendants = true, Parent = wrap,
    })
    paint(face, "BackgroundColor3", faceKey or "Card")
    corner(face, 4)
    stroke(face, "Ink", 2)
    return wrap, face
end
local POP_EXTRA = 7

-- tooltip
local Tip = frame({
    AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = Theme.Info, Visible = false,
    ZIndex = 200, Rotation = -1.5, Parent = TopGui,
})
corner(Tip, 3)
stroke(Tip, "NoteInk", 1.5)
pad(Tip, 8, 4, 8, 4)
local TipText = text({
    AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextSize = 15,
    FontFace = Fonts.Note, TextWrapped = true, TextColor3 = Theme.NoteInk, ZIndex = 201, Parent = Tip,
})
new("UISizeConstraint", { MaxSize = Vector2.new(240, 400), Parent = TipText })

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
            if side then
                local function place()
                    local a = toUnits(TopGui, obj.AbsolutePosition)
                    local s = obj.AbsoluteSize / Library.Scale
                    local tw = Tip.AbsoluteSize.X / Library.Scale
                    local th = Tip.AbsoluteSize.Y / Library.Scale
                    if side == "right" then
                        Tip.Position = UDim2.fromOffset(a.X + s.X + 10, a.Y + s.Y / 2 - th / 2)
                    else
                        Tip.Position = UDim2.fromOffset(a.X + s.X / 2 - tw / 2, a.Y + s.Y + 8)
                    end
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
        f.Rotation += wobble(2.5)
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
        f.Rotation = wobble(2)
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
    local w = size < 13 and 1.75 or 2.25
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

local NOTE_OUT, SH, HEAD, LEFT, RIGHT, GAP, ROW = 80, 6, 78, 36, 24, 22, 28
local NOTE_W, NOTE_H, NOTE_STEP = 78, 36, 44
local TITLE_SIZE, SUB_SIZE = 32, 15
local Search

local function totalScale(w)
    local r = w.Root
    local off = r.Size.X.Offset
    if off <= 0 then return Library.Scale end
    local k = r.AbsoluteSize.X / off
    return k > 0 and k or Library.Scale
end

local function inkButton(parent, icon, size, props)
    props.Parent = parent
    local b = button(props)
    local ic = themedIcon(icon, size or 14, "Muted", b, (props.ZIndex or 1) + 1)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    b.MouseEnter:Connect(function()
        iconColor(ic, Theme.Ink, Motion.Fast)
        tween(ic, { Rotation = 8 }, Motion.Fast)
    end)
    b.MouseLeave:Connect(function()
        iconColor(ic, Theme.Muted, Motion.Fast)
        tween(ic, { Rotation = 0 }, Motion.Fast)
    end)
    return b, ic
end

function Library:CreateWindow(o)
    o = o or {}
    local size = o.Size or Vector2.new(660, 440)
    local w = setmetatable({
        Pages = {}, Title = o.Title or "scrapbook", User = o.User or LocalPlayer.DisplayName,
        Visible = false, MinSize = o.MinSize or Vector2.new(560, 360), _noDrag = {}, _top = 0, _bottom = 0,
    }, Window)
    table.insert(Library.Windows, w)

    local root = new("CanvasGroup", {
        Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -(NOTE_OUT - SH) / 2, 0.5, 0),
        Size = UDim2.fromOffset(size.X + NOTE_OUT + SH, size.Y + SH), BackgroundTransparency = 1, BorderSizePixel = 0,
        Visible = false, Parent = MainGui,
    })
    w.Root = root
    w.Pop = new("UIScale", { Parent = root })

    local shadow = line(root, "Shadow", { Position = UDim2.fromOffset(NOTE_OUT + SH, SH), Size = UDim2.new(1, -NOTE_OUT - SH, 1, -SH) })
    corner(shadow, 7)
    local paper = frame({
        Position = UDim2.fromOffset(NOTE_OUT, 0), Size = UDim2.new(1, -NOTE_OUT - SH, 1, -SH), BackgroundColor3 = Theme.Paper,
        ClipsDescendants = true, ZIndex = 2, Parent = root,
    })
    paint(paper, "BackgroundColor3", "Paper")
    corner(paper, 7)
    stroke(paper, "Ink", 2.5)
    w.Paper = paper

    -- grid
    local grid = frame({ Size = UDim2.fromScale(1, 1), Parent = paper })
    for i = 1, 90 do line(grid, "Grid", { Position = UDim2.fromOffset(i * 18, 0), Size = UDim2.new(0, 1, 1, 0) }) end
    for i = 1, 56 do line(grid, "Grid", { Position = UDim2.fromOffset(0, i * 18), Size = UDim2.new(1, 0, 0, 1) }) end
    local stain = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -46, 1, -18), Size = UDim2.fromOffset(92, 88), Rotation = 14, ZIndex = 2, Parent = paper })
    corner(stain, FULL)
    stroke(stain, "Stain", 4, 0.72)
    local stain2 = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -40, 1, -14), Size = UDim2.fromOffset(84, 86), Rotation = -20, ZIndex = 2, Parent = paper })
    corner(stain2, FULL)
    stroke(stain2, "Stain", 1.5, 0.8)

    -- header
    local top = frame({ Size = UDim2.new(1, 0, 0, HEAD), ZIndex = 3, Parent = paper })
    w.Top = top

    local file = text({
        Position = UDim2.fromOffset(LEFT, 8), Size = UDim2.fromOffset(300, 14), FontFace = Fonts.Type, TextSize = 12,
        Text = w.Title:lower() .. (o.Subtitle and ("  /  " .. tostring(o.Subtitle)) or ""), ZIndex = 4, Parent = paper,
    })
    paint(file, "TextColor3", "Faint")

    local titleHolder = frame({ Position = UDim2.fromOffset(LEFT, 18), Size = UDim2.fromOffset(0, 44), ZIndex = 4, Parent = paper })
    local swipe = line(titleHolder, "Mark", {
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -6, 1, -5), Size = UDim2.fromOffset(0, 16), Rotation = -2, ZIndex = 4,
    })
    corner(swipe, 3)
    marker(swipe)
    local title = text({ Size = UDim2.fromScale(1, 1), Text = "", FontFace = Fonts.Marker, TextSize = TITLE_SIZE, ZIndex = 5, Parent = titleHolder })
    paint(title, "TextColor3", "Ink")
    w._title, w._swipe, w._titleHolder = title, swipe, titleHolder

    -- polaroid
    local pol, polFace = shadowed(paper, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 9), Size = UDim2.fromOffset(52, 64), Rotation = 5, ZIndex = 6,
    }, 2, "Card")
    stroke(polFace, "Ink", 1.5)
    local av = new("ImageLabel", {
        Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(42, 40), BackgroundColor3 = Theme.Grid, BorderSizePixel = 0, ZIndex = 3,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", ScaleType = Enum.ScaleType.Crop, Parent = polFace,
    })
    paint(av, "BackgroundColor3", "Grid")
    local polName = text({
        Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 17), Text = w.User, FontFace = Fonts.Note, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = polFace,
    })
    paint(polName, "TextColor3", "NoteInk")
    local polHit = button({ Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = pol })
    polHit.MouseEnter:Connect(function() tween(pol, { Rotation = 1 }, Motion.Base, Enum.EasingStyle.Back) end)
    polHit.MouseLeave:Connect(function() tween(pol, { Rotation = 5 }, Motion.Base, Enum.EasingStyle.Back) end)
    polHit.MouseButton1Click:Connect(function()
        for _, p in ipairs(w.Pages) do
            if p.Bottom then w:SelectPage(p) return end
        end
    end)
    attachTip(polHit, function()
        for _, p in ipairs(w.Pages) do
            if p.Bottom then return p.Name:lower() end
        end
        return w.User
    end, "below")
    tape(pol, 0.5, 1, 34, wobble(10), 10, "Tape")
    w._polName = polName
    table.insert(w._noDrag, pol)

    local hide = inkButton(paper, "x", 13, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(22, 22), ZIndex = 7 })
    attachTip(hide, "hide", "below")
    hide.MouseButton1Click:Connect(function()
        Library:Toggle(false)
        Library:Notify({ Title = "menu hidden", Text = "press " .. Library:_keyName(Library.MenuKey) .. " to bring it back", Icon = "keyboard" })
    end)
    table.insert(w._noDrag, hide)

    -- search
    local sb = frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -104, 0, 28), Size = UDim2.fromOffset(128, 28), ZIndex = 6, Parent = paper })
    local sIcon = themedIcon("search", 15, "Muted", sb, 6)
    sIcon.Position = UDim2.new(0, 0, 0.5, -9)
    local box = text({
        Class = "TextBox", Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -24, 1, 0), Text = "", PlaceholderText = "find...",
        TextSize = TS, ClipsDescendants = true, ZIndex = 6, Parent = sb,
    })
    paint(box, "TextColor3", "Ink")
    paint(box, "PlaceholderColor3", "Faint")
    attachTip(sb, "ctrl + k", "below")
    local sLine = line(sb, "Ink", { Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 2), Rotation = -0.6, ZIndex = 6 })
    corner(sLine, FULL)
    w.SearchBox, w.SearchShell, w.SearchIcon, w.SearchLine = box, sb, sIcon, sLine
    table.insert(w._noDrag, sb)

    -- content
    local content = frame({ Position = UDim2.fromOffset(0, HEAD), Size = UDim2.new(1, 0, 1, -HEAD), ClipsDescendants = true, ZIndex = 3, Parent = paper })
    w.Content = content

    local sign = text({
        AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -8), Size = UDim2.fromOffset(200, 22), Text = "- " .. w.User,
        FontFace = Fonts.Note, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, Rotation = -3, ZIndex = 2, Parent = paper,
    })
    paint(sign, "TextColor3", "Muted")
    w._sign = sign

    -- notes
    local notes = frame({ Size = UDim2.new(0, NOTE_OUT + 16, 1, -SH), ZIndex = 4, Parent = root })
    w.Notes = notes

    -- resize
    local grip = button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -5, 1, -5), Size = UDim2.fromOffset(18, 18), ZIndex = 9, Parent = paper })
    corner(line(grip, "Faint", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(13, 2), Rotation = -45, ZIndex = 9 }), FULL)
    corner(line(grip, "Faint", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(6, 2), Rotation = -45, ZIndex = 9 }), FULL)
    grip.InputBegan:Connect(function(input)
        if not isClick(input) then return end
        local start, pos = pointer(input), root.Position
        local from = Vector2.new(root.Size.X.Offset, root.Size.Y.Offset)
        local extra = Vector2.new(NOTE_OUT + SH, SH)
        trackDrag(function(p)
            local d = (p - start) / Library.Scale
            local view = viewUnits(MainGui)
            local nw = math.max(w.MinSize.X + extra.X, math.min(from.X + d.X, view.X - 20))
            local nh = math.max(w.MinSize.Y + extra.Y, math.min(from.Y + d.Y, view.Y - 20))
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
            for _, t in ipairs(pg.Tabs) do t:_paint(pg.CurrentTab == t, 0) end
        end
    end)

    if Search then Search.Attach(w) end
    local intro = o.Intro
    if intro == nil then intro = Library.Prefs and Library.Prefs.intro ~= false end
    task.defer(function()
        if Library.Unloaded then return end
        if intro and Library.Animations and w.PlayIntro then
            w:PlayIntro(o.IntroText)
        else
            w:SetVisible(true)
        end
    end)
    return w
end

function Window:SetVisible(v)
    v = v and true or false
    if self.Visible == v and self.Root.Visible == v then return end
    self.Visible = v
    self._vt = (self._vt or 0) + 1
    local token = self._vt
    local root = self.Root
    if v then
        local fresh = not root.Visible
        if fresh and Library.Animations then
            root.GroupTransparency = 1
            root.Rotation = -2.5
            self.Pop.Scale = 0.93
        end
        root.Visible = true
        tween(root, { GroupTransparency = 0 }, Motion.Base)
        tween(root, { Rotation = 0 }, Motion.Slow + 0.1, Enum.EasingStyle.Back)
        tween(self.Pop, { Scale = 1 }, Motion.Slow + 0.1, Enum.EasingStyle.Back)
        if fresh and Library.Animations then
            local n = 0
            for _, p in ipairs(self.Pages) do
                n += 1
                local wrap = p._note
                local y = wrap.Position.Y
                wrap.Position = UDim2.new(0, 46, y.Scale, y.Offset)
                local mine = n
                task.delay(0.08 + mine * 0.05, function()
                    if self._vt == token then p:_paint(self.CurrentPage == p) end
                end)
            end
            local tab = self.CurrentPage and self.CurrentPage.CurrentTab
            if tab then tab:_drop() end
        end
    else
        closeAllPopups()
        hideTip()
        if Search then Search.Close() end
        tween(root, { GroupTransparency = 1, Rotation = 2 }, Motion.Base)
        tween(self.Pop, { Scale = 0.95 }, Motion.Base)
        after(Motion.Base, function()
            if self._vt == token then root.Visible = false end
        end)
    end
end

function Window:Center()
    self.Root.Position = UDim2.new(0.5, -(NOTE_OUT - SH) / 2, 0.5, 0)
end

function Window:SetUser(name)
    self.User = name
    self._polName.Text = name
    self._sign.Text = "- " .. name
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
    local color = o.Color or Library.Notes[(#self.Pages - 1) % #Library.Notes + 1]

    local pos
    if p.Bottom then
        self._bottom += 1
        pos = UDim2.new(0, 14, 1, -(20 + NOTE_H + (self._bottom - 1) * NOTE_STEP))
    else
        self._top += 1
        pos = UDim2.new(0, 14, 0, 22 + (self._top - 1) * NOTE_STEP)
    end
    local wrap, face = shadowed(self.Notes, { Position = pos, Size = UDim2.fromOffset(NOTE_W, NOTE_H), Rotation = wobble(2.2) }, 2, color)
    corner(face, 3)
    stroke(face, "NoteInk", 2)
    new("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
            ColorSequenceKeypoint.new(0.55, Color3.new(1, 1, 1)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 222, 222)),
        }),
        Parent = face,
    })
    local lbl = text({ Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -12, 1, 0), Text = p.Name:lower(), TextSize = 18, TextColor3 = Theme.NoteInk, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = face })
    paint(lbl, "TextColor3", "NoteInk")
    local hit = button({ Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = wrap })
    p._note, p._noteRot = wrap, wrap.Rotation
    if p.Description then attachTip(hit, p.Description, "right") end
    hit.MouseEnter:Connect(function()
        if self.CurrentPage == p then return end
        local y = wrap.Position.Y
        tween(wrap, { Position = UDim2.new(0, 7, y.Scale, y.Offset), Rotation = 0 }, Motion.Fast)
    end)
    hit.MouseLeave:Connect(function()
        if self.CurrentPage ~= p then p:_paint(false) end
    end)
    hit.MouseButton1Click:Connect(function() self:SelectPage(p) end)

    local tw = measure(p.Name:lower(), TITLE_SIZE, Fonts.Marker).X
    local subs = frame({ Position = UDim2.fromOffset(LEFT + tw + 28, 22), Size = UDim2.fromOffset(0, 44), Visible = false, ZIndex = 6, Parent = self.Paper })
    local circle = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -4, Visible = false, ZIndex = 6, Parent = subs })
    corner(circle, FULL)
    p._circleStroke = stroke(circle, "Pen", 2)
    local _, loop = penLoop(circle)
    p._loopStroke = loop
    p.Subs, p.Circle, p._subX = subs, circle, 0
    table.insert(self._noDrag, subs)
    return p
end

function Page:_paint(active, t)
    local wrap = self._note
    local y = wrap.Position.Y
    tween(wrap, {
        Position = UDim2.new(0, active and 0 or 14, y.Scale, y.Offset),
        Size = UDim2.fromOffset(NOTE_W + (active and 14 or 0), NOTE_H),
        Rotation = active and self._noteRot * 0.4 or self._noteRot,
    }, t or Motion.Base, Enum.EasingStyle.Back)
end

function Window:_setTitle(p)
    local name = p.Name:lower()
    local tw = measure(name, TITLE_SIZE, Fonts.Marker).X
    self._title.Text = name
    self._titleHolder.Size = UDim2.fromOffset(tw + 4, 44)
    local target = UDim2.fromOffset(tw + 14, 16)
    if Library.Animations then
        self._swipe.Size = UDim2.fromOffset(0, 16)
        tween(self._swipe, { Size = target }, Motion.Slow + 0.1, Enum.EasingStyle.Quad)
    else
        self._swipe.Size = target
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
        old.Subs.Visible = false
        if old.CurrentTab then old.CurrentTab.Scroll.Visible = false end
    end
    for _, x in ipairs(self.Pages) do x:_paint(x == p) end
    self:_setTitle(p)
    p.Subs.Visible = #p.Tabs > 1
    if p.CurrentTab then
        p.CurrentTab:_show()
    elseif p.Tabs[1] then
        p:SelectTab(p.Tabs[1])
    end
    p:_moveCircle(true)
end

-- tabs
function Page:AddTab(name, o)
    if type(name) == "table" then o, name = name, name.Name end
    o = o or {}
    local w = self.Window
    local t = setmetatable({ Page = self, Window = w, Name = name or "General", Columns = {}, Est = {}, Cards = {} }, Tab)
    table.insert(self.Tabs, t)

    local label = t.Name:lower()
    local tw = math.ceil(measure(label, SUB_SIZE, Fonts.Type).X)
    t._x, t._w = self._subX + 10, tw
    self._subX += tw + 26
    self.Subs.Size = UDim2.fromOffset(self._subX + 10, 44)
    local b = button({
        Position = UDim2.fromOffset(t._x - 6, 0), Size = UDim2.fromOffset(tw + 12, 44), Text = label, FontFace = Fonts.Type,
        TextSize = SUB_SIZE, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Muted, ZIndex = 7, Parent = self.Subs,
    })
    t.Button = b
    b.MouseEnter:Connect(function()
        if self.CurrentTab ~= t then tween(b, { TextColor3 = Theme.Ink }, Motion.Fast) end
    end)
    b.MouseLeave:Connect(function()
        if self.CurrentTab ~= t then tween(b, { TextColor3 = Theme.Muted }, Motion.Fast) end
    end)
    b.MouseButton1Click:Connect(function() self:SelectTab(t) end)
    if w.CurrentPage == self then self.Subs.Visible = #self.Tabs > 1 end

    local scroll = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
        ScrollBarThickness = 4, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
        VerticalScrollBarInset = Enum.ScrollBarInset.None, ZIndex = 3,
        TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png", BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
        Parent = w.Content,
    })
    paint(scroll, "ScrollBarImageColor3", "Ink")
    local holder = frame({ Position = UDim2.fromOffset(LEFT, 16), Size = UDim2.new(1, -LEFT - RIGHT, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = scroll })
    function t._fitCanvas()
        local k = totalScale(w)
        scroll.CanvasSize = UDim2.fromOffset(0, holder.AbsoluteSize.Y / k + 44)
    end
    holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(t._fitCanvas)
    local n = o.Columns or 2
    for i = 1, n do
        local col = frame({
            Position = UDim2.new((i - 1) / n, (i - 1) * GAP / n, 0, 0), Size = UDim2.new(1 / n, -GAP * (n - 1) / n, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, Parent = holder,
        })
        list(col, false, 24)
        t.Columns[i], t.Est[i] = col, 0
    end
    t.Scroll, t.Holder = scroll, holder

    table.insert(Library._search, { Text = t.Name, Path = self.Name:lower(), Window = w, Page = self, Tab = t })
    if not w.CurrentPage and not self.Bottom then
        w:SelectPage(self)
    elseif w.CurrentPage == self and not self.CurrentTab then
        self:SelectTab(t)
    end
    return t
end

function Tab:_paint(active, t)
    tween(self.Button, { TextColor3 = active and Theme.Ink or Theme.Muted }, t or Motion.Base)
end

function Tab:_drop()
    if not Library.Animations then return end
    for i, c in ipairs(self.Cards) do
        local body = c.Body
        body.Position = UDim2.fromOffset(0, 16)
        body.Rotation = (i % 2 == 0) and 1.5 or -1.5
        task.delay((i - 1) * 0.035, function()
            tween(body, { Position = UDim2.fromOffset(0, 0), Rotation = 0 }, Motion.Slow, Enum.EasingStyle.Back)
        end)
    end
end

function Tab:_show()
    self.Scroll.Visible = true
    task.defer(self._fitCanvas)
    self:_drop()
end

function Page:_moveCircle(instant)
    local t = self.CurrentTab
    if not t then return end
    local c, st = self.Circle, self._circleStroke
    local pos = UDim2.fromOffset(t._x + t._w / 2, 22)
    local size = UDim2.fromOffset(t._w + 22, 28)
    if instant or not c.Visible then
        c.Visible = true
        c.Position = pos
        if Library.Animations then
            c.Size = UDim2.fromOffset(t._w + 44, 44)
            c.Rotation = -18
            st.Transparency = 1
            self._loopStroke.Transparency = 1
            tween(c, { Size = size, Rotation = -4 }, Motion.Slow, Enum.EasingStyle.Back)
            tween(st, { Transparency = 0 }, Motion.Base)
            tween(self._loopStroke, { Transparency = 0.45 }, Motion.Slow)
        else
            c.Size = size
        end
    else
        tween(c, { Position = pos, Size = size }, Motion.Slow, Enum.EasingStyle.Back)
        c.Rotation = -4 + wobble(3)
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
    self:_moveCircle(old == nil)
end

function Page:AddCard(o)
    if not self._general then self._general = self:AddTab("General") end
    return self._general:AddCard(o)
end

-- cards
local function newContainer(info)
    return setmetatable({
        Tab = info.Tab, Window = info.Window, Title = info.Title or "", Column = info.Column,
        Rows = {}, Elements = {}, Enabled = true, Owner = info.Owner, JumpRow = info.JumpRow,
        FaceKey = info.FaceKey or "Card",
    }, Container)
end

local function cardShadow(face, sh, scaleOf)
    local function sync()
        local k = scaleOf()
        if k > 0 then sh.Size = UDim2.new(1, -4, 0, face.AbsoluteSize.Y / k) end
    end
    face:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
    task.defer(sync)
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
    local faceKey = o.Color or (col % 2 == 0 and "CardAlt" or "Card")
    local c = newContainer({ Tab = self, Window = self.Window, Title = o.Title, Column = col, FaceKey = faceKey })
    table.insert(self.Cards, c)

    local outer = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = #self.Cards, Parent = self.Columns[col] })
    local body = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = outer })
    local sh = line(body, "Shadow", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -4, 0, 40) })
    corner(sh, 4)
    local face = frame({ Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme[faceKey], ZIndex = 2, Parent = body })
    paint(face, "BackgroundColor3", faceKey)
    corner(face, 4)
    stroke(face, "Ink", 2)
    pad(face, 14, 10, 14, 10)
    list(face, false, 0)
    local w = self.Window
    cardShadow(face, sh, function() return totalScale(w) end)
    if #self.Cards % 3 == 0 then
        paperclip(body, UDim2.new(1, -42, 0, -12), 8 + wobble(6), 6)
    else
        tape(body, 0.5, 1, 66, wobble(5), 5)
    end
    c.Frame, c.Body, c.Panel = outer, body, face

    local head = frame({ Size = UDim2.new(1, 0, 0, o.Description and 50 or 34), LayoutOrder = 0, Parent = face })
    local tw = measure(c.Title, 21, Fonts.Hand).X
    local title = text({ Size = UDim2.new(1, o.Toggle and -26 or 0, 0, 24), Text = c.Title, TextSize = 21, TextTruncate = Enum.TextTruncate.AtEnd, Parent = head })
    paint(title, "TextColor3", "Ink")
    local ul = line(head, "Ink", { Position = UDim2.fromOffset(0, 25), Size = UDim2.fromOffset(math.min(tw + 6, 400), 2), Rotation = -1.4 + wobble(0.6) })
    corner(ul, FULL)
    if o.Description then
        local d = text({
            Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 16), Text = o.Description, FontFace = Fonts.Note,
            TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd, Parent = head,
        })
        paint(d, "TextColor3", "Muted")
    end
    c._head, c._title = head, title

    self.Est[col] += 60 + (o.Description and 16 or 0)
    if o.Toggle then c:_switch(o) end
    return c
end
Tab.AddGroup = Tab.AddCard
Page.AddGroup = Page.AddCard

function Container:_row(h)
    local row = frame({ Size = UDim2.new(1, 0, 0, h or ROW), LayoutOrder = #self.Rows + 1, Parent = self.Panel })
    table.insert(self.Rows, row)
    if self.Tab and self.Column then self.Tab.Est[self.Column] += (h ~= 0 and h or 40) end
    return row
end

function Container:_dividers() end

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
        local veil = button({ Position = UDim2.fromOffset(-4, 0), Size = UDim2.new(1, 8, 1, 0), BackgroundColor3 = Theme[c.FaceKey], BackgroundTransparency = 1, Visible = false, ZIndex = 9, Parent = row })
        paint(veil, "BackgroundColor3", c.FaceKey)
        e.Veil = veil
        if o.Tooltip then attachTip(row, o.Tooltip) end
        if o.Visible == false then row.Visible = false end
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
        if Library.Options[flag] then warn("[scrapbook] duplicate flag: " .. tostring(flag)) end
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
        if instant then veil.BackgroundTransparency = 0.4 else tween(veil, { BackgroundTransparency = 0.4 }, Motion.Base) end
    end
end

function Element:SetDisabled(v)
    self.Disabled = v and true or false
    self:_refresh()
end

function Element:SetVisible(v)
    self.Visible = v and true or false
    if self.Row then self.Row.Visible = self.Visible end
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
    local path = (page and page.Name:lower() or "") .. "  /  " .. (tab and tab.Name:lower() or "") .. (c.Title ~= "" and ("  /  " .. c.Title:lower()) or "")
    table.insert(self._search, {
        Text = str, Path = path, Element = e, Window = c.Window, Page = page, Tab = tab, Row = c.JumpRow or e.Row,
    })
end

-- elements
local CHECK_X = 26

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
local function labelBlock(row, o, h, x)
    x = x or 0
    local lbl = text({ Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 0, h), Text = o.Text or "", TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
    paint(lbl, "TextColor3", "Ink")
    local desc
    if o.Description then
        lbl.Position = UDim2.fromOffset(x, math.floor(h / 2) - 17)
        lbl.Size = UDim2.new(1, -x, 0, 18)
        desc = text({
            Position = UDim2.fromOffset(x, math.floor(h / 2) + 1), Size = UDim2.new(1, -x, 0, 15), Text = o.Description,
            FontFace = Fonts.Note, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
        })
        paint(desc, "TextColor3", "Muted")
    end
    return lbl, desc
end

local function rightHolder(row, y)
    local r = frame({
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, y or 14), Size = UDim2.fromOffset(0, 22),
        AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = row,
    })
    list(r, true, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    return r
end

local function fitLabel(lbl, desc, right)
    local x = lbl.Position.X.Offset
    local function fit()
        local wd = right.AbsoluteSize.X / Library.Scale
        local off = -x - (wd > 0 and wd + 10 or 0)
        lbl.Size = UDim2.new(1, off, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(1, off, 0, 15) end
    end
    right:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    fit()
end

local function penBar(parent, a, b)
    local f = line(parent, "Pen", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(a.X, a.Y), Size = UDim2.fromOffset(0, 3), Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X)), ZIndex = 4 })
    corner(f, FULL)
    return { f = f, a = a, b = b, len = (b - a).Magnitude }
end

local function drawBar(bar, on, t, style)
    local mid = (bar.a + bar.b) / 2
    if t == 0 then
        bar.f.Position = on and UDim2.fromOffset(mid.X, mid.Y) or UDim2.fromOffset(bar.a.X, bar.a.Y)
        bar.f.Size = UDim2.fromOffset(on and bar.len or 0, 3)
        return
    end
    if on then
        bar.f.Position = UDim2.fromOffset(bar.a.X, bar.a.Y)
        bar.f.Size = UDim2.fromOffset(0, 3)
        tween(bar.f, { Position = UDim2.fromOffset(mid.X, mid.Y), Size = UDim2.fromOffset(bar.len, 3) }, t, style or Enum.EasingStyle.Quad)
    else
        tween(bar.f, { Position = UDim2.fromOffset(bar.a.X, bar.a.Y), Size = UDim2.fromOffset(0, 3) }, t, style or Enum.EasingStyle.Quad)
    end
end

local function buildCheck(parent, props)
    local s = {}
    props.Size = UDim2.fromOffset(13, 13)
    props.BackgroundColor3 = Theme.Card
    props.Rotation = props.Rotation or wobble(3.5)
    props.Parent = parent
    local box = frame(props)
    paint(box, "BackgroundColor3", "Card")
    corner(box, 3)
    stroke(box, "Ink", 2)
    local sc = new("UIScale", { Parent = box })
    local short = penBar(box, Vector2.new(1.2, 6.7), Vector2.new(6.8, 12.3))
    local long = penBar(box, Vector2.new(6.2, 12.6), Vector2.new(14.8, 0.4))
    local token = 0
    function s.set(on, instant)
        token += 1
        local mine = token
        if instant or not Library.Animations then
            drawBar(short, on, 0)
            drawBar(long, on, 0)
            return
        end
        if on then
            drawBar(short, true, 0.08)
            long.f.Size = UDim2.fromOffset(0, 3)
            long.f.Position = UDim2.fromOffset(long.a.X, long.a.Y)
            task.delay(0.07, function()
                if token == mine then drawBar(long, true, 0.12, Enum.EasingStyle.Quart) end
            end)
            sc.Scale = 0.82
            tween(sc, { Scale = 1 }, Motion.Slow, Enum.EasingStyle.Back)
        else
            drawBar(long, false, 0.08)
            drawBar(short, false, 0.08)
        end
    end
    function s.hover(on) tween(sc, { Scale = on and 1.12 or 1 }, Motion.Fast) end
    s.frame = box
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
    local h = o.Description and 44 or 28
    local row = self:_row(h)
    local e = element(self, "Toggle", flag, o, row)
    local hit = button({ Size = UDim2.fromScale(1, 1), Parent = row })
    local lbl, desc = labelBlock(row, o, h, CHECK_X)
    local cy = o.Description and (math.floor(h / 2) - 8) or h / 2
    local sw = buildCheck(row, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0, cy), ZIndex = 2 })
    local right = rightHolder(row, cy)
    fitLabel(lbl, desc, right)
    e._label, e._right = lbl, right

    function e:Set(v, silent)
        v = v and true or false
        local changed = self.Value ~= v
        self.Value = v
        if changed or self._instant then sw.set(v, self._instant) end
        self:_fire(silent)
        Library:_bindsChanged()
    end
    hit.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    local ly = lbl.Position.Y.Offset
    hit.MouseEnter:Connect(function()
        sw.hover(true)
        tween(lbl, { Position = UDim2.fromOffset(CHECK_X + 3, ly) }, Motion.Fast)
    end)
    hit.MouseLeave:Connect(function()
        sw.hover(false)
        tween(lbl, { Position = UDim2.fromOffset(CHECK_X, ly) }, Motion.Fast)
    end)
    return init(e, o.Default or false)
end

function Container:_switch(o)
    local holder = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(24, 24), Parent = self._head })
    local sw = buildCheck(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
    local c = self
    local e = element(self, "Toggle", type(o.Toggle) == "string" and o.Toggle or nil, { Callback = o.Callback, Text = o.Title }, nil)
    function e:Set(v, silent)
        v = v and true or false
        local changed = self.Value ~= v
        self.Value = v
        if changed or self._instant then sw.set(v, self._instant) end
        c.Enabled = v
        c:_refreshAll()
        tween(c._title, { TextColor3 = v and Theme.Ink or Theme.Faint }, Motion.Base)
        self:_fire(silent)
    end
    holder.MouseButton1Click:Connect(function() e:Set(not e.Value) end)
    holder.MouseEnter:Connect(function() sw.hover(true) end)
    holder.MouseLeave:Connect(function() sw.hover(false) end)
    Library:OnTheme(function() c._title.TextColor3 = e.Value and Theme.Ink or Theme.Faint end)
    c.Switch = e
    if o.Default == nil then return init(e, true) end
    return init(e, o.Default)
end

-- slider + range
local function pin(parent)
    local k = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Theme.Pen, ZIndex = 3, Parent = parent })
    paint(k, "BackgroundColor3", "Pen")
    corner(k, FULL)
    stroke(k, "Ink", 2)
    local shine = frame({ Position = UDim2.fromScale(0.2, 0.14), Size = UDim2.fromScale(0.26, 0.26), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, ZIndex = 4, Parent = k })
    corner(shine, FULL)
    return k
end

local function sliderBase(c, kind, flag, o)
    local range = kind == "Range"
    local h = o.Description and 62 or 48
    local row = c:_row(h)
    local e = element(c, kind, flag, o, row)
    local min, max, step = o.Min or 0, o.Max or 100, o.Step or 1
    local places = decimals(step)
    local top = o.Description and 36 or 24

    local lbl = labelBlock(row, { Text = o.Text or flag or "", Description = o.Description }, top)
    lbl.Size = UDim2.new(1, -104, 0, lbl.Size.Y.Offset)
    local valueBox = text({
        Class = "TextBox", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, o.Description and 1 or 0), Size = UDim2.fromOffset(100, 24),
        TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 4, Parent = row,
    })
    paint(valueBox, "TextColor3", "Ink")

    local trackY = h - 12
    local track = frame({ Position = UDim2.new(0, 8, 0, trackY - 1.5), Size = UDim2.new(1, -16, 0, 3), BackgroundColor3 = Theme.Ink, ZIndex = 2, Parent = row })
    paint(track, "BackgroundColor3", "Ink")
    corner(track, FULL)
    local fill = frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 0, 0, 12), BackgroundColor3 = Theme.Mark, ZIndex = 2, Parent = track })
    paint(fill, "BackgroundColor3", "Mark")
    corner(fill, 2)
    for i = 0, 4 do
        line(row, "Faint", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(i / 4, 8 - 4 * i, 0, trackY + 8), Size = UDim2.fromOffset(2, i % 2 == 0 and 5 or 3), ZIndex = 1 })
    end
    local k1 = pin(track)
    local k2 = range and pin(track) or nil
    local hit = button({ Position = UDim2.new(0, 0, 0, trackY - 11), Size = UDim2.new(1, 0, 0, 22), ZIndex = 5, Parent = row })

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
        local t = instant and 0 or (dragging and 0.06 or Motion.Base)
        if range then
            local a, b = alpha(e.Value[1]), alpha(e.Value[2])
            tween(fill, { Position = UDim2.fromScale(a, 0.5), Size = UDim2.new(b - a, 0, 0, 12) }, t)
            tween(k1, { Position = UDim2.fromScale(a, 0.5) }, t)
            tween(k2, { Position = UDim2.fromScale(b, 0.5) }, t)
            if not valueBox:IsFocused() then valueBox.Text = fmt(e.Value[1]) .. " - " .. fmt(e.Value[2]) end
        else
            local a = alpha(e.Value)
            tween(fill, { Size = UDim2.new(a, 0, 0, 12) }, t)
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
        local s = UDim2.fromOffset(on and 20 or 16, on and 20 or 16)
        tween(k1, { Size = s }, Motion.Fast, Enum.EasingStyle.Back)
        if k2 then tween(k2, { Size = s }, Motion.Fast, Enum.EasingStyle.Back) end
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
    hit.MouseEnter:Connect(function() if not dragging then tween(valueBox, { TextColor3 = Theme.Pen }, Motion.Fast) end end)
    hit.MouseLeave:Connect(function() tween(valueBox, { TextColor3 = Theme.Ink }, Motion.Fast) end)

    valueBox.Focused:Connect(function()
        valueBox.Text = range and (tostring(e.Value[1]) .. " " .. tostring(e.Value[2])) or tostring(e.Value)
        valueBox.TextColor3 = Theme.Pen
    end)
    valueBox.FocusLost:Connect(function()
        valueBox.TextColor3 = Theme.Ink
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
local function listItem(parent, str, selected, multi, order)
    local it = button({ Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Theme.Grid, BackgroundTransparency = 1, LayoutOrder = order or 0, ZIndex = 52, Parent = parent })
    paint(it, "BackgroundColor3", "Grid")
    corner(it, 3)
    local tw = measure(str, TS).X
    if selected then
        local m = line(it, "Mark", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 3), Size = UDim2.fromOffset(math.min(tw + 10, 220), 11), Rotation = -1.5 + wobble(0.8), ZIndex = 52 })
        corner(m, 2)
    end
    local t = text({ Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, multi and -30 or -12, 1, 0), Text = str, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 53, Parent = it })
    paint(t, "TextColor3", "Ink")
    if multi then
        local box = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(11, 11), BackgroundColor3 = Theme.Card, Rotation = wobble(3), ZIndex = 53, Parent = it })
        paint(box, "BackgroundColor3", "Card")
        corner(box, 2)
        stroke(box, "Ink", 1.5)
        if selected then
            local ck = themedIcon("check", 12, "Pen", box, 54)
            ck.Position = UDim2.fromOffset(0, -2)
        end
    end
    it.MouseEnter:Connect(function() tween(it, { BackgroundTransparency = 0.35 }, Motion.Fast) end)
    it.MouseLeave:Connect(function() tween(it, { BackgroundTransparency = 1 }, Motion.Fast) end)
    return it
end

local function scrollIn(parent, props)
    props.BackgroundTransparency = 1
    props.BorderSizePixel = 0
    props.ScrollBarThickness = 3
    props.CanvasSize = UDim2.new()
    props.AutomaticCanvasSize = Enum.AutomaticSize.Y
    props.ScrollingDirection = Enum.ScrollingDirection.Y
    props.Parent = parent
    local s = new("ScrollingFrame", props)
    paint(s, "ScrollBarImageColor3", "Ink")
    return s
end

local function inkField(row, w, h)
    local field = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, h / 2), Size = UDim2.fromOffset(w, 24), ZIndex = 3, Parent = row })
    local ul = line(field, "Ink", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), Rotation = wobble(0.8), ZIndex = 3 })
    corner(ul, FULL)
    return field, ul
end

function Container:AddDropdown(flag, o)
    flag, o = args(flag, o)
    local h = o.Description and 44 or 28
    local row = self:_row(h)
    local e = element(self, "Dropdown", flag, o, row)
    e.Values = o.Values or {}
    e.Multi = o.Multi
    local fw = o.Width or 100

    local lbl, desc = labelBlock(row, o, h)
    local field, ul = inkField(row, fw, h)
    if o.Text then
        lbl.Size = UDim2.new(1, -fw - 10, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(1, -fw - 10, 0, 15) end
    else
        field.Size = UDim2.new(1, 0, 0, 24)
    end
    local shown = text({ Position = UDim2.fromOffset(2, 0), Size = UDim2.new(1, -18, 1, -2), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = field })
    local chev = themedIcon("down", 10, "Ink", field, 3)
    chev.AnchorPoint = Vector2.new(0.5, 0.5)
    chev.Position = UDim2.new(1, -6, 0.5, -1)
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
            if n > 0 then str = n <= 2 and table.concat(e.Value, ", ") or (n .. " picked") end
        else
            str = e.Value ~= nil and tostring(e.Value) or nil
        end
        shown.Text = str and str:lower() or (o.Placeholder or "none")
        shown.TextColor3 = str and Theme.Ink or Theme.Faint
    end

    local open, entry = false, nil
    local useSearch = o.Search or #e.Values > 10
    local popW = math.max(fw + 30, o.PopupWidth or 150)
    local pop, face = popupShell(popW)
    local inner = frame({ Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = face })
    pad(inner, 4, 4, 4, 4)
    local sbox
    if useSearch then
        local sf = frame({ Size = UDim2.new(1, 0, 0, 26), ZIndex = 52, Parent = inner })
        local si = themedIcon("search", 12, "Muted", sf, 53)
        si.Position = UDim2.new(0, 6, 0.5, -7)
        sbox = text({ Class = "TextBox", Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -28, 1, 0), Text = "", PlaceholderText = "filter...", ClipsDescendants = true, ZIndex = 53, Parent = sf })
        paint(sbox, "TextColor3", "Ink")
        paint(sbox, "PlaceholderColor3", "Faint")
        corner(line(sf, "Ink", { Position = UDim2.new(0, 4, 1, -2), Size = UDim2.new(1, -8, 0, 1.5), ZIndex = 53 }), FULL)
    end
    local scroll = scrollIn(inner, { Position = UDim2.fromOffset(0, useSearch and 30 or 0), Size = UDim2.new(1, 0, 1, useSearch and -30 or 0), ZIndex = 52 })
    list(scroll, false, 2)

    local items = {}
    local function rebuild()
        for _, it in ipairs(items) do it:Destroy() end
        table.clear(items)
        local q = sbox and sbox.Text:lower() or ""
        for i, v in ipairs(e.Values) do
            local s = tostring(v)
            if q == "" or s:lower():find(q, 1, true) then
                local it = listItem(scroll, s:lower(), isSel(v), e.Multi, i)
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
            local none = text({ Size = UDim2.new(1, 0, 0, 26), Text = "nothing matches", FontFace = Fonts.Note, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 53, Parent = scroll })
            paint(none, "TextColor3", "Muted")
            table.insert(items, none)
        end
        local n = math.min(#items, o.MaxVisible or 7)
        return n * 28 - 2 + 8 + (useSearch and 30 or 0) + POP_EXTRA
    end

    local function openList()
        open = true
        if sbox then sbox.Text = "" end
        local target = rebuild()
        pop.Size = UDim2.fromOffset(popW, 0)
        placePopup(pop, field, popW, target, 6, true)
        pop.Visible = true
        tween(pop, { Size = UDim2.fromOffset(popW, target) }, Motion.Base)
        tween(chev, { Rotation = 180 }, Motion.Base)
        tween(ul, { BackgroundColor3 = Theme.Pen }, Motion.Fast)
        entry = openPopup(pop, field, function()
            open = false
            entry = nil
            tween(chev, { Rotation = 0 }, Motion.Base)
            tween(ul, { BackgroundColor3 = Theme.Ink }, Motion.Fast)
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
    field.MouseEnter:Connect(function() if not open then tween(shown, { TextColor3 = Theme.Pen }, Motion.Fast) end end)
    field.MouseLeave:Connect(function() display() end)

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
    local h = labelled and 54 or 32
    local row = self:_row(h)
    local e = element(self, "Segment", flag, o, row)
    local values = o.Values or {}
    if labelled then
        local lbl = labelBlock(row, o, 24)
        e._label = lbl
    end
    local seg = frame({ Position = UDim2.fromOffset(0, labelled and 24 or 2), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = row })
    local circle = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -3, ZIndex = 3, Parent = seg })
    corner(circle, FULL)
    stroke(circle, "Pen", 2)
    penLoop(circle)
    local btns, x = {}, 4
    for i, v in ipairs(values) do
        local str = tostring(v):lower()
        local tw = math.ceil(measure(str, TS).X)
        local b = button({
            Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(tw + 12, 28), Text = str, TextXAlignment = Enum.TextXAlignment.Center,
            TextColor3 = Theme.Muted, ZIndex = 4, Parent = seg,
        })
        btns[i] = { b = b, x = x, w = tw + 12 }
        b.MouseButton1Click:Connect(function() e:Set(v) end)
        b.MouseEnter:Connect(function() if e.Value ~= v then tween(b, { TextColor3 = Theme.Ink }, Motion.Fast) end end)
        b.MouseLeave:Connect(function() if e.Value ~= v then tween(b, { TextColor3 = Theme.Muted }, Motion.Fast) end end)
        x += tw + 22
    end
    local function paintSeg(t)
        for i, bt in ipairs(btns) do tween(bt.b, { TextColor3 = values[i] == e.Value and Theme.Ink or Theme.Muted }, t) end
    end
    function e:Set(v, silent)
        local idx = 1
        for i, xv in ipairs(values) do
            if xv == v then idx = i end
        end
        self.Value = values[idx]
        local bt = btns[idx]
        if bt then
            local pos, size = UDim2.fromOffset(bt.x + bt.w / 2, 14), UDim2.fromOffset(bt.w + 10, 26)
            if self._instant then
                circle.Position, circle.Size = pos, size
            else
                tween(circle, { Position = pos, Size = size }, Motion.Slow, Enum.EasingStyle.Back)
                circle.Rotation = -3 + wobble(3)
            end
        end
        paintSeg(self._instant and 0 or Motion.Base)
        self:_fire(silent)
    end
    Library:OnTheme(function() paintSeg(0) end)
    return init(e, o.Default == nil and values[1] or o.Default)
end

-- buttons
local BUTTON_FACE = { default = "Card", primary = "Mark", danger = "Bad" }

local function styledButton(parent, def, onClick)
    local key = BUTTON_FACE[def.Style or "default"] or "Card"
    local inkKey = key == "Card" and "Ink" or "NoteInk"
    local b = button({ ZIndex = 3, Parent = parent })
    local sh = line(b, "Shadow", { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -3, 1, -3), ZIndex = 3 })
    corner(sh, 4)
    local face = frame({ Size = UDim2.new(1, -3, 1, -3), BackgroundColor3 = Theme[key], ZIndex = 4, Parent = b })
    corner(face, 4)
    stroke(face, "Ink", 2)
    local inner = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5, Parent = face })
    list(inner, true, 6, nil, Enum.VerticalAlignment.Center)
    local ic
    if def.Icon then
        ic = drawIcon(def.Icon, 14, Theme[inkKey], inner, 5)
        ic.LayoutOrder = 1
    end
    local label = (def.Text or "button"):lower()
    local lbl = text({ Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = label, LayoutOrder = 2, ZIndex = 5, Parent = inner })
    local hover, armed, token = false, false, 0

    local function paintB(t)
        local bg = armed and Theme.Warn or Theme[key]
        if hover and not armed and key == "Card" then bg = Theme.Card:Lerp(Theme.Mark, 0.35) end
        local fg = (armed or key ~= "Card") and Theme.NoteInk or Theme.Ink
        tween(face, { BackgroundColor3 = bg }, t)
        tween(lbl, { TextColor3 = fg }, t)
        if ic then iconColor(ic, fg, t) end
    end
    paintB(0)
    Library:OnTheme(function() paintB(0) end)

    local function lift(state)
        local off = state == "down" and 3 or (state == "hover" and -1 or 0)
        tween(face, { Position = UDim2.fromOffset(off, off) }, state == "down" and 0.06 or Motion.Fast, state == "up" and Enum.EasingStyle.Back or nil)
    end
    b.MouseEnter:Connect(function() hover = true paintB(Motion.Fast) lift("hover") end)
    b.MouseLeave:Connect(function() hover = false paintB(Motion.Fast) lift("rest") end)
    b.MouseButton1Down:Connect(function() lift("down") end)
    b.MouseButton1Up:Connect(function() lift(hover and "hover" or "rest") end)
    b.MouseButton1Click:Connect(function()
        if def.Confirm then
            if not armed then
                armed = true
                token += 1
                local mine = token
                lbl.Text = "sure? click again"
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
    local row = self:_row(40)
    local e = element(self, "Button", nil, o, row)
    local b, lbl = styledButton(row, o, function() safe(o.Callback) end)
    b.Position = UDim2.fromOffset(0, 5)
    b.Size = UDim2.new(1, 0, 0, 31)
    e._label = lbl
    e:_refresh(true)
    return e
end

function Container:AddButtons(defs)
    local row = self:_row(40)
    local e = element(self, "Buttons", nil, {}, row)
    local n = #defs
    local gap = 10
    local shrink = gap * (n - 1) / n
    for i, d in ipairs(defs) do
        local b = styledButton(row, d, function() safe(d.Callback) end)
        b.Position = UDim2.new((i - 1) / n, (i - 1) * (gap - shrink), 0, 5)
        b.Size = UDim2.new(1 / n, -shrink, 0, 31)
        if d.Text then Library:_register(e, d.Text) end
    end
    e:_refresh(true)
    return e
end

-- input
function Container:AddInput(flag, o)
    flag, o = args(flag, o)
    local labelled = o.Text ~= nil
    local h = labelled and (o.Description and 44 or 30) or 32
    local row = self:_row(h)
    local e = element(self, "Input", flag, o, row)
    local field = frame({ ZIndex = 3, Parent = row })
    if labelled then
        local lbl, desc = labelBlock(row, o, h)
        lbl.Size = UDim2.new(0.45, -4, 0, lbl.Size.Y.Offset)
        if desc then desc.Size = UDim2.new(0.45, -4, 0, 15) end
        field.AnchorPoint = Vector2.new(1, 0.5)
        field.Position = UDim2.new(1, 0, 0, h / 2)
        field.Size = UDim2.new(0.55, -6, 0, 24)
        e._label = lbl
    else
        field.Position = UDim2.fromOffset(0, 4)
        field.Size = UDim2.new(1, 0, 0, 24)
    end
    local ul = line(field, "Ink", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), Rotation = wobble(0.6), ZIndex = 3 })
    corner(ul, FULL)
    local box = text({
        Class = "TextBox", Position = UDim2.fromOffset(2, 0), Size = UDim2.new(1, -4, 1, -2), Text = "",
        PlaceholderText = o.Placeholder or "", ClipsDescendants = true, ZIndex = 3, Parent = field,
    })
    paint(box, "TextColor3", "Ink")
    paint(box, "PlaceholderColor3", "Faint")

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
        tween(ul, { BackgroundColor3 = Theme.Pen, Size = UDim2.new(1, 0, 0, 3) }, Motion.Fast)
    end)
    box.FocusLost:Connect(function()
        tween(ul, { BackgroundColor3 = Theme.Ink, Size = UDim2.new(1, 0, 0, 2) }, Motion.Fast)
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
        Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Theme.Card, FontFace = Fonts.Type,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = order or 50, ZIndex = 3, Parent = parent,
    })
    paint(chip, "BackgroundColor3", "Card")
    paint(chip, "TextColor3", "Ink")
    corner(chip, 4)
    stroke(chip, "Ink", 1.5)
    pad(chip, 6, 0, 6, 0)
    local depth = line(chip, "Ink", { Position = UDim2.new(0, 1, 1, 0), Size = UDim2.new(1, -2, 0, 2.5), ZIndex = 3 })
    corner(depth, 2)
    new("UISizeConstraint", { MinSize = Vector2.new(28, 18), Parent = chip })
    e.Chip = chip

    function e._show()
        if Library._listening == e then
            chip.Text = "..."
        else
            chip.Text = e.Value and Library:_keyName(e.Value):upper() or "--"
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
        if Library._listening ~= e then tween(chip, { BackgroundColor3 = Theme.Card:Lerp(Theme.Mark, 0.45) }, Motion.Fast) end
    end)
    chip.MouseLeave:Connect(function()
        if Library._listening ~= e then tween(chip, { BackgroundColor3 = Theme.Card }, Motion.Fast) end
    end)
    attachTip(chip, function()
        if o.Modes == false or e.Passive then return "click to rebind" end
        return "click to rebind, right click for " .. e.Mode:lower() .. " / hold / always"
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
    tween(e.Chip, { BackgroundColor3 = Theme.Mark }, Motion.Fast)
end

function Library:_stopListen()
    local e = self._listening
    if not e then return end
    self._listening = nil
    e._show()
    tween(e.Chip, { BackgroundColor3 = Theme.Card }, Motion.Fast)
end

function Library:_modeMenu(e, anchor)
    if self._modeEntry then closePopup(self._modeEntry) end
    local W = 124
    local pop, face = popupShell(W)
    local inner = frame({ Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = face })
    pad(inner, 4, 4, 4, 4)
    list(inner, false, 2)
    for i, m in ipairs(MODES) do
        local it = listItem(inner, m:lower(), e.Mode == m, false, i)
        it.MouseButton1Click:Connect(function()
            e:SetMode(m)
            closePopup(self._modeEntry)
        end)
    end
    local h = #MODES * 28 - 2 + 8 + POP_EXTRA
    placePopup(pop, anchor, W, h, 6, true)
    pop.Visible = true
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
    local h = o.Description and 44 or 28
    local row = self:_row(h)
    local lbl, desc = labelBlock(row, o, h)
    local right = rightHolder(row, o.Description and (math.floor(h / 2) - 8) or h / 2)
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

local function knob(parent, size)
    local k = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 56, Parent = parent })
    corner(k, FULL)
    new("UIStroke", { Color = Color3.fromRGB(27, 26, 23), Thickness = 2, Parent = k })
    return k
end

function Picker:Build()
    if self.Frame then return end
    local W = 236
    local pop, face = popupShell(W)
    self.Frame, self.W = pop, W

    local sv = frame({ Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 128), BackgroundColor3 = Color3.new(1, 0, 0), ZIndex = 52, Parent = face })
    corner(sv, 3)
    stroke(sv, "Ink", 2)
    local white = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 53, Parent = sv })
    corner(white, 3)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
    local black = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 54, Parent = sv })
    corner(black, 3)
    new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
    local svKnob = knob(sv, 12)

    local hue = frame({ Position = UDim2.fromOffset(10, 150), Size = UDim2.new(1, -20, 0, 12), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 52, Parent = face })
    corner(hue, 3)
    stroke(hue, "Ink", 2)
    new("UIGradient", { Color = HUES, Parent = hue })
    local hueKnob = knob(hue, 14)

    local alpha = frame({ Position = UDim2.fromOffset(10, 172), Size = UDim2.new(1, -20, 0, 12), BackgroundColor3 = Theme.Grid, ZIndex = 52, Parent = face })
    paint(alpha, "BackgroundColor3", "Grid")
    corner(alpha, 3)
    stroke(alpha, "Ink", 2)
    local alphaFill = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 53, Parent = alpha })
    corner(alphaFill, 3)
    new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = alphaFill })
    local alphaKnob = knob(alpha, 14)

    local bottom = frame({ Position = UDim2.fromOffset(10, 194), Size = UDim2.new(1, -20, 0, 24), ZIndex = 52, Parent = face })
    local hexField = frame({ Size = UDim2.fromOffset(78, 24), ZIndex = 52, Parent = bottom })
    corner(line(hexField, "Ink", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), ZIndex = 52 }), FULL)
    local hexBox = text({ Class = "TextBox", Size = UDim2.new(1, 0, 1, -2), Text = "", FontFace = Fonts.Type, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 53, Parent = hexField })
    paint(hexBox, "TextColor3", "Ink")
    local preview = frame({ Position = UDim2.fromOffset(88, 2), Size = UDim2.fromOffset(22, 20), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 52, Parent = bottom })
    corner(preview, 3)
    stroke(preview, "Ink", 2)
    local presets = Library.Pens
    for i = 1, 5 do
        local col = presets[i]
        local p = button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(5 - i) * 19, 0.5, 0), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = col, ZIndex = 53, Parent = bottom })
        corner(p, FULL)
        stroke(p, "Ink", 1.5)
        p.MouseButton1Click:Connect(function()
            self.H, self.S, self.V = col:ToHSV()
            self:Apply()
        end)
    end

    self.SV, self.SVKnob, self.Hue, self.HueKnob = sv, svKnob, hue, hueKnob
    self.Alpha, self.AlphaFill, self.AlphaKnob = alpha, alphaFill, alphaKnob
    self.Bottom, self.Hex, self.Preview = bottom, hexBox, preview

    local function dragOn(obj, fn)
        local hit = button({ Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8), ZIndex = 58, Parent = obj })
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
    if not self.Hex:IsFocused() then self.Hex.Text = hex(col):lower() end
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
    local y = e.HasAlpha and 194 or 172
    self.Bottom.Position = UDim2.fromOffset(10, y)
    local h = y + 34 + POP_EXTRA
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
    local sw = button({ Size = UDim2.fromOffset(24, 15), BackgroundColor3 = Theme.Grid, Rotation = wobble(3), LayoutOrder = order or 60, ZIndex = 3, Parent = parent })
    paint(sw, "BackgroundColor3", "Grid")
    corner(sw, 3)
    stroke(sw, "Ink", 2)
    local fillc = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = sw })
    corner(fillc, 3)
    e.Swatch = sw
    sw.MouseEnter:Connect(function() tween(sw, { Rotation = 0 }, Motion.Fast) end)
    sw.MouseLeave:Connect(function() tween(sw, { Rotation = wobble(3) }, Motion.Fast) end)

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
    local h = o.Description and 44 or 28
    local row = self:_row(h)
    local lbl, desc = labelBlock(row, o, h)
    local right = rightHolder(row, o.Description and (math.floor(h / 2) - 8) or h / 2)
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
    local ic = themedIcon("gear", 14, "Muted", gear, 3)
    ic.AnchorPoint = Vector2.new(0.5, 0.5)
    ic.Position = UDim2.fromScale(0.5, 0.5)
    gear.MouseEnter:Connect(function() iconColor(ic, Theme.Ink, Motion.Fast) end)
    gear.MouseLeave:Connect(function() iconColor(ic, Theme.Muted, Motion.Fast) end)

    local W = o.Width or 260
    local pop, face = popupShell(W)
    local title = (o.Title or ((self.Options.Text or "") .. " settings")):lower()
    local head = text({ Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 26), Text = title, TextSize = 19, ZIndex = 52, Parent = face })
    paint(head, "TextColor3", "Ink")
    local tw = measure(title, 19, Fonts.Hand).X
    corner(line(face, "Ink", { Position = UDim2.fromOffset(14, 31), Size = UDim2.fromOffset(tw + 6, 2), Rotation = -1.4, ZIndex = 52 }), FULL)
    local body = frame({ Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 52, Parent = face })
    list(body, false, 0)
    pad(body, 14, 0, 14, 10)

    local c = newContainer({ Tab = self.Container.Tab, Window = self.Container.Window, Title = title, Owner = self, JumpRow = self.Row, FaceKey = "Card" })
    c.Panel = body

    local entry
    local function height() return body.AbsoluteSize.Y / Library.Scale + 38 + POP_EXTRA end
    body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if entry then pop.Size = UDim2.fromOffset(W, height()) end
    end)
    gear.MouseButton1Click:Connect(function()
        if entry then closePopup(entry) return end
        local h = height()
        pop.Size = UDim2.fromOffset(W, 0)
        placePopup(pop, gear, W, h, 6, true)
        pop.Visible = true
        tween(pop, { Size = UDim2.fromOffset(W, h) }, Motion.Base)
        tween(ic, { Rotation = 90 }, Motion.Slow, Enum.EasingStyle.Back)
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
    local row = self:_row(rows * 26 + 16)
    local e = element(self, "List", flag, o, row)
    e.Values = o.Values or {}
    local box = frame({ Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -12), BackgroundColor3 = Theme.Card, ClipsDescendants = true, ZIndex = 3, Parent = row })
    paint(box, "BackgroundColor3", "Card")
    corner(box, 3)
    stroke(box, "Ink", 2)
    for i = 1, rows do line(box, "Ruled", { Position = UDim2.fromOffset(0, i * 26 + 1), Size = UDim2.new(1, 0, 0, 1), ZIndex = 3 }) end
    local margin = line(box, "Pen", { Position = UDim2.fromOffset(22, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundTransparency = 0.5, ZIndex = 3 })
    margin.BackgroundTransparency = 0.5
    local scroll = scrollIn(box, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
    pad(scroll, 0, 2, 0, 2)
    list(scroll, false, 0)
    local empty = text({ Size = UDim2.fromScale(1, 1), Text = o.Empty or "nothing here yet", FontFace = Fonts.Note, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = box })
    paint(empty, "TextColor3", "Muted")

    local items = {}
    local function rebuild()
        for _, it in ipairs(items) do it:Destroy() end
        table.clear(items)
        for i, v in ipairs(e.Values) do
            local sel = e.Value == v
            local str = tostring(v)
            local it = button({ Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i, ZIndex = 4, Parent = scroll })
            if sel then
                local m = line(it, "Mark", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 26, 0.5, 3), Size = UDim2.fromOffset(math.min(measure(str, TS).X + 10, 300), 11), Rotation = -1.2, ZIndex = 4 })
                corner(m, 2)
                local arrow = themedIcon("right", 11, "Pen", it, 5)
                arrow.Position = UDim2.new(0, 6, 0.5, -6)
            end
            local t = text({ Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -36, 1, 0), Text = str, TextColor3 = sel and Theme.Ink or Theme.Muted, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5, Parent = it })
            it.MouseEnter:Connect(function() if e.Value ~= v then tween(t, { TextColor3 = Theme.Ink }, Motion.Fast) end end)
            it.MouseLeave:Connect(function() if e.Value ~= v then tween(t, { TextColor3 = Theme.Muted }, Motion.Fast) end end)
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
    Library:OnTheme(rebuild)
    return init(e, o.Default)
end

-- swatches
function Container:AddSwatches(flag, o)
    flag, o = args(flag, o)
    local row = self:_row(32)
    local e = element(self, "Swatches", flag, o, row)
    local values = o.Values or Library.Pens
    if o.Text then
        local lbl = labelBlock(row, o, 32)
        lbl.Size = UDim2.new(1, -#values * 26, 0, 32)
        e._label = lbl
    end
    local holder = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = row })
    list(holder, true, 9, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    if not o.Text then
        holder.AnchorPoint = Vector2.new(0, 0.5)
        holder.Position = UDim2.new(0, 4, 0.5, 0)
    end
    local rings = {}
    for i, col in ipairs(values) do
        local b = button({ Size = UDim2.fromOffset(16, 16), BackgroundColor3 = col, LayoutOrder = i, ZIndex = 3, Parent = holder })
        corner(b, FULL)
        stroke(b, "Ink", 2)
        local ring = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(28, 25), Rotation = wobble(20), ZIndex = 4, Parent = b })
        corner(ring, FULL)
        rings[i] = stroke(ring, "Pen", 2, 1)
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
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = str,
            FontFace = Fonts.Note, TextSize = 14, Parent = row,
        })
        pad(lbl, 0, 4, 0, 6)
        paint(lbl, "TextColor3", o.Dim and "Muted" or "Ink")
        e = element(self, "Label", nil, {}, row)
        e._label = lbl
    else
        local row = self:_row(28)
        e = element(self, "Label", nil, { Text = str, Tooltip = o.Tooltip }, row)
        local lbl = labelBlock(row, { Text = str }, 28)
        paint(lbl, "TextColor3", o.Dim and "Muted" or "Ink")
        local right = rightHolder(row, 14)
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
    pad(inner, 0, 4, 0, 6)
    list(inner, false, 1)
    local e = element(self, "Paragraph", nil, {}, row)
    if o.Title then
        local t = text({ Size = UDim2.new(1, 0, 0, 20), Text = o.Title, TextSize = 18, LayoutOrder = 1, Parent = inner })
        paint(t, "TextColor3", "Pen")
        e._title = t
    end
    local body = text({
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = o.Text or "",
        FontFace = Fonts.Note, TextSize = 14, LineHeight = 1.05, LayoutOrder = 2, Parent = inner,
    })
    paint(body, "TextColor3", "Muted")
    e._label = body
    e:_refresh(true)
    return e
end

function Container:AddDivider(str)
    local row = self:_row(str and 30 or 14)
    local e = element(self, "Divider", nil, {}, row)
    local x = 0
    if str then
        local s = tostring(str):lower()
        local t = text({ Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, Text = s, FontFace = Fonts.Type, TextSize = 12, Parent = row })
        paint(t, "TextColor3", "Muted")
        e._label = t
        x = math.ceil(measure(s, 12, Fonts.Type).X) + 8
    end
    local dashes = frame({ Position = UDim2.new(0, x, 0, str and 17 or 7), Size = UDim2.new(1, -x, 0, 2), ClipsDescendants = true, Parent = row })
    list(dashes, true, 4, nil, Enum.VerticalAlignment.Center)
    for i = 1, 60 do
        corner(line(dashes, "Faint", { Size = UDim2.fromOffset(6, 2), LayoutOrder = i }), FULL)
    end
    return e
end

-- overlays
local Overlay = {}

-- toasts
Overlay.Toasts = frame({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -18), Size = UDim2.new(0, 280, 1, -36), Parent = TopGui })
list(Overlay.Toasts, false, 14, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
Overlay.ToastOrder = 0

local TOAST = {
    info    = { "info", "Info" },
    success = { "success", "Good" },
    warn    = { "warn", "Warn" },
    error   = { "error", "Bad" },
}

function Library:Notify(o)
    if type(o) == "string" then o = { Text = o } end
    o = o or {}
    if self.Unloaded or (not self.Notifications and not o.Force) then return end
    local kind = TOAST[o.Type or "info"] or TOAST.info
    local duration = o.Duration or 4
    local W = 270
    local textW = W - 3 - 36 - 14
    local th = o.Text and math.ceil(measure(o.Text, 14, Fonts.Note, textW).Y) or 0
    local H = 12 + 22 + (o.Text and (th + 2) or 0) + 16 + 3
    local rot = wobble(2.4)

    Overlay.ToastOrder += 1
    local slot = frame({ Size = UDim2.new(1, 0, 0, 0), LayoutOrder = Overlay.ToastOrder, Parent = Overlay.Toasts })
    local card = frame({ Position = UDim2.fromOffset(340, 0), Size = UDim2.new(1, 0, 0, H), Rotation = rot + 12, Parent = slot })
    corner(line(card, "Shadow", { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -3, 1, -3) }), 3)
    local face = frame({ Size = UDim2.new(1, -3, 1, -3), BackgroundColor3 = Theme[kind[2]], ZIndex = 2, Parent = card })
    corner(face, 3)
    stroke(face, "NoteInk", 2)
    tape(card, 0.5, 1, 56, wobble(7), 4)

    local ic = drawIcon(o.Icon or kind[1], 16, Theme.NoteInk, face, 3)
    ic.Position = UDim2.fromOffset(12, 15)
    text({ Position = UDim2.fromOffset(36, 10), Size = UDim2.new(1, -48, 0, 24), Text = (o.Title or "note"):lower(), TextSize = 19, TextColor3 = Theme.NoteInk, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = face })
    if o.Text then
        text({
            Position = UDim2.fromOffset(36, 34), Size = UDim2.fromOffset(textW, th), Text = o.Text, TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Top, FontFace = Fonts.Note, TextSize = 14, TextColor3 = Theme.NoteInk, ZIndex = 3, Parent = face,
        })
    end
    local bar = frame({ Position = UDim2.new(0, 12, 1, -8), Size = UDim2.new(1, -24, 0, 2), BackgroundColor3 = Theme.NoteInk, BackgroundTransparency = 0.45, ZIndex = 3, Parent = face })
    corner(bar, FULL)

    tween(slot, { Size = UDim2.new(1, 0, 0, H) }, Motion.Slow)
    tween(card, { Position = UDim2.fromOffset(0, 0), Rotation = rot }, Motion.Slow + 0.12, Enum.EasingStyle.Back)

    local gone = false
    local function dismiss()
        if gone then return end
        gone = true
        tween(card, { Position = UDim2.fromOffset(340, -10), Rotation = rot + 16 }, Motion.Slow, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        task.delay(Library.Animations and Motion.Base or 0, function()
            tween(slot, { Size = UDim2.new(1, 0, 0, 0) }, Motion.Base)
        end)
        task.delay(Library.Animations and Motion.Slow + Motion.Base or 0, function() slot:Destroy() end)
    end
    local timer = TweenService:Create(bar, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) })
    timer.Completed:Connect(function(state)
        if state == Enum.PlaybackState.Completed then dismiss() end
    end)
    timer:Play()
    face.MouseEnter:Connect(function()
        if gone then return end
        timer:Pause()
        tween(card, { Rotation = 0 }, Motion.Fast)
    end)
    face.MouseLeave:Connect(function()
        if gone then return end
        timer:Play()
        tween(card, { Rotation = rot }, Motion.Fast)
    end)
    face.InputBegan:Connect(function(input)
        if isClick(input) then dismiss() end
    end)
    return { Dismiss = dismiss }
end

-- watermark
do
    local wm = frame({
        Position = UDim2.fromOffset(18, 16), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Tape, BackgroundTransparency = 0.1, Rotation = -1.2, Visible = false, Parent = TopGui,
    })
    paint(wm, "BackgroundColor3", "Tape")
    pad(wm, 12, 0, 14, 0)
    list(wm, true, 8, nil, Enum.VerticalAlignment.Center)
    local dot = frame({ Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Theme.Pen, LayoutOrder = 1, Parent = wm })
    paint(dot, "BackgroundColor3", "Pen")
    corner(dot, FULL)
    local name = text({ Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Text = "scrapbook", FontFace = Fonts.Marker, TextSize = 15, TextColor3 = Theme.NoteInk, LayoutOrder = 2, Parent = wm })
    local rest = text({ Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Text = "", FontFace = Fonts.Type, TextSize = 12, TextColor3 = Theme.NoteInk, LayoutOrder = 3, Parent = wm })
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
        rest.Text = string.format("%s / %d fps / %d ms / %s", Overlay.Watermark.User, fps, ping, os.date("%H:%M"))
    end)
end

function Library:SetWatermark(v)
    Overlay.Watermark.Frame.Visible = v and true or false
end

function Library:SetWatermarkText(s)
    Overlay.Watermark.Name.Text = tostring(s or "scrapbook"):lower()
end

function Library:SetWatermarkUser(s)
    Overlay.Watermark.User = tostring(s or LocalPlayer.Name)
end

-- keybind list
do
    local kb = frame({ Position = UDim2.new(0, 18, 0.5, -80), Size = UDim2.fromOffset(196, 0), AutomaticSize = Enum.AutomaticSize.Y, Rotation = -1, Visible = false, Parent = TopGui })
    local sh = line(kb, "Shadow", { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -3, 0, 40) })
    corner(sh, 3)
    local face = frame({ Size = UDim2.new(1, -3, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Card, ZIndex = 2, Parent = kb })
    paint(face, "BackgroundColor3", "Card")
    corner(face, 3)
    stroke(face, "Ink", 2)
    list(face, false, 0)
    cardShadow(face, sh, function() return Library.Scale end)
    local head = frame({ Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, ZIndex = 2, Parent = face })
    local t = text({ Position = UDim2.fromOffset(12, 2), Size = UDim2.new(1, -24, 1, 0), Text = "binds", FontFace = Fonts.Marker, TextSize = 16, ZIndex = 3, Parent = head })
    paint(t, "TextColor3", "Ink")
    line(face, "Pen", { Size = UDim2.new(1, 0, 0, 2), LayoutOrder = 2, ZIndex = 2 })
    local body = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, ZIndex = 2, Parent = face })
    pad(body, 0, 0, 0, 6)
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
                local r = frame({ Size = UDim2.new(1, 0, 0, 25), LayoutOrder = n, ZIndex = 2, Parent = kb.Body })
                line(r, "Ruled", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), ZIndex = 2 })
                text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -100, 1, 0), Text = tostring(e.Text or "bind"):lower(), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = on and Theme.Ink or Theme.Faint, ZIndex = 3, Parent = r })
                text({
                    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(84, 18),
                    Text = self:_keyName(e.Value) .. " " .. e.Mode:lower(), FontFace = Fonts.Type, TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = on and Theme.Pen or Theme.Faint, ZIndex = 3, Parent = r,
                })
            end
        end
        if n == 0 then
            text({ Size = UDim2.new(1, 0, 0, 26), Text = "no binds yet", FontFace = Fonts.Note, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Faint, ZIndex = 3, Parent = kb.Body })
        end
    end)
end

-- search
Search = { Results = {}, Rows = {}, Index = 1, Open = false }
do
    local pop, face = popupShell(330)
    local inner = frame({ Size = UDim2.fromScale(1, 1), ZIndex = 52, Parent = face })
    pad(inner, 4, 4, 4, 4)
    list(inner, false, 2)
    Search.Frame, Search.Inner = pop, inner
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
    local box, icon, ul = w.SearchBox, w.SearchIcon, w.SearchLine
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if box:IsFocused() then Search.Run(box.Text) end
    end)
    box.Focused:Connect(function()
        tween(ul, { BackgroundColor3 = Theme.Pen }, Motion.Fast)
        iconColor(icon, Theme.Ink, Motion.Fast)
        Search.Run(box.Text)
    end)
    box.FocusLost:Connect(function(enter)
        tween(ul, { BackgroundColor3 = Theme.Ink }, Motion.Fast)
        iconColor(icon, Theme.Muted, Motion.Fast)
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
        tween(r.Button, { BackgroundTransparency = i == Search.Index and 0.45 or 1 }, Motion.Fast)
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

    local inner = Search.Inner
    for _, ch in ipairs(inner:GetChildren()) do
        if ch:IsA("GuiObject") then ch:Destroy() end
    end
    Search.Rows = {}
    if #Search.Results == 0 then
        local none = text({ Size = UDim2.new(1, 0, 0, 34), Text = "nothing about \"" .. q .. "\" in here", FontFace = Fonts.Note, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 53, Parent = inner })
        paint(none, "TextColor3", "Muted")
    end
    for i, en in ipairs(Search.Results) do
        local b = button({ Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Theme.Mark, BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 52, Parent = inner })
        corner(b, 3)
        local ic = drawIcon(en.Element and "right" or "list", 12, Theme.Pen, b, 53)
        ic.Position = UDim2.new(0, 9, 0.5, -6)
        text({ Position = UDim2.fromOffset(28, 3), Size = UDim2.new(1, -36, 0, 20), Text = en.Text:lower(), TextColor3 = Theme.Ink, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 53, Parent = b })
        text({ Position = UDim2.fromOffset(28, 22), Size = UDim2.new(1, -36, 0, 14), Text = en.Path or "", FontFace = Fonts.Type, TextSize = 11, TextColor3 = Theme.Muted, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 53, Parent = b })
        b.MouseEnter:Connect(function()
            Search.Index = i
            Search.Paint()
        end)
        b.MouseButton1Down:Connect(function() Search.Go(en) end)
        Search.Rows[i] = { Button = b }
    end
    local h = math.max(1, #Search.Results) * 42 - 2 + 8 + POP_EXTRA
    if #Search.Results == 0 then h = 42 + POP_EXTRA end
    local pop = Search.Frame
    pop.Size = UDim2.fromOffset(330, h)
    placePopup(pop, w.SearchShell, 330, h, 8, true)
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
        task.wait(Library.Animations and Motion.Slow or 0)
        RunService.RenderStepped:Wait()
        if not row.Parent then return end
        local s = tab.Scroll
        local k = totalScale(w)
        local y = (row.AbsolutePosition.Y - s.AbsolutePosition.Y) / k + s.CanvasPosition.Y - 60
        local maxY = math.max(0, (s.AbsoluteCanvasSize.Y - s.AbsoluteWindowSize.Y) / k)
        tween(s, { CanvasPosition = Vector2.new(0, math.clamp(y, 0, maxY)) }, Motion.Slow)
        local tw = measure(en.Text, TS).X
        local x0 = row:FindFirstChildWhichIsA("TextLabel") and row:FindFirstChildWhichIsA("TextLabel").Position.X.Offset or 0
        local flash = frame({
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, x0 - 4, 0, 16), Size = UDim2.fromOffset(0, 14),
            BackgroundColor3 = Theme.Mark, Rotation = -1.5, ZIndex = 0, Parent = row,
        })
        corner(flash, 2)
        tween(flash, { Size = UDim2.fromOffset(tw + 10, 14) }, Motion.Slow, Enum.EasingStyle.Quad)
        task.wait(1.4)
        tween(flash, { BackgroundTransparency = 1 }, 0.8, Enum.EasingStyle.Sine)
        task.delay(0.9, function() flash:Destroy() end)
    end)
end

function Search.Focus()
    local w = Search.Window
    if not w then return end
    if not w.Visible then w:SetVisible(true) end
    task.defer(function() w.SearchBox:CaptureFocus() end)
end

-- intro
function Window:PlayIntro(str)
    local w = self
    local name = tostring(str or w.Title):lower()
    local skip, done = false, false

    local holder = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -170), Size = UDim2.fromOffset(370, 210), Rotation = -14, ZIndex = 300, Parent = TopGui })
    local sc = new("UIScale", { Scale = 0.7, Parent = holder })
    corner(line(holder, "Shadow", { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -6, 1, -6), ZIndex = 300 }), 6)
    local sheet = frame({ Size = UDim2.new(1, -6, 1, -6), BackgroundColor3 = Theme.Paper, ZIndex = 301, Parent = holder })
    paint(sheet, "BackgroundColor3", "Paper")
    corner(sheet, 6)
    stroke(sheet, "Ink", 2.5)
    for i = 1, 19 do line(sheet, "Grid", { Position = UDim2.fromOffset(i * 18, 0), Size = UDim2.new(0, 1, 1, 0), ZIndex = 301 }) end
    for i = 1, 11 do line(sheet, "Grid", { Position = UDim2.fromOffset(0, i * 18), Size = UDim2.new(1, 0, 0, 1), ZIndex = 301 }) end

    local tapes = { tape(holder, 0.14, 6, 64, -30, 310, "Washi1"), tape(holder, 0.86, 6, 64, 26, 310, "Tape") }
    for _, t in ipairs(tapes) do t.Visible = false end

    local tw = measure(name, 46, Fonts.Marker).X
    local swipe = line(sheet, "Mark", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, -tw / 2 - 10, 0, 98), Size = UDim2.fromOffset(0, 20), Rotation = -2, ZIndex = 302 })
    corner(swipe, 3)
    marker(swipe)
    local title = text({ Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 60), Text = name, FontFace = Fonts.Marker, TextSize = 46, TextXAlignment = Enum.TextXAlignment.Center, MaxVisibleGraphemes = 0, ZIndex = 303, Parent = sheet })
    paint(title, "TextColor3", "Ink")
    local by = text({ Position = UDim2.fromOffset(0, 128), Size = UDim2.new(1, 0, 0, 26), Text = "by " .. tostring(w.User), FontFace = Fonts.Note, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, Rotation = -10, ZIndex = 303, Parent = sheet })
    paint(by, "TextColor3", "Pen")
    local star = themedIcon("sparkle", 22, "Pen", sheet, 303)
    star.AnchorPoint = Vector2.new(0.5, 0.5)
    star.Position = UDim2.new(0.5, tw / 2 + 22, 0, 62)
    star.Visible = false
    local starScale = new("UIScale", { Scale = 0, Parent = star })
    local hit = button({ Size = UDim2.fromScale(1, 1), ZIndex = 320, Parent = holder })
    hit.MouseButton1Click:Connect(function() skip = true end)

    local function pause(t)
        local e = 0
        while e < t and not skip and not Library.Unloaded do e += RunService.Heartbeat:Wait() end
    end
    local function finish()
        if done then return end
        done = true
        if Library.Unloaded then holder:Destroy() return end
        tween(holder, { Position = UDim2.new(0.5, 60, 1, 260), Rotation = 18 }, 0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        task.delay(0.16, function()
            if not Library.Unloaded then w:SetVisible(true) end
        end)
        task.delay(0.6, function() holder:Destroy() end)
    end

    task.spawn(function()
        tween(holder, { Position = UDim2.new(0.5, 0, 0.5, -24), Rotation = -3 }, 0.6, Enum.EasingStyle.Back)
        tween(sc, { Scale = 1 }, 0.6, Enum.EasingStyle.Back)
        pause(0.42)
        for _, t in ipairs(tapes) do
            if skip then break end
            local goal = t.Size
            t.Size = UDim2.fromOffset(goal.X.Offset * 1.6, goal.Y.Offset * 1.6)
            t.BackgroundTransparency = 1
            t.Visible = true
            tween(t, { Size = goal, BackgroundTransparency = 0.2 }, 0.16, Enum.EasingStyle.Quad)
            pause(0.1)
        end
        pause(0.12)
        local n = utf8.len(name) or #name
        for i = 1, n do
            if skip then break end
            title.MaxVisibleGraphemes = i
            pause(0.07)
        end
        title.MaxVisibleGraphemes = -1
        if not skip then
            tween(swipe, { Size = UDim2.fromOffset(tw + 20, 20) }, 0.32, Enum.EasingStyle.Quad)
            pause(0.24)
            tween(by, { TextTransparency = 0, Rotation = -4 }, 0.3, Enum.EasingStyle.Back)
            star.Visible = true
            tween(starScale, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
            tween(star, { Rotation = 20 }, 0.6)
            pause(0.85)
        end
        finish()
    end)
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
    local mb = button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 72), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Theme.Mark, Rotation = -6, Parent = TopGui })
    paint(mb, "BackgroundColor3", "Mark")
    corner(mb, FULL)
    stroke(mb, "Ink", 2.5)
    local g = text({ Size = UDim2.fromScale(1, 1), Text = "e", FontFace = Fonts.Marker, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Parent = mb })
    paint(g, "TextColor3", "NoteInk")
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
Library.Prefs = { watermark = true, keybinds = false, intro = true }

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
    if type(p.mark) == "string" then
        local c = fromHex(p.mark)
        if c then self:SetHighlighter(c) end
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
    local page = self:AddPage({ Name = "Settings", Icon = "gear", Description = "interface, pens and your saved configs", Bottom = true, Color = Color3.fromRGB(236, 233, 224) })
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
    general:AddToggle("ui_intro", {
        Text = "Intro on launch", Default = L.Prefs.intro ~= false, NoSave = true, Depends = "ui_animations",
        Callback = function(v) L:_setSetting("intro", v) end,
    })
    general:AddButton({ Text = "Center window", Icon = "target", Callback = function() self:Center() end })

    local theme = ui:AddCard({ Title = "Pens", Side = 2 })
    local custom
    local swatches = theme:AddSwatches("ui_pen_preset", {
        Text = "Pen", Values = L.Pens, Default = Theme.Pen, NoSave = true,
        Callback = function(c)
            L:SetAccent(c)
            L:_setSetting("accent", hex(c))
            if custom then custom:Set(c, true) end
        end,
    })
    custom = theme:AddColor("ui_pen", {
        Text = "Mix your own", Default = Theme.Pen, NoSave = true,
        Callback = function(c)
            L:SetAccent(c)
            L:_setSetting("accent", hex(c))
            swatches:Set(c, true)
        end,
    })
    theme:AddSwatches("ui_mark", {
        Text = "Highlighter", Values = { L.Notes[1], L.Notes[2], L.Notes[3], L.Notes[4], L.Notes[5] }, Default = Theme.Mark, NoSave = true,
        Callback = function(c)
            L:SetHighlighter(c)
            L:_setSetting("mark", hex(c))
        end,
    })
    local bases = {}
    for name in pairs(L.Bases) do table.insert(bases, name) end
    table.sort(bases)
    theme:AddDropdown("ui_base", {
        Text = "Paper", Values = bases, Default = L.BaseName, NoSave = true, Width = 110,
        Callback = function(v)
            L:SetBase(v)
            L:_setSetting("base", v)
        end,
    })

    local about = ui:AddCard({ Title = "About", Side = 2 })
    about:AddParagraph({ Title = "scrapbook " .. L.Version, Text = "made by yari. settings save to " .. L.Folder .. "/settings.json and configs to " .. L.Folder .. "/configs." })
    about:AddButtons({
        { Text = "Replay intro", Icon = "sparkle", Callback = function()
            self:SetVisible(false)
            task.delay(0.3, function() self:PlayIntro() end)
        end },
        { Text = "Unload", Icon = "power", Style = "danger", Confirm = true, Callback = function() L:Unload() end },
    })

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
    if env.ScrapbookUI == self then env.ScrapbookUI = nil end
end

Library.Util = {
    new = new, frame = frame, text = text, button = button, corner = corner, stroke = stroke, pad = pad,
    list = list, tween = tween, connect = connect, paint = paint, drawIcon = drawIcon, iconColor = iconColor,
    hex = hex, fromHex = fromHex, Theme = Theme, Fonts = Fonts, Motion = Motion, shadowed = shadowed, tape = tape,
}

Library:_loadSettings()
return Library
