--!nonstrict
--[[
    esp-lib-rbx
    ESP на GUI для игроков и любых объектов: скруглённые боксы, градиенты,
    свечение, заливка, полоска здоровья, подписи.
    Настройки меняются на лету через esp:Set / group:Set.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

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

    -- чтобы вдали бокс не превращался в кружок
    Scaling = {
        FullSize = 90, -- ширина бокса (px), с которой эффекты в полную силу
        SimpleBelow = 30, -- уже этой ширины: тонкий цельный бокс без свечения
    },

    Box = {
        Enabled = true,
        Style = "Corners", -- "Full" | "Corners"
        Bounds = "Static", -- для персонажей: "Static" | "Dynamic"
        Color = Color3.fromRGB(110, 200, 255),
        Transparency = 0,
        Thickness = 2,
        Rounding = 0.24, -- скругление, доля ширины (0..0.5)
        CornerLength = 0.34, -- длина уголков, доля ширины (0..0.45)

        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.45 },

        Gradient = {
            Enabled = true,
            Colors = false, -- false = из основного цвета со сдвигом оттенка
            HueShift = 0.15,
            Rotation = 90,
            Speed = 0, -- градусов в секунду
        },

        Rainbow = { Enabled = false, Speed = 0.2, Saturation = 0.7 },

        Glow = {
            Enabled = true,
            Color = false, -- false = цвет бокса
            Size = 6,
            Transparency = 0.9,
        },

        Fill = {
            Enabled = true,
            Color = false, -- false = цвет бокса
            Transparency = 0.85, -- без градиента
            Gradient = {
                Enabled = true,
                Colors = false,
                Transparency = { 1, 0.65 }, -- сверху вниз
                Rotation = 90,
                Speed = 0,
            },
        },
    },

    HealthBar = {
        Enabled = true,
        Width = 3,
        Gap = 4,
        High = Color3.fromRGB(90, 255, 150),
        Low = Color3.fromRGB(255, 70, 90),
    },

    Text = {
        Name = true,
        Distance = true,
        DistanceFormat = "%d m",
        Font = Enum.Font.GothamMedium,
        Size = 13,
        Color = WHITE,
        DistanceColor = Color3.fromRGB(190, 195, 210),
    },
}

---------------------------------------------------------------- utils

