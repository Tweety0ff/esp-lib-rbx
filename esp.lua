--!nonstrict
--[[
    esp-lib-rbx · Boxes
    ESP на GUI: скругления, уголки, градиенты, свечение, заливка.
    Все настройки читаются каждый кадр, поэтому меняются на лету.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local DEFAULTS = {
    Enabled = true,
    TeamCheck = false, -- true: не показывать свою команду
    UseTeamColor = false,
    MaxDistance = 2000,
    GetColor = nil, -- function(target) -> Color3?  свой цвет для цели

    VisibleCheck = {
        Enabled = false,
        VisibleColor = Color3.fromRGB(90, 255, 140),
        HiddenColor = Color3.fromRGB(255, 80, 100),
    },

    Box = {
        Enabled = true,
        Style = "Full", -- "Full" | "Corners"
        Bounds = "Static", -- "Static" (стабильный) | "Dynamic" (по частям тела)
        Color = Color3.fromRGB(255, 255, 255),
        Transparency = 0,
        Thickness = 1,
        CornerRadius = 0, -- 0 = острые углы
        CornerLength = 0.28, -- доля меньшей стороны, для "Corners" (0..0.5)

        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.2 },

        Gradient = {
            Enabled = false,
            Colors = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(200, 120, 255) },
            Rotation = 90,
            Speed = 0, -- градусов в секунду
        },

        Rainbow = { Enabled = false, Speed = 0.2, Saturation = 0.7 },

        Glow = {
            Enabled = false,
            Color = nil, -- nil = цвет бокса
            Size = 6,
            Transparency = 0.88,
        },

        Fill = {
            Enabled = false,
            Color = nil, -- nil = цвет бокса
            Transparency = 0.8,
            Gradient = {
                Enabled = false,
                Colors = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(200, 120, 255) },
                Transparency = { 1, 0.5 }, -- прозрачность от начала к концу
                Rotation = 90,
                Speed = 0,
            },
        },
    },
}

---------------------------------------------------------------- utils

-- списки (Colors, Transparency) заменяются целиком, словари сливаются
local function merge(base, patch)
    for key, value in pairs(patch) do
        if type(value) == "table" and type(base[key]) == "table" and value[1] == nil then
            merge(base[key], value)
        else
            base[key] = value
        end
    end
    return base
end

local function clone(tbl)
    local out = {}
    for key, value in pairs(tbl) do
        out[key] = type(value) == "table" and clone(value) or value
    end
    return out
end

local function create(class, props)
    local object = Instance.new(class)
    for key, value in pairs(props) do
        if key ~= "Parent" then
            object[key] = value
        end
    end
    object.Parent = props.Parent
    return object
end

local function colorSequence(colors)
    if #colors < 2 then
        return ColorSequence.new(colors[1] or WHITE)
    end
    local points = {}
    for i, color in ipairs(colors) do
        points[i] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color)
    end
    return ColorSequence.new(points)
end

