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
        FullSize = 60, -- ширина бокса (px), с которой эффекты в полную силу
        SimpleBelow = 30, -- уже этой ширины: тонкий цельный бокс без свечения
    },

    Box = {
        Enabled = true,
        Style = "Corners", -- "Full" | "Corners"
        Bounds = "Static", -- для персонажей: "Static" | "Dynamic"
        Color = WHITE,
        Transparency = 0,
        Thickness = 2,
        Rounding = 0.24, -- скругление, доля ширины (0..0.5)
        CornerLength = 0.3, -- длина уголков, доля ширины (0..0.45)

        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.2 },

        Gradient = {
            Enabled = true,
            Colors = { Color3.fromRGB(100, 220, 255), Color3.fromRGB(190, 110, 255) },
            HueShift = 0.15, -- для своих цветов (команда, видимость, Color)
            Rotation = 90,
            Speed = 90, -- градусов в секунду
        },

        Rainbow = { Enabled = false, Speed = 0.2, Saturation = 0.7 },

        Glow = {
            Enabled = true,
            Color = false, -- false = цвет бокса
            Size = 6,
            Transparency = 0.88,
        },

        Fill = {
            Enabled = true,
            Color = false, -- false = цвет бокса
            Transparency = 0.8, -- без градиента
            Gradient = {
                Enabled = true,
                Colors = { Color3.fromRGB(120, 200, 255), Color3.fromRGB(200, 120, 255) },
                Transparency = { 1, 0.5 }, -- сверху вниз
                Rotation = 90,
                Speed = 0,
            },
        },
    },

    Skeleton = {
        Enabled = true,
        Color = false, -- false = цвета бокса
        Thickness = 2,
        Transparency = 0,
        MaxDistance = 600,
        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.4 },
        Gradient = {
            Enabled = true,
            Colors = false, -- false = цвета бокса
            Speed = 0.5, -- перелив в секунду, 0 = неподвижный
        },
        Rainbow = { Enabled = false, Speed = 0.2, Saturation = 0.7 },
        Head = { Enabled = true },
        Joints = { Enabled = false, Size = 5, Color = false },
    },

    Highlight = {
        Enabled = true,
        FillColor = false, -- false = второй цвет градиента
        FillTransparency = 0.75,
        OutlineColor = false, -- false = первый цвет градиента
        OutlineTransparency = 0,
        DepthMode = "AlwaysOnTop", -- "AlwaysOnTop" | "Occluded"
        MaxDistance = 1000,
        Cycle = { -- цвет плавно переходит по списку
            Enabled = false,
            Colors = { Color3.fromRGB(100, 220, 255), Color3.fromRGB(190, 110, 255) },
            Speed = 0.5,
        },
        Rainbow = { Enabled = false, Speed = 0.2, Saturation = 0.7 },
        Pulse = { Enabled = false, Speed = 1, Min = 0.5, Max = 0.95 }, -- прозрачность заливки
    },
    HighlightLimit = 100, -- только через ESP.new / esp:Set; ближние в приоритете

    Tracer = {
        Enabled = false,
        Origin = "Bottom", -- "Bottom" | "Center" | "Top"
        Color = false,
        Thickness = 1,
        Transparency = 0.2,
    },

    Arrows = { -- стрелки к целям вне экрана
        Enabled = false,
        Color = false,
        Size = 18,
        Radius = 0.35, -- доля меньшей стороны экрана
    },

    ShouldShow = nil, -- function(target, model) -> bool  false прячет цель

    -- автоотключение по условию (например, на спавне). По умолчанию выключено.
    -- Когда Enabled = true, Check вызывается раз в Interval секунд;
    -- вернул true: всё прячется, false: всё возвращается.
    AutoHide = {
        Enabled = false,
        Interval = 0.1,
        Check = function()
            return false
        end,
    },

    -- дальние цели обновляются реже: в глаза не бросается, FPS заметно выше
    Performance = {
        FarDistance = 250,
        FarEvery = 3, -- обновлять каждый N-й кадр; 1 = всегда
    },

    Box3D = {
        Enabled = false,
        Color = false, -- false = цвет цели (с градиентом по высоте)
        Gradient = true,
        Thickness = 1,
        Transparency = 0.1,
        MaxDistance = 300,
    },

    LookLine = { -- куда смотрит игрок
        Enabled = false,
        Length = 10, -- студов
        Color = false,
        Thickness = 2,
        Transparency = 0.1,
        MaxDistance = 300,
    },

    HealthBar = {
        Enabled = false,
        Width = 3,
        Gap = 4,
        High = Color3.fromRGB(90, 255, 150),
        Low = Color3.fromRGB(255, 70, 90),
    },

    Text = {
        Name = false,
        Distance = false,
        Tool = false, -- предмет в руке
        ToolColor = Color3.fromRGB(255, 215, 120),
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

-- запись свойства в GUI дорогая, поэтому пишем только изменения
local written = setmetatable({}, { __mode = "k" })

local function record(object)
    local entry = written[object]
    if not entry then
        entry = {}
        written[object] = entry
    end
    return entry
end

local function set(object, key, value)
    local entry = record(object)
    if entry[key] ~= value then
        entry[key] = value
        object[key] = value
    end
end

local function move(object, x, y)
    local entry = record(object)
    if entry.x ~= x or entry.y ~= y then
        entry.x, entry.y = x, y
        object.Position = UDim2.fromOffset(x, y)
    end
end

local function resize(object, w, h)
    local entry = record(object)
    if entry.w ~= w or entry.h ~= h then
        entry.w, entry.h = w, h
        object.Size = UDim2.fromOffset(w, h)
    end
end

local function place(object, x, y, w, h)
    move(object, x, y)
    resize(object, w, h)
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
        set(piece.clip, "Visible", false)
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
        set(piece.clip, "Visible", visible)
        if visible then
            local cx, cy, cw, ch = -expand, -expand, w + expand * 2, h + expand * 2
            if style.corners then
                local side = CORNERS[i]
                -- свечение не выходит за конец уголка, иначе перекрывает зазор
                local cap = math.min(expand, style.cap)
                cw, ch = style.length + expand + cap, style.length + expand + cap
                cx = side[1] == 0 and -expand or w - style.length - cap
                cy = side[2] == 0 and -expand or h - style.length - cap
            end
            place(piece.clip, x + cx, y + cy, cw, ch)
            place(piece.frame, inset - cx, inset - cy, innerW, innerH)

            set(piece.corner, "CornerRadius", UDim.new(0, math.max(radius - inset, 0)))
            set(piece.stroke, "LineJoinMode", (round or radius > 0) and Enum.LineJoinMode.Round or Enum.LineJoinMode.Miter)
            set(piece.stroke, "Thickness", thickness + expand * 2)
            set(piece.stroke, "Transparency", transparency)
            set(piece.stroke, "Color", gradient and WHITE or color)

            set(piece.gradient, "Enabled", gradient ~= nil)
            if gradient then
                set(piece.gradient, "Color", gradient.sequence)
                set(piece.gradient, "Rotation", gradient.rotation)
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
    local corners = box.Style == "Corners"
    local outline = box.Outline
    local edge = outline.Enabled and math.max(1, math.floor(outline.Thickness)) or 0
    local radius = math.floor(shortest * math.clamp(box.Rounding, 0, 0.5))
    local length = 0
    if corners then
        -- между уголками всегда остаётся видимый зазор
        local gap = math.max(3, math.floor(shortest * 0.3))
        length = math.min(math.floor(shortest * box.CornerLength), math.floor((shortest - gap) / 2) - edge)
        length = math.max(length, 1)
        radius = math.min(radius, math.floor(length * 0.8)) -- оставить прямой хвостик
    end
    local style = {
        thickness = thickness,
        radius = radius,
        length = length,
        cap = edge,
        corners = corners,
    }

    local gradient = nil
    local list = nil
    if box.Rainbow.Enabled then
        color = Color3.fromHSV((now * box.Rainbow.Speed) % 1, box.Rainbow.Saturation, 1)
    elseif box.Gradient.Enabled then
        list = box.Gradient.Colors
        if not list or color ~= box.Color then -- цвет команды, видимости и т.п.
            list = self:_autoColors(color, box.Gradient.HueShift)
        end
        color = list[1]
        gradient = {
            sequence = self:_cached("stroke", list, colorSequence),
            rotation = (box.Gradient.Rotation + now * box.Gradient.Speed) % 360,
        }
    end

    drawLayer(self.main, rect, style, 0, color, box.Transparency, gradient)

    if outline.Enabled then
        -- у мелких боксов обводка остаётся, но бледнее
        local fade = simple and math.max(outline.Transparency, 0.6) or outline.Transparency
        drawLayer(self.outline, rect, style, edge, outline.Color, fade)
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
    set(self.fill, "Visible", fill.Enabled)
    if fill.Enabled then
        place(self.fill, rect.x, rect.y, rect.w, rect.h)
        set(self.fillCorner, "CornerRadius", UDim.new(0, radius))

        local fade = fill.Gradient
        set(self.fillGradient, "Enabled", fade.Enabled)
        if fade.Enabled then
            local default = not box.Rainbow.Enabled
                and (list == box.Gradient.Colors or (not list and color == box.Color))
            local colors = (default and fade.Colors) or list or self:_autoColors(color, box.Gradient.HueShift)
            set(self.fill, "BackgroundColor3", WHITE)
            set(self.fill, "BackgroundTransparency", 0)
            set(self.fillGradient, "Color", self:_cached("fill", colors, colorSequence))
            set(self.fillGradient, "Transparency", self:_cached("fade", fade.Transparency, numberSequence))
            set(self.fillGradient, "Rotation", (fade.Rotation + now * fade.Speed) % 360)
        else
            set(self.fill, "BackgroundColor3", fill.Color or color)
            set(self.fill, "BackgroundTransparency", fill.Transparency)
        end
    end
end

function Box:Hide()
    set(self.fill, "Visible", false)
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
        tool = newText(holder),
    }, Info)
