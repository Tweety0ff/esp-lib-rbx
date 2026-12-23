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

-- шаблон любого индикатора: недостающее в Stats.<имя> берётся отсюда
local STAT_TEMPLATE = {
    Enabled = true,
    Position = "Top", -- имя пресета из StatPresets
    Order = 0, -- порядок среди индикаторов в одном пресете
    Offset = { 0, 0 }, -- сдвиг в пикселях
    MaxDistance = 150,
    Scale = true, -- уменьшать вдали
    MinScale = 0.6,
    MinBoxWidth = 0, -- не показывать, если бокс уже (px)
    Smooth = 0, -- плавность заполнения, 0.15 = мягко, 0 = сразу

    -- function(target, model, humanoid) -> число | nil (nil прячет индикатор)
    Value = function()
        return nil
    end,
    Max = function() -- число или function(target, model, humanoid)
        return nil
    end,

    ColorByValue = {
        Enabled = false,
        Low = Color3.fromRGB(255, 70, 90),
        High = Color3.fromRGB(90, 255, 150),
    },

    Icons = {
        Enabled = true,
        Mode = "Scaled", -- "Scaled": Count значков = весь максимум
        --                  "Value":  один значок на единицу значения
        --                  "Single": один значок (+ число рядом)
        Count = 10, -- для Scaled
        Limit = 20, -- максимум значков для Value
        ShowEmpty = true, -- Value: показывать пустые до максимума
        PerRow = 10, -- значков в ряду
        Size = 12,
        Spacing = 1,
        Half = true, -- половинки (стиль Minecraft); false = плавное заполнение
        Glyph = "●", -- символ: "♥", "▮", "★", "➤", любой текст
        EmptyGlyph = false, -- false = тот же символ
        Image = false, -- "rbxassetid://..." или getcustomasset(...) вместо символа
        HalfImage = false, -- картинка половинки (если нет, делается обрезкой)
        EmptyImage = false, -- картинка пустого (если нет, затемняется Image)
        Color = WHITE,
        EmptyColor = Color3.fromRGB(60, 60, 70),
        Transparency = 0,
        EmptyTransparency = 0.35,
        Font = Enum.Font.GothamBold,
        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.3 },
    },

    Number = {
        Enabled = false,
        Format = "%d", -- строка (получает значение и максимум) или function(value, max) -> string
        Side = "Right", -- "Right" | "Left" | "Above" | "Below" относительно значков
        Size = 12,
        Gap = 4,
        Color = WHITE,
        Font = Enum.Font.GothamBold,
        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.3 },
        Gradient = {
            Enabled = false,
            Colors = { Color3.fromRGB(100, 220, 255), Color3.fromRGB(190, 110, 255) },
            Rotation = 0,
            Speed = 0,
        },
    },

    Background = { -- подложка под индикатор
        Enabled = false,
        Color = BLACK,
        Transparency = 0.5,
        Padding = 3,
        Rounding = 4,
    },
}

