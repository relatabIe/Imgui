local Players     = game:GetService("Players")
local Lighting    = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local LIB_URL = "https://raw.githubusercontent.com/relatabIe/Imgui/main/Fruitgeraeroyams.cc/lib.lua"
local Library
if isfile and readfile and isfile("example-ui/lib.lua") then
    Library = loadstring(readfile("example-ui/lib.lua"))()
else
    Library = loadstring(game:HttpGet(LIB_URL))()
end
local U = Library.Util
local Theme = Library.Theme
local Fonts = Library.Fonts

local LocalPlayer = Players.LocalPlayer
local NAME = "yari"
local SKIP_BOOT = false

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- shared widgets

local Spectrum = { Bars = 48, Sensitivity = 1, Smoothing = 0.55, Bass = 0, Peaks = true, Mirror = false, Energy = 0.8 }
local SPECTRUM_DATA
local Recorded

local function recorded(x, t)
    if not Recorded then
        if not SPECTRUM_DATA then return 0 end
        local digits = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        local raw = SPECTRUM_DATA:gsub("%s", "")
        Recorded = { frames = #raw // 48 }
        for i = 1, #raw do Recorded[i] = (digits:find(raw:sub(i, i), 1, true) - 1) / 63 end
    end
    local n = Recorded.frames
    local pos = (t * 20) % n
    local f0 = math.floor(pos)
    local f1, ft = (f0 + 1) % n, pos - f0
    local bx = x * 47
    local b0 = math.floor(bx)
    local b1, bt = math.min(47, b0 + 1), bx - b0
    local function at(f, b) return Recorded[f * 48 + b + 1] end
    local a = at(f0, b0) + (at(f0, b1) - at(f0, b0)) * bt
    local b = at(f1, b0) + (at(f1, b1) - at(f1, b0)) * bt
    return a + (b - a) * ft
end

local function loudness()
    local best = 0
    for _, s in ipairs(SoundService:GetDescendants()) do
        if s:IsA("Sound") and s.IsPlaying then best = math.max(best, s.PlaybackLoudness) end
    end
    for _, s in ipairs(workspace:GetDescendants()) do
        if s:IsA("Sound") and s.IsPlaying then best = math.max(best, s.PlaybackLoudness) end
    end
    return best > 0 and math.clamp(best / 600, 0, 1) or nil
end

local function makeVisualizer(parent)
    local box = U.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Group, Parent = parent })
    U.paint(box, "BackgroundColor3", "Group")
    U.stroke(box, "FieldEdge")

    U.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(115, 115, 115), Color3.fromRGB(200, 200, 200)), Parent = box })
    U.label({ Text = "live", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 3), Size = UDim2.fromOffset(40, 14), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = box }, "TextOff")

    local area = U.frame({ Position = UDim2.fromOffset(6, 11), Size = UDim2.new(1, -12, 1, -17), ClipsDescendants = true, Parent = box })

    for q = 1, 3 do
        local line = U.frame({ Position = UDim2.new(0, 0, q / 4, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme.GroupEdge, BackgroundTransparency = 0.55, Parent = area })
        U.paint(line, "BackgroundColor3", "GroupEdge")
    end

    local bars, values, peaks = {}, {}, {}
    local function rebuild(n)
        for _, b in ipairs(bars) do b.bar:Destroy(); b.cap:Destroy() end
        table.clear(bars)
        for i = 1, n do
            local bar = U.frame({ AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0, Parent = area })
            local g = U.new("UIGradient", { Rotation = 90, Parent = bar })
            U.themed(function(t) g.Color = ColorSequence.new(t.AccentHi, t.AccentLo) end)
            local cap = U.frame({ AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = rgb(235, 210, 195), BackgroundTransparency = 0, Parent = area })
            bars[i] = { bar = bar, cap = cap }
            values[i], peaks[i] = values[i] or 0, peaks[i] or 0
        end
    end
    rebuild(Spectrum.Bars)

    local stop = U.onRender(function(dt)
        if not box.Parent then return end
        dt = dt or 1 / 60
        local n = Spectrum.Bars
        if #bars ~= n then rebuild(n) end
        local w, h = U.units(area.AbsoluteSize.X), U.units(area.AbsoluteSize.Y)
        local bw = w / n
        local t = os.clock()
        local real = loudness()
        for i = 1, n do
            local x = (i - 1) / math.max(1, n - 1)
            if Spectrum.Mirror then x = math.abs(x - 0.5) * 2 end

            local target = recorded(x, t) * (real and (0.3 + real) or Spectrum.Energy / 0.8)
            target *= 1 + Spectrum.Bass * (1 - x) ^ 2
            target = math.clamp(target * Spectrum.Sensitivity, 0.02, 1)
            values[i] += (target - values[i]) * (1 - Spectrum.Smoothing ^ (dt * 60 / 4))
            peaks[i] = math.max(values[i], peaks[i] - dt * 0.35)
            local b = bars[i]
            local bh = math.floor(values[i] * h + 0.5)
            b.bar.Position = UDim2.fromOffset(math.floor((i - 1) * bw), h)
            b.bar.Size = UDim2.fromOffset(math.max(1, math.floor(bw) - 1), bh)
            b.cap.Visible = Spectrum.Peaks

            b.cap.Position = UDim2.fromOffset(math.floor((i - 1) * bw), h - math.floor(peaks[i] * h + 0.5) - 1)
            b.cap.Size = UDim2.fromOffset(math.max(1, math.floor(bw) - 1), 2)
        end
    end)
    box.Destroying:Connect(stop)
    return box
end

local function makeEspPreview(parent)
    local box = U.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Group, Parent = parent })
    U.paint(box, "BackgroundColor3", "Group")
    U.stroke(box, "FieldEdge")

    local view = U.new("ViewportFrame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 8), Size = UDim2.new(0, 120, 1, -40),
        BackgroundTransparency = 1, Ambient = Color3.new(1, 1, 1), LightColor = Color3.new(0, 0, 0), Parent = box,
    })
    local camera = U.new("Camera", { FieldOfView = 30, Parent = view })
    view.CurrentCamera = camera

    local function silhouette()
        view:ClearAllChildren()
        camera = U.new("Camera", { FieldOfView = 30, Parent = view })
        view.CurrentCamera = camera
        local model = Instance.new("Model")
        local char = LocalPlayer.Character
        if char then
            char.Archivable = true
            local ok, copy = pcall(function() return char:Clone() end)
            if ok and copy then
                for _, d in ipairs(copy:GetDescendants()) do
                    if d:IsA("BasePart") then
                        d.Color, d.Material, d.Anchored = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true
                        if d:IsA("MeshPart") then d.TextureID = "" end
                        if d.Name == "HumanoidRootPart" then d.Transparency = 1 end
                    elseif d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance") or d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
                        d:Destroy()
                    elseif d:IsA("SpecialMesh") then
                        d.TextureId = ""
                    elseif d:IsA("Clothing") or d:IsA("ShirtGraphic") then
                        d:Destroy()
                    elseif d:IsA("Humanoid") then
                        d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                    end
                end
                model = copy
            end
        end
        if #model:GetChildren() == 0 then

            for _, p in ipairs({ { 0, 4.5, 0, 1.2, 1.2, 1.2 }, { 0, 3, 0, 2, 2, 1 }, { -1.5, 3, 0, 1, 2, 1 }, { 1.5, 3, 0, 1, 2, 1 }, { -0.5, 1, 0, 1, 2, 1 }, { 0.5, 1, 0, 1, 2, 1 } }) do
                U.new("Part", { Anchored = true, Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic, Position = Vector3.new(p[1], p[2], p[3]), Size = Vector3.new(p[4], p[5], p[6]), Parent = model })
            end
        end
        model.Parent = view
        local cf, size = model:GetBoundingBox()
        local dist = (size.Y / 2) / math.tan(math.rad(camera.FieldOfView / 2)) * 1.08 + size.Z
        camera.CFrame = CFrame.lookAt((cf * CFrame.new(0, 0, -dist)).Position, cf.Position)
    end
    task.spawn(function()
        if not LocalPlayer.Character then LocalPlayer.CharacterAdded:Wait() end
        if not LocalPlayer:HasAppearanceLoaded() then LocalPlayer.CharacterAppearanceLoaded:Wait() end
        task.wait(0.3)
        silhouette()
    end)
    LocalPlayer.CharacterAppearanceLoaded:Connect(function() task.wait(0.5); silhouette() end)

    local esp = U.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = view.Position, Size = UDim2.new(0, 70, 1, -40), ZIndex = 3, Parent = box })
    U.new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1, Parent = esp })
    local outline = U.frame({ Position = UDim2.fromOffset(-1, -1), Size = UDim2.new(1, 2, 1, 2), ZIndex = 2, Parent = esp })
    U.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Parent = outline })

    local name = U.label({ Text = NAME, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -3), Size = UDim2.fromOffset(120, 14), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = esp }, "TextHi")
    local hpBack = U.frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0, -4, 0, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = rgb(20, 20, 20), ZIndex = 4, Parent = esp })
    local hpFill = U.frame({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.87), BackgroundColor3 = rgb(225, 225, 225), ZIndex = 5, Parent = hpBack })
    local hpText = U.label({ Text = "87", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0, -9, 0, 0), Size = UDim2.fromOffset(30, 14), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = esp }, "TextHi")
    local flags = U.label({ Text = "Scoped\nArmor\nReloading", Position = UDim2.new(1, 6, 0, -2), Size = UDim2.fromOffset(90, 48), TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 0.95, ZIndex = 4, Parent = esp }, "TextHi")

    local obj = {}
    function obj:SetHealth(v)
        hpFill.Size = UDim2.fromScale(1, v / 100)
        hpText.Text = tostring(math.floor(v + 0.5))
    end
    function obj:Show(part, on)
        if part == "box" then esp:FindFirstChildOfClass("UIStroke").Enabled = on; outline:FindFirstChildOfClass("UIStroke").Enabled = on
        elseif part == "name" then name.Visible = on
        elseif part == "health bar" then hpBack.Visible = on
        elseif part == "health number" then hpText.Visible = on
        elseif part == "tags" then flags.Visible = on end
    end

    local function fit()
        local hgt = U.units(box.AbsoluteSize.Y) - 40
        view.Size = UDim2.fromOffset(hgt * 0.75, hgt)
        esp.Size = UDim2.fromOffset(math.floor(hgt * 0.36), hgt)
    end
    box:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    task.defer(fit)
    return obj
end

local Playlist = {
    { title = "mrrp in the club (nya mix)", artist = "dj whiskers", length = 192 },
    { title = "blep lord anthem", artist = "the bleps", length = 167 },
    { title = "3am zoomies (sped up)", artist = "kitten collective", length = 150 },
    { title = "yari lullaby", artist = "yari", length = 220 },
}
local Music = { index = 1, time = 60, playing = true, shuffle = false, loop = false, listeners = {} }
function Music:Track() return Playlist[self.index] end
function Music:Go(delta)
    if self.shuffle and delta ~= 0 then
        self.index = math.random(1, #Playlist)
    else
        self.index = (self.index - 1 + delta) % #Playlist + 1
    end
    self.time = 0
    for _, fn in ipairs(self.listeners) do fn(true) end
end
function Music:OnChange(fn) table.insert(self.listeners, fn) end
U.onRender(function(dt)
    if not Music.playing then return end
    Music.time += dt or 0
    if Music.time >= Music:Track().length then
        if Music.loop then Music.time = 0 else Music:Go(1) end
    end
end)

local function clock(sec)
    sec = math.floor(sec)
    return string.format("%d:%02d", sec // 60, sec % 60)
end

-- boot flow

local function boot()
    local dialog = Library:CreateDialog({ Title = "example", Size = Vector2.new(490, 120), Padding = 8 })
    dialog.OnClose = function() Library:Unload() end

    local function morph(width, build)
        local c = dialog:Clear(0.12)
        build(c)
        dialog.Holder.Visible = false
        task.wait(0.12)
        dialog:Resize(Vector2.new(width, dialog:FitHeight()), 0.35).Completed:Wait()
        dialog.Holder.Visible = true
        dialog:FadeIn(0.2)
        return c
    end

    local c = dialog.Container
    c:AddHeader({ Icon = "user", Title = "starting up", Text = "checking for updates" })
    c:AddSpacer(4)
    local bar = c:AddProgress({ Text = "fetching" })
    task.wait()
    dialog.Root.Size = UDim2.fromOffset(490, dialog:FitHeight())
    for i, step in ipairs({ "fetching", "fetching", "verifying", "unpacking", "done" }) do
        bar:Set(i / 5, step, 0.35)
        task.wait(0.45)
    end
    task.wait(0.2)

    local signedIn = Instance.new("BindableEvent")
    local user, _pass
    morph(594, function(s)
        s:AddHeader({ Icon = "user", Title = "sign in", Text = "enter your account to continue" })
        s:AddSpacer(6)
        user = s:AddTextbox({ Text = "username", Default = NAME })
        s:AddSpacer(2)
        _pass = s:AddTextbox({ Text = "password", Password = true, OnEnter = function() signedIn:Fire() end })
        s:AddSpacer(6)
        s:AddButton({ Text = "login", Accent = true, Callback = function() signedIn:Fire() end })
    end)
    signedIn.Event:Wait()

    local name = (user.Value ~= "" and user.Value) or NAME
    local prep
    morph(504, function(s)
        s:AddHeader({ Icon = "user", Title = "signing in", Text = name })
        s:AddSpacer(4)
        prep = s:AddProgress({ Text = "preparing" })
    end)
    for _, v in ipairs({ 0.2, 0.45, 0.63, 0.81, 1 }) do
        prep:Set(v, nil, 0.3)
        task.wait(0.35)
    end
    task.wait(0.15)

    local chosen = Instance.new("BindableEvent")
    local games = {
        { name = "this place", status = "undetected", build = "build 10.3", expires = "30 days", updated = "06/12/2026", icon = "monitor" },
        { name = "universal", status = "undetected", build = "build 4.1", expires = "30 days", updated = "01/12/2026", icon = "globe" },
        { name = "sandbox", status = "updating", build = "build 2.7", expires = "30 days", updated = "28/11/2026", icon = "grid" },
        { name = "obby time", status = "undetected", build = "build 1.9", expires = "12 days", updated = "15/11/2026", icon = "folder" },
    }
    morph(794, function(s)
        local details
        s:AddCustom(330, function(row)
            local left = U.frame({ Size = UDim2.new(1, -232, 1, 0), Parent = row })
            local right = U.frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 224, 1, 0), Parent = row })

            local g = Library:CreateGroup(left, "games")
            local rows = {}
            for _, gm in ipairs(games) do
                table.insert(rows, { Cells = { gm.name, gm.status }, Indent = 2, Colors = { "Text", gm.status == "updating" and "Text" or "TextOff" } })
            end
            local lv = g:AddList({ Rows = rows, RowHeight = 24, Height = 288, AccentSelected = true, Columns = { { X = 0, XO = 8, W = 1, WO = -110 }, { X = 1, XO = -100, W = 0, WO = 92, Align = "Right" } } })
            for i, gm in ipairs(games) do
                local cell = lv:Cell(i, 1)
                U.icon(cell.Parent, gm.icon, "TextDim", { Position = UDim2.fromOffset(10, 5) })
            end

            local d = Library:CreateGroup(right, "details")
            local head = d:AddStat("", "", { Height = 17 })
            head.Left.FontFace, head.Left.TextColor3 = Fonts.Bold, Theme.TextHi
            head.Left.Size = UDim2.fromScale(0.6, 1)
            head.Right.TextColor3 = Theme.TextOff
            local status = d:AddStat("status", "")
            local expires = d:AddStat("expires in", "")
            local updated = d:AddStat("updated", "")
            d:AddDivider()
            d:AddLabel({ Text = "launch options", Dim = true, Wrap = false })
            d:AddToggle({ Text = "run game", Default = true })
            d:AddSpacer(64)
            d:AddButtons({
                { Text = "load", Accent = true, Callback = function() chosen:Fire() end },
                { Text = "exit", Callback = function() Library:Unload() end },
            })
            details = function(gm)
                head.Left.Text, head.Right.Text = gm.name, gm.build
                status:Set(gm.status); expires:Set(gm.expires); updated:Set(gm.updated)
            end
            lv:OnChanged(function(r) for _, gm in ipairs(games) do if gm.name == r.Cells[1] then details(gm) end end end)
            lv:Select(1, true)
            details(games[1])
        end)
        local ready = s:AddProgress({ Text = "ready to load" })
        ready:Set(1, nil, 0.6)
    end)
    chosen.Event:Wait()
    dialog:Destroy()
    task.wait(0.18)
end

if not SKIP_BOOT then boot() end
if Library.Unloaded then return end

-- main window
local Window = Library:CreateWindow({ Title = "example", User = NAME, SubText = "Roblox", Size = Vector2.new(690, 650), Visible = false })

local Controls = Window:AddTab("Controls")
local Visuals  = Window:AddTab("Visuals")
local MusicTab = Window:AddTab("Music")
local PlayersTab = Window:AddTab("Players")
local Scripts  = Window:AddTab("Scripts")
local Settings = Window:AddTab("Settings")

