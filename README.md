# esp-lib-rbx

ESP-библиотека для Roblox: игроки и любые объекты. Пример в `example.lua`.

```lua
local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/Tweety0ff/esp-lib-rbx/main/esp.lua"))()
local esp = ESP.new()
```

## API

| Метод | Что делает |
|---|---|
| `ESP.new(settings?)` | создать, игроки добавляются сами в `esp.Players` |
| `esp:Set(patch)` | общие настройки на лету |
| `esp:Group(settings?)` | своя группа со своими настройками |
| `group:Set(patch)` | настройки группы |
| `group:Add(target, { Text, Color }?)` / `group:Remove(target)` | `Player`, `Model`, `BasePart`, `Tool` |
| `group:Watch(container, { Filter, Descendants, Text, Color }?)` | следить за папкой |
| `group:WatchTag(tag, { Text, Color }?)` | следить за тегом `CollectionService` |
| `group:Clear()` / `esp:Destroy()` | убрать |
| `esp:SetEnabled(bool)` / `group:SetEnabled(bool)` | временно выключить и вернуть |
| `esp:SetFeature(name, bool)` | `"Box"`, `"Skeleton"`, `"Highlight"`, `"HealthBar"`, `"Tracer"`, `"Arrows"` |

Настройки меняйте только через `Set`.

## Общие настройки

`Enabled`, `AutoHide { Enabled, Interval, Check }`, `Performance { FarDistance, FarEvery }`, `ShouldShow(target, model)`, `TeamCheck`, `UseTeamColor`, `MaxDistance`, `GetColor(target)`,
`VisibleCheck { Enabled, VisibleColor, HiddenColor }`,
`Scaling { FullSize, SimpleBelow }`

## Box

| Ключ | По умолчанию | Описание |
|---|---|---|
| `Enabled` | `true` | |
| `Style` | `"Corners"` | `"Full"` обычный бокс, `"Corners"` уголки, `"Dots"` точки по углам |
| `CornerShape` | `"Round"` | `"Round"`, `"Square"`, `"Cut"` (срезанные) |
| `CutSize`, `DotSize` | `0.14`, `7` | размер среза и точек |
| `Bounds` | `"Tight"` | для персонажей: `"Tight"`, `"Static"`, `"Dynamic"` |
| `Smooth` | `14` | сглаживание размера, `0` выключает |
| `Color`, `Transparency` | белый, `0` | свой `Color` перекрашивает и градиент |
| `Thickness` | `2` | максимум, вдали тоньше |
| `Rounding` | `0.24` | скругление; число или `{TL, TR, BR, BL}` |
| `CornerLength` | `0.3` | длина уголков, `0..0.45` |
| `Outline` | вкл | `Color`, `Thickness`, `Transparency` |
| `Gradient` | вкл | `Colors` (`false` = из `Color`), `HueShift`, `Rotation`, `Speed` |
| `Rainbow` | выкл | `Speed`, `Saturation` |
| `Glow` | вкл | `Color`, `Size`, `Transparency` |
| `Fill` | вкл | `Color`, `Transparency`, `Gradient { Colors, Transparency, Rotation, Speed }` |

## Skeleton

Только для персонажей (R15 и R6).

`Enabled`, `Color`, `Thickness`, `Transparency`, `MaxDistance`,
`Outline { Enabled, Color, Thickness, Transparency }`, `Gradient { Enabled, Colors, Speed }`,
`Rainbow { Enabled, Speed, Saturation }`, `Head { Enabled }`, `Joints { Enabled, Size, Color }`

## Highlight

Для персонажей и любых объектов.

`Enabled`, `FillColor`, `FillTransparency`, `OutlineColor`, `OutlineTransparency`,
`DepthMode` (`"AlwaysOnTop"` / `"Occluded"`), `MaxDistance`, `Cycle { Enabled, Colors, Speed }`,
`Rainbow { Enabled, Speed, Saturation }`, `Pulse { Enabled, Speed, Min, Max }`

`HighlightLimit` (общая настройка, `100`): сколько ближайших целей получают Highlight.

## Stats (индикаторы над игроком)

Универсальная замена полоске здоровья: значения HP, патроны, что угодно, значками
или цифрой, в любом месте вокруг игрока. По умолчанию есть `Health` (выключен).