-- Anchor: точка на боксе (0..1), Pivot: какая точка индикатора садится в Anchor,
-- Offset: сдвиг (px), Stack: куда растёт список индикаторов ("Up" | "Down" | "Center"),
-- Gap: отступ между ними, Avoid: обходить имя/дистанцию ("Top" | "Bottom" | "Left")
local STAT_PRESETS = {
    Top = { Anchor = { 0.5, 0 }, Pivot = { 0.5, 1 }, Offset = { 0, -4 }, Stack = "Up", Gap = 3, Avoid = "Top" },
    Bottom = { Anchor = { 0.5, 1 }, Pivot = { 0.5, 0 }, Offset = { 0, 4 }, Stack = "Down", Gap = 3, Avoid = "Bottom" },
    Left = { Anchor = { 0, 0.5 }, Pivot = { 1, 0.5 }, Offset = { -5, 0 }, Stack = "Center", Gap = 3, Avoid = "Left" },
    Right = { Anchor = { 1, 0.5 }, Pivot = { 0, 0.5 }, Offset = { 5, 0 }, Stack = "Center", Gap = 3, Avoid = "Right" },
    TopLeft = { Anchor = { 0, 0 }, Pivot = { 1, 1 }, Offset = { -4, -4 }, Stack = "Up", Gap = 3 },
    TopRight = { Anchor = { 1, 0 }, Pivot = { 0, 1 }, Offset = { 4, -4 }, Stack = "Up", Gap = 3 },
    BottomLeft = { Anchor = { 0, 1 }, Pivot = { 1, 0 }, Offset = { -4, 4 }, Stack = "Down", Gap = 3 },
    BottomRight = { Anchor = { 1, 1 }, Pivot = { 0, 0 }, Offset = { 4, 4 }, Stack = "Down", Gap = 3 },
    Center = { Anchor = { 0.5, 0.5 }, Pivot = { 0.5, 0.5 }, Offset = { 0, 0 }, Stack = "Center", Gap = 3 },
}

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
        Style = "Corners", -- "Full" (обычный) | "Corners" (4 уголка) | "Dots" (точки по углам)
        CornerShape = "Round", -- "Round" | "Square" | "Cut" (срезанные)
        CutSize = 0.14, -- размер среза для "Cut", доля ширины
        DotSize = 7, -- точки для "Dots", px
        -- размер бокса персонажа:
        -- "Tight" по частям тела (не толстеет под углом), "Static" объёмная коробка, "Dynamic" все части
        Bounds = "Tight",
        Smooth = 14, -- сглаживание размера (чтобы не дрожал от анимаций), 0 = без него
        Color = WHITE,
        Transparency = 0,
        Thickness = 2,
        -- скругление, доля ширины (0..0.5); можно каждый угол отдельно:
        -- Rounding = { верхний левый, верхний правый, нижний правый, нижний левый }
        Rounding = 0.24,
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
        Outline = { Enabled = false, Color = BLACK, Thickness = 1, Transparency = 0.4 },
        Gradient = {
            Enabled = false,
            Colors = { Color3.fromRGB(100, 220, 255), Color3.fromRGB(190, 110, 255) },
            Rotation = 0,
            Speed = 0,
        },
    },

    Arrows = { -- стрелки к целям вне экрана
        Enabled = false,
        Color = false,
        Size = 18,
        Radius = 0.35, -- доля меньшей стороны экрана
        Symbol = "▲",
        Font = Enum.Font.GothamBold,
        Transparency = 0,
        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.4 },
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

    -- куда сохранять картинки, скачанные по ссылке (папка внутри workspace экзекьютора)
    Assets = {
        Folder = "esp-lib/icons",
        Download = true, -- false: ссылки не качаются, берутся только уже сохранённые файлы
    },

    StatPresets = STAT_PRESETS, -- свои пресеты: StatPresets = { Мой = { Anchor = ..., ... } }

    -- индикаторы над игроком: HP значками, патроны, что угодно.
    -- Свои добавляются так: esp:Set({ Stats = { Ammo = { Value = ..., Max = ... } } })
    Stats = {
        Health = {
            Enabled = false,
            Position = "Top",
            Order = 1,
            Value = function(_, _, humanoid)
                return humanoid and humanoid.Health
            end,
            Max = function(_, _, humanoid)
                return humanoid and humanoid.MaxHealth
            end,
            Icons = { Glyph = "♥", Color = Color3.fromRGB(255, 60, 80) },
        },
    },

    HealthBar = {
        Enabled = false,
        Width = 3,
        Gap = 4,
        High = Color3.fromRGB(90, 255, 150),
        Low = Color3.fromRGB(255, 70, 90),
        Side = "Left", -- "Left" | "Right" | "Bottom"
        Transparency = 0,
        Rounded = true,
        Smooth = 0.15, -- плавность убывания, 1 = сразу
        Background = { Color = BLACK, Transparency = 0.45 },
        Gradient = { -- вместо High/Low
            Enabled = false,
            Colors = { Color3.fromRGB(255, 70, 90), Color3.fromRGB(255, 220, 90), Color3.fromRGB(90, 255, 150) },
            Speed = 0,
        },
    },

    Text = {
        Name = false,
        Distance = false,
        Tool = false, -- предмет в руке
        ToolColor = Color3.fromRGB(255, 215, 120),
        DistancePosition = "Bottom", -- "Bottom" снизу | "Top" над игроком (под именем)
        DistanceFormat = "[%dm]", -- [30m]; "%d m" даст 30 m
        Font = Enum.Font.GothamMedium,
        Size = 13,
        Color = WHITE,
        DistanceColor = Color3.fromRGB(190, 195, 210),
        NameFormat = "%s", -- например "[%s]"
        ToolFormat = "%s",

        -- общий вид всех надписей
        Transparency = 0,
        UseTargetColor = false, -- красить в цвет цели (команда, видимость)
        Outline = { Enabled = true, Color = BLACK, Thickness = 1, Transparency = 0.35 },
        Gradient = {
            Enabled = false,
            Colors = { Color3.fromRGB(100, 220, 255), Color3.fromRGB(190, 110, 255) },
            Rotation = 0,
            Speed = 0, -- перелив, 0 = неподвижный
        },
        Rainbow = { Enabled = false, Speed = 0.2, Saturation = 0.7 },
        Background = { Enabled = false, Color = BLACK, Transparency = 0.5, Padding = 4, Rounding = 4 },

        -- отдельный вид каждой надписи: любое из общего, а также Color, Font, Size, Offset = { x, y }
        NameStyle = {},
        DistanceStyle = {},
        ToolStyle = {},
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

---------------------------------------------------------------- line box

-- определены ниже, нужны боксу из линий
local newDot, newLine, drawLine, sample

-- бокс из отдельных линий: срезанные углы и точки
local LineBox = {}
LineBox.__index = LineBox

function LineBox.new(parent)
    return setmetatable({ parent = parent, main = {}, back = {}, glow = {}, dots = {}, dotsBack = {} }, LineBox)
end

function LineBox:Hide()
    for _, pool in ipairs({ self.main, self.back, self.glow }) do
        for _, line in ipairs(pool) do
            set(line.frame, "Visible", false)
        end
    end
    for _, pool in ipairs({ self.dots, self.dotsBack }) do
        for _, dot in ipairs(pool) do
            set(dot, "Visible", false)
        end
    end
end

-- отрезки { x1, y1, x2, y2 } для рамки со срезанными углами
local function cutSegments(rect, cut, length, corners)
    local segments = {}
    if corners then
        -- у каждого угла: плечо, срез, плечо
        for _, side in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
            local x, y = rect.x + rect.w * side[1], rect.y + rect.h * side[2]
            local dx, dy = side[1] == 0 and 1 or -1, side[2] == 0 and 1 or -1
            table.insert(segments, { x + dx * cut, y, x + dx * length, y })
            table.insert(segments, { x, y + dy * cut, x + dx * cut, y })
            table.insert(segments, { x, y + dy * cut, x, y + dy * length })
        end
    else
        local x, y, r, b = rect.x, rect.y, rect.x + rect.w, rect.y + rect.h
        segments = {
            { x + cut, y, r - cut, y },
            { r - cut, y, r, y + cut },
            { r, y + cut, r, b - cut },
            { r, b - cut, r - cut, b },
            { r - cut, b, x + cut, b },
            { x + cut, b, x, b - cut },
            { x, b - cut, x, y + cut },
            { x, y + cut, x + cut, y },
        }
    end
    return segments
end

local function lineAt(pool, parent, index, zindex)
    local line = pool[index]
    if not line then
        line = newLine(parent, zindex)
        pool[index] = line
    end
    return line
end

local function paintLine(line, x1, y1, x2, y2, thickness, first, second, transparency)
    drawLine(line.frame, { X = x1, Y = y1 }, { X = x2, Y = y2 }, thickness)
    set(line.frame, "BackgroundTransparency", transparency)
    local shaded = first ~= second
    set(line.gradient, "Enabled", shaded)
    set(line.frame, "BackgroundColor3", shaded and WHITE or first)
    if shaded then
        local key = tostring(first) .. tostring(second)
        if line.key ~= key then
            line.key = key
            line.gradient.Color = ColorSequence.new(first, second)
        end
    end
end

local function dotAt(pool, parent, index, zindex, x, y, size, color, transparency)
    local dot = pool[index]
    if not dot then
        dot = newDot(parent, zindex)
        pool[index] = dot
    end
    set(dot, "Visible", true)
    move(dot, x, y)
    resize(dot, size, size)
    set(dot, "BackgroundColor3", color)
    set(dot, "BackgroundTransparency", transparency)
end

-- info: thickness, edge, scale, length, color, list, rotation
function LineBox:Draw(rect, box, info)
    local thickness, edge = info.thickness, info.edge
    local outline = box.Outline
    local list = info.list
    local radians = math.rad(info.rotation or 0)
    local dirX, dirY = math.cos(radians), math.sin(radians)
    local span = math.abs(rect.w * dirX) + math.abs(rect.h * dirY)
    local function colorAt(x, y)
        if not list then
            return info.color
        end
        local t = ((x - rect.x - rect.w / 2) * dirX + (y - rect.y - rect.h / 2) * dirY) / math.max(span, 1) + 0.5
        return sample(list, math.clamp(t, 0, 1))
    end

    local lines, dots = 0, 0
    if box.Style == "Dots" then
        local size = math.max(3, math.floor(box.DotSize * math.max(info.scale, 0.5) + 0.5))
        for _, side in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
            dots += 1
            local x, y = rect.x + rect.w * side[1], rect.y + rect.h * side[2]
            dotAt(self.dots, self.parent, dots, 4, x, y, size, colorAt(x, y), box.Transparency)
            if edge > 0 then
                dotAt(self.dotsBack, self.parent, dots, 3, x, y, size + edge * 2, outline.Color, outline.Transparency)
            end
        end
    else
        local shortest = math.min(rect.w, rect.h)
        local cut = math.max(2, math.floor(shortest * math.clamp(box.CutSize, 0, 0.3)))
        local length = math.max(info.length, cut + 2)
        local glow = box.Glow
        local glowSize = math.floor(glow.Size * info.scale + 0.5)
        for _, segment in ipairs(cutSegments(rect, cut, length, box.Style == "Corners")) do
            lines += 1
            local x1, y1, x2, y2 = segment[1], segment[2], segment[3], segment[4]
            local first, second = colorAt(x1, y1), colorAt(x2, y2)
            paintLine(lineAt(self.main, self.parent, lines, 4), x1, y1, x2, y2, thickness, first, second, box.Transparency)
            if edge > 0 then
                paintLine(lineAt(self.back, self.parent, lines, 3), x1, y1, x2, y2, thickness + edge * 2,
                    outline.Color, outline.Color, outline.Transparency)
            elseif self.back[lines] then
                set(self.back[lines].frame, "Visible", false)
            end
            if glow.Enabled and glowSize >= 2 then
                local color = glow.Color or first
                paintLine(lineAt(self.glow, self.parent, lines, 2), x1, y1, x2, y2, thickness + glowSize,
                    color, color, glow.Transparency)
            elseif self.glow[lines] then
                set(self.glow[lines].frame, "Visible", false)
            end
        end
    end

    for _, pool in ipairs({ self.main, self.back, self.glow }) do
        for i = lines + 1, #pool do
            set(pool[i].frame, "Visible", false)
        end
    end
    for i = dots + 1, #self.dots do
        set(self.dots[i], "Visible", false)
    end
    for i = (edge > 0 and dots or 0) + 1, #self.dotsBack do
        set(self.dotsBack[i], "Visible", false)
    end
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
        local pieceRadius = style.radii and style.radii[i] or radius
        set(piece.clip, "Visible", visible)
        if visible then
            local cx, cy, cw, ch = -expand, -expand, w + expand * 2, h + expand * 2
            if style.halves then
                -- обычный бокс с разными углами: четыре четверти одной рамки
                local side = CORNERS[i]
                local halfW, halfH = math.floor(w / 2), math.floor(h / 2)
                cw = (side[1] == 0 and halfW or w - halfW) + expand
                ch = (side[2] == 0 and halfH or h - halfH) + expand
                cx = side[1] == 0 and -expand or halfW
                cy = side[2] == 0 and -expand or halfH
            elseif style.corners then
                local side = CORNERS[i]
                -- свечение не выходит за конец уголка, иначе перекрывает зазор
                local cap = math.min(expand, style.cap)
                cw, ch = style.length + expand + cap, style.length + expand + cap
                cx = side[1] == 0 and -expand or w - style.length - cap
                cy = side[2] == 0 and -expand or h - style.length - cap
            end
            place(piece.clip, x + cx, y + cy, cw, ch)
            place(piece.frame, inset - cx, inset - cy, innerW, innerH)

            set(piece.corner, "CornerRadius", UDim.new(0, math.max(pieceRadius - inset, 0)))
            set(piece.stroke, "LineJoinMode", (round or pieceRadius > 0) and Enum.LineJoinMode.Round or Enum.LineJoinMode.Miter)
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
        lines = LineBox.new(holder),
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
    -- скругление: одно число или четыре (TL, TR, BR, BL)
    local function toPixels(value)
        return math.floor(shortest * math.clamp(value or 0, 0, 0.5))
    end
    local radius, radii = 0, nil
    if box.CornerShape ~= "Square" then
        local rounding = box.Rounding
        if type(rounding) == "table" then
            local tl, tr = toPixels(rounding[1]), toPixels(rounding[2])
            local br, bl = toPixels(rounding[3]), toPixels(rounding[4])
            radius = math.floor((tl + tr + br + bl) / 4)
            if tl ~= tr or tr ~= br or br ~= bl then
                radii = { tl, tr, bl, br } -- порядок кусков: TL, TR, BL, BR
            end
        else
            radius = toPixels(rounding)
        end
    end
    local length = 0
    if corners then
        -- между уголками всегда остаётся видимый зазор
        local gap = math.max(3, math.floor(shortest * 0.3))
        length = math.min(math.floor(shortest * box.CornerLength), math.floor((shortest - gap) / 2) - edge)
        length = math.max(length, 1)
        local limit = math.floor(length * 0.8) -- оставить прямой хвостик
        radius = math.min(radius, limit)
        if radii then
            for i = 1, 4 do
                radii[i] = math.min(radii[i], limit)
            end
        end
    end
    local halves = not corners and radii ~= nil
    local style = {
        thickness = thickness,
        radius = radius,
        radii = radii,
        length = length,
        cap = edge,
        corners = corners or halves,
        halves = halves,
    }
    -- вдали срезы и точки не читаются, там остаётся простой бокс
    local useLines = not simple and (box.Style == "Dots" or box.CornerShape == "Cut")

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

    if useLines then
        hideLayer(self.main)
        hideLayer(self.outline)
        for _, layer in ipairs(self.glow) do
            hideLayer(layer)
        end
        self.lines:Draw(rect, box, {
            thickness = thickness,
            edge = edge,
            scale = scale,
            length = length,
            color = color,
            list = list,
            rotation = gradient and gradient.rotation,
        })
        radius = 0
    else
        self.lines:Hide()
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
    self.lines:Hide()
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

local function styleStroke(stroke, outline)
    set(stroke, "Enabled", outline.Enabled)
    set(stroke, "Color", outline.Color)
    set(stroke, "Thickness", outline.Thickness)
    set(stroke, "Transparency", outline.Transparency)
end

-- holder = { gradient = UIGradient }. Speed пускает перелив (пересчёт 30 раз на цикл)
local function applyGradient(holder, options, now, rotation)
    local list = options.Colors
    if not options.Enabled or not list then
        set(holder.gradient, "Enabled", false)
        return false
    end
    local speed = options.Speed or 0
    local phase = speed ~= 0 and math.floor((now * speed % 2) * 30) / 30 or 0
    local key = tostring(phase) .. tostring(speed ~= 0)
    for _, color in ipairs(list) do
        key ..= tostring(color)
    end
    if holder.key ~= key then
        holder.key = key
        if speed == 0 then
            holder.gradient.Color = colorSequence(list)
        else
            local points = {}
            for i = 0, 5 do
                points[i + 1] = ColorSequenceKeypoint.new(i / 5, sample(list, phase + i / 5))
            end
            holder.gradient.Color = ColorSequence.new(points)
        end
    end
    set(holder.gradient, "Rotation", rotation or options.Rotation or 0)
    set(holder.gradient, "Enabled", true)
    return true
end

local function labelSize(style, scale)
    return math.floor(math.max(9, style.Size * (0.8 + 0.2 * scale)) + 0.5)
end

local Info = {}
Info.__index = Info

local function newTag(parent)
    local label = create("TextLabel", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0),
        ZIndex = 6,
        Visible = false,
        Parent = parent,
    })
    local back = create("Frame", { BorderSizePixel = 0, ZIndex = 5, Visible = false, Parent = parent })
    return {
        label = label,
        stroke = create("UIStroke", { Parent = label }),
        gradient = create("UIGradient", { Enabled = false, Parent = label }),
        back = back,
        corner = create("UICorner", { Parent = back }),
    }