end

local function drawText(label, style, text, color, size, x, y)
    set(label, "Visible", true)
    set(label, "Font", style.Font)
    set(label, "TextSize", size)
    set(label, "TextColor3", color)
    set(label, "Text", text)
    place(label, x, y, 300, size + 2)
end

-- health: 0..1 или nil, если у цели нет здоровья
function Info:Update(rect, settings, health, name, distance, tool)
    local scale = math.clamp(rect.w / settings.Scaling.FullSize, 0, 1)

    local bar = settings.HealthBar
    set(self.back, "Visible", bar.Enabled and health ~= nil and rect.h >= 16)
    if self.back.Visible then
        local width = math.max(2, math.floor(bar.Width * scale + 0.5))
        local gap = math.max(2, math.floor(bar.Gap * scale + 0.5))
        -- плавное убывание
        self.shown = self.shown and self.shown + (health - self.shown) * 0.15 or health
        place(self.back, rect.x - gap - width - 1, rect.y - 1, width + 2, rect.h + 2)
        local filled = math.floor(rect.h * self.shown + 0.5)
        place(self.bar, 1, 1 + rect.h - filled, width, filled)
        set(self.bar, "BackgroundColor3", bar.Low:Lerp(bar.High, self.shown))
    end

    local text = settings.Text
    local size = math.floor(math.max(10, text.Size * (0.8 + 0.2 * scale)) + 0.5)
    local center = rect.x + math.floor(rect.w / 2)

    if text.Name and name then
        drawText(self.name, text, name, text.Color, size, center, rect.y - size - 6)
    else
        set(self.name, "Visible", false)
    end
    local below = rect.y + rect.h + 4
    if text.Distance then
        local value = string.format(text.DistanceFormat, math.floor(distance))
        drawText(self.distance, text, value, text.DistanceColor, size - 1, center, below)
        below += size + 1
    else
        set(self.distance, "Visible", false)
    end
    if text.Tool and tool then
        drawText(self.tool, text, tool, text.ToolColor, size - 1, center, below)
    else
        set(self.tool, "Visible", false)
    end
