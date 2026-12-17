# esp-lib-rbx

ESP-библиотека для Roblox. Сейчас: боксы. Пример в `example.lua`.

```lua
local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/Tweety0ff/esp-lib-rbx/main/esp.lua"))()
local esp = ESP.new()
```

## API

| Метод | Что делает |
|---|---|
| `ESP.new(settings?)` | создать, игроки добавляются сами |
| `esp:Set(patch)` | изменить часть настроек на лету |
| `esp:Add(target)` / `esp:Remove(target)` | `Player` или `Model` (NPC) |
| `esp:Destroy()` | убрать всё |

## Общие настройки

`Enabled`, `TeamCheck`, `UseTeamColor`, `MaxDistance`, `GetColor(target)`,
`VisibleCheck { Enabled, VisibleColor, HiddenColor }`

## Box

| Ключ | По умолчанию | Описание |
|---|---|---|
| `Enabled` | `true` | |
| `Style` | `"Full"` | `"Full"` или `"Corners"` |
| `Bounds` | `"Static"` | `"Static"` или `"Dynamic"` |
| `Color`, `Transparency` | белый, `0` | |
| `Thickness` | `1` | пиксели |
| `CornerRadius` | `0` | скругление |
| `CornerLength` | `0.28` | длина уголков, `0..0.5` |
| `Outline` | вкл | `Color`, `Thickness`, `Transparency` |
| `Gradient` | выкл | `Colors`, `Rotation`, `Speed` |
| `Rainbow` | выкл | `Speed`, `Saturation` |
| `Glow` | выкл | `Color`, `Size`, `Transparency` |
| `Fill` | выкл | `Color`, `Transparency`, `Gradient { Colors, Transparency, Rotation, Speed }` |

Цвет обводки: `Rainbow`, затем `Gradient`, затем `GetColor`, `VisibleCheck`, `UseTeamColor`, `Color`.