end

local function hideTag(tag)
    set(tag.label, "Visible", false)
    set(tag.back, "Visible", false)
end

local function drawTag(tag, style, text, targetColor, scale, x, y, now)
    local label = tag.label
    local size = labelSize(style, scale)
    x, y = x + style.Offset[1], y + style.Offset[2]

    local color = style.UseTargetColor and targetColor or style.Color
    local shaded = false
    local rainbow = style.Rainbow
    if rainbow.Enabled then
        color = Color3.fromHSV((now * rainbow.Speed) % 1, rainbow.Saturation, 1)
        set(tag.gradient, "Enabled", false)
    else
        shaded = applyGradient(tag, style.Gradient, now)
    end

    set(label, "Visible", true)
    set(label, "Font", style.Font)
    set(label, "TextSize", size)
    set(label, "TextColor3", shaded and WHITE or color)
    set(label, "TextTransparency", style.Transparency)
    set(label, "Text", text)
    styleStroke(tag.stroke, style.Outline)

    -- ширина по тексту, чтобы градиент и подложка совпадали с надписью
    local bounds = label.TextBounds
    local width = bounds and bounds.X > 0 and math.ceil(bounds.X)
        or math.ceil((utf8.len(text) or #text) * size * 0.58) + 2
    place(label, x, y, width, size + 2)

    local back = style.Background
    set(tag.back, "Visible", back.Enabled)
    if back.Enabled then
        local pad = back.Padding
        place(tag.back, x - math.floor(width / 2) - pad, y - 1, width + pad * 2, size + 4)
        set(tag.back, "BackgroundColor3", back.Color)
        set(tag.back, "BackgroundTransparency", back.Transparency)
        if tag.rounding ~= back.Rounding then
            tag.rounding = back.Rounding
            tag.corner.CornerRadius = UDim.new(0, back.Rounding)
        end
    end
end

function Info.new(parent)
    local holder = create("Folder", { Name = "Info", Parent = parent })
    local back = create("Frame", { BorderSizePixel = 0, ZIndex = 5, Visible = false, Parent = holder })
    local backCorner = create("UICorner", { Parent = back })
    local bar = create("Frame", { BorderSizePixel = 0, ZIndex = 6, Parent = back })

    return setmetatable({
        holder = holder,
        back = back,
        backCorner = backCorner,
        bar = bar,
        barCorner = create("UICorner", { Parent = bar }),
        barGradient = { gradient = create("UIGradient", { Enabled = false, Parent = bar }) },
        name = newTag(holder),
        distance = newTag(holder),
        tool = newTag(holder),
    }, Info)
end

-- полоска здоровья; возвращает, сколько места она заняла снизу
function Info:_bar(rect, settings, health, scale, now)
    local bar = settings.HealthBar
    local vertical = bar.Side ~= "Bottom"
    local visible = bar.Enabled and health ~= nil and (vertical and rect.h or rect.w) >= 16
    set(self.back, "Visible", visible)
    if not visible then
        return 0
    end

    local width = math.max(2, math.floor(bar.Width * scale + 0.5))
    local gap = math.max(2, math.floor(bar.Gap * scale + 0.5))
    local smooth = math.clamp(bar.Smooth, 0.01, 1)
    self.shown = self.shown and self.shown + (health - self.shown) * smooth or health

    if self.rounded ~= bar.Rounded then
        self.rounded = bar.Rounded
        local radius = UDim.new(bar.Rounded and 1 or 0, 0)
        self.backCorner.CornerRadius = radius
        self.barCorner.CornerRadius = radius
    end
    set(self.back, "BackgroundColor3", bar.Background.Color)
    set(self.back, "BackgroundTransparency", bar.Background.Transparency)

    if vertical then
        local x = bar.Side == "Right" and (rect.x + rect.w + gap - 1) or (rect.x - gap - width - 1)
        place(self.back, x, rect.y - 1, width + 2, rect.h + 2)
        local filled = math.floor(rect.h * self.shown + 0.5)
        place(self.bar, 1, 1 + rect.h - filled, width, filled)
    else
        place(self.back, rect.x - 1, rect.y + rect.h + gap - 1, rect.w + 2, width + 2)
        place(self.bar, 1, 1, math.floor(rect.w * self.shown + 0.5), width)
    end

    local shaded = applyGradient(self.barGradient, bar.Gradient, now, vertical and -90 or 0)
    set(self.bar, "BackgroundColor3", shaded and WHITE or bar.Low:Lerp(bar.High, self.shown))
    set(self.bar, "BackgroundTransparency", bar.Transparency)
    return vertical and 0 or width + gap + 1
end

-- health: 0..1 или nil, если у цели нет здоровья
function Info:Update(rect, settings, health, name, distance, tool, color, now)
    local scale = math.clamp(rect.w / settings.Scaling.FullSize, 0, 1)
    local under = self:_bar(rect, settings, health, scale, now)

    local text = settings.Text
    local styles = text._styles
    local center = rect.x + math.floor(rect.w / 2)

    -- дистанция над игроком занимает строку у бокса, имя поднимается выше
    local above = text.Distance and text.DistancePosition == "Top"
    local distanceSize = labelSize(styles.Distance, scale)
    if text.Name and name then
        local lift = above and (distanceSize + 2) or 0
        local y = rect.y - labelSize(styles.Name, scale) - 6 - lift
        drawTag(self.name, styles.Name, string.format(text.NameFormat, name), color, scale, center, y, now)
    else
        hideTag(self.name)
    end
    local below = rect.y + rect.h + 4 + under
    if text.Distance then
        local value = string.format(text.DistanceFormat, math.floor(distance))
        local y = above and (rect.y - distanceSize - 6) or below
        drawTag(self.distance, styles.Distance, value, color, scale, center, y, now)
        if not above then
            below += distanceSize + 2
        end
    else
        hideTag(self.distance)
    end
    if text.Tool and tool then
        drawTag(self.tool, styles.Tool, string.format(text.ToolFormat, tool), color, scale, center, below, now)
    else
        hideTag(self.tool)
    end
end

function Info:Hide()
    set(self.back, "Visible", false)
    hideTag(self.name)
    hideTag(self.distance)
    hideTag(self.tool)
end

function Info:Destroy()
    self.holder:Destroy()
end

---------------------------------------------------------------- assets

-- Картинки для значков: rbxassetid, файл из workspace или ссылка на любой сайт.
-- Ссылка качается один раз (в фоне, кадры не висят), сохраняется в папку и дальше
-- берётся с диска. Пока картинка не готова, рисуется символ Glyph.
local Assets = { folder = "esp-lib/icons", download = true, cache = {}, warned = {} }

local function warnOnce(key, message)
    if not Assets.warned[key] then
        Assets.warned[key] = true
        warn("[esp-lib] " .. message)
    end
end

local IMAGE_EXTENSIONS = { "png", "jpg", "bmp" }

local function sniff(body)
    if body:sub(1, 8) == "\137PNG\r\n\26\n" then
        return "png"
    elseif body:sub(1, 3) == "\255\216\255" then
        return "jpg"
    elseif body:sub(1, 2) == "BM" then
        return "bmp"
    end
    return nil
end

-- ссылки "поделиться" -> прямые ссылки на файл
local function normalizeUrl(url)
    local drive = url:match("drive%.google%.com/file/d/([%w_-]+)") or url:match("drive%.google%.com/open%?id=([%w_-]+)")
    if drive then
        return "https://drive.google.com/uc?export=download&id=" .. drive
    end
    if url:find("dropbox.com", 1, true) then
        url = (url:gsub("dl=0", "dl=1"))
        if not url:find("dl=1", 1, true) then
            url ..= (url:find("?", 1, true) and "&" or "?") .. "dl=1"
        end
        return url
    end
    local imgur = url:match("^https?://imgur%.com/(%w+)/?$")
    if imgur then
        return "https://i.imgur.com/" .. imgur .. ".png"
    end
    local user, rest = url:match("^https?://github%.com/([^/]+/[^/]+)/blob/(.+)$")
    if user then
        return "https://raw.githubusercontent.com/" .. user .. "/" .. rest
    end
    return url
end

local function fetch(url)
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(body) == "string" and #body > 0 then
        return body
    end
    local requester = typeof(request) == "function" and request or typeof(http_request) == "function" and http_request or nil
    if requester then
        local okRequest, response = pcall(requester, { Url = url, Method = "GET" })
        if okRequest and type(response) == "table" and response.StatusCode == 200 and type(response.Body) == "string" then
            return response.Body
        end
    end
    return nil
end

local function hash(text)
    local value = 5381
    for i = 1, #text do
        value = (value * 33 + text:byte(i)) % 4294967296
    end
    return string.format("%08x", value)
end

local function hasFiles()
    return typeof(writefile) == "function"
        and typeof(isfile) == "function"
        and typeof(makefolder) == "function"
        and typeof(isfolder) == "function"
        and typeof(getcustomasset) == "function"
end

local function ensureFolder(path)
    local current = ""
    for part in path:gmatch("[^/\\]+") do
        current = current == "" and part or (current .. "/" .. part)
        if not isfolder(current) then
            makefolder(current)
        end
    end
end

-- блокирующая загрузка (вызывается из отдельного потока)
local function load(entry, url, folder, name)
    if not hasFiles() then
        entry.failed = true
        warnOnce("files", "executor has no file functions (writefile/getcustomasset), icons from URLs are unavailable")
        return
    end
    ensureFolder(folder)
    local base = folder:gsub("\\", "/"):gsub("/+$", "") .. "/" .. (name or hash(url))
    for _, extension in ipairs(IMAGE_EXTENSIONS) do
        local path = base .. "." .. extension
        if isfile(path) then
            entry.path, entry.asset = path, getcustomasset(path)
            return
        end
    end
    if not Assets.download then
        entry.failed = true
        return
    end
    local body = fetch(url)
    if not body then
        entry.failed = true
        warnOnce(url, "could not download " .. url)
        return
    end
    if #body > 8 * 1024 * 1024 then
        entry.failed = true
        warnOnce(url, "image is too large (over 8 MB): " .. url)
        return
    end
    local extension = sniff(body)
    if not extension then
        entry.failed = true
        warnOnce(url, "not a PNG/JPG/BMP image (GIF, WebP and SVG are not supported by Roblox), convert it: " .. url)
        return
    end
    local path = base .. "." .. extension
    writefile(path, body)
    entry.path, entry.asset = path, getcustomasset(path)
end

function Assets.configure(options)
    if options then
        Assets.folder = options.Folder or "esp-lib/icons"
        Assets.download = options.Download ~= false
    end
end

-- source: "rbxassetid://1", 123456, "https://...", "file.png" (из workspace) или
--         { Url = "...", Folder = "моя/папка", Name = "heart" }
-- Возвращает строку для Image или nil, пока картинка не готова.
function Assets.resolve(source, wait)
    if not source then
        return nil
    end
    local url, folder, name
    if type(source) == "table" then
        url, folder, name = source.Url or source[1], source.Folder, source.Name
    elseif type(source) == "number" then
        url = tostring(source)
    else
        url = source
    end
    if type(url) ~= "string" or url == "" then
        return nil
    end

    if url:match("^%d+$") then
        return "rbxassetid://" .. url
    end
    local library = url:match("roblox%.com/library/(%d+)") or url:match("roblox%.com/catalog/(%d+)")
    if library then
        return "rbxassetid://" .. library
    end
    if url:match("^rbx") then
        return url
    end

    local isUrl = url:match("^https?://") ~= nil
    folder = folder or Assets.folder
    if name then
        name = tostring(name):gsub("[^%w_%-]", "_")
    end
    local key = (isUrl and "url|" or "file|") .. folder .. "|" .. url .. "|" .. tostring(name)
    local entry = Assets.cache[key]
    if not entry then
        entry = {}
        Assets.cache[key] = entry
        if isUrl then
            if wait then
                load(entry, normalizeUrl(url), folder, name)
            else
                task.spawn(load, entry, normalizeUrl(url), folder, name)
            end
        end
    end

    if not isUrl and not entry.asset and not entry.failed and hasFiles() then
        local now = os.clock()
        if not entry.next or now >= entry.next then
            entry.next = now + 1 -- файл может появиться позже
            local path = url:gsub("^file:", "")
            if isfile(path) then
                entry.path, entry.asset = path, getcustomasset(path)
            end
        end
    end
    return entry.asset, entry.path
end

---------------------------------------------------------------- stats

-- сколько места занимают имя, дистанция, предмет и полоска здоровья
local function reserved(settings, rect)
    local text = settings.Text
    local styles = text._styles
    local scale = math.clamp(rect.w / settings.Scaling.FullSize, 0, 1)
    local top = text.Name and (labelSize(styles.Name, scale) + 4) or 0
    local bottom = 0
    if text.Distance then
        local height = labelSize(styles.Distance, scale) + 2
        if text.DistancePosition == "Top" then
            top += height
        else
            bottom += height
        end
    end
    if text.Tool then
        bottom += labelSize(styles.Tool, scale) + 2
    end
    local bar = settings.HealthBar
    local side = bar.Enabled and (bar.Width + bar.Gap + 3) or 0
    local left = bar.Side == "Left" and side or 0
    local right = bar.Side == "Right" and side or 0
    if bar.Side == "Bottom" then
        bottom += side
    end
    return top, bottom, left, right
end

local Stats = {}
Stats.__index = Stats

function Stats.new(parent)
    return setmetatable({
        holder = create("Folder", { Name = "Stats", Parent = parent }),
        states = {},
    }, Stats)
end

local function newState(holder)
    local plate = create("Frame", { BorderSizePixel = 0, ZIndex = 5, Visible = false, Parent = holder })
    local number = create("TextLabel", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 8,
        Visible = false,
        Parent = holder,
    })
    return {
        plate = plate,
        corner = create("UICorner", { Parent = plate }),
        number = number,
        numberStroke = create("UIStroke", { Parent = number }),
        numberGradient = { gradient = create("UIGradient", { Enabled = false, Parent = number }) },
        icons = {},
    }
end

local function newIcon(holder, image)
    local object = create(image and "ImageLabel" or "TextLabel", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 7,
        Visible = false,
        Parent = holder,
    })
    return {
        object = object,
        image = image,
        stroke = (not image) and create("UIStroke", { Parent = object }) or nil,
        gradient = create("UIGradient", { Enabled = false, Parent = object }),
    }