end

function Info:Hide()
    set(self.back, "Visible", false)
    set(self.name, "Visible", false)
    set(self.distance, "Visible", false)
    set(self.tool, "Visible", false)
end

function Info:Destroy()
    self.holder:Destroy()
end

---------------------------------------------------------------- skeleton

local function shiftHue2(color, amount)
    local h, s, v = color:ToHSV()
    return Color3.fromHSV((h + amount) % 1, s, v)
end

-- цвета цели: общие для скелета и highlight
local function palette(settings, color)
    local box = settings.Box
    if box.Gradient.Colors and color == box.Color then
        return box.Gradient.Colors
    end
    return { color, shiftHue2(color, box.Gradient.HueShift) }
end

-- t: 0..1 по списку, дальше идёт туда-обратно
local function sample(list, t)
    if #list < 2 then
        return list[1] or WHITE
    end
    t %= 2
    if t > 1 then
        t = 2 - t
    end
    local position = t * (#list - 1)
    local index = math.min(math.floor(position) + 1, #list - 1)
    return list[index]:Lerp(list[index + 1], position - (index - 1))
end

-- суставы персонажа: R15 и R6
local function joints(part)
    local function at(object, y) -- y: доля высоты части от центра
        return object and object.CFrame * Vector3.new(0, object.Size.Y * y, 0)
    end

    local points, bones = {}, {}
    local head = part("Head")
    points.head = head and head.Position

    local upper = part("UpperTorso")
    if upper then
        local lower = part("LowerTorso")
        points.neck = at(upper, 0.5)
        points.pelvis = lower and lower.Position
        for _, side in ipairs({ "Left", "Right" }) do
            points[side .. "Shoulder"] = at(part(side .. "UpperArm"), 0.3)
            points[side .. "Elbow"] = at(part(side .. "LowerArm"), 0.5)
            local hand = part(side .. "Hand")
            points[side .. "Hand"] = hand and hand.Position
            points[side .. "Hip"] = at(part(side .. "UpperLeg"), 0.4)
            points[side .. "Knee"] = at(part(side .. "LowerLeg"), 0.5)
            local foot = part(side .. "Foot")
            points[side .. "Foot"] = foot and foot.Position
        end
    else
        local torso = part("Torso")
        points.neck = at(torso, 0.5)
        points.pelvis = at(torso, -0.5)
        for _, side in ipairs({ "Left", "Right" }) do
            local arm, leg = part(side .. " Arm"), part(side .. " Leg")
            points[side .. "Shoulder"] = at(arm, 0.3)
            points[side .. "Hand"] = at(arm, -0.5)
            points[side .. "Hip"] = at(leg, 0.5)
            points[side .. "Foot"] = at(leg, -0.5)
        end
    end

    local function chain(...)
        local previous = nil
        for _, name in ipairs({ ... }) do
            if points[name] then
                if previous then
                    table.insert(bones, { previous, name })
                end
                previous = name
            end
        end
    end
    chain("neck", "pelvis")
    for _, side in ipairs({ "Left", "Right" }) do
        chain("neck", side .. "Shoulder", side .. "Elbow", side .. "Hand")
        chain("pelvis", side .. "Hip", side .. "Knee", side .. "Foot")
    end
    return points, bones, head
end

local Skeleton = {}
Skeleton.__index = Skeleton

local function newDot(parent, zindex)
    local frame = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BorderSizePixel = 0,
        ZIndex = zindex,
        Visible = false,
        Parent = parent,
    })
    create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = frame })
    return frame