-- списки (Colors, Transparency) заменяются целиком, словари сливаются
local function clone(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, item in pairs(value) do
        out[key] = clone(item)
    end
    return out
end

local function merge(base, patch)
    for key, value in pairs(patch) do
        if type(value) == "table" and type(base[key]) == "table" and value[1] == nil then
            merge(base[key], value)
        else
            base[key] = clone(value)
        end
    end
    return base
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

local function shiftHue(color, amount)
    local h, s, v = color:ToHSV()
    return Color3.fromHSV((h + amount) % 1, s, v)
end

-- color и color со сдвигом оттенка; пересчёт только при смене
function Box:_autoColors(color, shift)
    if self.autoColor ~= color or self.autoShift ~= shift then
        self.autoColor, self.autoShift = color, shift
        self.autoList = { color, shiftHue(color, shift) }
    end
    return self.autoList
end

function Box:Update(rect, settings, color, now)
    local box = settings.Box
    if not box.Enabled then
        self:Hide()
        return
    end

    -- всё считается от ширины бокса, поэтому вблизи и вдали пропорции одни
    local shortest = math.min(rect.w, rect.h)
    local scaling = settings.Scaling
    local scale = math.clamp(shortest / scaling.FullSize, 0, 1)
    local simple = shortest < scaling.SimpleBelow
    local thickness = math.max(1, math.floor(box.Thickness * scale + 0.5))
    local corners = box.Style == "Corners" and not simple
    local length = math.floor(shortest * math.clamp(box.CornerLength, 0, 0.45))
    local radius = math.floor(shortest * math.clamp(box.Rounding, 0, 0.5))
    if corners then
        radius = math.min(radius, math.floor(length * 0.8)) -- оставить прямой хвостик
    end
    local style = {
        thickness = thickness,
        radius = radius,
        length = math.max(length, thickness + 1),
        corners = corners,
    }

    local gradient = nil
    local list = nil
    if box.Rainbow.Enabled then
        color = Color3.fromHSV((now * box.Rainbow.Speed) % 1, box.Rainbow.Saturation, 1)
    elseif box.Gradient.Enabled then
        list = box.Gradient.Colors or self:_autoColors(color, box.Gradient.HueShift)
        color = list[1]
        gradient = {
            sequence = self:_cached("stroke", list, colorSequence),
            rotation = (box.Gradient.Rotation + now * box.Gradient.Speed) % 360,
        }
    end

    local outline = box.Outline
    local edge = 0
    if outline.Enabled and not simple then
        edge = math.max(1, math.floor(outline.Thickness))
    end

    drawLayer(self.main, rect, style, 0, color, box.Transparency, gradient)

    if outline.Enabled then
        -- у мелких боксов обводка остаётся, но бледнее
        local fade = simple and math.max(outline.Transparency, 0.6) or outline.Transparency
        drawLayer(self.outline, rect, style, math.max(edge, 1), outline.Color, fade)
    else
        hideLayer(self.outline)
    end

    local glow = box.Glow
    local glowSize = math.floor(glow.Size * scale + 0.5)
    for i, layer in ipairs(self.glow) do
        if glow.Enabled and not simple and glowSize >= 2 then
            local expand = edge + math.max(1, math.floor(glowSize * i / GLOW_STEPS))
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
            local colors = fade.Colors or list or self:_autoColors(color, box.Gradient.HueShift)
            self.fill.BackgroundColor3 = WHITE
            self.fill.BackgroundTransparency = 0
            self.fillGradient.Color = self:_cached("fill", colors, colorSequence)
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

---------------------------------------------------------------- health + text

local Info = {}
Info.__index = Info

local function newText(parent)
    local label = create("TextLabel", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0),
        ZIndex = 6,
        Visible = false,
        Parent = parent,
    })
    create("UIStroke", { Color = BLACK, Thickness = 1, Transparency = 0.35, Parent = label })
    return label
end

function Info.new(parent)
    local holder = create("Folder", { Name = "Info", Parent = parent })
    local back = create("Frame", {
        BackgroundColor3 = BLACK,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        ZIndex = 5,
        Visible = false,
        Parent = holder,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = back })
    local bar = create("Frame", { BorderSizePixel = 0, ZIndex = 6, Parent = back })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })

    return setmetatable({
        holder = holder,
        back = back,
        bar = bar,
        name = newText(holder),
        distance = newText(holder),
    }, Info)
end

local function drawText(label, style, text, color, size, x, y)
    label.Visible = true
    label.Font = style.Font
    label.TextSize = size
    label.TextColor3 = color
    label.Text = text
    place(label, x, y, 300, size + 2)
end

-- health: 0..1 или nil, если у цели нет здоровья
function Info:Update(rect, settings, health, name, distance)
    local scale = math.clamp(rect.w / settings.Scaling.FullSize, 0, 1)

    local bar = settings.HealthBar
    self.back.Visible = bar.Enabled and health ~= nil and rect.h >= 16
    if self.back.Visible then
        local width = math.max(2, math.floor(bar.Width * scale + 0.5))
        local gap = math.max(2, math.floor(bar.Gap * scale + 0.5))
        -- плавное убывание
        self.shown = self.shown and self.shown + (health - self.shown) * 0.15 or health
        place(self.back, rect.x - gap - width - 1, rect.y - 1, width + 2, rect.h + 2)
        local filled = math.floor(rect.h * self.shown + 0.5)
        place(self.bar, 1, 1 + rect.h - filled, width, filled)
        self.bar.BackgroundColor3 = bar.Low:Lerp(bar.High, self.shown)
    end

    local text = settings.Text
    local size = math.floor(math.max(10, text.Size * (0.8 + 0.2 * scale)) + 0.5)
    local center = rect.x + math.floor(rect.w / 2)

    if text.Name and name then
        drawText(self.name, text, name, text.Color, size, center, rect.y - size - 6)
    else
        self.name.Visible = false
    end
    if text.Distance then
        local value = string.format(text.DistanceFormat, math.floor(distance))
        drawText(self.distance, text, value, text.DistanceColor, size - 1, center, rect.y + rect.h + 4)
    else
        self.distance.Visible = false
    end