end

local function hideState(state)
    set(state.plate, "Visible", false)
    set(state.number, "Visible", false)
    for _, icon in ipairs(state.icons) do
        set(icon.object, "Visible", false)
    end
end

function Stats:Hide()
    for _, state in pairs(self.states) do
        hideState(state)
    end
end

function Stats:Destroy()
    self.holder:Destroy()
end

-- резкая граница на доле f: слева цвет a, справа b (так делается половинка)
local function twoTone(a, b, f)
    f = math.clamp(f, 0.02, 0.98)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, a),
        ColorSequenceKeypoint.new(f, a),
        ColorSequenceKeypoint.new(f + 0.004, b),
        ColorSequenceKeypoint.new(1, b),
    })
end

local function twoAlpha(a, b, f)
    f = math.clamp(f, 0.02, 0.98)
    return NumberSequence.new({
        NumberSequenceKeypoint.new(0, a),
        NumberSequenceKeypoint.new(f, a),
        NumberSequenceKeypoint.new(f + 0.004, b),
        NumberSequenceKeypoint.new(1, b),
    })
end

-- f: 0 пустой, 1 полный, между ними частично
local function paint(icon, ic, f, color, images)
    local object, image = icon.object, icon.image
    local colorKey, alphaKey = image and "ImageColor3" or "TextColor3", image and "ImageTransparency" or "TextTransparency"
    local source = image and images.full or ic.Glyph
    local tint, alpha = color, ic.Transparency
    local partial = false

    if f <= 0 then
        if image then
            source = images.empty or images.full
            tint = images.empty and WHITE or ic.EmptyColor
        else
            source = ic.EmptyGlyph or ic.Glyph
            tint = ic.EmptyColor
        end
        alpha = ic.EmptyTransparency
    elseif f < 1 then
        if image and f == 0.5 and images.half then
            source = images.half
        else
            partial = true
        end
    end

    set(object, image and "Image" or "Text", source)
    if partial then
        set(object, colorKey, WHITE)
        set(object, alphaKey, 0)
        local key = string.format("%.3f", f) .. tostring(color) .. tostring(ic.EmptyColor)
            .. ic.Transparency .. ic.EmptyTransparency
        if icon.key ~= key then
            icon.key = key
            icon.gradient.Color = twoTone(color, ic.EmptyColor, f)
            icon.gradient.Transparency = twoAlpha(ic.Transparency, ic.EmptyTransparency, f)
            icon.gradient.Rotation = 0
        end
        set(icon.gradient, "Enabled", true)
    else
        set(icon.gradient, "Enabled", false)
        set(object, colorKey, tint)
        set(object, alphaKey, alpha)
    end