end

local function newLine(parent, zindex)
    local frame = newDot(parent, zindex)
    return { frame = frame, gradient = create("UIGradient", { Enabled = false, Parent = frame }) }
end

local function newRing(parent, zindex)
    local frame = newDot(parent, zindex)
    frame.BackgroundTransparency = 1
    local stroke = create("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = frame })
    local gradient = create("UIGradient", { Enabled = false, Rotation = 90, Parent = stroke })
    return { frame = frame, stroke = stroke, gradient = gradient }
end

function Skeleton.new(parent)
    local holder = create("Folder", { Name = "Skeleton", Parent = parent })
    return setmetatable({
        holder = holder,
        lines = {},
        dots = {},
        ring = newRing(holder, 8),
        ringBack = newRing(holder, 7),
    }, Skeleton)
end

local function drawLine(frame, a, b, thickness)
    local dx, dy = b.X - a.X, b.Y - a.Y
    set(frame, "Visible", true)
    move(frame, (a.X + b.X) / 2, (a.Y + b.Y) / 2)
    -- запас на толщину, чтобы скруглённые концы стыковались
    resize(frame, math.sqrt(dx * dx + dy * dy) + thickness, thickness)
    set(frame, "Rotation", math.floor(math.deg(math.atan2(dy, dx)) * 4 + 0.5) / 4)
end

-- поиск частей кешируется; отсутствующие перепроверяются раз в полсекунды
function Skeleton:_finder(model, now)
    if self.model ~= model or now >= self.refresh then
        self.model, self.refresh, self.parts = model, now + 0.5, {}
    end
    local parts = self.parts
    return function(name)
        local found = parts[name]
        if found == nil or (found and found.Parent ~= model) then
            found = model:FindFirstChild(name) or false
            parts[name] = found
        end
        return found or nil
    end
end

function Skeleton:Hide()
    for _, line in ipairs(self.lines) do
        set(line.main.frame, "Visible", false)
        set(line.back.frame, "Visible", false)
    end
    for _, dot in ipairs(self.dots) do
        set(dot, "Visible", false)
    end
    set(self.ring.frame, "Visible", false)
    set(self.ringBack.frame, "Visible", false)
end

function Skeleton:Update(camera, model, rect, settings, color, now)
    local options = settings.Skeleton
    local points, bones, head = joints(self:_finder(model, now))
    local screen = {}
    for name, position in pairs(points) do
        local point = camera:WorldToViewportPoint(position)
        if point.Z > 0.1 then
            screen[name] = point
        end
    end

    local scale = math.clamp(rect.w / settings.Scaling.FullSize, 0, 1)
    local small = rect.w < settings.Scaling.SimpleBelow
    local thickness = math.max(1, math.floor(options.Thickness * scale + 0.5))
    local outline = options.Outline
    local edge = (outline.Enabled and not small) and outline.Thickness or 0

    -- цвет зависит от высоты точки, поэтому градиент единый на всё тело
    local list
    if options.Gradient.Enabled then
        list = options.Gradient.Colors or palette(settings, options.Color or color)
    end
    local function colorAt(point)
        if options.Rainbow.Enabled then
            return Color3.fromHSV((now * options.Rainbow.Speed) % 1, options.Rainbow.Saturation, 1)
        elseif list then
            return sample(list, math.max((point.Y - rect.y) / rect.h, 0) + now * options.Gradient.Speed)
        end
        return options.Color or color
    end

    local headRadius = 0
    if options.Head.Enabled and head and screen.head then
        local top = camera:WorldToViewportPoint(head.Position + Vector3.new(0, head.Size.Y / 2, 0))
        headRadius = math.abs(top.Y - screen.head.Y)
    end

    local used = 0
    local function bone(a, b)
        used += 1
        local line = self.lines[used]
        if not line then
            line = { main = newLine(self.holder, 8), back = newLine(self.holder, 7) }
            self.lines[used] = line
        end

        drawLine(line.main.frame, a, b, thickness)
        set(line.main.frame, "BackgroundTransparency", options.Transparency)
        local first, second = colorAt(a), colorAt(b)
        local shaded = first ~= second
        set(line.main.gradient, "Enabled", shaded)
        set(line.main.frame, "BackgroundColor3", shaded and WHITE or first)
        if shaded then
            set(line.main.gradient, "Color", ColorSequence.new(first, second))
        end

        if edge > 0 then
            drawLine(line.back.frame, a, b, thickness + edge * 2)
            set(line.back.frame, "BackgroundColor3", outline.Color)
            set(line.back.frame, "BackgroundTransparency", outline.Transparency)
        else
            set(line.back.frame, "Visible", false)
        end
    end

    for _, pair in ipairs(bones) do
        local a, b = screen[pair[1]], screen[pair[2]]
        if a and b then
            bone(a, b)
        end
    end

    local ringShown, backShown = false, false
    local headSize = math.floor(headRadius * 2)
    if headSize > thickness * 2 + 2 then
        local function ring(object, stroke, ringColor, transparency, shade)
            local inner = headSize - stroke * 2
            set(object.frame, "Visible", inner > 0)
            move(object.frame, screen.head.X, screen.head.Y)
            resize(object.frame, inner, inner)
            set(object.stroke, "Thickness", stroke)
            set(object.stroke, "Color", shade and WHITE or ringColor)
            set(object.stroke, "Transparency", transparency)
            set(object.gradient, "Enabled", shade ~= nil)
            if shade then
                set(object.gradient, "Color", shade)
            end
        end
        local above = { X = screen.head.X, Y = screen.head.Y - headRadius }
        local below = { X = screen.head.X, Y = screen.head.Y + headRadius }
        ringShown = true
        ring(self.ring, thickness, colorAt(above), options.Transparency,
            ColorSequence.new(colorAt(above), colorAt(below)))
        if edge > 0 then
            -- обводка кольца с обеих сторон
            local back = self.ringBack
            ring(back, thickness + edge * 2, outline.Color, outline.Transparency)
            local size = headSize + edge * 2 - (thickness + edge * 2) * 2
            resize(back.frame, size, size)
            set(back.frame, "Visible", size > 0)
            backShown = true
        end
    elseif screen.head and screen.neck then
        bone(screen.head, screen.neck)
    end

    local joint = options.Joints
    local count = 0
    if joint.Enabled and not small then
        local size = math.max(2, math.floor(joint.Size * scale + 0.5))
        for name, point in pairs(screen) do
            if name ~= "head" then
                count += 1
                local dot = self.dots[count]
                if not dot then
                    dot = newDot(self.holder, 9)
                    self.dots[count] = dot
                end
                set(dot, "Visible", true)
                move(dot, point.X, point.Y)
                resize(dot, size, size)
                set(dot, "BackgroundColor3", joint.Color or colorAt(point))
            end
        end
    end

    -- прячем только то, что в этом кадре не понадобилось
    for i = used + 1, #self.lines do
        set(self.lines[i].main.frame, "Visible", false)
        set(self.lines[i].back.frame, "Visible", false)
    end
    for i = count + 1, #self.dots do
        set(self.dots[i], "Visible", false)
    end
    if not ringShown then
        set(self.ring.frame, "Visible", false)
    end
    if not backShown then
        set(self.ringBack.frame, "Visible", false)
    end
end

function Skeleton:Destroy()
    self.holder:Destroy()
end

---------------------------------------------------------------- highlight

local function updateHighlight(highlight, model, settings, color, now)
    local options = settings.Highlight
    local list = palette(settings, color)
    local fill = options.FillColor or list[#list]
    local outline = options.OutlineColor or list[1]

    if options.Rainbow.Enabled then
        fill = Color3.fromHSV((now * options.Rainbow.Speed) % 1, options.Rainbow.Saturation, 1)
        outline = fill
    elseif options.Cycle.Enabled then
        fill = sample(options.Cycle.Colors, now * options.Cycle.Speed)
        outline = fill
    end

    local transparency = options.FillTransparency
    local pulse = options.Pulse
    if pulse.Enabled then
        local wave = (math.sin(now * pulse.Speed * math.pi * 2) + 1) / 2
        transparency = pulse.Min + (pulse.Max - pulse.Min) * wave
    end

    set(highlight, "Adornee", model)
    set(highlight, "FillColor", fill)
    set(highlight, "FillTransparency", transparency)
    set(highlight, "OutlineColor", outline)
    set(highlight, "OutlineTransparency", options.OutlineTransparency)
    set(highlight, "DepthMode", Enum.HighlightDepthMode[options.DepthMode])
    set(highlight, "Enabled", true)
end

---------------------------------------------------------------- bounds

local function project(camera, cframe, size, acc, offset)
    local half = size / 2
    offset = offset or Vector3.new(0, 0, 0)
    for x = -1, 1, 2 do
        for y = -1, 1, 2 do
            for z = -1, 1, 2 do
                local point = camera:WorldToViewportPoint(cframe * (offset + half * Vector3.new(x, y, z)))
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
local boxes = setmetatable({}, { __mode = "k" })

local function boundingBox(model, now)
    local pivot = model:GetPivot()
    local cached = boxes[model]
    if not cached or now >= cached.expires then
        local cframe, size = model:GetBoundingBox()
        cached = { offset = pivot:ToObjectSpace(cframe), size = size, expires = now + 0.5 }
        boxes[model] = cached
    end
    return pivot * cached.offset, cached.size
end

local function measure(object, now)
    if object:IsA("BasePart") then
        return object.Position, nil, object.CFrame, object.Size
    end
    local humanoid = object:FindFirstChildOfClass("Humanoid")
    local root = object:FindFirstChild("HumanoidRootPart")
    if humanoid and root then
        return root.Position, root, nil, nil, humanoid
    end
    if object:IsA("Model") then
        local cframe, size = boundingBox(object, now)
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
        -- объёмный бокс по повороту персонажа: лёжа и под углом он не схлопывается
        local center = camera:WorldToViewportPoint(root.Position)
        if center.Z <= 0.1 then
            return nil
        end
        if not project(camera, root.CFrame, Vector3.new(3.4, 5.7, 1.8), acc, Vector3.new(0, -0.25, 0)) then
            return nil
        end
        -- минимум: половина размера персонажа лицом к камере, чтобы вид сверху не давал точку
        local focal = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
        local minW, minH = 3.4 * focal / center.Z * 0.5, 5.7 * focal / center.Z * 0.5
        local width, height = acc.maxX - acc.minX, acc.maxY - acc.minY
        if width < minW then
            acc.minX, acc.maxX = acc.minX - (minW - width) / 2, acc.maxX + (minW - width) / 2
        end
        if height < minH then
            acc.minY, acc.maxY = acc.minY - (minH - height) / 2, acc.maxY + (minH - height) / 2
        end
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

---------------------------------------------------------------- tracer + arrow

local Extra = {}
Extra.__index = Extra

function Extra.new(parent)
    local holder = create("Folder", { Name = "Extra", Parent = parent })
    local arrow = create("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Text = "▲",
        ZIndex = 9,
        Visible = false,
        Parent = holder,
    })
    create("UIStroke", { Color = BLACK, Thickness = 1, Transparency = 0.4, Parent = arrow })
    return setmetatable({ holder = holder, line = newDot(holder, 2), arrow = arrow }, Extra)
end

function Extra:Tracer(camera, rect, options, color)
    local view = camera.ViewportSize
    local y = view.Y
    if options.Origin == "Center" then
        y = view.Y / 2
    elseif options.Origin == "Top" then
        y = 0
    end
    local from = { X = view.X / 2, Y = y }
    local to = { X = rect.x + rect.w / 2, Y = rect.y + rect.h }
    drawLine(self.line, from, to, options.Thickness)
    set(self.line, "BackgroundColor3", options.Color or color)
    set(self.line, "BackgroundTransparency", options.Transparency)
end

-- стрелка к цели, которой нет на экране
function Extra:Arrow(camera, position, options, color)
    local view = camera.ViewportSize
    local point = camera:WorldToViewportPoint(position)
    if point.Z > 0 and point.X >= 0 and point.X <= view.X and point.Y >= 0 and point.Y <= view.Y then
        set(self.arrow, "Visible", false)
        return false
    end
    local relative = camera.CFrame:PointToObjectSpace(position)
    local angle = math.atan2(-relative.Y, relative.X)
    local radius = math.min(view.X, view.Y) * options.Radius
    set(self.arrow, "Visible", true)
    set(self.arrow, "TextSize", options.Size)
    set(self.arrow, "TextColor3", options.Color or color)
    set(self.arrow, "Rotation", math.deg(angle) + 90)
    resize(self.arrow, options.Size, options.Size)
    move(self.arrow, view.X / 2 + math.cos(angle) * radius, view.Y / 2 + math.sin(angle) * radius)
    return true
end

local CUBE = {}
for a = 0, 7 do
    for _, bit in ipairs({ 1, 2, 4 }) do
        if math.floor(a / bit) % 2 == 0 then
            table.insert(CUBE, { a, a + bit })
        end
    end
end

function Extra:HideCube()
    if self.cube then
        for _, line in ipairs(self.cube) do
            set(line.frame, "Visible", false)
        end
    end
end

-- объёмный бокс вокруг цели
function Extra:Cube(camera, cframe, size, rect, settings, color)
    local options = settings.Box3D
    local points = {}
    for a = 0, 7 do
        local corner = Vector3.new(a % 2 * 2 - 1, math.floor(a / 2) % 2 * 2 - 1, math.floor(a / 4) * 2 - 1)
        local point = camera:WorldToViewportPoint(cframe * (size / 2 * corner))
        if point.Z <= 0.1 then
            return self:HideCube()
        end
        points[a] = point
    end

    self.cube = self.cube or {}
    local base = options.Color or color
    local list = options.Gradient and palette(settings, base) or nil
    for i, edge in ipairs(CUBE) do
        local line = self.cube[i]
        if not line then
            line = newLine(self.holder, 4)
            self.cube[i] = line
        end
        local a, b = points[edge[1]], points[edge[2]]
        drawLine(line.frame, a, b, options.Thickness)
        set(line.frame, "BackgroundTransparency", options.Transparency)
        local first, second = base, base
        if list then
            first = sample(list, math.clamp((a.Y - rect.y) / rect.h, 0, 1))
            second = sample(list, math.clamp((b.Y - rect.y) / rect.h, 0, 1))
        end
        local shaded = first ~= second
        set(line.gradient, "Enabled", shaded)
        set(line.frame, "BackgroundColor3", shaded and WHITE or first)
        if shaded then
            set(line.gradient, "Color", ColorSequence.new(first, second))
        end
    end
end

function Extra:Look(camera, head, options, color)
    local from = camera:WorldToViewportPoint(head.Position)
    local to = camera:WorldToViewportPoint(head.Position + head.CFrame.LookVector * options.Length)
    if from.Z <= 0.1 or to.Z <= 0.1 then
        self.lookShown = false
        if self.look then
            set(self.look.frame, "Visible", false)
        end
        return
    end
    self.look = self.look or newLine(self.holder, 5)
    drawLine(self.look.frame, from, to, options.Thickness)
    set(self.look.frame, "BackgroundColor3", options.Color or color)
    set(self.look.frame, "BackgroundTransparency", options.Transparency)
end

function Extra:HideLook()
    if self.look then
        set(self.look.frame, "Visible", false)
    end
end

function Extra:Hide()
    set(self.line, "Visible", false)
    set(self.arrow, "Visible", false)
    self:HideCube()
    self:HideLook()
end

function Extra:Destroy()
    self.holder:Destroy()
end

---------------------------------------------------------------- group

local function destroyEntry(entry)
    if entry.box then
        entry.box:Destroy()
        entry.info:Destroy()
        entry.skeleton:Destroy()
        entry.extra:Destroy()
        entry.box, entry.info, entry.skeleton, entry.extra = nil, nil, nil, nil
    end
    if entry.highlight then
        entry.highlight:Destroy()
        entry.highlight = nil
    end
    if entry.connection then
        entry.connection:Disconnect()
    end
end

local function hideOverlay(entry) -- всё, кроме highlight
    if entry.visible then
        entry.visible = false
        entry.box:Hide()
        entry.info:Hide()
        entry.skeleton:Hide()
        entry.extra:Hide()
    end
end

local function hideEntry(entry)
    entry.far, entry.wantedItem = false, nil
    hideOverlay(entry)
    if entry.highlight then
        set(entry.highlight, "Enabled", false)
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

    -- задан свой Color без Colors: градиент строится из этого цвета
    local custom, explicit = false, false
    for _, patch in ipairs({ self._esp._patch, self._patch }) do
        local box = patch.Box
        if box then
            custom = custom or box.Color ~= nil
            explicit = explicit or (box.Gradient ~= nil and box.Gradient.Colors ~= nil)
        end
    end
    if custom and not explicit then
        self.Settings.Box.Gradient.Colors = false
        self.Settings.Box.Fill.Gradient.Colors = false
    end
end

-- временно выключить группу, настройки и цели сохраняются
function Group:SetEnabled(enabled)
    self._paused = not enabled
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
    local entry = { info_ = info or {}, phase = math.random(0, 9) }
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

local rayParams = nil

function Group:_color(camera, target, entry, player, model, position, now)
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
        if not entry.rayAt or now >= entry.rayAt then
            entry.rayAt = now + 0.1
            if not rayParams then
                rayParams = RaycastParams.new()
                rayParams.FilterType = Enum.RaycastFilterType.Exclude
            end
            rayParams.FilterDescendantsInstances = { model, LocalPlayer.Character }
            local origin = camera.CFrame.Position
            entry.hidden = Workspace:Raycast(origin, position - origin, rayParams) ~= nil
        end
        return entry.hidden and check.HiddenColor or check.VisibleColor
    end
    if settings.UseTeamColor and player and player.Team then
        return player.TeamColor.Color
    end
    return settings.Box.Color
end

function Group:_draw(camera, target, entry, now, wanted)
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

    if settings.ShouldShow and not settings.ShouldShow(target, model) then
        return hideEntry(entry)
    end

    local position, root, cframe, size, humanoid = measure(model, now)
    if not position or (humanoid and humanoid.Health <= 0) then
        return hideEntry(entry)
    end
    local distance = (position - camera.CFrame.Position).Magnitude
    if distance > settings.MaxDistance then
        return hideEntry(entry)
    end

    entry.far = distance > settings.Performance.FarDistance
    local color = self:_color(camera, target, entry, player, model, position, now)

    -- highlight не зависит от рамки на экране, лимит раздаётся в ESP:_render
    if settings.Highlight.Enabled and distance <= settings.Highlight.MaxDistance then
        entry.wantedItem = {
            entry = entry, model = model, settings = settings, color = color, distance = distance,
        }
        table.insert(wanted, entry.wantedItem)
    elseif entry.highlight then
        entry.wantedItem = nil
        set(entry.highlight, "Enabled", false)
    end

    local rect = getRect(camera, model, root, settings.Box.Bounds, cframe, size)
    local arrows = settings.Arrows.Enabled
    if not rect and not arrows then
        return hideOverlay(entry)
    end

    if not entry.box then -- GUI создаётся только когда понадобился
        entry.box = Box.new(self._esp._gui)
        entry.info = Info.new(self._esp._gui)
        entry.skeleton = Skeleton.new(self._esp._gui)
        entry.extra = Extra.new(self._esp._gui)
    end

    if not rect then
        hideOverlay(entry)
        entry.visible = entry.extra:Arrow(camera, position, settings.Arrows, color)
        return
    end
    entry.visible = true
    set(entry.extra.arrow, "Visible", false)
    if settings.Tracer.Enabled then
        entry.extra:Tracer(camera, rect, settings.Tracer, color)
    else
        set(entry.extra.line, "Visible", false)
    end

    local cube = settings.Box3D
    if cube.Enabled and distance <= cube.MaxDistance then
        local space, extent = cframe, size
        if root then
            space, extent = root.CFrame * CFrame.new(0, -0.2, 0), Vector3.new(3.6, 5.6, 2.2)
        end
        entry.extra:Cube(camera, space, extent, rect, settings, color)
    else
        entry.extra:HideCube()
    end

    local look = settings.LookLine
    local head = look.Enabled and humanoid and distance <= look.MaxDistance and model:FindFirstChild("Head")
    if head then
        entry.extra:Look(camera, head, look, color)
    else
        entry.extra:HideLook()
    end

    if settings.Skeleton.Enabled and humanoid and distance <= settings.Skeleton.MaxDistance then
        entry.skeleton:Update(camera, model, rect, settings, color, now)
    else
        entry.skeleton:Hide()
    end
    local name = entry.info_.Text
    if type(name) == "function" then
        name = name(target)
    end
    name = name or (player and player.DisplayName) or target.Name
    local health = nil
    if humanoid and humanoid.MaxHealth > 0 then
        health = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
    end

    local tool = nil
    if settings.Text.Tool and humanoid then
        if not entry.toolAt or now >= entry.toolAt then
            entry.toolAt = now + 0.3
            local held = model:FindFirstChildOfClass("Tool")
            entry.tool = held and held.Name or false
        end
        tool = entry.tool or nil
    end

    entry.box:Update(rect, settings, color, now)
    entry.info:Update(rect, settings, health, name, distance, tool)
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
    -- повторный запуск скрипта не оставляет старый ESP поверх нового
    local env = typeof(getgenv) == "function" and getgenv() or nil
    if env and env.__EspLib then
        env.__EspLib:Destroy()
    end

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

    self._highlights = create("Folder", { Name = "EspLibHighlights", Parent = guiParent() })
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
    -- сразу после камеры, чтобы боксы не отставали на кадр
    self._bind = "EspLib_" .. tostring(self)
    RunService:BindToRenderStep(self._bind, Enum.RenderPriority.Camera.Value + 1, function()
        self:_render()
    end)

    if env then
        env.__EspLib = self
    end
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

-- временно выключить всё; пока выключено, кадры почти ничего не стоят
function ESP:SetEnabled(enabled)
    self._paused = not enabled
end

function ESP:IsEnabled()
    return not self._paused
end

-- true, пока сработало условие AutoHide
function ESP:IsSuppressed()
    return self._auto == true
end

-- name: "Box", "Skeleton", "Highlight", "HealthBar", "Tracer", "Arrows", "Box3D", "LookLine"
function ESP:SetFeature(name, enabled)
    assert(type(DEFAULTS[name]) == "table" and DEFAULTS[name].Enabled ~= nil, "unknown feature")
    self:Set({ [name] = { Enabled = enabled } })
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
    local wanted = {}
    self._frame = (self._frame or 0) + 1

    local auto = self.Players.Settings.AutoHide
    if auto.Enabled and auto.Check then
        if not self._autoAt or now >= self._autoAt then
            self._autoAt = now + math.max(auto.Interval, 0.03)
            local ok, result = pcall(auto.Check)
            self._auto = ok and result == true
        end
    else
        self._auto = false
    end

    for _, group in ipairs(self._groups) do
        local paused = self._paused or group._paused or self._auto
        local every = group.Settings.Performance.FarEvery
        for target, entry in pairs(group._targets) do
            if paused then
                hideEntry(entry)
            elseif entry.far and every > 1 and (self._frame + entry.phase) % every ~= 0 then
                -- дальняя цель: оставляем прошлый кадр, но highlight учитываем
                if entry.wantedItem then
                    table.insert(wanted, entry.wantedItem)
                end
            else
                -- ошибка на одной цели не ломает остальные
                local ok, message = pcall(group._draw, group, camera, target, entry, now, wanted)
                if not ok and not self._warned then
                    self._warned = true
                    warn("[esp-lib] " .. tostring(message))
                end
            end
        end
    end

    table.sort(wanted, function(a, b)
        return a.distance < b.distance
    end)
    local limit = self.Players.Settings.HighlightLimit
    -- сначала освобождаем слоты дальних
    for i = limit + 1, #wanted do
        local highlight = wanted[i].entry.highlight
        if highlight then
            set(highlight, "Enabled", false)
        end
    end
    for i = 1, math.min(limit, #wanted) do
        local item = wanted[i]
        if not item.entry.highlight then
            item.entry.highlight = create("Highlight", { Parent = self._highlights })
        end
        updateHighlight(item.entry.highlight, item.model, item.settings, item.color, now)
    end
end

function ESP:Destroy()
    if self._destroyed then
        return
    end
    self._destroyed = true
    RunService:UnbindFromRenderStep(self._bind)
    for _, connection in ipairs(self._connections) do
        connection:Disconnect()
    end
    for _, group in ipairs(self._groups) do
        group:Clear()
    end
    table.clear(self._connections)
    table.clear(self._groups)
    self._highlights:Destroy()
    self._gui:Destroy()
end

return ESP