-- controls / toggles
do
    local page = Controls:AddSubTab("Toggles", "toggle")

    local g = page:AddGroup("toggles", 1)
    g:AddToggle({ Text = "big toggle", Default = true, Flag = "BigToggle" })
    g:AddToggle({ Text = "panic button", Default = true, Flag = "Panic" }):AddKeybind({ Default = "M4" })
    g:AddToggle({ Text = "paint job", Default = true }):AddColor({ Default = rgb(118, 118, 124) })
    local greedy = g:AddToggle({ Text = "greedy toggle", Default = true })
    greedy:AddColor({ Default = rgb(98, 206, 120) })
    greedy:AddKeybind({ Default = Enum.KeyCode.F, Hidden = true })
    g:AddToggle({ Text = "locked (ask yari)", Disabled = true })
    g:AddToggle({ Text = "smol toggle" })
    g:AddToggle({ Text = "zoomies", Default = true })
    g:AddToggle({ Text = "cog of wisdom", Default = true }):AddSettings(function(c)
        c:AddToggle({ Text = "extra wise", Default = true })
        c:AddSlider({ Text = "wisdom", Default = 42, Suffix = "%" })
        c:AddDropdown({ Text = "flavour", Options = { "tuna", "salmon", "chicken" } })
    end)
    g:AddToggle({ Text = "what does this do", Default = true, Info = "it does a thing. probably." })
    g:AddToggle({ Text = "tail wag stepper", Default = true }):AddStepper({ Default = 3, Min = 0, Max = 9 })

    local b = page:AddGroup("buttons", 1)
    local boops = 0
    local counter
    local function boop(n)
        boops += n
        counter:Set(boops == 0 and "booped 0 times. why" or ("booped " .. boops .. (boops == 1 and " time. more" or " times. nya")))
    end
    b:AddButton({ Text = "boop me", Callback = function() boop(1) end })
    b:AddButton({ Text = "boop me harder", Accent = true, Callback = function() boop(5) end })
    b:AddButton({ Text = "can't boop me", Disabled = true })
    b:AddButtons({ { Text = "new" }, { Text = "rename" } })
    b:AddButtons({ { Text = "yes" }, { Text = "no" }, { Text = "mrrp", Callback = function() Library:Notify({ Title = "mrrp", Text = "mrrp right back at you" }) end } })
    counter = b:AddLabel({ Text = "booped 0 times. why", Dim = true })

    local t1 = page:AddTabbox({ "sweaty", "cuddly" }, 1)
    for _, row in ipairs({ { "box", true }, { "name", true }, { "health", false }, { "distance", false } }) do
        t1.Tabs.sweaty:AddToggle({ Text = row[1], Default = row[2] }):AddColor({ Default = rgb(120, 120, 126) })
    end
    for _, row in ipairs({ { "hugs", true }, { "headpats", true }, { "blankets", false } }) do
        t1.Tabs.cuddly:AddToggle({ Text = row[1], Default = row[2] }):AddColor({ Default = rgb(120, 120, 126) })
    end

    local t2 = page:AddTabbox({ "morning", "afternoon", "3am" }, 1)
    for _, row in ipairs({ { "coffee", true }, { "toast", false }, { "cereal", false }, { "more coffee", true } }) do
        t2.Tabs.morning:AddToggle({ Text = row[1], Default = row[2] }):AddColor({ Default = rgb(120, 120, 126) })
    end
    for _, row in ipairs({ { "nap", true }, { "snack", true }, { "pretend to work", false } }) do
        t2.Tabs.afternoon:AddToggle({ Text = row[1], Default = row[2] })
    end
    for _, row in ipairs({ { "zoomies", true }, { "knock things off tables", true }, { "sleep", false } }) do
        t2.Tabs["3am"]:AddToggle({ Text = row[1], Default = row[2] })
    end

    local k = page:AddGroup("toggles with kittens", 2)
    local parent = k:AddToggle({ Text = "parent toggle (hi uwu)", Default = true })
    local kids = parent:AddExtras()
    kids:AddSlider({ Text = "kitten slider", Default = 25 })
    kids:AddDropdown({ Text = "kitten dropdown", Options = { "first", "second", "third" } })
    kids:AddToggle({ Text = "sub toggle", Default = true })
    local grand = kids:AddToggle({ Text = "grandparent", Default = true }):AddExtras()
    grand:AddSlider({ Text = "grandkid slider", Default = 15 })
    local great = grand:AddToggle({ Text = "great grandparent", Default = true }):AddExtras()
    great:AddSlider({ Text = "ancient slider", Default = 3, Max = 10 })
    great:AddToggle({ Text = "dust" })
    k:AddToggle({ Text = "a sibling, ignored" })
    local sleepy = k:AddToggle({ Text = "sleepy cat parent" }):AddExtras({ Open = false })
    sleepy:AddToggle({ Text = "dreaming", Default = true })
    sleepy:AddSlider({ Text = "snore volume", Default = 30, Suffix = "%" })
    k:AddSubmenu({ Text = "sock drawer", Build = function(c)
        c:AddToggle({ Text = "left sock", Default = true })
        c:AddToggle({ Text = "right sock" })
        c:AddToggle({ Text = "the third sock (??)" })
    end })

    local h = page:AddGroup("hotkeys", 2)
    h:AddKeybind({ Text = "menu thing", Default = Enum.KeyCode.Insert, Hidden = true })
    h:AddKeybind({ Text = "mouse button four", Default = "M4", Hidden = true })
    h:AddKeybind({ Text = "mouse button five", Default = "M5", Hidden = true })
    h:AddKeybind({ Text = "the f key", Default = Enum.KeyCode.F, Hidden = true })
    h:AddKeybind({ Text = "caps lock (mrrp)", Default = Enum.KeyCode.CapsLock, Hidden = true })
    h:AddKeybind({ Text = "zoomies key", Default = Enum.KeyCode.Space, Hidden = true })
    h:AddKeybind({ Text = "delete everything", Default = Enum.KeyCode.Delete, Hidden = true })
    h:AddKeybind({ Text = "unbound, free", Hidden = true })
    h:AddKeybind({ Text = "hold to purr", Default = Enum.KeyCode.V, Mode = "hold", Checkbox = true })
    h:AddKeybind({ Text = "toggle to chill", Default = Enum.KeyCode.C, Checkbox = true })
    h:AddLabel({ Text = "click a key, then press the new one. right click it for hold, toggle or always on. owo", Dim = true })

    local s = page:AddGroup("scroll fade", 2, { MaxHeight = 130 })
    for i = 1, 14 do
        s:AddToggle({ Text = string.format("keep scrolling %02d", i), Default = i == 1 })
    end
end

-- controls / sliders
do
    local page = Controls:AddSubTab("Sliders", "sliders")

    local w = page:AddGroup("whole number sliders", 1)
    w:AddSlider({ Text = "tail wag speed", Default = 500, Max = 1000, Suffix = " rpm" })
    w:AddSlider({ Text = "cringe level", Style = "bar", Default = 70, Suffix = "%" })
    w:AddSlider({ Text = "ping tolerance", Default = 6, Max = 17, Suffix = "ms", Range = true })
    w:AddSlider({ Text = "treats owned", Default = 12, Max = 50, Below = true })
    w:AddSlider({ Text = "left or right", Default = -20, Min = -100, Max = 100, Center = true })
    w:AddSlider({ Text = "wag, with buttons", Default = 0, Max = 1000, Suffix = " rpm", Buttons = true, Step = 10 })
    w:AddSlider({ Text = "cringe, with buttons", Style = "bar", Default = 1, Max = 10, Buttons = true })
    w:AddSlider({ Text = "ping, with buttons", Default = 0, Max = 17, Suffix = "ms", Buttons = true, Range = true })
    w:AddSlider({ Text = "lean, with buttons", Default = -50, Min = -100, Max = 100, Center = true, Buttons = true, Step = 10 })
    w:AddLabel({ Text = "whole numbers only. a range of 100 or more steps by 10 (sorry nya)", Dim = true })

    local n = page:AddGroup("nap time sliders", 1)
    n:AddSlider({ Text = "sleepy kitty slider", Style = "bar", Default = 30, Suffix = "%", Disabled = true })
    n:AddSlider({ Text = "loaf slider", Default = 0.5, Max = 1, Decimals = 2, Below = true, Disabled = true })
    n:AddSlider({ Text = "on break", Default = 5, Max = 10, Buttons = true, Range = true, Disabled = true })
    n:AddLabel({ Text = "these are disabled. they are napping. mrrp", Dim = true })

    local f = page:AddGroup("wobbly number sliders", 2)
    f:AddSlider({ Text = "fov", Default = 4.04, Max = 10, Decimals = 2, Suffix = "deg" })
    f:AddSlider({ Text = "fluff opacity", Style = "bar", Default = 37, Suffix = "%" })
    f:AddSlider({ Text = "microwave timer", Default = 0.5, Max = 2, Decimals = 1, Suffix = "s", Range = true })
    f:AddSlider({ Text = "mystery number", Default = 0.39, Max = 1, Decimals = 2, Below = true })
    f:AddSlider({ Text = "ear twitch", Default = -0.35, Min = -1, Max = 1, Decimals = 2, Center = true })
    f:AddSlider({ Text = "bar, with buttons", Style = "bar", Default = 0, Max = 10, Decimals = 1, Buttons = true, Step = 0.1 })
    f:AddSlider({ Text = "under, with buttons", Default = 0, Max = 1, Decimals = 2, Below = true, Buttons = true, Step = 0.01 })
    f:AddSlider({ Text = "twitch, with buttons", Default = -1, Min = -1, Max = 1, Decimals = 2, Center = true, Buttons = true, Step = 0.05 })
    f:AddLabel({ Text = "click a number to type one. enter keeps it, escape runs away. owo", Dim = true })

    local z = page:AddGroup("slider zoo", 2)
    z:AddSlider({ Text = "tiny slider", Style = "bar", Default = 2, Max = 3 })
    z:AddSlider({ Text = "chonky slider", Default = 640, Max = 1000, Buttons = true, Step = 10 })
    z:AddSlider({ Text = "meow volume", Default = 55, Suffix = "%", Below = true })
    z:AddSlider({ Text = "gravity (lol)", Default = 9.8, Max = 20, Decimals = 1, Suffix = "m/s" })
    z:AddSlider({ Text = "temperature", Default = -4, Min = -20, Max = 40, Suffix = " deg", Center = true })
    z:AddSlider({ Text = "loading bar", Default = 99, Suffix = "%" })
end