end

local function formatNumber(format, value, max)
    if type(format) == "function" then
        local ok, result = pcall(format, value, max)
        return ok and tostring(result) or ""
    end
    local shown = math.ceil(value - 1e-6)
    local ok, result = pcall(string.format, format, shown, math.ceil((max or value) - 1e-6))
    return ok and result or ""
end

-- считает размер индикатора; ничего не рисует
function Stats:_measure(key, o, scale, target, model, humanoid)
    local okValue, value = pcall(o.Value, target, model, humanoid)
    if not okValue or type(value) ~= "number" then
        return nil
    end
    local max = o.Max
    if type(max) == "function" then
        local okMax, result = pcall(max, target, model, humanoid)
        max = okMax and result or nil
    end
    if type(max) ~= "number" or max <= 0 then
        max = nil
    end

    local state = self.states[key]
    if not state then
        state = newState(self.holder)
        self.states[key] = state
    end

    local ic, nm, bg = o.Icons, o.Number, o.Background

    -- картинки: пока не загружены, вместо них рисуется символ
    local images = ic._images
    if ic.Image and not images then
        local full = Assets.resolve(ic.Image)
        if full then
            images = { full = full, half = Assets.resolve(ic.HalfImage), empty = Assets.resolve(ic.EmptyImage) }
            if (not ic.HalfImage or images.half) and (not ic.EmptyImage or images.empty) then
                ic._images = images
            end
        end
    end

    local k = o.Scale and math.max(scale, o.MinScale) or 1

    local frac = max and math.clamp(value / max, 0, 1) or 1
    if o.Smooth > 0 then
        state.shown = state.shown and state.shown + (frac - state.shown) * o.Smooth or frac
        frac = state.shown
    else
        state.shown = frac
    end

    local fractions = {}
    if ic.Enabled then
        if ic.Mode == "Single" then
            fractions[1] = value > 0 and 1 or 0
        elseif ic.Mode == "Value" then
            local filled = math.max(math.ceil(value - 1e-6), 0)
            local total = (ic.ShowEmpty and max) and math.ceil(max - 1e-6) or filled
            total = math.min(math.max(total, filled), ic.Limit)
            for i = 1, total do
                fractions[i] = i <= filled and 1 or 0
            end
        else
            local total = math.clamp(math.floor(ic.Count), 1, 64)
            local exact = frac * total
            local halves = math.ceil(exact * 2 - 1e-6)
            for i = 1, total do
                if ic.Half then
                    fractions[i] = halves >= i * 2 and 1 or (halves == i * 2 - 1 and 0.5 or 0)
                else
                    fractions[i] = math.clamp(exact - (i - 1), 0, 1)
                end
            end
        end
    end

    local n = #fractions
    local item = { key = key, o = o, state = state, fractions = fractions, n = n, value = value, max = max, images = images }

    local color = ic.Color
    if o.ColorByValue.Enabled then
        color = o.ColorByValue.Low:Lerp(o.ColorByValue.High, frac)
    end
    item.color = color

    -- размеры значков
    local size = math.max(4, math.floor(ic.Size * k + 0.5))
    local spacing = math.max(0, math.floor(ic.Spacing * k + 0.5))
    local perRow = math.max(1, math.floor(ic.PerRow))
    local iconsW, iconsH = 0, 0
    if n > 0 then
        iconsW = math.min(n, perRow) * (size + spacing) - spacing
        iconsH = math.ceil(n / perRow) * (size + spacing) - spacing
    end
    item.size, item.spacing, item.perRow = size, spacing, perRow

    -- число
    local numW, numH = 0, 0
    if nm.Enabled then
        item.text = formatNumber(nm.Format, value, max)
        item.numSize = math.max(8, math.floor(nm.Size * k + 0.5))
        numW = math.floor(#item.text * item.numSize * 0.58 + 2)
        numH = item.numSize + 2
    end
    if n == 0 and not nm.Enabled then
        return nil
    end

    local gap = math.max(1, math.floor(nm.Gap * k + 0.5))
    local w, h = iconsW, iconsH
    item.iconX, item.iconY, item.numX, item.numY = 0, 0, 0, 0
    if nm.Enabled and n > 0 then
        local side = nm.Side
        if side == "Left" then
            w, h = iconsW + gap + numW, math.max(iconsH, numH)
            item.numX, item.iconX = 0, numW + gap
            item.numY, item.iconY = (h - numH) / 2, (h - iconsH) / 2
        elseif side == "Above" or side == "Below" then
            w, h = math.max(iconsW, numW), iconsH + gap + numH
            item.iconX, item.numX = (w - iconsW) / 2, (w - numW) / 2
            if side == "Above" then
                item.numY, item.iconY = 0, numH + gap
            else
                item.iconY, item.numY = 0, iconsH + gap
            end
        else
            w, h = iconsW + gap + numW, math.max(iconsH, numH)
            item.iconY, item.numX = (h - iconsH) / 2, iconsW + gap
            item.numY = (h - numH) / 2
        end
    elseif nm.Enabled then
        w, h = numW, numH
    end
    item.numW, item.numH = numW, numH

    local pad = bg.Enabled and math.max(0, math.floor(bg.Padding * k + 0.5)) or 0
    item.pad = pad
    item.w, item.h = w + pad * 2, h + pad * 2
    return item
end

function Stats:_render(item, x, y)
    local o, state = item.o, item.state
    local ic, nm, bg = o.Icons, o.Number, o.Background
    local pad = item.pad

    set(state.plate, "Visible", bg.Enabled)
    if bg.Enabled then
        place(state.plate, x, y, item.w, item.h)
        set(state.plate, "BackgroundColor3", bg.Color)
        set(state.plate, "BackgroundTransparency", bg.Transparency)
        local rounding = math.floor(bg.Rounding)
        if state.rounding ~= rounding then
            state.rounding = rounding
            state.corner.CornerRadius = UDim.new(0, rounding)
        end
    end

    -- смена типа значка (символ <-> картинка) пересоздаёт пул
    local image = item.images ~= nil
    if state.image ~= image then
        for _, icon in ipairs(state.icons) do
            icon.object:Destroy()
        end
        state.icons, state.image = {}, image
    end

    local step = item.size + item.spacing
    local baseX, baseY = x + pad + item.iconX, y + pad + item.iconY
    for i = 1, item.n do
        local icon = state.icons[i]
        if not icon then
            icon = newIcon(self.holder, image)
            state.icons[i] = icon
        end
        local column, row = (i - 1) % item.perRow, math.floor((i - 1) / item.perRow)
        local object = icon.object
        place(object, math.floor(baseX + column * step), math.floor(baseY + row * step), item.size, item.size)
        set(object, "Visible", true)
        if not image then
            set(object, "Font", ic.Font)
            set(object, "TextSize", item.size)
            styleStroke(icon.stroke, ic.Outline)
        end
        paint(icon, ic, item.fractions[i], item.color, item.images)
    end
    for i = item.n + 1, #state.icons do
        set(state.icons[i].object, "Visible", false)
    end

    local label = state.number
    set(label, "Visible", nm.Enabled)
    if nm.Enabled then
        place(label, math.floor(x + pad + item.numX), math.floor(y + pad + item.numY), item.numW, item.numH)
        set(label, "Font", nm.Font)
        set(label, "TextSize", item.numSize)
        local shaded = applyGradient(state.numberGradient, nm.Gradient, os.clock())
        set(label, "TextColor3", shaded and WHITE or nm.Color)
        set(label, "Text", item.text)
        styleStroke(state.numberStroke, nm.Outline)
    end
end

function Stats:Update(rect, settings, keys, target, model, humanoid, distance)
    local scale = math.clamp(rect.w / settings.Scaling.FullSize, 0, 1)
    local groups, used = {}, {}

    for _, key in ipairs(keys) do
        local o = settings.Stats[key]
        if o.Enabled and distance <= o.MaxDistance and rect.w >= o.MinBoxWidth then
            local item = self:_measure(key, o, scale, target, model, humanoid)
            if item then
                used[key] = true
                local list = groups[o.Position]
                if not list then
                    list = {}
                    groups[o.Position] = list
                end
                table.insert(list, item)
            end
        end
    end

    for key, state in pairs(self.states) do
        if not used[key] then
            hideState(state)
        end
    end
    if next(groups) == nil then
        return
    end

    local top, bottom, left, right = reserved(settings, rect)
    for name, list in pairs(groups) do
        local preset = settings.StatPresets[name] or settings.StatPresets.Top
        local anchor, pivot, offset = preset.Anchor, preset.Pivot or { 0.5, 0.5 }, preset.Offset or { 0, 0 }
        local gap = preset.Gap or 3

        local ax = rect.x + rect.w * anchor[1] + offset[1]
        local ay = rect.y + rect.h * anchor[2] + offset[2]
        if preset.Avoid == "Top" then
            ay -= top
        elseif preset.Avoid == "Bottom" then
            ay += bottom
        elseif preset.Avoid == "Left" then
            ax -= left
        elseif preset.Avoid == "Right" then
            ax += right
        end

        local stack = preset.Stack or "Center"
        local total = -gap
        for _, item in ipairs(list) do
            total += item.h + gap
        end
        local cursor = ay
        if stack == "Center" then
            cursor = ay - total * pivot[2]
        end

        for _, item in ipairs(list) do
            local px = ax - item.w * pivot[1]
            local py
            if stack == "Up" then
                cursor -= item.h
                py = cursor
                cursor -= gap
            else
                py = cursor
                cursor += item.h + gap
            end
            local extra = item.o.Offset
            self:_render(item, math.floor(px + extra[1] + 0.5), math.floor(py + extra[2] + 0.5))
        end
    end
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
function sample(list, t)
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

function newDot(parent, zindex)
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

function newLine(parent, zindex)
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

function drawLine(frame, a, b, thickness)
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

-- части тела, по которым строится "Tight"
local R15_PARTS = {
    "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftHand", "RightHand",
    "LeftUpperLeg", "RightUpperLeg", "LeftFoot", "RightFoot",
}
local R6_PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local tightCache = setmetatable({}, { __mode = "k" })

local function tightParts(model, now)
    local cached = tightCache[model]
    if not cached or now >= cached.expires then
        local names = model:FindFirstChild("UpperTorso") and R15_PARTS or R6_PARTS
        local parts = {}
        for _, name in ipairs(names) do
            local part = model:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                table.insert(parts, part)
            end
        end
        cached = { parts = parts, expires = now + 0.5 }
        tightCache[model] = cached
    end
    return cached.parts
end

local function getRect(camera, model, root, mode, cframe, size, now)
    local acc = { minX = math.huge, minY = math.huge, maxX = -math.huge, maxY = -math.huge }

    if cframe then
        if not project(camera, cframe, size, acc) then
            return nil
        end
    elseif mode == "Tight" then
        -- центр части на экране плюс её средняя толщина: от угла камеры бокс не раздувается
        local focal = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
        for _, part in ipairs(tightParts(model, now)) do
            if part.Parent == model then
                local point = camera:WorldToViewportPoint(part.Position)
                if point.Z > 0.1 then
                    local extent = part.Size
                    local r = (extent.X + extent.Y + extent.Z) / 6 * focal / point.Z
                    acc.minX, acc.maxX = math.min(acc.minX, point.X - r), math.max(acc.maxX, point.X + r)
                    acc.minY, acc.maxY = math.min(acc.minY, point.Y - r), math.max(acc.maxY, point.Y + r)
                end
            end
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
        -- объёмная коробка по повороту персонажа: режим Static и запасной вариант
        local center = camera:WorldToViewportPoint(root.Position)
        if center.Z <= 0.1 then
            return nil
        end
        if not project(camera, root.CFrame, Vector3.new(3.4, 5.7, 1.8), acc, Vector3.new(0, -0.25, 0)) then
            return nil
        end
    end

    -- минимальный размер, чтобы вид строго сверху не давал точку
    if root and not cframe and mode ~= "Dynamic" then
        local center = camera:WorldToViewportPoint(root.Position)
        if center.Z > 0.1 then
            local focal = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
            local minW, minH = 3.4 * focal / center.Z * 0.45, 5.7 * focal / center.Z * 0.4
            local width, height = acc.maxX - acc.minX, acc.maxY - acc.minY
            if width < minW then
                acc.minX, acc.maxX = acc.minX - (minW - width) / 2, acc.maxX + (minW - width) / 2
            end
            if height < minH then
                acc.minY, acc.maxY = acc.minY - (minH - height) / 2, acc.maxY + (minH - height) / 2
            end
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
        ZIndex = 9,
        Visible = false,
        Parent = holder,
    })
    local line = newDot(holder, 2)
    return setmetatable({
        holder = holder,
        line = line,
        lineBack = newDot(holder, 1),
        lineGradient = { gradient = create("UIGradient", { Enabled = false, Parent = line }) },
        arrow = arrow,
        arrowStroke = create("UIStroke", { Parent = arrow }),
    }, Extra)