end

function Info:Hide()
    self.back.Visible = false
    self.name.Visible = false
    self.distance.Visible = false
end

function Info:Destroy()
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

-- что подсвечивать: персонаж (есть root) или произвольный объект (cframe + size)
local function measure(object)
    if object:IsA("BasePart") then
        return object.Position, nil, object.CFrame, object.Size
    end
    local humanoid = object:FindFirstChildOfClass("Humanoid")
    local root = object:FindFirstChild("HumanoidRootPart")
    if humanoid and root then
        return root.Position, root, nil, nil, humanoid
    end
    if object:IsA("Model") then
        local cframe, size = object:GetBoundingBox()
        if size.Magnitude > 0 then
            return cframe.Position, nil, cframe, size
        end
        return nil
    end
    local part = object:FindFirstChildWhichIsA("BasePart", true)
    if part then
        return part.Position, nil, part.CFrame, part.Size
    end
    return nil
end

local function getRect(camera, model, root, mode, cframe, size)
    local acc = { minX = math.huge, minY = math.huge, maxX = -math.huge, maxY = -math.huge }

    if cframe then
        if not project(camera, cframe, size, acc) then
            return nil
        end
    elseif mode == "Dynamic" then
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

---------------------------------------------------------------- group

local function destroyEntry(entry)
    if entry.box then
        entry.box:Destroy()
        entry.info:Destroy()
        entry.box, entry.info = nil, nil
    end
    if entry.connection then
        entry.connection:Disconnect()
    end
end

local function hideEntry(entry)
    if entry.visible then
        entry.visible = false
        entry.box:Hide()
        entry.info:Hide()
    end
end

-- группа = набор целей со своими настройками поверх общих
local Group = {}
Group.__index = Group

function Group.new(esp, patch)
    local group = setmetatable({
        _esp = esp,
        _patch = clone(patch or {}),
        _targets = {},
        _connections = {},
    }, Group)
    group:_rebuild()
    return group
end

function Group:_rebuild()
    self.Settings = merge(merge(clone(DEFAULTS), self._esp._patch), self._patch)
end

function Group:Set(patch)
    merge(self._patch, patch)
    self:_rebuild()
end

-- target: Player, Model, BasePart, Tool, Folder
-- info: { Text = "имя" | function(target) -> string, Color = Color3 }
function Group:Add(target, info)
    if self._targets[target] then
        return
    end
    local entry = { info_ = info or {} }
    self._targets[target] = entry
    if not target:IsA("Player") then
        entry.connection = target.Destroying:Connect(function()
            self:Remove(target)
        end)
    end
end

function Group:Remove(target)
    local entry = self._targets[target]
    if entry then
        destroyEntry(entry)
        self._targets[target] = nil
    end
end

local function track(group, existing, added, removed, options)
    local function try(object)
        if not options.Filter or options.Filter(object) then
            group:Add(object, options)
        end
    end
    table.insert(group._connections, added:Connect(try))
    table.insert(group._connections, removed:Connect(function(object)
        group:Remove(object)
    end))
    for _, object in ipairs(existing) do
        try(object)
    end
end

-- следить за папкой: всё, что появится, подсветится само
-- options: { Filter = fn(object) -> bool, Descendants = bool, Text, Color }
function Group:Watch(container, options)
    options = options or {}
    if options.Descendants then
        track(self, container:GetDescendants(), container.DescendantAdded, container.DescendantRemoving, options)
    else
        track(self, container:GetChildren(), container.ChildAdded, container.ChildRemoved, options)
    end
end

-- то же по тегу CollectionService
function Group:WatchTag(tag, options)
    track(
        self,
        CollectionService:GetTagged(tag),
        CollectionService:GetInstanceAddedSignal(tag),
        CollectionService:GetInstanceRemovedSignal(tag),
        options or {}
    )
end