local function numberSequence(values)
    if #values < 2 then
        return NumberSequence.new(values[1] or 0)
    end
    local points = {}
    for i, value in ipairs(values) do
        points[i] = NumberSequenceKeypoint.new((i - 1) / (#values - 1), value)
    end
    return NumberSequence.new(points)
end

local function place(object, x, y, w, h)
    object.Position = UDim2.fromOffset(x, y)
    object.Size = UDim2.fromOffset(w, h)
end

---------------------------------------------------------------- piece / layer

-- piece = обрезающий контейнер + рамка внутри.
-- Для уголков берём 4 куска одной и той же скруглённой рамки,
-- поэтому уголки тоже закругляются и градиент идёт непрерывно.
local function newPiece(parent, zindex)
    local clip = create("Frame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = zindex,
        Visible = false,
        Parent = parent,
    })
    local frame = create("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Parent = clip })
    local corner = create("UICorner", { Parent = frame })
    local stroke = create("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = frame })
    local gradient = create("UIGradient", { Enabled = false, Parent = stroke })
    return { clip = clip, frame = frame, corner = corner, stroke = stroke, gradient = gradient }
end

local function newLayer(parent, zindex)
    local pieces = {}
    for i = 1, 4 do
        pieces[i] = newPiece(parent, zindex)
    end
    return pieces
end

local function hideLayer(layer)
    for _, piece in ipairs(layer) do
        piece.clip.Visible = false
    end
end

local CORNERS = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }

-- expand: на сколько пикселей слой выступает за основную обводку
local function drawLayer(layer, rect, style, expand, color, transparency, gradient, round)
    local x, y, w, h = rect.x, rect.y, rect.w, rect.h
    local thickness, radius = style.thickness, style.radius
    local inset = thickness + expand
    local innerW, innerH = w - inset * 2, h - inset * 2
    if innerW <= 0 or innerH <= 0 then
        hideLayer(layer)
        return
    end

    for i, piece in ipairs(layer) do
        local visible = style.corners or i == 1
        piece.clip.Visible = visible
        if visible then
            local cx, cy, cw, ch = -expand, -expand, w + expand * 2, h + expand * 2
            if style.corners then
                local side = CORNERS[i]
                cw, ch = style.length + expand * 2, style.length + expand * 2
                cx = side[1] == 0 and -expand or w - style.length - expand
                cy = side[2] == 0 and -expand or h - style.length - expand
            end
            place(piece.clip, x + cx, y + cy, cw, ch)
            place(piece.frame, inset - cx, inset - cy, innerW, innerH)

            piece.corner.CornerRadius = UDim.new(0, math.max(radius - inset, 0))
            piece.stroke.LineJoinMode = (round or radius > 0) and Enum.LineJoinMode.Round
                or Enum.LineJoinMode.Miter
            piece.stroke.Thickness = thickness + expand * 2
            piece.stroke.Transparency = transparency
            piece.stroke.Color = gradient and WHITE or color

            piece.gradient.Enabled = gradient ~= nil
            if gradient then
                piece.gradient.Color = gradient.sequence
                piece.gradient.Rotation = gradient.rotation
            end
        end
    end
end

---------------------------------------------------------------- box component

local GLOW_STEPS = 3

local Box = {}
Box.__index = Box

function Box.new(parent)
    local holder = create("Folder", { Name = "Box", Parent = parent })
    local fill = create("Frame", { BorderSizePixel = 0, ZIndex = 1, Visible = false, Parent = holder })

    local glow = {}
    for i = 1, GLOW_STEPS do
        glow[i] = newLayer(holder, 2)
    end

    return setmetatable({
        holder = holder,
        fill = fill,
        fillCorner = create("UICorner", { Parent = fill }),
        fillGradient = create("UIGradient", { Enabled = false, Parent = fill }),
        glow = glow,
        outline = newLayer(holder, 3),
        main = newLayer(holder, 4),
        cache = {},
    }, Box)
end

-- ColorSequence пересоздаётся только когда поменялись сами цвета
function Box:_cached(slot, list, build)
    local entry = self.cache[slot]
    if not entry then
        entry = { snapshot = {} }
        self.cache[slot] = entry
    end
    local changed = #entry.snapshot ~= #list
    for i, value in ipairs(list) do
        if entry.snapshot[i] ~= value then
            changed = true
        end
    end
    if changed then
        entry.snapshot = table.clone(list)
        entry.value = build(list)
    end
    return entry.value
end

function Box:Update(rect, settings, color, now)
    local box = settings.Box
    if not box.Enabled then
        self:Hide()
        return
    end

    local shortest = math.min(rect.w, rect.h)
    local thickness = math.max(1, math.floor(box.Thickness))
    local radius = math.floor(math.clamp(box.CornerRadius, 0, shortest / 2))
    local length = math.floor(shortest * math.clamp(box.CornerLength, 0, 0.5))
    local style = {
        thickness = thickness,
        radius = radius,
        length = math.max(length, thickness + 1, radius),
        corners = box.Style == "Corners",
    }

    local gradient = nil
    if box.Rainbow.Enabled then
        color = Color3.fromHSV((now * box.Rainbow.Speed) % 1, box.Rainbow.Saturation, 1)
    elseif box.Gradient.Enabled then
        gradient = {
            sequence = self:_cached("stroke", box.Gradient.Colors, colorSequence),
            rotation = (box.Gradient.Rotation + now * box.Gradient.Speed) % 360,
        }
    end

    local outline = box.Outline
    local edge = outline.Enabled and math.max(1, math.floor(outline.Thickness)) or 0

    drawLayer(self.main, rect, style, 0, color, box.Transparency, gradient)

    if outline.Enabled then
        drawLayer(self.outline, rect, style, edge, outline.Color, outline.Transparency)
    else
        hideLayer(self.outline)
    end

    local glow = box.Glow
    for i, layer in ipairs(self.glow) do
        if glow.Enabled then
            local expand = edge + math.max(1, math.floor(glow.Size * i / GLOW_STEPS))
            local glowGradient = not glow.Color and gradient or nil
            drawLayer(layer, rect, style, expand, glow.Color or color, glow.Transparency, glowGradient, true)
        else
            hideLayer(layer)
        end
    end

    local fill = box.Fill
    self.fill.Visible = fill.Enabled
    if fill.Enabled then
        place(self.fill, rect.x, rect.y, rect.w, rect.h)
        self.fillCorner.CornerRadius = UDim.new(0, radius)

        local fade = fill.Gradient
        self.fillGradient.Enabled = fade.Enabled
        if fade.Enabled then
            self.fill.BackgroundColor3 = WHITE
            self.fill.BackgroundTransparency = 0
            self.fillGradient.Color = self:_cached("fill", fade.Colors, colorSequence)
            self.fillGradient.Transparency = self:_cached("fade", fade.Transparency, numberSequence)
            self.fillGradient.Rotation = (fade.Rotation + now * fade.Speed) % 360
        else
            self.fill.BackgroundColor3 = fill.Color or color
            self.fill.BackgroundTransparency = fill.Transparency
        end
    end
end

function Box:Hide()
    self.fill.Visible = false
    hideLayer(self.main)
    hideLayer(self.outline)
    for _, layer in ipairs(self.glow) do
        hideLayer(layer)
    end
end

function Box:Destroy()
    self.holder:Destroy()
end

---------------------------------------------------------------- bounds

local function project(camera, cframe, size, acc)
    local half = size / 2
    for x = -1, 1, 2 do
        for y = -1, 1, 2 do
            for z = -1, 1, 2 do
                local point = camera:WorldToViewportPoint(cframe * (half * Vector3.new(x, y, z)))
                if point.Z <= 0.1 then
                    return false
                end
                acc.minX, acc.maxX = math.min(acc.minX, point.X), math.max(acc.maxX, point.X)
                acc.minY, acc.maxY = math.min(acc.minY, point.Y), math.max(acc.maxY, point.Y)
            end
        end
    end
    return true
end

local function getRect(camera, model, root, mode)
    local acc = { minX = math.huge, minY = math.huge, maxX = -math.huge, maxY = -math.huge }

    if mode == "Dynamic" then
        -- только прямые части: без аксессуаров и инструментов
        for _, part in ipairs(model:GetChildren()) do
            if part:IsA("BasePart") and part ~= root then
                if not project(camera, part.CFrame, part.Size, acc) then
                    return nil
                end
            end
        end
    end

    if acc.minX == math.huge then
        local center = root.Position
        local top = camera:WorldToViewportPoint(center + Vector3.new(0, 2.6, 0))
        local bottom = camera:WorldToViewportPoint(center - Vector3.new(0, 3.1, 0))
        if top.Z <= 0.1 or bottom.Z <= 0.1 then
            return nil
        end
        local height = math.abs(bottom.Y - top.Y)
        local width = height * 0.6
        local middle = (top.X + bottom.X) / 2
        acc.minX, acc.maxX = middle - width / 2, middle + width / 2
        acc.minY, acc.maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
    end

    local view = camera.ViewportSize
    if acc.maxX < 0 or acc.maxY < 0 or acc.minX > view.X or acc.minY > view.Y then
        return nil
    end

    local x, y = math.floor(acc.minX), math.floor(acc.minY)
    local w, h = math.ceil(acc.maxX) - x, math.ceil(acc.maxY) - y
    if w < 3 or h < 3 then
        return nil
    end
    return { x = x, y = y, w = w, h = h }
end

---------------------------------------------------------------- library

local ESP = {}
ESP.__index = ESP

local function guiParent()
    if typeof(gethui) == "function" then
        return gethui()
    end
    local ok, coreGui = pcall(function()
        local service = game:GetService("CoreGui")
        service:GetFullName()
        Instance.new("Folder", service):Destroy() -- есть ли права на запись
        return service
    end)
    return ok and coreGui or LocalPlayer:WaitForChild("PlayerGui")
end

function ESP.new(settings)
    local self = setmetatable({
        Settings = merge(clone(DEFAULTS), settings or {}),
        _targets = {},
        _connections = {},
    }, ESP)

    self._gui = create("ScreenGui", {
        Name = "EspLib",
        IgnoreGuiInset = true,
        ResetOnSpawn = false,
        DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        Parent = guiParent(),
    })
    pcall(function()
        self._gui.ScreenInsets = Enum.ScreenInsets.None
    end)

    local function connect(signal, callback)
        table.insert(self._connections, signal:Connect(callback))
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            self:Add(player)
        end
    end
    connect(Players.PlayerAdded, function(player)
        self:Add(player)
    end)
    connect(Players.PlayerRemoving, function(player)
        self:Remove(player)
    end)
    connect(RunService.RenderStepped, function()
        self:_render()
    end)

    return self
end

-- target: Player или Model (NPC)
function ESP:Add(target)
    if not self._targets[target] then
        self._targets[target] = Box.new(self._gui)
    end
end

function ESP:Remove(target)
    local box = self._targets[target]
    if box then
        box:Destroy()
        self._targets[target] = nil
    end
end

-- изменить часть настроек: esp:Set({ Box = { Style = "Corners" } })
function ESP:Set(patch)
    merge(self.Settings, patch)
end

function ESP:_color(camera, target, player, model, root)
    local settings = self.Settings
    if settings.GetColor then
        local custom = settings.GetColor(target)
        if custom then
            return custom
        end
    end
    local check = settings.VisibleCheck
    if check.Enabled then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { model, LocalPlayer.Character }
        local origin = camera.CFrame.Position
        local hit = Workspace:Raycast(origin, root.Position - origin, params)
        return hit and check.HiddenColor or check.VisibleColor
    end
    if settings.UseTeamColor and player and player.Team then
        return player.TeamColor.Color
    end
    return settings.Box.Color
end

function ESP:_draw(camera, target, box, now)
    local settings = self.Settings
    local player = target:IsA("Player") and target or nil
    local model = target
    if player then
        model = player.Character
    end

    if not settings.Enabled or not model or not model.Parent then
        return box:Hide()
    end
    if player and settings.TeamCheck and player.Team and player.Team == LocalPlayer.Team then
        return box:Hide()
    end

    local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not root or (humanoid and humanoid.Health <= 0) then
        return box:Hide()
    end
    if (root.Position - camera.CFrame.Position).Magnitude > settings.MaxDistance then
        return box:Hide()
    end

    local rect = getRect(camera, model, root, settings.Box.Bounds)
    if not rect then
        return box:Hide()
    end

    box:Update(rect, settings, self:_color(camera, target, player, model, root), now)
end

function ESP:_render()
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end
    local now = os.clock()
    for target, box in pairs(self._targets) do
        self:_draw(camera, target, box, now)
    end
end

function ESP:Destroy()
    for _, connection in ipairs(self._connections) do
        connection:Disconnect()
    end
    table.clear(self._connections)
    table.clear(self._targets)
    self._gui:Destroy()
end

return ESP