-- controls / pickers
do
    local page = Controls:AddSubTab("Pickers", "pen")

    local d = page:AddGroup("dropdowns", 1)
    d:AddDropdown({ Text = "dropdown of destiny", Options = { "option a", "option b", "option c" } })
    d:AddDropdown({ Text = "what's for dinner", Multi = true, Options = { "pizza", "tacos", "soup", "cereal", "noodles" }, Default = { "pizza", "tacos", "soup", "cereal", "noodles" } })
    d:AddDropdown({ Text = "pick a day", Options = { "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday" }, Default = "wednesday" })
    d:AddDropdown({ Text = "closed for lunch", Options = { "option a", "option b" }, Default = "option b", Disabled = true })
    d:AddDropdown({ Text = "also closed", Multi = true, Options = { "pizza", "tacos" }, Default = { "pizza", "tacos" }, Disabled = true })

    local p = page:AddGroup("paw palette", 1)
    for _, c in ipairs({
        { "sky", rgb(118, 152, 222) }, { "grass", rgb(96, 186, 104) }, { "sunburn", rgb(214, 98, 98) }, { "grape soda", rgb(136, 88, 196) },
        { "toe beans", rgb(196, 168, 108) }, { "mint", rgb(122, 216, 176) }, { "blush", rgb(86, 66, 112) }, { "ghost", rgb(150, 150, 150) },
    }) do
        p:AddColor({ Text = c[1], Default = c[2] })
    end

    local l = page:AddGroup("the long list", 1)
    local first = { "sleepy kitten", "angry toaster", "fluffy sock", "wobbly bun", "suspicious lamp", "tiny kitten", "sleepy sock", "angry bun" }
    local adj = { "sleepy", "angry", "fluffy", "wobbly", "suspicious", "tiny" }
    local noun = { "kitten", "toaster", "sock", "bun", "lamp" }
    local rows = {}
    for i = 1, 30 do
        local base = first[i] or (adj[(i * 7) % #adj + 1] .. " " .. noun[(i * 3) % #noun + 1])
        rows[i] = { base .. " " .. i }
    end
    local count
    local search = l:AddTextbox({ Icon = "search", Placeholder = "search 30 things nya...", Live = true })
    local lv = l:AddList({ Rows = rows, Height = 170, Default = 1, Columns = { { X = 0, XO = 8, W = 1, WO = -16 } } })
    count = l:AddLabel({ Text = "30 of 30 things", Dim = true })
    search:OnChanged(function(text) count:Set(lv:Filter(text) .. " of 30 things") end)

    local c = page:AddGroup("colours", 2)
    c:AddColor({ Text = "colour one", Default = rgb(112, 112, 112) })
    c:AddColor({ Text = "colour two (nicer)", Default = rgb(92, 170, 112) })
    local two = c:AddToggle({ Text = "two colours", Default = true })
    two:AddColor({ Default = rgb(236, 236, 236), Order = 31 })
    two:AddColor({ Default = rgb(128, 128, 128), Order = 32 })
    local three = c:AddToggle({ Text = "three colours, why" })
    three:AddColor({ Default = rgb(204, 92, 104), Order = 31 })
    three:AddColor({ Default = rgb(222, 196, 92), Order = 32 })
    three:AddColor({ Default = rgb(104, 168, 222), Order = 33 })
    c:AddColor({ Text = "colour (nap time)", Default = rgb(70, 58, 86), Disabled = true })
    c:AddLabel({ Text = "right click a swatch to copy, paste or clear it.", Dim = true })

    local pr = page:AddGroup("presets", 2)
    local presets = { "legit-ish", "catboy rage", "soft legit :3", "owo whats this", "yari_final_v3_REAL", "do not load this" }
    pr:AddDropdown({ Text = "preset", Options = presets, Default = "legit-ish" })
    pr:AddList({ Height = 98, Default = 5, Rows = {
        { Cells = { "legit-ish", "DEFAULT" }, Colors = { "Text", "TextOff" } },
        { "catboy rage" }, { "soft legit :3" }, { "owo whats this" },
        { Cells = { "yari_final_v3_REAL", "NEW" }, Colors = { "Text", "Text" } },
        { Cells = { "do not load this", "OOPS" }, Colors = { "Text", "TextOff" } },
    } })
    pr:AddButtons({ { Text = "apply" }, { Text = "undo" }, { Text = "nya" } })

    local t = page:AddGroup("text and lists", 2)
    t:AddTextbox({ Text = "your name", Default = NAME .. "_enjoyer" })
    t:AddTextbox({ Text = "notes", Default = "asdfghjkl uwu mrrp" })
    t:AddTextbox({ Icon = "search", Placeholder = "find something nya..." })
    t:AddTextbox({ Default = "120", Numeric = true })
    t:AddTextbox({ Text = "locked field", Default = "e", Disabled = true })
    t:AddList({ Height = 66, Default = 1, Rows = {
        { Cells = { "first entry", "DEFAULT" }, Colors = { "Text", "TextOff" } },
        { "second entry" },
        { Cells = { "third entry", "NEW" }, Colors = { "Text", "TextOff" } },
        { "this one is new :3" },
    } })
end

-- visuals / player
do
    local page = Visuals:AddSubTab("Player", "user")

    local e = page:AddGroup("ESP", 1)
    local preview
    e:AddCustom(250, function(row) preview = makeEspPreview(row) end)
    for _, part in ipairs({ "box", "name", "health bar", "health number", "tags" }) do
        local t = e:AddToggle({ Text = part, Default = true, Callback = function(on) preview:Show(part, on) end })
        t:AddSettings(function(c)
            c:AddColor({ Text = part .. " colour", Default = Color3.new(1, 1, 1) })
            c:AddToggle({ Text = "outline", Default = true })
        end)
    end
    e:AddSlider({ Text = "fake health", Default = 87, Callback = function(v) preview:SetHealth(v) end })
    local glow = e:AddToggle({ Text = "glow-up (uwu)", Default = true }):AddExtras()
    glow:AddDropdown({ Text = "paint type", Options = { "flat", "soft", "pulse" } })
    glow:AddColor({ Text = "paint", Default = rgb(236, 236, 236) })
    glow:AddSlider({ Text = "see-through", Default = 100, Suffix = "%" })
    glow:AddToggle({ Text = "peekaboo" })

    local gl = page:AddGroup("the guest list", 2)
    gl:AddToggle({ Text = "team one", Default = true })
    gl:AddToggle({ Text = "team two" })
    gl:AddSlider({ Text = "how far", Default = 250, Max = 1000, Suffix = "m" })
    gl:AddDropdown({ Text = "on the guest list", Multi = true, Options = { "the sweats", "the copers", "the lurkers" }, Default = { "the sweats", "the copers" } })

    local lk = page:AddGroup("looks", 2)
    lk:AddToggle({ Text = "fade when far", Default = true })
    lk:AddSlider({ Text = "fade amount", Default = 40, Suffix = "%" })
    lk:AddDropdown({ Text = "text size", Options = { "small", "normal", "big" }, Default = "normal" })
end

-- visuals / world (these really touch Lighting)
do
    local page = Visuals:AddSubTab("World", "globe")
    local original = { ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, FogColor = Lighting.FogColor, Brightness = Lighting.Brightness }
    Library.RestoreLighting = function() for k, v in pairs(original) do Lighting[k] = v end end

    local env = page:AddGroup("environment", 1)
    env:AddSlider({ Text = "time of day", Default = 12, Max = 24, Decimals = 1, Suffix = "h", Range = true, Callback = function(v) Lighting.ClockTime = v end })
    env:AddSlider({ Text = "ambient light", Default = 60, Suffix = "%", Callback = function(v) Lighting.Brightness = v / 30 end })
    local fogOn = true
    local fogStart, fogThick = 120, 0.35
    local function fog()
        Lighting.FogStart = fogOn and fogStart or original.FogStart
        Lighting.FogEnd = fogOn and (fogStart + (1 - fogThick) * 1500 + 50) or original.FogEnd
    end
    local fogKids = env:AddToggle({ Text = "fog (spooky)", Default = true, Callback = function(v) fogOn = v; fog() end }):AddExtras()
    fogKids:AddSlider({ Text = "thickness", Default = 0.35, Max = 1, Decimals = 2, Callback = function(v) fogThick = v; fog() end })
    fogKids:AddSlider({ Text = "starts at", Default = 120, Max = 500, Suffix = "m", Callback = function(v) fogStart = v; fog() end })
    fogKids:AddColor({ Text = "fog colour", Default = rgb(118, 118, 118), Callback = function(c) Lighting.FogColor = c end })
    env:AddColor({ Text = "sky colour", Default = rgb(134, 136, 168) })
    env:AddDropdown({ Text = "weather", Options = { "nothing", "drizzle", "storm", "snow" } })

    local ff = page:AddGroup("floaty fluff", 1)
    ff:AddDropdown({ Text = "floating around", Multi = true, Options = { "leaves", "dust", "socks", "feathers" }, Default = { "leaves", "dust", "socks" } })
    ff:AddSlider({ Text = "amount", Default = 40, Suffix = "%" })
    ff:AddSlider({ Text = "fall speed", Default = 1, Max = 3, Decimals = 2, Suffix = "x", Below = true })
    ff:AddToggle({ Text = "bounce (zoomies)", Default = true })
    ff:AddColor({ Text = "sparkle", Default = rgb(92, 92, 92) })

    local st = page:AddGroup("stuff on the ground", 2)
    st:AddDropdown({ Text = "show these", Multi = true, Options = { "cardboard boxes", "crates", "barrels" }, Default = { "cardboard boxes", "crates", "barrels" } })
    st:AddSlider({ Text = "how far", Default = 300, Max = 1000, Suffix = "m" })
    st:AddDropdown({ Text = "label size", Options = { "small", "normal", "big" }, Default = "normal" })
    local names = st:AddToggle({ Text = "show names", Default = true }):AddExtras()
    names:AddToggle({ Text = "show distance", Default = true })
    names:AddToggle({ Text = "shorten long names" })
    names:AddSlider({ Text = "max length", Default = 16, Min = 4, Max = 32 })

    local wm = page:AddGroup("weather machine", 2)
    wm:AddToggle({ Text = "rain", Default = true })
    wm:AddSlider({ Text = "how wet", Style = "bar", Default = 35, Suffix = "%" })
    wm:AddSlider({ Text = "wind", Default = 0, Max = 10, Decimals = 1 })
    wm:AddToggle({ Text = "thunder" }):AddColor({ Default = rgb(150, 160, 112) })
    wm:AddSlider({ Text = "temperature", Default = 18, Min = -20, Max = 40, Suffix = " deg", Range = true })
    wm:AddLabel({ Text = "none of this is real weather. bring a jacket anyway. nya", Dim = true })

    local fx = page:AddGroup("effects", 3)
    for _, row in ipairs({ { "soft shadows", true }, { "bloom (too much)", false }, { "colour grading", true } }) do
        fx:AddToggle({ Text = row[1], Default = row[2] }):AddSettings(function(c)
            c:AddSlider({ Text = "strength", Default = 50, Suffix = "%" })
        end)
    end

    local sky = page:AddGroup("sky", 3)
    sky:AddToggle({ Text = "stars", Default = true })
    sky:AddToggle({ Text = "shooting stars" }):AddKeybind({ Default = Enum.KeyCode.N, Hidden = true })
    sky:AddDropdown({ Text = "moon phase", Options = { "new", "half", "full" }, Default = "full" })
    sky:AddSlider({ Text = "cloud speed", Default = 1, Max = 5, Decimals = 1, Suffix = "x", Below = true })
    sky:AddColor({ Text = "aurora", Default = rgb(82, 140, 126) })
    sky:AddSubmenu({ Text = "sunset settings", Build = function(c)
        c:AddColor({ Text = "sunset colour", Default = rgb(230, 130, 80) })
        c:AddSlider({ Text = "how long", Default = 20, Max = 60, Suffix = "s" })
        c:AddToggle({ Text = "dramatic", Default = true })
    end })
end

-- visuals / local (not in the capture, same style)
do
    local page = Visuals:AddSubTab("Local", "eye")
    local camera = workspace.CurrentCamera
    local baseFov = camera and camera.FieldOfView or 70

    local you = page:AddGroup("you", 1)
    you:AddToggle({ Text = "self glow" }):AddColor({ Default = rgb(205, 100, 62) })
    you:AddDropdown({ Text = "material", Options = { "forcefield", "neon", "glass" } })
    you:AddSlider({ Text = "see-through", Default = 0, Suffix = "%" })
    you:AddToggle({ Text = "hide accessories" })

    local cam = page:AddGroup("camera", 2)
    cam:AddSlider({ Text = "field of view", Default = math.floor(baseFov), Min = 30, Max = 120, Suffix = "deg", Callback = function(v)
        if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = v end
    end })
    cam:AddToggle({ Text = "third person" }):AddKeybind({ Default = Enum.KeyCode.T, Text = "third person" })
    cam:AddSlider({ Text = "distance", Default = 12, Min = 4, Max = 40, Suffix = " studs" })
    cam:AddLabel({ Text = "field of view is real, the rest is for show. mrrp", Dim = true })
end

-- music

local Cards = {}
local refreshNowPlaying
do
    local YM = Library.YTMusic
    local page = MusicTab:AddSubTab("Player", "note")

    local c = page:AddGroup("now playing", 2)
    Cards["now playing"] = c
    local title, artist, statusLbl, fill, left, right, pauseIcon, cover
    c:AddCustom(48, function(row)
        cover = U.new("ImageLabel", { Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Theme.Group, ScaleType = Enum.ScaleType.Crop, Parent = row })
        U.paint(cover, "BackgroundColor3", "Group")
        U.stroke(cover, "FieldEdge")

        local shade = U.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, ZIndex = 2, Parent = cover })
        U.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.85, 0.35), Parent = shade })
        title = U.label({ Font = Fonts.Bold, Position = UDim2.fromOffset(54, 4), Size = UDim2.new(1, -56, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row }, "TextHi")
        artist = U.label({ Position = UDim2.fromOffset(54, 20), Size = UDim2.new(1, -56, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row }, "TextDim")
        statusLbl = U.label({ Position = UDim2.fromOffset(54, 34), Size = UDim2.new(1, -56, 0, 12), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row }, "TextOff")
    end)
    c:AddCustom(18, function(row)
        local track = U.frame({ Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Theme.Track, Parent = row })
        fill = U.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent, Parent = track })
        U.paint(fill, "BackgroundColor3", "Accent")
        left = U.label({ Position = UDim2.fromOffset(0, 4), Size = UDim2.new(0.5, 0, 0, 14), Parent = row }, "TextDim")
        right = U.label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 4), Size = UDim2.new(0.5, 0, 0, 14), TextXAlignment = Enum.TextXAlignment.Right, Parent = row }, "TextDim")
    end)
    c:AddCustom(18, function(row)
        local bar = U.frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(5 * 14 + 4 * 16, 16), Parent = row })
        U.list(bar, 16, true)
        local function button(name, fn)
            local b = U.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(14, 14), Parent = bar })
            local ic, recolor = U.icon(b, name, "TextDim")
            b.MouseEnter:Connect(function() recolor(Theme.TextHi) end)
            b.MouseLeave:Connect(function() recolor(Theme.TextDim) end)
            b.MouseButton1Click:Connect(fn)
            return b, ic
        end
        local order = 0
        local function add(name, fn)
            order += 1
            local b, ic = button(name, fn)
            b.LayoutOrder = order
            return b, ic
        end
        add("shuffle", function()
            if YM and #YM.queue > 0 then
                YM.Settings.Shuffle = not YM.Settings.Shuffle
                Library:Notify({ Title = "shuffle", Text = YM.Settings.Shuffle and "on" or "off" })
            else
                Music.shuffle = not Music.shuffle
                Library:Notify({ Title = "shuffle", Text = Music.shuffle and "on. chaos mode" or "off" })
            end
        end)
        add("prev", function()
            if YM and #YM.queue > 0 then
                task.spawn(YM.prevTrack)
            else
                Music:Go(-1)
            end
        end)
        local pb
        pb, pauseIcon = add("pause", function()
            if YM and YM.currentTrack then
                YM.togglePause()
                pauseIcon:Destroy()
                pauseIcon = U.icon(pb, (YM.isPlaying and not YM.isPaused) and "pause" or "play", "TextDim")
            else
                Music.playing = not Music.playing
                pauseIcon:Destroy()
                pauseIcon = U.icon(pb, Music.playing and "pause" or "play", "TextDim")
            end
        end)
        add("next", function()
            if YM and #YM.queue > 0 then
                task.spawn(YM.nextTrack)
            else
                Music:Go(1)
            end
        end)
        add("loop", function()
            if YM and #YM.queue > 0 then
                YM.Settings.LoopMode = YM.Settings.LoopMode == "Track" and "Off" or "Track"
                if YM.sound then YM.sound.Looped = YM.Settings.LoopMode == "Track" end
                Library:Notify({ Title = "repeat", Text = YM.Settings.LoopMode == "Track" and "track" or "off" })
            else
                Music.loop = not Music.loop
                Library:Notify({ Title = "repeat", Text = Music.loop and "this song forever" or "off" })
            end
        end)
    end)

    local lastThumbVid, lastIconName
    local function coverFor(t)
        if t.cover then return t.cover end
        if loudness() and game.GameId > 0 then return "rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150" end
        return "rbxthumb://type=AvatarBust&id=" .. math.max(1, LocalPlayer.UserId) .. "&w=150&h=150"
    end
    refreshNowPlaying = function(changed)
        if YM and YM.currentTrack then
            local tr = YM.currentTrack
            title.Text = tostring(tr.title or "Unknown")
            artist.Text = tostring(tr.artist or "YouTube Music")
            statusLbl.Text = tostring(YM.uiState and YM.uiState.statusText or "idle")
            local wantIcon = (YM.isPlaying and not YM.isPaused) and "pause" or "play"
            if wantIcon ~= lastIconName and pauseIcon and pauseIcon.Parent then
                lastIconName = wantIcon
                local pb = pauseIcon.Parent
                pauseIcon:Destroy()
                pauseIcon = U.icon(pb, wantIcon, "TextDim")
            end
            if tr.videoId ~= lastThumbVid then
                lastThumbVid = tr.videoId
                task.spawn(function()
                    local img = YM.resolveThumb and YM.resolveThumb(tr)
                    if img and YM.currentTrack == tr then
                        cover.Image = img
                    end
                end)
            end
            if changed and Library.Flags.TrackToasts ~= false then
                Library:Notify({ Title = "now playing", Text = title.Text .. " - " .. artist.Text })
            end
            return
        end
        local t = Music:Track()
        title.Text, artist.Text = t.title, t.artist
        statusLbl.Text = "demo"
        cover.Image = coverFor(t)
        if changed and Library.Flags.TrackToasts ~= false then Library:Notify({ Title = "now playing", Text = t.title .. " - " .. t.artist }) end
    end
    Music:OnChange(refreshNowPlaying)
    refreshNowPlaying(false)
    U.onRender(function()
        if YM and YM.currentTrack and YM.sound then
            local pos = YM.sound.TimePosition or 0
            local len = YM.sound.TimeLength or 0
            if len > 0 then
                fill.Size = UDim2.fromScale(math.clamp(pos / len, 0, 1), 1)
                left.Text, right.Text = clock(pos), clock(len)
            else
                fill.Size = UDim2.fromScale(0, 1)
                left.Text = clock(pos)
                right.Text = tostring(YM.currentTrack.duration or "0:00")
            end
            return
        end
        local t = Music:Track()
        fill.Size = UDim2.fromScale(math.clamp(Music.time / t.length, 0, 1), 1)
        left.Text, right.Text = clock(Music.time), clock(t.length)
    end)

    local searchGrp = page:AddGroup("youtube music search", 1)
    local searchResults = {}
    local searchLv
    local searchStatus = searchGrp:AddLabel({ Text = "type a song or artist to search", Dim = true })
    local searchBox
    local function runSearch()
        if not YM then return end
        local q = searchBox.Value
        if q == "" then return end
        searchStatus:Set("searching...")
        task.spawn(function()
            local res, err = YM.search(q, YM.Settings.SearchFilter)
            if not res then
                searchStatus:Set("error: " .. tostring(err))
                return
            end
            searchResults = res
            local sRows = {}
            for _, item in ipairs(res) do
                table.insert(sRows, { Cells = { tostring(item.title or "?"), tostring(item.duration or "") }, Colors = { "TextOff", "TextDim" } })
            end
            searchLv:SetRows(sRows)
            searchStatus:Set(#res .. " results (click to play)")
        end)
    end
    searchBox = searchGrp:AddTextbox({ Icon = "search", Placeholder = "search youtube music...", OnEnter = runSearch })
    searchGrp:AddButton({ Text = "search", Accent = true, Callback = runSearch })
    searchLv = searchGrp:AddList({ Rows = {}, Height = 96 })
    searchLv:OnChanged(function(r)
        for _, item in ipairs(searchResults) do
            if item.title == r.Cells[1] then
                task.spawn(function() YM.enqueue(item, true) end)
                break
            end
        end
    end)

    local pl = page:AddGroup("queue / playlist", 1)
    local rows = {}
    for _, t in ipairs(Playlist) do table.insert(rows, { Cells = { t.title, clock(t.length) }, Colors = { "TextOff", "TextOff" } }) end
    local lv = pl:AddList({ Rows = rows, Height = 66, Default = 1 })
    local function refreshQueueList()
        if YM and #YM.queue > 0 then
            local qRows = {}
            for _, t in ipairs(YM.queue) do
                table.insert(qRows, { Cells = { tostring(t.title or "?"), tostring(t.duration or "") }, Colors = { "TextOff", "TextDim" } })
            end
            lv:SetRows(qRows)
            if YM.queueIndex > 0 then lv:Select(YM.queueIndex, true) end
        end
    end
    lv:OnChanged(function(r)
        if YM and #YM.queue > 0 then
            for i, t in ipairs(YM.queue) do
                if t.title == r.Cells[1] then
                    YM.queueIndex = i
                    task.spawn(YM.playTrack, t)
                    return
                end
            end
        end
        for i, t in ipairs(Playlist) do if t.title == r.Cells[1] then Music.index = i; Music.time = 0; Music:Go(0) end end
    end)
    Music:OnChange(function()
        if not (YM and #YM.queue > 0) then lv:Select(Music.index, true) end
    end)

    local vis = MusicTab:AddSubTab("Visualizer", "bars")
    local v = vis:AddGroup("visualizer", 1)
    v:AddCustom(150, function(row) makeVisualizer(row) end)
    v:InCard(99, 2)
    Cards.visualizer = v
    v:AddDropdown({ Text = "look", Options = { "bars", "mirror" }, Callback = function(o) Spectrum.Mirror = o == "mirror" end })
    v:InCard(false)
    local tune = vis:AddGroup("tuning", 2)
    tune:AddSlider({ Text = "bars", Default = 48, Min = 8, Max = 96, Buttons = true, Callback = function(n) Spectrum.Bars = n end })
    tune:AddSlider({ Text = "sensitivity", Default = 100, Max = 200, Suffix = "%", Callback = function(n) Spectrum.Sensitivity = n / 100 end })
    tune:AddSlider({ Text = "smoothing", Default = 55, Max = 95, Suffix = "%", Callback = function(n) Spectrum.Smoothing = n / 100 end })
    tune:AddSlider({ Text = "bass boost", Default = 0, Suffix = "%", Callback = function(n) Spectrum.Bass = n / 100 end })
    tune:AddToggle({ Text = "peak caps", Default = true, Callback = function(on) Spectrum.Peaks = on end })
    tune:AddToggle({ Text = "mirror sides", Callback = function(on) Spectrum.Mirror = on end })
    tune:AddLabel({ Text = "the bars follow any sound playing in the game including youtube music.", Dim = true })

    local ly = MusicTab:AddSubTab("Lyrics", "quote")
    local lg = ly:AddGroup("lyrics", 1)
    local lyricText
    Cards.lyrics = lg
    lg:AddCustom(162, function(row)
        lyricText = U.label({ Text = "play a youtube music track to fetch lyrics", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = row }, "TextDim")
    end)
    lg:InCard(106)
    lg:AddDropdown({ Text = "look", Options = { "scroll", "karaoke", "one line" } })
    lg:InCard(false)
    local lyricOffset = 0
    lg:AddSlider({ Text = "offset", Default = 0, Min = -5, Max = 5, Decimals = 1, Buttons = true, Step = 0.1, Format = function(n) return string.format("%+.1fs", n) end, Callback = function(n) lyricOffset = n end })
    lg:InCard(false)
    local about = ly:AddGroup("about these lyrics", 2)
    local lState = about:AddStat("state", "idle")
    local lLinesStat = about:AddStat("lines", "0")
    local lSungStat = about:AddStat("sung now", "0 / 0")
    local lTimingStat = about:AddStat("timing", "none")

    local currentLyrics, lastLyricsVid
    local function loadLyricsForTrack(tr)
        if not (YM and tr and tr.videoId) then return end
        if tr.videoId == lastLyricsVid then return end
        lastLyricsVid = tr.videoId
        currentLyrics = nil
        lyricText.Text = "fetching lyrics..."
        lState:Set("loading")
        task.spawn(function()
            local res, err = YM.get_lyrics(tr.videoId)
            if YM.currentTrack ~= tr then return end
            if not res or not res.lines or #res.lines == 0 then
                lyricText.Text = err or "lyrics unavailable"
                lState:Set("not found")
                lLinesStat:Set("0")
                lSungStat:Set("0 / 0")
                lTimingStat:Set("none")
                return
            end
            currentLyrics = res
            lState:Set("loaded")
            lLinesStat:Set(tostring(#res.lines))
            lTimingStat:Set(res.hasTimestamps and "synced" or "untimed")
            if not res.hasTimestamps then
                local buf = {}
                for i = 1, math.min(#res.lines, 12) do
                    table.insert(buf, res.lines[i].text)
                end
                lyricText.Text = table.concat(buf, "\n")
                lSungStat:Set("0 / " .. #res.lines)
            end
        end)
    end
    U.onRender(function()
        if not (currentLyrics and currentLyrics.hasTimestamps and YM and YM.sound) then return end
        local ms = ((YM.sound.TimePosition or 0) + lyricOffset) * 1000
        local lines = currentLyrics.lines
        local active = 1
        for i = 1, #lines do
            if (lines[i].startMs or 0) <= ms then
                active = i
            else
                break
            end
        end
        local prevLine = lines[active - 1] and lines[active - 1].text or ""
        local curLine = lines[active] and lines[active].text or ""
        local nextLine = lines[active + 1] and lines[active + 1].text or ""
        lyricText.Text = prevLine .. "\n\n" .. curLine .. "\n\n" .. nextLine
        lSungStat:Set(active .. " / " .. #lines)
    end)

    if YM and YM.onChange then
        YM.onChange(function(kind)
            if kind == "queue" then refreshQueueList() end
            refreshNowPlaying(kind == "queue")
            if YM.currentTrack then loadLyricsForTrack(YM.currentTrack) end
        end)
    end

    local src = MusicTab:AddSubTab("Source", "plug")
    local pf = src:AddGroup("youtube music", 1)
    pf:AddSlider({ Text = "volume", Default = 80, Suffix = "%", Callback = function(v) if YM then YM.setVolume(v) end end })
    pf:AddDropdown({ Text = "search filter", Options = { "Songs", "Videos", "Albums" }, Callback = function(o) if YM then YM.Settings.SearchFilter = o end end })
    pf:AddDropdown({ Text = "loop mode", Options = { "Off", "Track", "Queue" }, Callback = function(o)
        if YM then
            YM.Settings.LoopMode = o
            if YM.sound then YM.sound.Looped = o == "Track" end
        end
    end })
    pf:AddToggle({ Text = "auto radio", Default = true, Callback = function(on) if YM then YM.Settings.AutoRadio = on end end })
    pf:AddToggle({ Text = "track change toasts", Default = true, Flag = "TrackToasts" })
    pf:AddTextbox({ Text = "proxy url", Placeholder = "optional audio proxy...", Callback = function(v) if YM then YM.Settings.ProxyUrl = v end end })
    pf:AddButton({ Text = "stop playback", Callback = function() if YM then YM.stop() end end })

    local dp = src:AddGroup("demo playlist", 1)
    dp:AddDropdown({ Text = "demo track", Options = { Playlist[1].title }, Disabled = true })
    dp:AddSlider({ Text = "demo spectrum energy", Default = 80, Suffix = "%", Callback = function(n) Spectrum.Energy = n / 100 end })

    local det = src:AddGroup("what is detected", 2)
    local following = det:AddLabel({ Text = "following the demo" })
    local player = det:AddStat("player", "demo")
    det:AddStat("session", "this server")
    local capture = det:AddStat("audio capture", "no sound playing")
    local detLyrics = det:AddStat("lyrics", "not found")
    local detCover = det:AddStat("cover", "none")
    task.spawn(function()
        while not Library.Unloaded do
            local l = loudness()
            if YM and YM.currentTrack then
                following:Set("youtube music: " .. tostring(YM.uiState and YM.uiState.statusText or "idle"))
                player:Set("YouTube Music")
                detCover:Set(YM.currentTrack.thumbUrl and "loaded" or "none")
                detLyrics:Set(currentLyrics and (currentLyrics.hasTimestamps and "synced" or "loaded") or "none")
            else
                following:Set(l and "following a game sound" or "following the demo")
                player:Set(l and "SoundService" or "demo")
                detCover:Set("none")
                detLyrics:Set("not found")
            end
            capture:Set(l and ("yes, " .. math.floor(l * 100) .. "% loud") or "no sound playing")
            task.wait(1)
        end
    end)
end

-- players (real list + demo filler)
do
    local page = PlayersTab:AddSubTab()
    local demo = {
        { "headpat_dealer", 108, 95 }, { "e", 101, 100 }, { "skill_issue_42", 104, 38 }, { "cat_on_keyboard", 16, 26 },
        { "snack_break", 77, 83 }, { "pigeon_whisperer", 62, 17 }, { "not_a_bot_nya", 110, 26 }, { "ctrl_alt_defeat", 31, 50 },
        { "zoomie_zone", 54, 71 }, { "loaf_mode", 88, 64 }, { "bread_cat", 45, 12 }, { "toaster_bath", 93, 100 },
        { "mrrp_master", 23, 44 }, { "box_enjoyer", 67, 89 }, { "sock_thief", 39, 55 }, { "nap_champion", 120, 9 },
        { "tiny_beans", 12, 77 }, { "fish_fan", 71, 66 },
    }
    local gallery = { { "soft_boy_hours", 27 }, { "one_hp_hero", 137 }, { "uwu_sniper", 68 }, { "sleepy_sandwich", 107 } }
    local people, rows = {}, {}
    local function rebuild()
        table.clear(people); table.clear(rows)
        for _, p in ipairs(Players:GetPlayers()) do
            local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
            local ping = p == LocalPlayer and math.floor(LocalPlayer:GetNetworkPing() * 1000) or -1
            if ping <= 0 then ping = math.random(20, 120) end
            table.insert(people, { name = p.Name, ping = ping, hp = hum and math.floor(hum.Health) or 100, player = p })
        end
        for _, d in ipairs(demo) do table.insert(people, { name = d[1], ping = d[2], hp = d[3] }) end
        for _, person in ipairs(people) do table.insert(rows, { Cells = { person.name, person.ping, person.hp }, Indent = 1 }) end
        table.insert(rows, { Cells = { "peanut gallery", "ping", "hp" }, Section = true, Colors = { "TextHi", "TextOff", "TextOff" } })
        for _, gname in ipairs(gallery) do
            table.insert(people, { name = gname[1], ping = gname[2], hp = "-" })
            table.insert(rows, { Cells = { gname[1], gname[2], "-" }, Indent = 1 })
        end
    end
    rebuild()

    local pg = page:AddGroup("players", 1)
    local count
    local search = pg:AddTextbox({ Icon = "search", Placeholder = "find a catboy...", Live = true })
    local lv = pg:AddList({
        Rows = rows, Height = 270,
        Columns = { { X = 0, XO = 8, W = 1, WO = -110 }, { X = 1, XO = -100, W = 0, WO = 40, Align = "Right" }, { X = 1, XO = -54, W = 0, WO = 36, Align = "Right" } },
        OnCount = function() if count then count:Set(#people .. " of " .. #people .. " people") end end,
    })
    count = pg:AddStat(#people .. " of " .. #people .. " people", "undo everything", { Height = 19, LeftColor = "TextDim", RightColor = "TextOff" })
    search:OnChanged(function(text) count:Set("undo everything"); count.Left.Text = lv:Filter(text) .. " of " .. #people .. " people" end)

    local pats = page:AddGroup("pats and boops", 1)
    local selected
    pats:AddButton({ Text = "copy name", Callback = function()
        if selected and setclipboard then setclipboard(selected.name) end
        Library:Notify({ Title = "copied", Text = selected and selected.name or "nobody picked. pick someone first" })
    end })
    pats:AddButton({ Text = "forgive and forget", Disabled = true })
    pats:AddButton({ Text = "mute (pwetend)", Callback = function()
        Library:Notify({ Title = "muted", Text = (selected and selected.name or "nobody") .. " is now pretend muted" })
    end })

    local dossier = page:AddGroup("the dossier", 2)
    local avatar, nameLabel, stats = nil, nil, {}
    dossier:AddCustom(150, function(row)
        avatar = U.new("ImageLabel", { Size = UDim2.fromOffset(92, 92), BackgroundColor3 = Theme.Field, Parent = row })
        U.stroke(avatar, "FieldEdge")
        nameLabel = U.label({ Text = "", Font = Fonts.Bold, Position = UDim2.fromOffset(102, 0), Size = UDim2.new(1, -102, 0, 16), Parent = row }, "TextHi")
        for i, key in ipairs({ "team", "ping", "health", "distance", "weapon", "k / d", "mood" }) do
            local y = 3 + i * 19
            U.label({ Text = key, Position = UDim2.fromOffset(102, y), Size = UDim2.new(0.5, 0, 0, 16), Parent = row }, "TextDim")
            stats[key] = U.label({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, y), Size = UDim2.new(0.5, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
        end
    end)
    local moods = { "zoomies", "sleepy", "hungry", "plotting", "vibing" }
    local weapons = { "big stick", "pool noodle", "rubber duck", "sword", "nothing" }
    local function show(person)
        selected = person
        nameLabel.Text = person.name
        local seed = #person.name
        stats.team.Text = seed % 2 == 0 and "the sweats" or "the copers"
        stats.ping.Text = tostring(person.ping) .. " ms"
        stats.health.Text = tostring(person.hp)
        stats.distance.Text = (seed * 17 % 400) .. " m"
        stats.weapon.Text = weapons[seed % #weapons + 1]
        stats["k / d"].Text = (seed % 9) .. " / " .. (seed * 3 % 13)
        stats.mood.Text = moods[seed % #moods + 1]
        avatar.Image = ""
        local id = person.player and person.player.UserId or 1
        task.spawn(function()
            local ok, img = pcall(Players.GetUserThumbnailAsync, Players, id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
            if ok and selected == person then avatar.Image = img end
        end)
    end
    lv:OnChanged(function(r)
        for _, person in ipairs(people) do if person.name == r.Cells[1] then show(person) end end
    end)
    lv:Select(1, true)
    show(people[1])

    local op = page:AddGroup("opinions", 2)
    op:AddTextbox({ Text = "nickname" })
    op:AddToggle({ Text = "is cool" })
    op:AddToggle({ Text = "main character" })
    op:AddToggle({ Text = "hide from esp (shh)" })
    op:AddToggle({ Text = "pretend they left" })
    op:AddDropdown({ Text = "relationship", Options = { "meh", "besties", "rivals", "who?" } })
    op:AddTextbox({ Text = "notes" })

    Players.PlayerAdded:Connect(function() rebuild(); lv:SetRows(rows) end)
    Players.PlayerRemoving:Connect(function() task.defer(function() rebuild(); lv:SetRows(rows) end) end)
end

-- scripts
do
    local page = Scripts:AddSubTab()
    local scripts = {
        { "headpat_macro.lua", "sock_wizard", true, "LOADED", "2.3.6", "5.4 kb" },
        { "tail_wag_sync.lua", "snack_dev", true, "LOADED", "1.0.2", "2.1 kb" },
        { "nyaa_autoclicker_lol.lua", "xX_catboy_xX", true, "LOADED", "0.9.0", "1.2 kb" },
        { "ping_checker.lua", "mild_panic", false, "IDLE", "3.1.0", "3.3 kb" },
        { "vibe_check.lua", "aaaaa_why", false, "IDLE", "0.0.1", "0.4 kb" },
        { "chat_goblin.lua", "pigeon_labs", false, "ERROR", "1.4.4", "6.0 kb" },
        { "fridge_hud.lua", "fox_enjoyer", false, "IDLE", "2.0.0", "8.8 kb" },
        { "asdfghjkl_uwu.lua", "asdf_uwu", false, "IDLE", "0.1.0", "0.1 kb" },
    }
    local statusColor = { LOADED = "TextHi", IDLE = "TextOff", ERROR = "TextDim" }
    local function rows()
        local out = {}
        for _, s in ipairs(scripts) do
            table.insert(out, { Cells = { s[1], s[2], nil, s[4] }, Check = s[3], CheckAt = 0.69, Colors = { "Text", "TextOff", nil, statusColor[s[4]] }, Bold = { false, false, false, s[4] == "LOADED" } })
        end
        return out
    end

    local consoleLines = {}
    local consoleList
    local function log(text)
        table.insert(consoleLines, { Cells = { os.date("%H:%M:%S"), text }, Colors = { "TextOff", "Text" } })
        if consoleList then
            consoleList:SetRows(consoleLines)
            consoleList.Scroll.CanvasPosition = Vector2.new(0, 1e5)
        end
    end
    for _, l in ipairs({ "loaded headpat_macro.lua in 4 ms", "loaded tail_wag_sync.lua in 2 ms", "loaded nyaa_autoclicker_lol.lua in 6 ms", "nyaa_autoclicker_lol: unused 'paw'", "chat_goblin:31: nil value. nyo", "chat_goblin unloaded. aaaaa why", "asdfghjkl uwu", "3 scripts running. pwobabwy" }) do
        log(l)
    end

    local sg = page:AddGroup("Scripts", 1)
    local picked = 1
    local list = sg:AddList({
        Header = { "Name", "Author", "On", "Status" }, Height = 176, Default = 1, AccentSelected = false,
        Columns = { { X = 0, XO = 8, W = 0.47, WO = -12 }, { X = 0.47, XO = 0, W = 0.22, WO = 0 }, { X = 0.69, XO = 0, W = 0.1, WO = 0 }, { X = 0.79, XO = 0, W = 0.21, WO = -8 } },
        Rows = rows(),
    })

    local dg = page:AddGroup("Script details", 1)
    local det = {}
    for _, k in ipairs({ "Name", "Author", "Version", "Size", "Last run", "Status" }) do det[k] = dg:AddStat(k, "") end
    dg:AddToggle({ Text = "Run on load (nya)", Default = true })
    dg:AddToggle({ Text = "Reload when changed, mrrp" })
    local function details()
        local s = scripts[picked]
        det.Name:Set(s[1]); det.Author:Set(s[2]); det.Version:Set(s[5]); det.Size:Set(s[6])
        det["Last run"]:Set(s[3] and "an hour ago" or "never"); det.Status:Set(s[4])
    end
    details()
    list:OnChanged(function(r) for i, s in ipairs(scripts) do if s[1] == r.Cells[1] then picked = i end end; details() end)

    local function setStatus(status, msg)
        local s = scripts[picked]
        s[4], s[3] = status, status == "LOADED"
        list:SetRows(rows())
        list:Select(picked, true)
        details()
        log(msg:format(s[1]))
    end
    sg:AddButtons({
        { Text = "Load", Callback = function() setStatus("LOADED", "loaded %s in " .. math.random(1, 9) .. " ms") end },
        { Text = "Reload", Callback = function() setStatus("LOADED", "reloaded %s. good as new") end },
        { Text = "Unload", Callback = function() setStatus("IDLE", "%s unloaded. bye bye") end },
    })

    local cg = page:AddGroup("Console", 2)
    consoleList = cg:AddList({ Rows = consoleLines, Height = 170, Selectable = false, Columns = { { X = 0, XO = 8, W = 0, WO = 62, Mono = true }, { X = 0, XO = 76, W = 1, WO = -82 } } })
    cg:AddButtons({
        { Text = "Clear", Callback = function() table.clear(consoleLines); consoleList:SetRows(consoleLines) end },
        { Text = "Copy (mrrp)", Callback = function()
            local out = {}
            for _, l in ipairs(consoleLines) do table.insert(out, l.Cells[1] .. "  " .. l.Cells[2]) end
            if setclipboard then setclipboard(table.concat(out, "\n")) end
            Library:Notify({ Title = "console", Text = #consoleLines .. " lines copied. mrrp" })
        end },
    })

    local eg = page:AddGroup("Editor", 2)
    eg:AddCode({ Height = 270, Marker = 12, Lines = {
        "-- tail_wag_sync.lua",
        "-- asdfghjkl uwu (do not touch)",
        "local bar = ui.bar(\"tail wag\", 120)",
        "local t0 = 0",
        "",
        "local function fmt(sec)",
        "  local m = sec // 60",
        "  return m .. \":\" .. sec % 60",
        "end",
        "",
        "events.on(\"frame\", function()",
        "  if bar.hidden then return end",
        "  local left = 90 - clock() - t0",
        "  bar:set(left / 90, fmt(left))",
        "end)",
    } })
    eg:AddLabel({ Text = "Read only. Click a line to move the marker. owo", Dim = true })
end

-- overlays
local Watermark = Library:Watermark({ Title = "example", User = NAME })
local Keybinds = Library:KeybindList({ Title = "Keybinds", Position = UDim2.fromOffset(18, 200) })

local Spectators = Library:CreatePanel({ Name = "Spectators", Title = "Spectators", Size = Vector2.new(146, 140), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 40), Padding = 5 })
local function refreshSpectators()
    local c = Spectators:Clear(0)
    local names = {}
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then table.insert(names, p.Name) end end
    for _, n in ipairs({ "mrrp_enjoyer", "the_dog", "pizza_cat", "nap_enjoyer", "mom_watching" }) do table.insert(names, n) end
    for i = 1, math.min(#names, 6) do
        local row = c:AddCustom(17)
        local tile = U.frame({ Position = UDim2.fromOffset(0, 1), Size = UDim2.fromOffset(15, 15), BackgroundColor3 = Theme.Field, Parent = row })
        U.stroke(tile, "FieldEdge")
        U.label({ Text = names[i]:sub(1, 1):upper(), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = tile }, "TextDim")
        U.label({ Text = names[i], Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -22, 1, 0), Parent = row })
    end
    Spectators.Root.Size = UDim2.fromOffset(146, 20 + 4 + 12 + math.min(#names, 6) * 19)
end
refreshSpectators()
Players.PlayerAdded:Connect(refreshSpectators)
Players.PlayerRemoving:Connect(function() task.defer(refreshSpectators) end)

local CardHome = {
    ["now playing"] = function() return UDim2.fromOffset(278, 260), Vector2.new(215, 134) end,
    visualizer      = function() return UDim2.fromOffset(250, 418), Vector2.new(318, 143) end,
    lyrics          = function() return UDim2.fromOffset(258, 602), Vector2.new(318, 144) end,
}
local function popCard(name)
    local at, size = CardHome[name]()
    return Cards[name]:PopOut(at, size)
end
for _, name in ipairs({ "now playing", "visualizer", "lyrics" }) do popCard(name) end

local Overlays = {
    watermark = { obj = Watermark.Root, home = Watermark.Root.Position },
    ["hotkey list"] = { obj = Keybinds.Root, home = Keybinds.Root.Position },
    ["peanut gallery"] = { obj = Spectators.Root, home = Spectators.Root.Position },
}

-- settings / menu
do
    local page = Settings:AddSubTab("Menu", "monitor")

    local ui = page:AddGroup("interface", 1)
    ui:AddKeybind({ Text = "menu key", Default = Library.MenuKey, Hidden = true, Callback = function(k) if typeof(k) == "EnumItem" then Library.MenuKey = k end end })
    ui:AddDropdown({ Text = "interface scale", Options = { "auto", "like the video", "0.75x", "1.25x", "1.5x" }, Callback = function(o)
        Library:SetScale(o == "auto" and 1 or o == "like the video" and "video" or tonumber(o:match("[%d%.]+")))
    end })
    ui:AddToggle({ Text = "animations", Default = true, Callback = function(on) Library.Animations = on end })
    ui:AddSlider({ Text = "animation speed", Default = 1, Min = 0.25, Max = 3, Decimals = 2, Suffix = "x", Callback = function(v) Library.AnimSpeed = v end })

    local misc = page:AddGroup("misc", 1)
    misc:AddToggle({ Text = "show tooltips", Default = true, Callback = function(on) Library.Tooltips = on end })
    misc:AddToggle({ Text = "confirm scary buttons", Default = true, Callback = function(on) Library.ConfirmScary = on end })
    misc:AddToggle({ Text = "save on exit" }):AddKeybind({ Default = Enum.KeyCode.F5, Hidden = true, Pressed = function() Library:SaveConfig("autosave"); Library:Notify({ Title = "configs", Text = "saved to autosave" }) end })
    misc:AddToggle({ Text = "rainbow mode (no)", Disabled = true })
    misc:AddDropdown({ Text = "on startup", Options = { "menu", "hidden" } })
    misc:AddSlider({ Text = "autosave every", Default = 5, Min = 1, Max = 60, Suffix = " min", Range = true })
    misc:AddSlider({ Text = "cursor zoomies", Default = 1, Max = 3, Decimals = 2, Suffix = "x", Below = true })
    local tabs = misc:AddSlider({ Text = "tab key presses", Style = "bar", Default = 0, Max = 100, Buttons = true })
    UserInputService.InputBegan:Connect(function(input)
        if input.KeyCode == Enum.KeyCode.Tab then tabs:Set(tabs.Value + 1) end
    end)

    local nt = page:AddGroup("notifications", 1)
    nt:AddToggle({ Text = "notifications", Default = true, Callback = function(on) Library.NotifyOn = on end })
    nt:AddSlider({ Text = "stays for", Style = "bar", Default = 3.5, Min = 1, Max = 10, Decimals = 1, Suffix = "s", Callback = function(v) Library.NotifyTime = v end })
    nt:AddDropdown({ Text = "which ones", Multi = true, Options = { "whatever", "hotkeys", "configs", "widgets", "music" }, Default = { "whatever", "hotkeys", "configs", "widgets", "music" } })
    nt:AddLabel({ Text = "try them", Dim = true, Wrap = false })
    nt:AddButtons({
        { Text = "ping", Callback = function() Library:Notify({ Title = "ping", Text = "hi. this is a notification" }) end },
        { Text = "big ping", Callback = function() Library:Notify({ Title = "BIG PING", Text = "this one has a bit more to say than the small one. nya" }) end },
        { Text = "essay ping", Callback = function() Library:Notify({ Title = "essay ping", Text = "dear reader, this notification goes on for a while so you can see how the text wraps onto more lines and the box grows to fit it all. thank you for coming to my ted talk. mrrp", Duration = 6 }) end },
    })
    nt:AddLabel({ Text = "notifications stack in the bottom right. they slide in, the line runs out, they fade.", Dim = true })

    local ov = page:AddGroup("overlays", 2)
    for _, name in ipairs({ "watermark", "hotkey list", "peanut gallery" }) do
        ov:AddToggle({ Text = name, Default = true, Callback = function(on) Overlays[name].obj.Visible = on end }):AddSettings(function(c)
            c:AddSlider({ Text = "opacity", Default = 100, Suffix = "%", Callback = function(v)
                local o = Overlays[name].obj
                if o:IsA("CanvasGroup") then o.GroupTransparency = 1 - v / 100 end
            end })
        end)
    end

    for _, name in ipairs({ "now playing", "visualizer", "lyrics" }) do
        local t = ov:AddToggle({ Text = name .. " card", Default = true, Callback = function(on)
            if on then popCard(name) else Cards[name]:Dock() end
        end })

        Cards[name].OnFloat = function(on) t:Set(on, true) end
    end
    ov:AddLabel({ Text = "drag an overlay to move it. drag a music card onto the menu to dock it, drag a group out to float it.", Dim = true })
    ov:AddButton({ Text = "reset overlay positions", Callback = function()
        for _, o in pairs(Overlays) do U.tween(o.obj, 0.25, { Position = o.home }, Enum.EasingStyle.Quint) end
        for name, g in pairs(Cards) do
            if g.Floating then

                local at, size = CardHome[name]()
                g.Floating.Root.AnchorPoint = Vector2.zero
                U.tween(g.Floating.Root, 0.25, { Position = at, Size = UDim2.fromOffset(size.X, size.Y) }, Enum.EasingStyle.Quint)
            end
        end
    end })

    local snd = page:AddGroup("sounds", 2)
    snd:AddToggle({ Text = "click sounds", Default = true })
    snd:AddDropdown({ Text = "sound pack", Options = { "quiet clicks", "loud clicks", "meows" } })
    snd:AddSlider({ Text = "master volume", Style = "bar", Default = 60, Suffix = "%" })
    snd:AddSlider({ Text = "click volume", Default = 40, Suffix = "%" })
    snd:AddSlider({ Text = "toast volume", Default = 25, Suffix = "%" })
    snd:AddSlider({ Text = "meow volume", Default = 100, Suffix = "%", Below = true })
    snd:AddLabel({ Text = "none of these make a sound. use your imagination. mrrp", Dim = true })

    local win = page:AddGroup("window", 2)
    win:AddToggle({ Text = "stay on top", Callback = function(on) Window.Root.ZIndex = on and 900 or 20 end })
    win:AddToggle({ Text = "snap to edges", Default = true })
    win:AddDropdown({ Text = "edge magnetism", Options = { "none", "a bit", "a lot" }, Default = "a bit" })
    win:AddSlider({ Text = "menu opacity", Default = 100, Min = 20, Suffix = "%", Callback = function(v) if Library.Open then Window.Root.GroupTransparency = 1 - v / 100 end end })
    win:AddToggle({ Text = "title bar wiggle", Default = true, Callback = function(on) Window.Title.Visible = true; Window.Title:SetAttribute("Still", not on) end })
    win:AddButton({ Text = "put the window back", Callback = function()
        local s = U.units(Window.Root.AbsoluteSize)
        Window.Root.AnchorPoint = Vector2.zero
        U.tween(Window.Root, 0.3, { Position = UDim2.new(0.5, -s.X / 2, 0.5, -s.Y / 2) }, Enum.EasingStyle.Quint)
    end })

    local th = page:AddGroup("theme", 2)
    local themes = {
        Default = rgb(205, 100, 62), Mint = rgb(80, 190, 150), Grape = rgb(150, 100, 210),
        Ocean = rgb(70, 140, 220), Rose = rgb(215, 95, 130), Lemon = rgb(210, 180, 70),
    }
    local accent
    th:AddDropdown({ Text = "preset", Options = { "Default", "Mint", "Grape", "Ocean", "Rose", "Lemon" }, Callback = function(o)
        Library:SetAccent(themes[o])
        if accent then accent:Set(themes[o], nil, true) end
    end })
    local themeName = th:AddTextbox({ Default = NAME .. "_theme" })
    th:AddButtons({
        { Text = "load", Callback = function() Library:LoadConfig("theme_" .. themeName.Value) end },
        { Text = "save", Callback = function() Library:SaveConfig("theme_" .. themeName.Value); Library:Notify({ Title = "theme", Text = "saved " .. themeName.Value }) end },
        { Text = "reset", Callback = function() Library:SetAccent(themes.Default); accent:Set(themes.Default, nil, true) end },
    })
    accent = th:AddColor({ Text = "accent", Default = Theme.Accent, Flag = "ThemeAccent", Callback = function(c) Library:SetAccent(c) end })
    for _, key in ipairs({ "Text", "TextDim", "Content", "Group", "Edge" }) do
        th:AddColor({ Text = key:lower(), Default = Theme[key], Callback = function(c) Library:SetTheme(key, c) end })
    end
end

-- settings / layout
do
    local page = Settings:AddSubTab("Layout", "grid")
    local lay = page:AddGroup("columns", 1)
    lay:AddDropdown({ Text = "columns", Options = { "auto", "1", "2", "3" }, Callback = function(o)
        Window:SetColumns(o == "auto" and "auto" or tonumber(o))
    end })
    local size = lay:AddStat("window size", "")
    local function showSize()
        local s = U.units(Window.Root.AbsoluteSize)
        size:Set(math.floor(s.X) .. " x " .. math.floor(s.Y))
    end
    Window.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(showSize)
    task.defer(showSize)
    lay:AddLabel({ Text = "drag a group by its title to move it, drop it outside the window to pop it out. drag the corner to resize, the columns follow.", Dim = true })
    lay:AddButton({ Text = "default size", Callback = function() Window:Resize(Vector2.new(690, 650), 0.35) end })
    lay:AddButton({ Text = "wide (three columns)", Callback = function() Window:Resize(Vector2.new(980, 650), 0.35) end })
end

-- settings / configs
do
    local page = Settings:AddSubTab("Configs", "save")
    local cfg = page:AddGroup("configs", 1)
    local name = cfg:AddTextbox({ Text = "config name", Default = "default" })
    local list
    local function refresh()
        local rows = {}
        for _, n in ipairs(Library:ListConfigs()) do
            if not n:find("^theme_") then table.insert(rows, { n }) end
        end
        list:SetRows(rows)
    end
    list = cfg:AddList({ Height = 120, Rows = {} })
    list:OnChanged(function(r) if r then name:Set(r[1]) end end)
    cfg:AddButtons({
        { Text = "save", Callback = function() Library:SaveConfig(name.Value); refresh(); Library:Notify({ Title = "configs", Text = "saved " .. name.Value }) end },
        { Text = "load", Callback = function()
            local ok = Library:LoadConfig(name.Value)
            Library:Notify({ Title = "configs", Text = ok and ("loaded " .. name.Value) or ("no config called " .. name.Value) })
        end },
        { Text = "delete", Confirm = true, Callback = function() Library:DeleteConfig(name.Value); refresh() end },
    })
    cfg:AddButton({ Text = "refresh", Callback = refresh })
    refresh()

    local danger = page:AddGroup("danger zone", 2)
    danger:AddLabel({ Text = "unload takes everything down and puts the lighting back.", Dim = true })
    danger:AddButton({ Text = "unload", Accent = true, Confirm = true, Callback = function()
        if Library.RestoreLighting then Library.RestoreLighting() end
        Library:Unload()
    end })
end

-- go
Window:Show(0.15)
task.delay(0.4, function()
    Library:Notify({ Title = "example", Text = "welcome back, " .. NAME .. ". press insert to hide the menu" })
end)

-- recorded spectrum

SPECTRUM_DATA = [[
arrrwwwxwuvwyy0rmmjrpopllw1yusmilmmkljjgccXXTURMevttzwzzxvvvxzzrmkjrqpmlkv0wurqjlpmkkikgcbXXTVTN
crqquuuwxvwwz00tmkjsstqmluyutrljlpmmkikicaZXTUTLcqqqvvvxxvww11zpmkktssqmluxutrlgipmmkikgeaXXTUTK
crttuuuwxvxwzzyoomktrrroluywuqljkommkiigeZXXTUTMetvvyzzzxvxwzzytomiqrqrmkszvroigkommliigeZaWUURN
dsstwxxyxtuwyzysmliqrqolkrvsroigkoomlkkibZXWTTRNbrrswwwxvtuz111tmlkprqmlkrtsqoifkmmmlikibXWVVTQM
aqrqvvvwustvz0zsokjorpmlmsurpmiglpmmkijhbXXVVTQMetvvxzzzvtuvyyxrmlkorpmmirtsplhfkmmmjjjidaWVVTTQ
dsttwwwxurtuxyxqplkqrpmmiruspmgejkmmjjjieXWVVTSOdrrsvvvwsqtzzzxppljqrommiqtqolgdjklmkkjibZVVVTSO
brrrvvwwsqtvzzxrpmmsrmmmiotookggkklmjijibaVVVSRNdvtuxy1zzrtvzzytqortvstoiotomjgfmmmmjljieaWVSSRM
esttxxxxvrtvzzysqptvwtvpilrmmkgfppomlkkibaVTRRRMdrrsvwwwttvz11zrrptuuuvrimqmliggprpplkjibXWTRQQM
dttvxxxytrvy01zrpostttvuoopklihiprrplkjibXWTQQQLesttxxwxvrtuxyxspmrrsuutrqpkkihiprqpmkjicaWVSSQM
ftttxwxxvrvuxxwrmmrrrtttsrqjmihjqrqpmkkfcaXVSSQLdqqrtuvwustvxxvrmmrsrssttrqmjhegrrppokkgcZXVSSQL
amomstuvuttvxxurmmrsrssttoplkhegrrppkkigcZXVSTPLZkllrrrsttvwwwupmorrqqqttmpljggiopppkjkfbZVVSSPK
crsstvwxwuwwwwvpkrvtqqqttopljggiopppljkgcZVVTTRMaopqtttvvtywwwvtktxxppptrmpkigeiopppkkkicZVUTTRM
Xmoosrsvutxx11ztktxxppptrmpkkiejppppljkgeXVVTSRLWmmmrqruutvvyywtpuwvpoostookkifjopopljkieXVVTSRL
crstwwyxxtuuxxwuouxzqmostqojkjgkopopljkicaVVTTQMdqqqtuvvuruuwwvrmtxxrmostrojkifimpoolkkicZVVVVSO
cooosssutrttxxvrouzzromsttokkjfimppplkkfcXWXVVSLamoossttspssxywrmuwwrmlrttsjkjejmppolkkibXWXSTSL
brstvwxxxsuuzzyqpuvwtlksttpmlkflmopolkkicXWXVVRMcrssvwwwwvvxxywrppttrkktvuolmjhlpoppokkgdXWWVVRM
aoppttuvvtvyz0zrmotsolktuupmkkimopoplkkgbXVVTTQLapqruvvwutvy110qpotrmlltuvromkikmmoolkkibXVVTVPL
appptuvuvvxy00zroorsmllrtutpmkikmpomlkkicZVWTVPLesttvwwxwwyzyzxromsrmklrtvvrokjkmpopmkkgdaVVTVRM
eqqrtttuwwyzxyxspottpklqsvutpkjmmpomkkkhebXXTUTMdqqruuvvvxx021zsppttokmrsvusplkmmpommlkiebZXTUTM
bqqruuvvwwx0zzztpmssmmjrrvtsqlkmmpoomlkibXXXTURLdrsswxxxxvxxxyxtmmrrmijqrvutrmklmpppmlkjdaWWUURM
etrrvvvwwuwwvwvpmmssmkipqwutrokklpppmkmjeaWWVURMdtqquuvvtruvyzwqmmttlkmptxstpmmkkmpomhkgebWWUTTO
crqrwwwxtrtvxxvrmmsvlkkrtxstrpjlmmmmohkgbXVVUVTLguuvxzzzwrttvxvqpqurrplrtvtqrkkmompmohmjeaVWUTRN
iwxwz1zzvqssuxvqppqqqpotvvvqpkjmmpmmohmgecVVUURNesttwxxxtqsvyzzpmoppttotuutqmkimmmmmkhmgbcVVUUTM
dqqrvvwwsoqsxyxolmmrttqttuspmjhlmommkimgcXUUUUTLdppqwwxywrstzzvpkrttttqtttrmkkhkmmmmkkjicbUUSSPL
grrrwwwxwttv0zvokttuvvrrtsrmkkgkpqmmmklgeaUURRPKdmmmtstuwtuv10wqjttvvvrrrspkmjfjrqmmmllgecVTRQOK
ckkkqqrsvttv11xojttruvrrrsplmieiqrlpkkmgbZVTRQOJdkjkppprwvvv00wtmttqtuosqsokliehrpmpljkgeZWURQOK
hsstvvwwxwxwyzwumttqrsmrqsmjkhdgoolokjkheZXVTTRMjqqrttuvxxxwxyvvmttpqrorprmklgdgoomokjkieXWVTTRM
eppqsstuxwwwzzwvmttoopqqmrmkjifgmompkjmjbXVVTTQNcooptttvxwwvxyysmssmmoqqmqlijfdfmompmjkjbXVVTSPN
fttuyyzzzyywxxwumqrmmmqpmokijfdgmopolikicbVVUTQMhvttwvvwzxywzzwtpqqmlmppmmlhjfdfmmppmikjcZVWUTQN
grstvtuwxxyx11ytpppllmpokmkgigefmmmplkkjcaWXUTQNesttwwwxxxxx12zsmppjppomlojfhgfelmmpmkjjcZWXVVQN
gtuuyyyzzxyx0zztpsplpomlkmhghffelmlpmjkjeaXXVTRNguvuyzy0zxxzxxwtqrolplllkkhfhffelmloomkjcaWXVTRN
frrrvvwxyxxxzzztstqptloljjggjffekmmmoikidaZVVTTPdppquuuwxwxw01ztstmmrkpmiigfjeeekmlooikiccaVVTTP
coppuuuvxwwwzzyrstklrirriifgjeefmompoikhebZVVTRPguttxxxyxvvv0zxqstmlrhppjgegheddmmmpkikhgcZVSSPP
frrsvvwxwuvv00xprummpgoojgdghegdkpmpmikhgZVVRRSPdqqrwwwxwuvvzzxprrppqjmmjfdegfcclpppmikhgZVURROP
bpqqvvvwvuuuyzwtrrmqqflmjfdgifbckpmpmhkgcZVUQQOPguvuzzz0wutuxywsruqqrhlmjgcgffbdkolmkhkieaVURQOP
fsttvwxyvtttxxvrrrmptgkkifceegadkompkjjhgcTUQQNKeqqruvvwvuuvyzwqrrlmtgklkfceigadjolmjhjhgdVTRPMK
bpqqvwvxvvvvwxvqqqlmugmoleeeidaeiolmjhjhgdWTQOLJbsstxzzzyyywxxuspqlmugopleeeidbdimlmjhjigaWUPOLL
fvvtxyy1yxyz0zvsttlmtippmcbdedbcjmmmjhjhccVTPNMGdrrrwvvxxxy111ztttmmuimpmcecfdacjmlmjijgdaWTRNLG
csstxxy0xyz014zrttmmtilolcbcgddbjmkmjhjgdaXUTNLGcrstxxyzzyzz11xrrrmosimpmbcdfeddjllmjijgdbXUTOLG
dvvtxyy1zzyz0zxqqqmmrimplccdgddcjmllkkkfccVTTPLJbsqrwvwxzyzyzyxqqqmmqgmmkbcdgecckkmkkkkfcZVTTPLJ
csstxxyyyzyy10zqpolpqipmibcdgebcllkkjjkeccXSSPKGcrrswwwyyzyz11zqpmlpqgppiccefgcdikkkjjifcaXSROLJ
fvwwzzz0zzxz0zyrppmqpkophdddegbcjmlljjkggaVSRPPLettuxyyzyzyy0zxrpooroimpfggdeebckmmomjkfcZVSROOJ
drstwwwxxwxy00ytomksoklojpmljiggmmpolikfcZUSRPNJbrrrvvvxxwzx0zztmmktohkmitxromkimmpomikgcZUSRPNJ
etttx1100wxwyywrmojpmikohrxtroojmmpomjkggcVSQPPLgsstwwwyzwxwxxvqmohoomkphrzwtoololmomjkicXTRQOPK
doppuuuxywxyzzwommjmookqgp1zwrokmmmpmjkfcXTRQPPKbmmouuuwxxwzxzxommkmppjqgo1zxrpkklmpmjjibWTRPPNJ
copqvvvwxuvvxzyqmmjrqokrho1zyrojlmmpljkgfXTTQQRNdtttxy1zxtuuwxztmkkrqpkpjo41xroikmlplkkicXTSQRRM
aopqwwxxwvuvwxxtmmisqpjolp11xrpikmmoljjibWTRQRQLZmopvvvwvtuxzzytmphsqpimko21wrpiklmojijiaWTRPOPL
Xmmouuvvvstvxzyupphrqrkmlo20wrmikmmojiigcWTSPOPMesttyxyzwstuxxywqqiqommmkp00wrmiklmmjhigcWTSPRPN
dpqqvwwxuqruxxywrripolpmkp10wrmiklmmjhigcVSRPOPLcqqqvwwxuqrxz10wrrjoolpmkmzzwtmkklmmjgifcWTSQRPL
bpppvvvwtssxz1zxrrjpmlomkpzzvtmilmmmjgigcWTSRQPMdsttxxyzwstxzyzvsshpmkmojpzzvtmimmmmjgigaXTTSQRN
dpqrwwwwwuvyzyzxrtholjmmjpzxtplimpmljgifZWVSSPRMcqqqwwwxwuvyz1zwrtholkmpjpzxtolimpmmjgiecWSRQPQL
apqrwwwxwuvxz10yrtgmmmmmltzwtokikpmlkgigZVSRQPPLftuuyzz0yvwxyyzvqqhoqpmmovzwtokimpmmkhjgaWTSQQQM
gttuzzzzwtuwyxxtpogppokpqwyvspkimlmmmhigaVTSPPQLesttxxxywtuwyxxroogpplmmpwxuspkkkmmmkhigaVSRPPQK
esssxwxxvstvzzzqpohpploprvwttmkhkmmmlhigaUSRPPPKessszzzzwrtvxxxromgrplmppuxstojhkmmmmilgaVTTTRQP
gsttxwxxwttuwyyromjopmmpptvrpmigkmmmjhigaVVSSTTPeqqqvuvwvtutvxxqmlirpooomsvrpmhfkmlmkhkgaVTTSTSN
eqqqvvvxvuvvzzxrrplrpmmmmsutokhfkmklmhjgZWSTSRRNdpppustvwvwwzzxrqpirrqomkrtpmkhgkmkljgjgcXTTSRRQ
gttvxxxzxvwx1ywtsriorqqmkrtpmjhfkmpmjijgcaUTSTVQfsttwwwxwvwxyywtrrgorromkrtpmifekppmjhjicXUTSRRO
epqquuvvwvwx111tsrgorrommrspmheekmkmjhjgZXWVVUROdpppttuuwvwx11zprrgpqqmpoormlheekmlmljjgcaabaXTO
fuvvzzzzzxyxzzytpqgpqqmpmorlkgfgkllmkiigccacaWTQftttxxyyzyyxzzzpppipqroplmpkkiefkkllkiigcaZZXUVP
irrswwxxyxyxxyxppphptttrkmpkkigimmmmkijgcaXZWTQOcsstxxxyyxzxxyxromhpttvtlmokkigjopmpkijfcZWVUTQN
gttuyz1zzwzzxyxtomitsvvtommkkihjorqpkjkgcZVVTSRNituvzy10ywwzyzztokituuuuoplkjhhgmrqpljkfaXUUSRQN
grrswxxxxvwzyzzpmkituvtvookjigigmpppmjkfaWUTRPQMcqrrwwxxwvvyz00qligtuvtvkmjkighglpppljjfaWURRPPM
cppqvwwyxvuwxyzpokkvwutskljijggglpppljjfcXUTRPQNesttyzz10uuwxxxqokktsttvrromkkkjlpopljkgcXTSQPRN
bpqqxxyzxtvxzxxroljtstrstuvtommilooomikfbVTSQOQLbrssxyyzxtvz11yqqmjtrsrrtuvvrqoikooplikebVTRQOPL
arrrxxxzwtuy0zzspkitqrrrqvzxurqhkompmhkfaWTRPOOKeuvvzz0zxtvxzzwpokhqqrqpqvzxvqlgkmlomhkfbXTSRRTO
dvtuxzzzzuvxyywomigqssporu1zurlgkmmomhkfbWTRTRUPcrssxxxyzvvy11zomkgprrpoptzxtrlgkmoomgjfaVTRRSRO
aqrqvwwxvtuy11zomkhopppmpw1ztqlhlmomkgjfaVSRQRQMcttuzz01zwxxzzyomkgmmmmloy4xtqjikmmmkijgbXUTRTTO
dtttyzzzywxxzxxpmkgkmmmkmz1xtqlhmmmmkijgbZTTRTUOcrrswwxyxwxz0ywomkfomomkmy1ztqlhmlmpliieaVTSRRRM
brrswwxyxwxz0zvqmmgopplmpz1xtqmhklmmlijfaVTSTRRMetttxxxzyyxzzxwppmgmmpkkmz1zurmimlpmkijgcZUTTTUQ
gtvuyyyz0yxyzwupomhmmmmkmz4ztsmimllmkgjgaaVTTUURerstxwwyxvxyxwvqmlipmmmkmw11vtmklmlmkgiiaWTVUVTR
bqqqvuvwwuvyzzwplkipmmmmmw0xsqoijmlmkgiiaWTSRSRObpqqutuvvtuxyywomlhpmmmllvywrpkijllojijiaZUTURSP
gtvuyxzzwtvxxxvmpkgrllmmpuxvrpjhjmkpkijicZTTURRPersswvwxvtuzzywpojgrllmjptwtrmjijmkpkijiaWTSRRRO
cqrrvuuvutvz1zzqpigolmmmosvttljijmkmkiiiaWTSRQQNbppqvtuvuuvy0zzsplgopmmmksusqkihkmlmliiiaWTSRRQO
etttzzz0yuvzzzxprqgqqrpmkruspkihjmlmljjgcaTTUSROersswwwxwvvyzzxpttgqrrpmjruromigjmlmkjjfaXTTRRQN
copputuwwutxzzxottjqrrqkkqurolhfjllmkjifaWTSQQQMboppvvwxuptvzzyorrkorrpkiptqokhekklmkiieaWTSQPPM
apqtvwxxwtvwzzxpqsstprppipupmkgikllmlkjicaTTSRQOerstvvxxuqvwyzysqrtuppppmrtrpmkklmmmlkkiaZVSRSPN
cppptttvtqvy01zrorttpomsosxvsqlkmmmoljkhaXTRQSPMcqrrvwwxtpwy240qmqttpoltorzxtrmkmmmmmjjhaXTRQPOM
cqrrvwwxupvx11zqmoqrmllqkqzyurmimmmomjkiaWTSQRQMettvzz11vpvwzzypkmqrmkkokr0ywrjhjpmpojkhaWTRQRQM
dsstwwwyuovwyyxojmqqmjjmjt1yxujhjpmpojkhZVSRPORMcrrsvvvwtoux11zoijppmkjmktzzxtjhjpopkjkgXVSRPOPK
bppquuvwurvx11ypijopmkmpms11zvjgjlppkikgaVSRPOOKevwwzzzzwsvx11zpjlpplmmmoq1yysjgjlppkmkgaWTSQPQM
etttvwwzwruw00zpimqrjmmmkp1zxwofjlppjmmgcVSRPORLdrstvvwyvsvw0zyrilqqilmmlp0yxsmglkppjjmgcUSRPORK
crssvwxywsuwzzxrkmqqkkkokr0yxsmgkkpojimfXUSRPNPKeuvvzzz0ytvvyxwtkottklkmkr0yxslgjlppjjmfaWSROOPM
dtuuxxyzzvuvxwwtmmttpklmls0xxsjejlppmjjfcVRROOPNcrstvvwxwruwywxtmmstppppmtzyyslgjkoojjjgZVRROMON
brssvvwzwruwyxwsimrtqppmot0xxrlgjlmojijgZURROMNJcqrrvwwxwvwxxvuripttqmompt0xxrkhkmmojkjgbXTRQPQN
gtttxzxzzswxxvurmpvtqmmqku0wvtliklmokijgaXSRQPROcqrqvuvxwrwxzvuriostsmmqkx1wtqjjjmmolijgcVRTRQRL
bqrqvvvxwrxz1zwtimqssoorkv0utqlgmpommhjicVRRPPPLbppqvvvxwrxz11xvkmqtsmoqmvzxsqlikmmmjhkiaWTRQPTN
gttuxzzzwrvx01zskottrmmqpvytrpmilmmllikgaWTRQQTOgsstwwwyvpvx121vlottrmmrqvxtroljlmpmmkkgcaSTRRTM
dqqqvvwwupux442tkmvtmqosrtwtsolklmpmmjkicVSTTRRMbpqqvvvwtmux41zslostmoptrsvrpmkkpmmpmhkiZVSTTRQM
fttuzzz0xrvz0yxrorvvomptqrtrmmkkpmppmhlgaXTSRRROesttxxxyxtwxzwwsprxxmoospqtqlkimppoopjlgZVVSTRRM
errsxxwxvpvxzyxrpsxxtppsoprpmjhiopoppkmiZVSRTQQMcrrsxxxxvpux0zxtotwzspmsootpmkihoooplkjiZVSRTQQM
itvtyyzzvpuw0zyuotwzrqmqmmtpmjhgmpoplhjgaXUSTRQPhvwuyyy1vpvzzzzsptvvttmqmmtoljgglomolhjfcZVRTRQN
grssvvvxvrvwxzysorstxxlqlmsokiggkmmmjhieaXVSTQPNerrrvvwzutuwyyyvopqsxwltlmrojiggkmlljhieZVSRTQPL
cpqqvvwxvrwwxxzwmppruuksklqmjhggkllmjhjfaWTTTQQNetttxzzzxswxwwxvmopqsulrimqljiffjmlljjjfaWUTQQQN
drrrwxwxxtxywwwtmsspsvmrjkpkigeejmmmkjjhaaSRSPRLcppqvuvwxsxyzzwtprsprtlojjmjigddkmmmkijfZVSRPPOK
bmmotttvvszxyywtprsmqtloiilihfeekklmkijfaXSRPPOLhtttxxy0xtwwxywsqqrmprkphikhgfddkklmlijgaWVTQQSO
fqqrvvvwvrvxzzwrmpqlmpmpjhjgggbckklmliigZVSURQTNeppquuuvtqux00xrmppmmmjmghjffdcfjklllhiiZVTRPPTM
cooputuvtoux11xsprpmkmimghiffdbcjmklihiiXVRRRQQMgttvzyzzwrvx00ytqrrpkmkmghheedddjomkihiibZTTRRSP
gtwvzy0zzrwxzywtprrokmkmighdedccjkmlihifcaTRRRTNdqqqvvvxvrwyzzxrprpmmrlmiggdfgccjoolkhifcWTRRPQM
bpqquuvwvrvyzywsqrpmmqmmiggdfgbbjmolkgiecWTRPRPMbrrrvvvxvrwxzxwsqrompplligfcedcdjpomlgjfcZTSRRQN
etttxxxxvrwxzxvqrrompmmmhffefdccjmkmlgiecWTRRPQNerrsuuvwuqvxzwwqqrmmpkmmifedegbbjmoomgifZWRQROPL
crqrvvvxuqvz11yqsskmpkpphggfgeabklkomhjgcVRQPPPLdtttwvxzwsyz11yqsrkmphpphiiefecckloomhjgcWTSPPOK
gsttvtuvvrxx44zsrrkppgorhifgegbbklkomgjgaWSROOPJeqqqtrsttqvx11ztrrkmrhrrkiighebbkklomgifaVSROPMH
coopsrrtspvy11ytrrkltjsrlffiidcaklmmmgifaVRROOLHcppqvxvxwsxwzzwsttjmtjsrlifiiddcjlmmmhifcXTTRRON
errttvwxvryxyxvruriktjtrjffggdcbklmmkiifdWTTRRPLdpprtstvurwxyyxrusmpvjtpieeiiecaklmmkgifdXVSRSPL
cpqqtttvurwxzyxtttpovftrieeggdeakmmmkiigaXVSRRPLcpqrtttvvtwxxwwvttlmvesriddfiddcoommliifdaUTRSPL
dtttxxxzxtyywvwvtukluftrjdddhdegmmmmmhkecaVWTVRMcqqrwvvxztz0zyxvrsmmthtrkifgifgkmmomlikgcaXZTURL
cqrrwvwxzvz111zvqrpmtgtpmkhhjgikmmmomhkfcaXaTTRLcqrrwuvxvs11440vppmmqgtromjikgimmmmpmjkfaaaWVTRN
gvvvzyzzxv0110yvqqlmqjqsppjjkikmommmmhkgccaWTUQMittuxxxyxt010zxvssppskqsppkkiglmlpmmmhkgbaaXTTRL
epqqutvvvv1144zsrroqrjqqmkhhiglplommkgjfbaZaVTRLcmooutuuurxz44zvqpmrsjsomkghighklommkgjfbaXaVTRL
ftttxxyyxtyy10xvoppttjsokighigikkmookgkgccZaVVRNirssvuvxztxy0zxtqpputprqpmllmlkjjoomlijgcbXaVVRM
eqrqustvxvxx01zspmovtprtqqtrqmihkopplgjgcbbaVVQMbqrrwwvwvuxy0zztmmortpttqtvvrmhhkmppkikgeaaaUTQL
bqrrvvvwvtwy0zzsmklrtptsmuwxumhhlpppljjgcaZaUTRNesstwwwwvtvx0yxrqkmstmprmvwxvmhhkppqljjgcaZZUVQN
cpqrttuvttuxzxxqmmptrmqqqttwumjgkoppmikgeaXXTTQNbmmorrrttsuy10ypmmptrmppossusljgjppplijheaXWTTQL
allmppqsuuwwzzzpmmotqmppmrrsqligjpppkkjgeZXWTTQLdsttwwwxwuvwzyysoqmtrmpokrqrqlhgjpmpmkmgeZXWVVRN
cpqqttuwxvwwxyyrommttprqkpppojkgkppomkjibZWWUURNbooptttvxvwx010qmmltsmppmqppommikpoomkjieZWWTUTO
Zooptttuvwvwx0zqookssmompstqpmmijmoomkjfeXVVTUTOdsttvxyyxxxwyzzqqojrslrpptttrmmjjopomkjfcZXWUTSO
gqrrvuvwzwwxzzzpppiqrmsrotxvrmljkopommjicZXWTUSOcooptttuvvzz111mooirpmrsotywrpkijmpolikgcZVWTUTQ
aopptsttvvz0111moojsppssotzytpkhjmmokijicZVWTUTQbttsvvvwxvxxz0zpoojspmttptzvtpjhjmpokijfdbWWUTTQ
fstuvvvwxwxxz00pmkmtplstps0wupkhjmpokhjfdcXXUTTMdrrrttvwzwxz01ypopmqpmrrot1wvplhjmpopikgcZXXTTTM
cqrqtttvzwyz111mmphpqopqptzxvokgjmpoljkgbZXXTTQMcrrsvvvwxwxy00ylmpgoppmpquzwvokgklppmkmicZWWTTTQ
ettuwyyzwvwwyywmomgqrmmppuyvvmigkmooljmjeZWWUTRQcqrsvvvwvtuvyxvmomittmlqrtxvumigkmpmlimgcZWWTTRP
aqqrvvvwutuuz1ymoomrupmrosvtsmlgjmpmlimgcZVVTTPLaqqrvvvwustuzzzoppkrrqmtmsusqlijkmpmlimgbZVVVTQL
evttxzyzusttxyvmpplrrpmtmsurqlhfkmomlkkgcZWWTTRMdqqrtttuusttyzyppmksrqktmruqpkgdimommkkgcaWXTTRM
crrruuvvtrtvzzympmhrttktkquqolidimommhkgcaXXTTQNbqrsvvvxsrsvzywmmkhsusjtiqtrmkicimmmmhjjdaXVTTRN
fuvvyyxzwvxwyywmmkgrusitiptommifimmpmhkhccXXUVQNftttwzxxvuxwxxvlmjhrurjthpspmjieimmomhkgeaWXUVQN
dqqruuuvuuvxz0zkljgqrrlrhotqliegimmpmhkgbaZXUTQPbmmotttuuuvzz0zmkjgqtrkrhmqqkhefjllpjhkgbaaXUTRP
coopvvvwvvtvxzwmkjgptrlphlrmkgefilmpjhjgdcaaVVQPerstxxxxxutvxywsqomssrmpkkrkjggfilpojgkieaaaVVQP
booouvvwvvuxzzztqqmuwxvsmkpmkkigjlmpkikgdaaaVVQPbmmmtttvuvtx110sromvxwwtppopmojfkopokikgcZaaUVQL
Zmmmtttvuvtwz0yrrolvxvvuurpmptjgkppplikgdaaZUVQPdtttyxzyxvvwyzzrrmjtttutttrpprjgmpppmikgeaaXUVRL
drrsvvwxxvvwxyxrolitttututsorrifkpppmjliecaaUVSMbppqvvvwxvwx11ysolisrrusvvtpsrjfkoqpmjkiccZZTURL
aoppttuwxvwwzzyrolhsqqvtvvtssrjfkrppmjkgcaZXTURLftuuxyzzyvxwzzysokjrqsutuvtvsrifkoppmjljdaaXTVRM
fstuvwxxwvxzyzysrkiqsstsuvtvtrhfjooppjljfZXXTURMcqrrvvvwvtvz11ztqkhquussuvuvtrlfjmpopklhcZXWTTRN
cqrrvvvwvtvz10zuqkhqvvqquxuttrjgjmppmmlhcZXXWTRNettuwwxzwtvxzzxrqjgpttqquzwstqigkrqppmmieaXWTTRP
fvvuzzyzvtuxyyxrokhosrqqwztrrpigkppolmliccWVTVROerstwwwxutuxzzyrolhmqqqquytrqpigjpoolmkibZVVTSRN
cqrsuuvvttux01zrolhmqrqquwsppmihlppplmkibXUUSSQNarrruuvvvtvxz01rpogpssrqtwqoopjhkooolikibXVUSRQM
evvvzyyywtvwz0zqqqgttttrtuqomoigmmmmlikgbXUTQROMcrstvvwxxxwwzzzsppkttoppqtpmmmkgjmmmkikgaWUSQQOK
brstvwwwvvwz110omoktsorpprplmlkgjmmmkijgaXTTQQNJbqrsvvvvuuvy111ommksrmpoprmkkkkgjmmlkijgcXTTQQNJ
ettuyyyzxwwx00yolkhttmropqmkkkhfjmmmkijgcaWVVTQNcrssvwwwvvtwzzxmkkhtsopopqmkjkgejkmmkijgcaWVVSQM
amoptttutstx111mkkjtrppmmokijkfeimmmkikibXXVTSPMXkllrrrssrsx111rmljsrppmmokijigdhmmmkhkicXXWSRRK
bopptuvwursx0zzppphrrqrpmojiihffimmmkhkhcbXVTTRNgttuvvxxusty0zypqqjqttspomiiihfhkmoomhkgcbXWTTQN
bopqtstutsvz0zyqrojptrtrqmjjjhgmmommmkkgcZXVTTQNaopptstutrvz0zyqrojpsrrroljjjigmmmmlmlkgcZUUTTQL
bpppvvvxusvxyxwroljmrqpttpjikhgmmmmmmkkgcZWVTTQMfrstvvvvusuwxxwqmljrrppttljiiggmopmmmkkgcZWVUTPN
coposrsutstvxwwqmljssqosrmjiiffklpomlkkgcaZaVVQOcppqttuvtttvzzxtmllsqoorpjjiigekkpmmkkkgcaZaXWQL
aopptttutuvuzyxvmkkrqooqojihhgdklmmmkkkidbZaWVQLdttuyyyzvuvuzzzvrrrttqppmijhigdilmmmkikiecXaWVRN
bqqruuuvtsutzzzuprvwttttrmpqtihgkpppmikgebaaVVRMbqrrvvvwtstu111xqrwwrsssstruvihgkpppmikgeaaaVVPL
apqruuuvsrttz10uqrvvrrrssutwzihfkmpplikgcaZZVVPLdrrrwwwxurrrzzzumrttpqqrtvuwxkgfmpqplijicbZXUVRN
grrrvvvwsppqwxxuopttpppttuvyxmiemprrlikicbcXUVRMfqqrtuuvrpqszzyuoptsttqtstvtxojflopokhjicabZUVPL
dqqrvvvvropryyxuqptuurpstsqsxqiekopokgkgbaaZTUPLapopuvvvvtvvxyxtlptuurqrqportlifjpopkikgecZXTURN
eqqqvuvvutvvyzysqtuvvrqrqompsliejpopmjkgcbZXTVQNdppptttttttv00zwqtyyvstqpolpsmgeloopmjkgdaaXTVQN
dpqquuvvtstw110tqtyytqrqtrqpsmgekpppojkgcaZXTUQLdpppttttsrtw01zwqtwxrppqtvvrtofdkppppkkgcaXWTUQL
gtvwzzzzvuvvzywsqrvwrppqvvvuuogekoppljjgcaWWTVQLgtttwwxxtrvvxxwrqtxxqompsvxuvogdkpopmkjhbZWVTVQL
drrruuvvtrtv01zqqtxxsmmprwxvvqgdkpopplmhaXVVTTSLcpppuuuvtrtv01ypltxxskkmqwzxwpgdkmpopljhaXVVTTPL
gtttxyzzwttvzzxrmrwwqjjmpv1zzqhgkmoollmgbZUTSSOKfqqrvwvxxuvwxxwpmruvpjjrmvzw0rjgkmopkimgaZTTRRNK
cmmotttvvuvw10yopossokirmvzw0rgekpopkijgaXUSRRNJbmlmsssuuuxv1zympoqqmjirmvywxrgekpopphjiaXTSRQNL
grrsvwvxwvxvxwwqpmqqmihroxywxogekmmolikgbaUTTTPLhrqruuuwvuvvyxwqpmppoihpovzwvoieipmomikgcZUTTTPL
eoootstuusvv11zsmkoopihopxyuvojhkpommikgbXVTTSPLcmmmssttusvuz00pmkmomihorxxuuojikmmomijhaXVTSTNK
dppqvvxwvsvuzzyopjmmmjlprwwtrkljmmoomjjicaUTTTQMistvxwxxvuvvzzxqmlpqsmmpswvrrjhkmmomlkjhcaVWUVQL
jrrruttuuuvvxywrpmqstlmptvtrpjgilpomljjgcaZaWVQLerrrvuvvvvvvxxwqpqvvvlpopvsqpighkmmplkkgeZXZWVRK
epqqtttutvvvwxwrprwvtkpoovsqoifgkmmolkkgeaXXVTRLhttuwxyyxvvw01ztosvxtmkmousqmhehkmmolhmhdbWXUVQL
jrrsvvvwusutzz0tprtttojkouspmhefjmmmlhmgdcWaVVQLeppquuvvtrtu11zpmqrsrpjlosromhefjmmmmhjggcXZVVRL
eooputuusqsv01zplppqqpipmrqmmjfejmmmkhjfccWXVVRKftvuxyzzxstv1zxsppqpprlmlqqomiffjmmmkhjigbWXSTRK
htttwwxxvstvxxxtmtuqptmmkqpkkieekmmmkkjgcaWVRTRKfrrrvuvwusvvzzzsltvpptmlkppkokdepqpmkimgcZWVRSPK
drrrwwxxvvtv00yrkttopupmkqokpgcdpqmookkgbXVVQROJeqrrvwxxyuvv11yrkttoptprkopjmfcdpqmpkkkicaXURROJ
iuuvyy0zwvvv11xpkssmosptimlimfccppmokkmhcZVUQQNJjsttwvwxwwww00xqlrrmmqmqilkglfdcoomokkjhcaVVPPMH
ersswwxxywww11zqlpqlllpqhlkgkedempmpmlmgeZVUPPMGdqrswwwxyvvv11xplppkjjpqklmfkeccpplplkkhcaVVRQMH
guvvzz10wuuv00xplppmmmrpkliekedcopmoklmhfcTURPLGftttwwxxvstv0zxpmppolprpgkhdledcopppjkmhfcUTROLH
esstxwxxvstx11ypmppmlmrofjhdifccopopjimicaVURPMKerrsxxxxustv0zwqkppkopmmgkgegfdempmpkijgcaVUQPMK
fuvvzz1zzttx0zvrmqplpplmgkggggddlpmpkkkgcaVVQPMLftttxyzzvrsuzyxsqrplpmkliiggggbcmplokikgcZUTQNOL
eqrruvvxtqrv00xsrsolrljkhhegihbboplpkijgcZTTQNLHcmoptttvrpquz0xsstmktkspghefkiaapolpkkkgbXTTQNNH
crrswwwxurssxzxstrkktisrhedhifbboompkikgccTVRQNGesstwxxxtstsxyvstrjmqitrheeigjdaoompkijgbZTTTNNG
dpqqtttvutttxxxuttmmqlpoheeggecalopolikgdXTTQNLGbpqquvwxvuttwxxutrmmqhmmiddfhhcakooplikgaXUSQNLG
bpqqvxxxwuvuwwvttrlprgkmjdeghhbbjpoolikgdZTTQNMLetttvxzyxtttwwvtttmmshlmidceeeaakopplimgeaTSPNNM
cqqrvwwxusttyxusttkmtglmidfeeeaakmomkjmibXTRONNJbrrrvwxwuqruyyvrtrjptiklidfeefbbkmlmkimfbWTRONNJ
bpqruvvvtoptxxusrqjptilmkfceeibbkpkmkjmiaXTQPNNMguuvyy01zrstxzurpmjltiopldceghdcjolmkimhdaTSQQRO
jrrtvwxxvuvx01wrqqlpthppldceheeejmlmkjmgcXVRRRQLepqqvuuvvtvy11xqttmmsipqplggggikmmpmkjmgcWTSRRPL
bpqqvvwwvtvz00zqtummsgmpppommkmmmmlmjjmfbWTRPRPKdqrrvwxxvwvwzzztvtmmrgoppqutpmqqmmmmmimgcWTTQRQN
drstvwxxvvvwzxzurqlpqgppmqvvspqqpmmmkijgbWUUQRQLbqqquuuvutvzzyyvrpppqgqrqsvvtqppllmmkhjfaVSRRRPL
Zoopsstttrtw00zupmorpjpoptxvtpomkklljhifaVSRRPPJaopqtvvvvttvzzztolmttirqmszvtomkklmlkhifaXSRPPPJ
erttvxvvxttwzzxsmmovvkqsptztqlkjllmmjhifaXSRPONJcoopttuvxtvy0zxrmlmvvmttprwvqmiiklmmkhigcZTRPONH
boppttuuvtv011zrlkltsmttrswvrmihkkppkhiedZTRROMHZmmotttuvvwz11zqlkltqjqrrtxvtmjikkppkhkgdbVTROOK
errrvvvvwuvxzzxpmmmtqkorstxvtomkkmppkikhcbVTRPRNdmpttsttustwyywrpmlqrqottrvvsmmlkmpqkgkhdaTURORK
cppptttutrtvyzxrpmkprrottrttrmmkkmpqmijhdcUVSQPKaoppttttsqrvxyxrrrkorrmtqprspllllopmkijhdcXVUQPK
ftuvyyzzwsuxyyxqpppqrqmtrprsokkkkmomkjkhdcaXVSRPgsttwwxywtvxzxwqooptrqotpoqrmkmkkmomlijhccXVURTM
dqrrvvvxwvwz0zwsommtqqstpoqqmmppmmmmljkibbXVTRSMcqqquuvxwvwxzyxsommtqpqtrqqqmpqmlmppljjibaXUSQOM
ctuuzzzzxvwwxxwtomksqoqrrstrppomkmmokkmicaVUSRPMfttuwwxyzvwwvwwtoojqqopqrtyrqqrlkmmokkkibZUURRRN
dqrsvvvwyvvvxxxuoohqpmpqpuxrqqrlkmmpkijhbXUTRRRMdsttwxxywvvwzzyupphppmpqpuwtrqomklmpkijgaXUSQRQM
fsttwwwxwvww1zzvrrjppooqpvwsrqrlmmmpmikhcZUTRSQMhtvuxxzyxwxxzzwqsthppmmrmsurpomllmmpkhmgcXUTRSRM
isttwwwwxxwx1zwpstgpommrqqtpommkmmmpkhmgbXUTRRQMcqrrvvvwxxwxyyvpttgpommpmptrmmkjllmokhmgaWTSQRPL
boooutuvvxxwxyyrttgmollmkpsmllkjkmmokhmgeZTTQQPLitttxxxywvxwxyzstrfoomopkoqmkjjikmmpkjmgdZTTRRQN
isstwvwwvuvvxyzrqogppkmmjlqljjhhjmmpkhmgbXTSRPPNeqqruuvvtrtu000qpofrrklmikqljihgjmmmlhigbXTRRPPM
dpqquuuvsqsu111qpoftqkkmikoljijglmmmkhjgbZTRQPOKittuvxxzvuxv11zqoogtqkkljkomihiimopmkhkicaTTRRSO
ittuwvwxxxxvxzzqomhrrokmlmmmkjkkkmmmkhjgbXTTRRSPgqrrutuvvvvvxzzsmmirrmpompqkmlmklmmoljjgbXSSRQRM
eqqruuvvvvvvyzzqlmjrropomvtomklmlmmokhjgaWSSRRQLdpqquuuvvutuxyyqmmjprppoltupmkmommmlkikgbaTSRQQO
ftttwxxyvruvxxxqqqjptrrrqtqplkkpmmmojiigaaTSPRQPeqrruuuvtqsvxxxqrskptsssqrpkkimlopmmjikgaXTRPPQL
crrrvvwwspvx0zzotrpstqqqprokkijkmppmmjkgaWTSPPPLbrrrvvwwtosx1zzmtrlsrqprppmijhijmmppkjkhbbTTRPQP
etvwzzz0wrvw11zptpkqrtprmmliikkimmlmkjjgdaUTTTTRcsttwxx0usvvzzzotplqtttqmmlkktkhlmmlljjgaZUTTTST
bqrruuvvtsvy0zzopokpststppllotkhkmmmmjjgaXTVTTRPaqqqtttuttvxyzylooiprtsrqqpqptkimmpmljkgaXTVSRRO
dtvvz1z0xwwxyzzopmhtststrrqqsvmgmmommjkgcZUUTTTTesstwwxxwvwwyxwopmjtstsrqporsvphlmooolkgdXTVTVTP
drrsvvvwxvwwy00mpmitrsrtopprrvphlmooklkgaXTVTSVPbrrswwwxvuvz01zmomhtqrqpmpppqsmgkmomklkgaWTVRRRO
fuvvxzzzxuux11zoomhtqrqpmooppqlgklmmklkgcZUUSSSPfttuyxyzxuvxyzzpmkgsrsrtprpsrsjfkmooklkhaXTVRRRP
crrrwvwxvstx1zyomjftrsrstrrttmigkmpoolkgaWUSRRRObpqrvuvwurtx00xmmkitssrstuuxxmiekppollkfaXTSRQQN
cpqruttvustw1ywpmjgtqrrstuuxzmhdjppollkgcZTTRRVRfsttwvvxuqrttwuppmhrpqrqsvuxzohdjpqplhjgcZTTSSVS
dqrruttvtqrstvvpmkjporqpruvzzphejptqmhkhcXTTRRTPboopsrrtrpquxzxpmkjomoporuvxzohfjppqmgjhcXTTTQQO
ZmlmqpqsrqruxzzqojjopopoquvzzpiejmpplijhcXTTRSTRgsttwwwywuvvxxxqmmjolpomptzy0pjfjmppljjgcaUTTTTQ
gqrruuuwwuvvwwulppjmlpomoszy0pjflmopljjgdaTTSSVQammotttuvuvwxyxkpphmkmoloszxyskhmmomliihdZTTRSRP
ammotttvvwwwxxxmppiplmmlmryxyslijlommijhdXTTRRRPbsstxxxyxwwvzwvmppimlmmlmswwxrojmmomlijhdaTTRSSP
grstvvvwxwwvzwuqrphomppmotvtvtokmommlhjhdZSTRRRPdpqqtstvusvxzyxprohpmoomosvstrqkopommhjhcXSSRRQN
brrrvwvwurvxzzxprmjutpomosurtrqmpqppkhjeaXSSRQQNcrstvwwxvwvxzzxppomxvpommrtrtrkipqpplijhaXTSRQSO
gtuwzyyzvuvwxwvqommxuoopkqsptpkhpmookjjecWSRSQTNcsrsvwwwvuvxyxvqomjxtmppkprpsljhoqmokkjfcWRRSQTN
cqqrtttuutvxzzyqpmitrmopimqorkifommokkjfcVRRTQQNapqqttuuxvwxzyxprmisqmplimporjgeommmkkkhbWTSTQRO
fttvyzyzxwxvwxwprrjrqqqmimqorjhfmmmmjkkhbaTSTRSOdsrsvwwxwtuuvxwossjqrrqphmpmsihemmlmjhigaaTSTRSN
crqrvvvxvsuwzyypssjrrrpphlolojhemmlmjhigaaSRQRTNbrqrvvvwtqsvxxxmssmqqrolhloloigdkpmmjhigZVRRQRQL
dttvwyzzuqwxz1zorvpspqmlhjmkmifekmmmkkifaaVSSRTNerstvwvxurwx110opttvrqophkmoogedkmlmkjieaVRRRTTM
crqruuuwurwz111mostwsrqsloppoiedkmmmljigaVRRTPQLaqrrvvvwtqwxzzxkmrtvrqstttttrhedmmmmljigZVRRSPQK
cqrrxxxzwrwxzzykmqttqpprtxvuuiffmmmmljkhcZTRRPQMftttvwx1xrvwyyxklpstqoortxvwwlfemppomjkhcaSRQPQL
cqpquuuyxruwxxwjlorrqooptxwxwjfdmppomjkgaVRRRPQKbqrrvwwywruvzzxjkmrrqpopvyxxxmfdmpppmjkgaVSRROPJ
aqqqvvwyvrvxzzxmlmppppppuyxxxmgekmppkjkgaXTRRQQMftvtxwxzyswxzyxsmmppmpppvxxxymgekppmmjkgbWSTPPPL
errrvvvxxsxzzxxulorrmpppvxwxymgeklpmkkjhaWRQPOOLcqrrvwwxxtz01zytkorrkppmrxxxwogellpmkkjhaVRRPONL
aqqrvwwxwtvw121slmqrkmoorxyywmgeklpmkkjgaXRRPONLgtttyxzzwqtv111qmpttkmppqwzvvogdjkpmkiigbaSSRRRP
errswwxywqtv110qmpttklppqwzvvqheklpmliihaaSSRRRNetstvxyzwqvv1zzqmovtmmmoqwzvvqifkkppkiigaWSSRQRN
crrtxzxyvtuvyyxroosspopprwxuupigklpokkigaVSTQRONhvvvzzz0wquvxxwrmprrppoorvxvtpigklpokkjicaTTRRRP
iuvvzzzzwqvvxwxskrttppmqswxttpkjlmppjkjhaaTTRRRNhtttzxzzxsvvyyytkrvtspmrrwwtrolkooookijhaZVUTQPM
gtstxxzzwtvw110wkpssrppsqvtqpmkkqmrokjjgaXVUTQPMgtrrxxyzxsxz00zwmoqrrprsrtspolkkromokjkgbZTTSQRP
grssxxxyxsyz00zvmosutttqosrpokhipmomlkkgcXVURQRQdooputtywrxz111woovuxvsqmrqpmkghppmmmkkgbXSUTQTP
ammmtrswvqz0441wqosuxssqmpqoqiggpmmmlljgaXSUTQTPckkltstxwqyz200xqoswwrrpoppmlighommmmljgbXVTTQSO
hrsswwwywrz010zvprvwvrqpopomligemmmmmijfbXVTRQSQgpqquttxvqzz1zytmrxxuqotkoomlieemmmmmijfaWTSTPTN
eppqtttxuqzz11ztmryxtpotkoommidemmmmmiieaWTSTSQNdmoptstvtpxz10zskqxxtpoqkoommhdeolmomikfaZSRTRPN
gttuxxxzwqzz0yxrkswwtpoqhmpljgddolmpojmfcaTTTQTPerrrvvvxuqxy0yxrosvwttmpiolljfdemmmpmlmgaXSRRRQN
coppttuvtqxy0zzqoqrvwvmoimkiifeelmmpkhidaVSRPOQNaooptttvsmwyzzzsmprswwmthlkhiedfkkkkjgidaVSRPOPN
dtssxxxywtwxyy0xpppsuvktikjhihddkkmkjhifaXTTRQSOgsttwwwyxqwzzz1ypoorvukthkifhedckllljhifaXTTRQSQ
errrutuxvrxx1yywpppqwvorgihfheccjlllmiigaXRSQRRPdrqrutuxvsyz21zuqrrprulpfhgfieccjmmljikgaVRSQRSM
dqqrvvvxxtz021ztsrrmqtlodggeidedkmmljkjgcXTTRRQMhsttwwwxwvwx0zyssrrlprmqdhgehdcckmlljikhdaSRSRQM
drqqvvvwwrwxzyxrssploqjqdgfggccbkmkmjjlgcaSRSPRLdrrswwwxvpwz11zprrplmojodggegdbcmmklihlgcaSRRPRL
brrrvvvxvrz011yprrokllimefgcfdcckllliiigbaTTRRSOdvtvxwxywt111zxppsrpkljmeggcfdcbimkkihigcaTTRRRP
crrrvuvxvu110xvppsspjmjmegfcecbbimlkihihcaVTQRQMcrrsvwwwvu01101omqqolqmmghecfdcckmkkkgiicaTTQRQM
atqrvvvwvrzz101oorppmqomggdefdbbkmklkgifcaTTQRQMdrssvwvxurxy0zxqqqplpqoqggdcfebbkmllkgiibXUUSTTQ
gtsuvuvvtqwxzywpqropqqmmggdcegdakmklkhifcXWTTTTOeqqqtstuspvx1zwrrrkprlmmhhgfeedakmlmmhjfcWWTTRTN
cqqrvvtxtruxzzxrrrjlrkomijgdfecakolmlgjgcWWTTRTOdqrrvwwxwsvwyywsttilrhpojjhegecdkompkhkgbZVTTTTR
isttxvwxvrvwxxxqrsklrgmmkjhegedcklookhjiaWVTTRSPfrrrvvvxvqvxzzyqrrklpgmmjehgiddckkmmkhkiaWWVTRRP
dqqqvvvxupux01ytqqkktfppkdehjddbjlmmkhkfZWWTRRRNaqqqvvvxxquwzzztqqkmtgppkdehidcbjkomkhjhaaVTTRQN
fssvxxzzwruvzzysppjltgprkcdggdcbklmmkhkgcaTVTTQNerrrvvvxwruvyzwrqqlotgpokdcegdbbllmmlgkgcXXXTTQN
erssxwwywttwz1zsssootirqkdcegdcbmmmmkgkhbXXXTTPObrrswwwxwrwwzyxrttomvirqifcehddbmmmmkgkhbaXVTTPO
csttyyyzxqwxyxwrutkmuiqoicbdidbbjmmmkgjicbXWVTQNboppvvvxwtwxzzxrvsklsirriccegecajmmmkikfdaaaUTQM
drttvwxywqyz41zrrrjlriroieddhddajmmmkgkfeaaaUTPLcrstxxyzwqvz420tqqmmtepokeddidbZikmmkgkebZZXTTPL
hwwx0011ytv0121tppkmpeomlgeeicccimmmlgjgbaZXUTRNgxvzz111zqux141vppompgomkggegcbcikmmlijgeaXXTURN
fsssxxyzwqux111vppmpoiomkecegebcmmmmkiifbZXXTTRObpqqxwwyvpux121vmmmmogomkgcdgfcammmmliifbXWVTTRL
amoouuvyvtvx011vmlmrogrpjgcefgcakmmpliifaXVVSTTLdtuvxz0zzwxx0zyvmmmrplppjedefgdajmoplgifbXWVVTPL
erssxxxyzvxxzzxtmmlpsqstmjikkpmejppokgifbaWUVSPLbpqqvxwxwvxxyxxtmmkptqtspqqpqqskoppokgifbaXTTROL
apqqwxxxvuvxyyysmljpsmtrqtuqrqrkopomlhifbaWTSQOKamoouuuwvvxzyxxrmmkprmtrmuxqsrrmoppolgifbZVTRQOK
csttyy11xvxzxxwqpokqrqtqptxqtrqkkmpmlhkgcaXUSTPKcrrrwxxyxvxwxwvppmltrrqpqsxptpojkpomlimhcaVUSROJ
apqqvxwxwuvwxxwpmmmtqqqqqrvptomijmomlijgbaUTTTOJappqvxwxwvvwxxxrpmkttpsqqrupsmlimmomkjmgbcUTTRNK
drrsxyyzywwvwxxtrkittrsqpquprkjhlmomkijgdbWVTVQKerrtwxxyzxywwwztrkirvwtpmoxpqkifmomoljjicbZXTVQK
bqrrvvwxxxxyyzzrqliruxwrqpxpqrkfmommkjjicaZXTTPJappqutuvxwwx110rqliruvutspwpsqojmommljjibZZUTTPJ
aoopuuuwxwxy011tpkgqsttttpvsqrpjmmmmkkjhdaWWTVQLfrrsvvvwxwxy000qpkgprsuttqtqqppjopomlkjicaXWTVQL
dopqtssuxvwz001qplhqrrttrtspqopkmommlhiicZXVTTRMdpqrutuvwvwy110pokgpqqttrssoommkmopolkkibXWVTTSM
copqtstuvuvwz10omljpppttqtrmmmmkmooplkjfbXWUTTRMfttvyx0zxwxwyzzomkhoqpssqsslmkmkmooomkkfcZXVSTRM
drsswwwxwwxwxzymkkgprqrtttrlmkkjkopmlklfbZaVSTPMcqqrutuvxxxwzzyoljjqsrqttrqkljjjlmpmkikjbXXUSTPM
bppqtttuwvwwxyxmkkiorqptrrojlljjmmlmkhjibaVTSSOJdtttyyzzzxxvwxwmlkhorppsrpmkkjjimmlmkjkicZVTRSOM
gsstwwxxxwxvwwvmmmkmrrorpqmkkjiimmmmkkkfbaVTRSOJcqqqvvvvwvzuxywmmmjmqporpqmjjkihmmmmkkkecWXTRSNH
cqrrvvwwwvzwyzwqmliottrtopmijtjhmmpmlijfcWXVQRMHdsvtwzxzywwxyzwsolirvvqtrpmkmtmhlpmpljkfcZXTQSNJ
gssswxxywuzxy0wuolisuurtttroptmhlompkikgcZVTQSNJbqqrvwwxvuvxxxxvokgtttptrwvtttlglmmpkikgcaVTQRQK
cpppuuuwvut011ztqkgsttpvuyxtvvlglmmmkikgbXWTRRQKammotuuvvuvvzzyspmgrttptqzztvvkhlmmmkikgcaXVTTQK
esttvwxxwvvvyzyqopirtsputwwvtrkilmmmlkmhcbXVVVRLeqqrvvvvvuvvyzypmlirttpvpvwssrjikmmmkjmiedZXWXRL
cqprvvvvutwxzzzpmlmpttqsottqrqjgjmmmkjmiedaWXXRLbqpquuuttvwxzzysqqjpttqrorrqppjikopookmiedaWXVTK
ettttzzzyxxxzzytrrirvvssorpoomhkmqqpmkkiecaXVUPKcrrrwwxxxxyxxyytrqhttttvtpommmhmprqomjmiecaVVSNJ
bqpquvuwyyyxyzxvsrjtttpvrqpmmmmmprqqqimiccaVVSNJaopptutvwzzz00zvsphtsrssrqppmmmmprqrqimigbWVTRNJ
errrwxxzzxzxxyxrpojrrrsssroommkmppqolikigcWVTUPJeqrrvvwxxwwuwxwtomjrqqtvtqmomlkmpppoljlicaWVTTPJ
bqoottuvwuvxzxxromjtrotsrpmmmkklpopomklgcaZVTTPLZommttuuvuvxyzzrolhttqtttoomljjklopqqkmgcaaZXTPK
aqoptuuwzxyxyywpmmhsutvtsmmkmjjklpoqpjliecaaaZSLfrrtvwwxzwwxxwwroohsvttttmmlllkklpoqmllidcbcaZSL
epqqtttxxwwxxxxromisvtpttsomllmkkpqqmjkidbbZXWRLdpqqvvvwxvwxxxwsolhrvvpruwqommommmqopjlidaaXXWQN
brpstuuvxwxxwyyqmliruupsuxusqppmlmpolklgfabXXVQNhuvvxyyzzwxxwyyqmlipstpsvwvsrppkmppolklggcbZXZSL
isttvvvwxwxvvwxtomiorrprsxvvsrmmmmpokjkjgaXXVXRNeqqqtvvwxwwvzzzrpmjmqqqqrxxvtqmlloooljkjgdXXVVRN
booputuvwvvu01ytqpiprpqprwxwtqlimmoopikgcaXXVVRNittvzzzzxwwtwxwtrripomppqwyxtqlimmmmljkgcaWXUVRN
isttxwxxwvvtuwxrrrjppmqprxywtrkhmmmmlikicaaWUVPNepqqwwwxwuvwzzyqrpgromspqwxxtrjgjmmlljkgcaWWUUPL
copqvvvwvuvwz10prrjrmmsppwxxtpigjmmmljkgbZWVTTOLdsttzzz0ytutxyxprpjrqrrpqwxvtoifjommkklfcaWVVVQL
gsstxyyyxtttwyxpprprtsropvwutoheimmmlkkggaZWTTQLeqrqvwwxwrstxy0oorqsttsqtuwusogeimmmlklgdaXWUTRK
copqvuvwvsttwy0oprorttrpptutrogejmmmljlgcaWXTTRKcmoouuuvwvvvwxxmproqsstqqsutqmgejmmmmilheaXVUXRL
gsttxxxyywxvwwwmmolqsrppqsusqljekmmmlilhecaXWXSMfqqrwvvyxxxvvwwmmmkpsrpomssrolgdlmmmlkmjebZXWWTM
eqqrvvwwwxxwyxwmmmkorpommrtspkgdlolmmkjhdbaXWWTMcqqrvuvvvvxxxxwpmmjormlmkrsrmlgdkmlmlljhdbaXWVQN
gttuxyyzxvvvwwvrookqrlkmkqrqmkgejplokkjhdcbXUTQKgtttvwxxvtvvwvuqopksrkkmkqqpmjegjplokljgdaXWTSOJ
eqqrtttuustx0zxrppmsqkkmkpqpmjdekmlmkijhdaaXTSOJbpqqtttutstw111tqpptpkklkopomjdekplmkijgdaaVSRNJ
bqrrxwxxxvxxzzytqqtttlmoloppojfgkpoplkjggcaVSRNJfsttxxzywtxzyxxuqqttoopqoprmkkhklpppmklggaZVRRNJ
dqqruvvwutvzzyxuppvtqpoprtpomkjkmpppmllgdaZVQQMHbqrrvxxyvtvzzzxtoosrlmmpsuqqqlkimppppkkgcaZURQMJ
crrsxzzzyvwxzxxtporrmmmpsvstsmmimpppljjhdcZVTSOJituxzz110wvxxxxtporpmlmppxwvsomimopoljjgdbXVTSOJ
dqrsxyyzwwvxxxxuporpmjkprxxwtpmhlopoljlgcaXVSRNKcqqqwxxywwvxzzytomqqmjkprxwvtpmhlppolilgcaXVRRNK
bopqvvwywwvxzzytopvtkjkrqxwvtqohlopolilhdaXVRSOJftttyyzzxwvxzzztotxxjilpswvttqmkkmomljmhdbXWSTQK
dqrrwxwywtuuyzztotxzjiirrwvtspoklpopkjmhcaXVTTQJdopquuuwusuwz00rmtxxkhirswuttpoklmopkmmgcaXVTTQK
bmmptttvtrtuzyxsorwxmjjqsvtsqomklmmpljmgbaXVTSRJesttxxyzwtvxxwwsotxxmklssvtqpolklompljmhdbaWTVRK
frrrwvwxwwvwwwvtptxzqmmrtvspomkklmpomijgdaZWVVRKepqqutuvuvvwzzwtotxxtqqqqtrommkkmmpomjjgcaXWWXRK
dpqquvvwutux21ztprxxtqrqprqllljkllpmmijgdZXWVUTMftttxyyzwtuzzzxtorwwtqrroqpklkjklopomjkgdcXXVXSM
ftttxxzzxtuzyywqopuvtpoqmqolkkiklpoplikidcbaXaSMcqrrvvvwusuvxyvpopsutmmrorqolljikpopljkieeaaWaSM
apqqtttutsuvxyvqomrstlksptrqomjikppoljkgeeaaXWTLbppqtstuvuwzxxvtmmrstkkrotrpomihjppoljkgeecaVWTL
erssvwwxwvxxzzyqmlqrskjqotrrqmihjppoljkgeecaVWTLdqrrttuvvvxxzzxqpkpqsjjqmttrpmihjppommmhdcZZUVQK
boppsrsuvuwz110rmjopskjpmutromkhjooolimhdcZXUVQKalmmrqrsuuvz000qmjoprjipmuvrmmkglmmplimidcZXUVQK
ftttvxzzxvwxwwxrolqrpihomuvromjgkpmmlmmhdcXXUVQKdrrruuuvxvwvuuvrpmttmihoovttomigjoomlmmidbXXSTQJ
booorssuxvwxzzyupottsjlpovstpmihmmomlmkidaZXTSPJZmmorrstutvxyyxuqqttqlkposrplmjikmmokmmidaXWTRPH
crsrstuvxuvvwxxrprvsqpmppsqokkjikmmpkmmidaXVSROHdttrvxvxxuxvwyxqlorqrpmpprpmkkjijpmpkimfcbXURQPG
cppqutuuutvvwyxokoorsrlqqqmkijkjjmoljhjecZUTQPMGamoosrsttsuvyzxojmoqtrlqpqlkijjjjmmmjhjecXTTQPMH
ZoopustuvvvxzzxmmttqqrlplqlkkpklmpookilhdaVTQQNJesttwvvyxwvyzzwlmttqprlooqoomoopppppljkidaWVPROK
dpqrutuvxuvuzyvpmtvpptmrpqoppqqoqqpolkmhebXVPROKbqqrvvvvxvvvzzxqlttpqtqrqprqorroqqqpmkkhebXVRROK
aqqrvvvvvuvvzzwtlrrorvprmopooorlrpmpmjkheaXTTOLGboppvvvvxvvvxxwumrrmrupqklommmmkoomplkkieaXUSOLG
XmmmvvvvxvvvwxwtlrrlorrqkjmlmmmjopmokkkieZaUROLGXllmttuvxxvuwwvtorrltvtqmmpklkkimpmpljjhcXaTRNLG
WjjkrrrsvuvuwxwuqqrlxxtsqmwmmjjhmpppkjjgcWVTQMKFWkklttttvtuuwxwtrprluwvvvuyoojjhmoppkijgcWXTPLKF
VjjkttttvtvtwwusrppksttuvvztqjihloppkijgbVVTPLJFWjjktttvwuvwzxtroopjrtrttuwtqolkmpqpkjjgaVVSOLJE
XmooxyyzxwwwzysqmppirtqsttwtqmlpmqqpkjjgaVVROKHEWlmmvwwxyxywxyrqrrokurpqrstspokmmrppkijgaVTRNKJG
VkklvvwxzzzxwxsqrpptvpppqqsrmmkmorpplikgaVVQNLHEViijsstwzz0yuutrrrpuxpooppqqmkjmoopomijfaUSRMLGE
Tkkisvtwz00yttsqrtowxqsqpqpqklkkmopomijfZTTQMLHEVmmmtuuw111zrstssrouxorrqrqsrmmjmopomijgcWRRNLJG
dsttxyyzzyywsstsssmtvoqrststsljimoppmijgdXTRPLJGcqrrwwxyzyywssutrsmrumqqstuvumihkpqpmhjgdXVTQLJG
cqrrwwxyyxyzzzwprrmrslrrruxyxmigkpppmhjgcZXVSOLGaqrrwwxxxxyz0zxorrmqtksrtvxywoggjpppljjgcZWUROMG
appqvwwwxxxy11ypsrmqujsttvyzwphgjoppkijgcaXVTQNGZpppuuuwxxxz11zotrlpuiqrtxxzwpgfkommkjjfecXVTPNH
XpppuuuvxxxwzzxppqkouiqqsxwzvoljkppmkikgeZWVSPMGWpoptuuvyy1yzzxmpokmtittswvyulkjkppmkikfbXWVROMH
Zmoottuz111zzzxmppmosgrsruvwuljikppmkhjfeXWVRNMJXmmmsssx111zzzvossoqsgqrruwwrkjhjmommhkebXVVQNKH
Wllmuuvz111zyyvmttqpsgpqquvwujhgimmmkhkeaWUTPMKGVjkktttz0zzzxxtpttmorjqqqtuwtjgijlmmjhigaVTRPLJF
Whiisttz000zywtqrrqmqjqqqsuwtigfjmpljhkfaVTRPLJGViiisssz0z0zzxsppqmoqjqrprtvtigeklpmjhkeXUSROLJF
VgghrrqxzzzyxwtopqlpqkpqprtuskhejllljgieXTRQNKJFTeffqrrxzxzxwxvooplrrkrqoqstqihejllkjgieXTRPMJGE
Tghhqrtxzz0ywwtoppmrrkqropqspigekokmkgifZTSQMKJEdrrsvww0zz0yzxvopportkpqmsrrolhfklmmkhifZUVQMLJE
csqtuvvx011zxxvoomkrpkoqquvurpjiklopmiifaVVRNKJEcppqvvxy100zyzvpmmjspkmoouzzsmjgklopmijfbVVRNLKE
appqvvxxz00yxxvqlkitokloqw10upigkmopmhkgbVVRNMJCcuuuwyzz111xxwvppoitokkoqv21vpigklopphkhcZVVRTQG
csstxwxyz1zxwwvpopiprqkqqt10yojhklompjkicZVVSSPGbqqquvvxzy1x11zoppkorsjqlt00ypjikmmmlimicaVVTSQG
aqqqvvwxxyyz011mqplorslqlr00yqkhmmmmlimicaVVSROGcsttwwwyxxxxzzxmmmmtrplqlr00yrjjmmlmkimhcaWVTTQG
]]