```lua
esp:SetStat("Health", true)                                   -- 10 сердечек с половинками
esp:Set({ Stats = { Health = { Icons = { Mode = "Value", Limit = 11 } } } })  -- 11 сердечек = 11 HP
esp:Set({ Stats = { Health = { Icons = { Mode = "Single" }, Number = { Enabled = true } } } }) -- ♥ 11
esp:Set({ Stats = { Ammo = {                                  -- свой индикатор
    Position = "Right",
    Value = function(target, model, humanoid)
        local tool = model:FindFirstChildOfClass("Tool")
        return tool and tool:GetAttribute("Ammo")
    end,
    Max = 30,
    Icons = { Mode = "Value", Glyph = "▮", Color = Color3.fromRGB(255, 200, 70) },
    Number = { Enabled = true, Format = "%d/%d" },
} } })
```

**Настройки индикатора:** `Enabled`, `Position`, `Order`, `Offset {x, y}`, `MaxDistance`, `Scale`, `MinScale`,
`MinBoxWidth`, `Smooth`, `Value(target, model, humanoid)`, `Max` (число или функция),
`ColorByValue { Enabled, Low, High }`, `Icons`, `Number`, `Background`.

- `Icons`: `Mode` (`"Scaled"`, `"Value"`, `"Single"`), `Count`, `Limit`, `ShowEmpty`, `PerRow`, `Size`, `Spacing`,
  `Half`, `Glyph`, `EmptyGlyph`, `Image`, `HalfImage`, `EmptyImage`, `Color`, `EmptyColor`, `Transparency`,
  `EmptyTransparency`, `Font`, `Outline`.
- `Number`: `Enabled`, `Format` (строка или функция), `Side` (`"Right"`, `"Left"`, `"Above"`, `"Below"`),
  `Size`, `Gap`, `Color`, `Font`, `Outline`.
- `Background`: `Enabled`, `Color`, `Transparency`, `Padding`, `Rounding`.

**Картинки по ссылке.** В `Image`, `HalfImage` и `EmptyImage` можно указать:
`"rbxassetid://123"` или просто число, файл из workspace (`"hearts/full.png"`), или ссылку на любой сайт:

```lua
esp:Set({ Assets = { Folder = "myscript/icons" } })   -- папка в workspace для скачанного
esp:Set({ Stats = { Health = { Icons = {
    Image      = "https://i.imgur.com/AAAA.png",
    HalfImage  = { Url = "https://drive.google.com/file/d/ID/view", Name = "heart_half" },
    EmptyImage = { Url = "https://example.com/empty.png", Folder = "myscript/other", Name = "heart_empty" },
} } } })
```
Картинка качается в фоне один раз, сохраняется в папку и дальше берётся с диска (пока она не готова, рисуется
`Glyph`). Чтобы скачать заново, удалите файл. Ссылки «поделиться» Google Drive, Dropbox, Imgur и GitHub (`blob`)
превращаются в прямые сами. Форматы: PNG, JPG, BMP (GIF, WebP и SVG Roblox не показывает).
Нужен экзекьютор с `writefile` и `getcustomasset`. Заранее скачать: `esp:Preload({ ссылки })`,
или сразу `ESP.Download(url, { Folder = "...", Name = "..." })`.

**Значки из Minecraft:** задайте `Image`, `HalfImage` и `EmptyImage` (`"rbxassetid://..."`
или `getcustomasset("heart.png")`). Без картинок используется символ `Glyph`;
если вместо него квадратик, смените `Font`.

**Позиции:** `Top`, `Bottom`, `Left`, `Right`, `TopLeft`, `TopRight`, `BottomLeft`, `BottomRight`, `Center`.
Несколько индикаторов в одном месте выстраиваются списком по `Order`.
Свой пресет:

```lua
esp:Set({ StatPresets = { MyPlace = {
    Anchor = { 1, 0 },   -- точка на боксе: 0..1 по x и y
    Pivot = { 0, 1 },    -- какая точка индикатора садится в неё
    Offset = { 6, -6 },  -- сдвиг в пикселях
    Stack = "Up",        -- "Up" | "Down" | "Center"
    Gap = 3,
} } })
esp:Set({ Stats = { Health = { Position = "MyPlace" } } })
```
Индикатор удаляется так: `esp:Set({ Stats = { Ammo = false } })`.

