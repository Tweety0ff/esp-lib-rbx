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

Настройки меняйте только через `Set`.

## Общие настройки

`Enabled`, `TeamCheck`, `UseTeamColor`, `MaxDistance`, `GetColor(target)`,
`VisibleCheck { Enabled, VisibleColor, HiddenColor }`,
`Scaling { FullSize, SimpleBelow }`

## Box

| Ключ | По умолчанию | Описание |
|---|---|---|
| `Enabled` | `true` | |
| `Style` | `"Corners"` | `"Full"` или `"Corners"` |
| `Bounds` | `"Static"` | для персонажей: `"Static"` или `"Dynamic"` |
| `Color`, `Transparency` | голубой, `0` | |
| `Thickness` | `2` | максимум, вдали тоньше |
| `Rounding` | `0.24` | скругление, доля ширины |
| `CornerLength` | `0.34` | длина уголков, `0..0.45` |
| `Outline` | вкл | `Color`, `Thickness`, `Transparency` |
| `Gradient` | вкл | `Colors` (`false` = из `Color`), `HueShift`, `Rotation`, `Speed` |
| `Rainbow` | выкл | `Speed`, `Saturation` |
| `Glow` | вкл | `Color`, `Size`, `Transparency` |
| `Fill` | вкл | `Color`, `Transparency`, `Gradient { Colors, Transparency, Rotation, Speed }` |

## HealthBar

`Enabled`, `Width`, `Gap`, `High`, `Low`

## Text

`Name`, `Distance`, `DistanceFormat`, `Font`, `Size`, `Color`, `DistanceColor`

Если скругление в `"Corners"` не растёт, увеличьте и `CornerLength`: радиус не больше 80% длины уголка.
