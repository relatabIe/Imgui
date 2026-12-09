local Players    = game:GetService("Players")
local Lighting   = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService  = game:GetService("TeleportService")

local LIB_URL = "https://raw.githubusercontent.com/relatabIe/Imguis-ported-to-lua/main/Scrapbook/lib.lua"
local Library
if isfile and readfile and isfile("scrapbook/lib.lua") then
    Library = loadstring(readfile("scrapbook/lib.lua"))()
else
    Library = loadstring(game:HttpGet(LIB_URL))()
end

local U = Library.Util
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local NAME = "yari"

local Window = Library:CreateWindow({ Title = "scrapbook", Subtitle = "v4", User = NAME })
Library:SetWatermarkUser(NAME)

local overlay = Instance.new("ScreenGui")
overlay.Name = "scrapbook.overlay"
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
    Text = "Watermark", Placeholder = "scrapbook", Default = "scrapbook", MaxLength = 24,
    Callback = function(v) Library:SetWatermarkText(v ~= "" and v or "scrapbook") end,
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
    Title = "scrapbook loaded",
    Text = "press " .. Library:_keyName(Library.MenuKey):lower() .. " to hide the menu, ctrl + k to search it",
    Type = "success",
})