## Полная настройка надписей

Общий вид задаётся в `Text`: `Font`, `Size`, `Transparency`, `UseTargetColor`,
`Outline { Enabled, Color, Thickness, Transparency }`, `Gradient { Enabled, Colors, Rotation, Speed }`,
`Rainbow { Enabled, Speed, Saturation }`, `Background { Enabled, Color, Transparency, Padding, Rounding }`,
`NameFormat`, `ToolFormat`. Любое из этого можно переопределить для одной надписи в
`NameStyle`, `DistanceStyle`, `ToolStyle` (там же `Color`, `Offset = {x, y}`).

```lua
esp:Set({ Text = { Name = true, NameStyle = {
    Size = 15,
    Gradient = { Enabled = true, Speed = 0.6,
        Colors = { Color3.fromRGB(255, 90, 140), Color3.fromRGB(255, 200, 90) } },
    Background = { Enabled = true },
} } })
esp:Set({ Text = { Distance = true, DistanceStyle = { Color = Color3.fromRGB(255, 220, 90) } } })
```

**Полоска здоровья:** `Side` (`"Left"`, `"Right"`, `"Bottom"`), `Width`, `Gap`, `High`, `Low`, `Transparency`,
`Rounded`, `Smooth`, `Background { Color, Transparency }`, `Gradient { Enabled, Colors, Speed }`.

**Трейсер:** `Outline`, `Gradient`. **Стрелки:** `Symbol`, `Font`, `Size`, `Color`, `Transparency`, `Outline`.
**Цифры индикаторов:** `Number.Gradient`.

## Box3D, LookLine, Text.Tool

`Box3D { Enabled, Color, Gradient, Thickness, Transparency, MaxDistance }`,
`LookLine { Enabled, Length, Color, Thickness, Transparency, MaxDistance }`,
`Text.Tool` показывает предмет в руке. Всё выключено по умолчанию.

## AutoHide

Редактируемое условие, по умолчанию выключено:

```lua
esp:Set({ AutoHide = { Enabled = true, Check = function() return false end } })
```
`Check` вызывается раз в `Interval` секунд. `true` прячет всё, `false` возвращает.
`esp:IsSuppressed()` показывает, сработало ли условие.

## Tracer и Arrows

`Tracer { Enabled, Origin, Color, Thickness, Transparency }`,
`Arrows { Enabled, Color, Size, Radius }`. По умолчанию выключены.

### Виды углов и заливка

```lua
esp:Set({ Box = { Style = "Full" } })                                   -- обычный бокс
esp:Set({ Box = { Style = "Full", CornerShape = "Square" } })           -- обычный, острые углы
esp:Set({ Box = { Style = "Corners", CornerShape = "Cut" } })           -- срезанные уголки
esp:Set({ Box = { Style = "Full", CornerShape = "Cut" } })              -- восьмиугольник
esp:Set({ Box = { Style = "Dots" } })                                   -- точки по углам
esp:Set({ Box = { Rounding = { 0.4, 0, 0.4, 0 } } })                    -- разные углы

esp:Set({ Box = { Fill = { Enabled = false } } })                       -- без заливки
esp:Set({ Box = { Fill = { Gradient = { Enabled = false },
    Color = Color3.fromRGB(255, 0, 0), Transparency = 0.85 } } })       -- свой сплошной цвет
esp:Set({ Box = { Fill = { Gradient = {
    Colors = { Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 0, 255) } } } } }) -- свой градиент
```
Заливка всегда прямоугольная: под `"Cut"` она чуть выступает за срезы.

## HealthBar

По умолчанию `HealthBar` и подписи выключены.

`Enabled`, `Width`, `Gap`, `High`, `Low`

## Text

`Name`, `Distance`, `DistancePosition` (`"Bottom"` / `"Top"`), `DistanceFormat` (по умолчанию `[30m]`),
`Font`, `Size`, `Color`, `DistanceColor`

```lua
esp:Set({ Text = { Distance = true, DistancePosition = "Top" } })  -- [30m] над игроком
```

Если скругление в `"Corners"` не растёт, увеличьте и `CornerLength`: радиус не больше 80% длины уголка.