end

function Extra:HideTracer()
    set(self.line, "Visible", false)
    set(self.lineBack, "Visible", false)
end

function Extra:Tracer(camera, rect, options, color, now)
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
    local shaded = applyGradient(self.lineGradient, options.Gradient, now)
    set(self.line, "BackgroundColor3", shaded and WHITE or options.Color or color)
    set(self.line, "BackgroundTransparency", options.Transparency)
    local outline = options.Outline
    if outline.Enabled then
        drawLine(self.lineBack, from, to, options.Thickness + outline.Thickness * 2)
        set(self.lineBack, "BackgroundColor3", outline.Color)
        set(self.lineBack, "BackgroundTransparency", outline.Transparency)
    else
        set(self.lineBack, "Visible", false)
    end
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
    set(self.arrow, "Text", options.Symbol)
    set(self.arrow, "Font", options.Font)
    set(self.arrow, "TextTransparency", options.Transparency)
    styleStroke(self.arrowStroke, options.Outline)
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
    self:HideTracer()
    set(self.arrow, "Visible", false)
    self:HideCube()
    self:HideLook()
end

function Extra:Destroy()
    self.holder:Destroy()
end

-- сглаживается только размер, центр остаётся точным, поэтому бокс не отстаёт
local function smoothRect(entry, rect, speed, now)
    local last = entry.smoothAt
    entry.smoothAt = now
    if speed <= 0 or not entry.width or not last or now - last > 0.25 then
        entry.width, entry.height = rect.w, rect.h
        return rect
    end
    local alpha = math.min(1, (now - last) * speed)
    entry.width += (rect.w - entry.width) * alpha
    entry.height += (rect.h - entry.height) * alpha
    local w, h = math.floor(entry.width + 0.5), math.floor(entry.height + 0.5)
    return { x = math.floor(rect.x + (rect.w - w) / 2 + 0.5), y = math.floor(rect.y + (rect.h - h) / 2 + 0.5), w = w, h = h }