function Group:Clear()
    for _, connection in ipairs(self._connections) do
        connection:Disconnect()
    end
    table.clear(self._connections)
    for _, entry in pairs(self._targets) do
        destroyEntry(entry)
    end
    table.clear(self._targets)
end

function Group:_color(camera, target, entry, player, model, position)
    local settings = self.Settings
    if settings.GetColor then
        local custom = settings.GetColor(target)
        if custom then
            return custom
        end
    end
    if entry.info_.Color then
        return entry.info_.Color
    end
    local check = settings.VisibleCheck
    if check.Enabled then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { model, LocalPlayer.Character }
        local origin = camera.CFrame.Position
        local hit = Workspace:Raycast(origin, position - origin, params)
        return hit and check.HiddenColor or check.VisibleColor
    end
    if settings.UseTeamColor and player and player.Team then
        return player.TeamColor.Color
    end
    return settings.Box.Color
end

function Group:_draw(camera, target, entry, now)
    local settings = self.Settings
    local player = target:IsA("Player") and target or nil
    local model = target
    if player then
        model = player.Character
    end

    if not settings.Enabled or not model or not model:IsDescendantOf(Workspace) then
        return hideEntry(entry)
    end
    if player and settings.TeamCheck and player.Team and player.Team == LocalPlayer.Team then
        return hideEntry(entry)
    end

    local position, root, cframe, size, humanoid = measure(model)
    if not position or (humanoid and humanoid.Health <= 0) then
        return hideEntry(entry)
    end
    local distance = (position - camera.CFrame.Position).Magnitude
    if distance > settings.MaxDistance then
        return hideEntry(entry)
    end

    local rect = getRect(camera, model, root, settings.Box.Bounds, cframe, size)
    if not rect then
        return hideEntry(entry)
    end

    if not entry.box then -- GUI создаётся только когда цель впервые на экране
        entry.box = Box.new(self._esp._gui)
        entry.info = Info.new(self._esp._gui)
    end
    entry.visible = true

    local color = self:_color(camera, target, entry, player, model, position)
    local name = entry.info_.Text
    if type(name) == "function" then
        name = name(target)
    end
    name = name or (player and player.DisplayName) or target.Name
    local health = nil
    if humanoid and humanoid.MaxHealth > 0 then
        health = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
    end

    entry.box:Update(rect, settings, color, now)
    entry.info:Update(rect, settings, health, name, distance)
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
        Instance.new("Folder", service):Destroy() -- есть ли права на запись
        return service
    end)
    return ok and coreGui or LocalPlayer:WaitForChild("PlayerGui")
end

function ESP.new(settings)
    local self = setmetatable({
        _patch = clone(settings or {}),
        _groups = {},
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

    self.Players = self:Group()

    local function connect(signal, callback)
        table.insert(self._connections, signal:Connect(callback))
    end
    local function addPlayer(player)
        if player ~= LocalPlayer then
            self.Players:Add(player)
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        addPlayer(player)
    end
    connect(Players.PlayerAdded, addPlayer)
    connect(Players.PlayerRemoving, function(player)
        self.Players:Remove(player)
    end)
    connect(RunService.RenderStepped, function()
        self:_render()
    end)

    return self
end

function ESP:Group(settings)
    local group = Group.new(self, settings)
    table.insert(self._groups, group)
    return group
end

-- общие настройки: действуют на все группы, где не переопределены
function ESP:Set(patch)
    merge(self._patch, patch)
    for _, group in ipairs(self._groups) do
        group:_rebuild()
    end
end

function ESP:Add(target, info)
    self.Players:Add(target, info)
end

function ESP:Remove(target)
    self.Players:Remove(target)
end

function ESP:_render()
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end
    local now = os.clock()
    for _, group in ipairs(self._groups) do
        for target, entry in pairs(group._targets) do
            group:_draw(camera, target, entry, now)
        end
    end
end

function ESP:Destroy()
    for _, connection in ipairs(self._connections) do
        connection:Disconnect()
    end
    for _, group in ipairs(self._groups) do
        group:Clear()
    end
    table.clear(self._connections)
    table.clear(self._groups)
    self._gui:Destroy()
end

return ESP
