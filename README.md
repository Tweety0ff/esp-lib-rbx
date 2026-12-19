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
| `Style` | `"Corners"` | `"Full"` или `"Corners"` |
| `Bounds` | `"Static"` | для персонажей: `"Static"` или `"Dynamic"` |
| `Color`, `Transparency` | белый, `0` | свой `Color` перекрашивает и градиент |
| `Thickness` | `2` | максимум, вдали тоньше |
| `Rounding` | `0.24` | скругление, доля ширины |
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

## HealthBar

По умолчанию `HealthBar` и подписи выключены.

`Enabled`, `Width`, `Gap`, `High`, `Low`

## Text

`Name`, `Distance`, `DistanceFormat`, `Font`, `Size`, `Color`, `DistanceColor`

Если скругление в `"Corners"` не растёт, увеличьте и `CornerLength`: радиус не больше 80% длины уголка.