end

---------------------------------------------------------------- group

local function destroyEntry(entry)
    if entry.box then
        entry.box:Destroy()
        entry.info:Destroy()
        entry.skeleton:Destroy()
        entry.extra:Destroy()
        entry.stats:Destroy()
        entry.box, entry.info, entry.skeleton, entry.extra, entry.stats = nil, nil, nil, nil, nil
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
        entry.stats:Hide()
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

    -- вид каждой надписи = общий + NameStyle / DistanceStyle / ToolStyle
    local text = self.Settings.Text
    local function style(override, color, size)
        local base = {
            Font = text.Font,
            Size = size,
            Color = color,
            Offset = { 0, 0 },
            Transparency = text.Transparency,
            UseTargetColor = text.UseTargetColor,
            Outline = text.Outline,
            Gradient = text.Gradient,
            Rainbow = text.Rainbow,
            Background = text.Background,
        }
        return merge(clone(base), override)
    end
    text._styles = {
        Name = style(text.NameStyle, text.Color, text.Size),
        Distance = style(text.DistanceStyle, text.DistanceColor, text.Size - 1),
        Tool = style(text.ToolStyle, text.ToolColor, text.Size - 1),
    }

    -- каждый индикатор дополняется шаблоном; порядок: Order, затем имя
    local stats = self.Settings.Stats
    local keys = {}
    for key, value in pairs(stats) do
        if type(value) == "table" then
            stats[key] = merge(clone(STAT_TEMPLATE), value)
            table.insert(keys, key)
        else
            stats[key] = nil -- Stats = { Ammo = false } удаляет индикатор
        end
    end
    table.sort(keys, function(a, b)
        local first, second = stats[a].Order, stats[b].Order
        if first ~= second then
            return first < second
        end
        return a < b
    end)
    self._statKeys = keys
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

    local rect = getRect(camera, model, root, settings.Box.Bounds, cframe, size, now)
    local arrows = settings.Arrows.Enabled
    if not rect and not arrows then
        return hideOverlay(entry)
    end

    if not entry.box then -- GUI создаётся только когда понадобился
        entry.box = Box.new(self._esp._gui)
        entry.info = Info.new(self._esp._gui)
        entry.skeleton = Skeleton.new(self._esp._gui)
        entry.extra = Extra.new(self._esp._gui)
        entry.stats = Stats.new(self._esp._gui)
    end

    if not rect then
        hideOverlay(entry)
        entry.visible = entry.extra:Arrow(camera, position, settings.Arrows, color)
        return
    end
    entry.visible = true
    rect = smoothRect(entry, rect, settings.Box.Smooth, now)
    set(entry.extra.arrow, "Visible", false)
    if settings.Tracer.Enabled then
        entry.extra:Tracer(camera, rect, settings.Tracer, color, now)
    else
        entry.extra:HideTracer()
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
    entry.info:Update(rect, settings, health, name, distance, tool, color, now)
    entry.stats:Update(rect, settings, self._statKeys, target, model, humanoid, distance)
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
    Assets.configure(self.Players.Settings.Assets)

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
    Assets.configure(self.Players.Settings.Assets)
end

-- скачать картинки заранее: esp:Preload({ "https://...", { Url = "...", Name = "heart" } })
function ESP:Preload(list)
    for _, source in ipairs(list) do
        Assets.resolve(source)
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

-- esp:SetStat("Health", true) включает индикатор
function ESP:SetStat(name, enabled)
    self:Set({ Stats = { [name] = { Enabled = enabled } } })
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

-- скачать и сохранить картинку сразу (ждёт загрузки). Возвращает asset для Image и путь к файлу.
-- ESP.Download("https://...", { Folder = "моя/папка", Name = "heart" })
function ESP.Download(url, options)
    options = options or {}
    return Assets.resolve({ Url = url, Folder = options.Folder, Name = options.Name }, true)
end

return ESP
