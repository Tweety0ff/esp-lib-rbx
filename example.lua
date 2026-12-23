local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/Tweety0ff/esp-lib-rbx/main/esp.lua"))()

-- боксы, скелеты и highlight для игроков включены по умолчанию
local esp = ESP.new()

-- отдельные переключатели:
-- esp:SetFeature("Box", false)
-- esp:SetFeature("Skeleton", false)
-- esp:SetFeature("Highlight", false)

-- отключение по условию (по умолчанию выключено), своё условие в Check:
-- esp:Set({ AutoHide = { Enabled = true, Check = function() return false end } })

-- дистанция [30m] снизу или сверху:
-- esp:Set({ Text = { Distance = true, DistancePosition = "Top" } })  -- или "Bottom"

-- ник с переливающимся градиентом и подложкой:
-- esp:Set({ Text = { Name = true, NameStyle = { Background = { Enabled = true },
--     Gradient = { Enabled = true, Speed = 0.6 } } } })

-- индикаторы над игроком (подробности в README, раздел Stats):
-- esp:SetStat("Health", true)
-- esp:Set({ Stats = { Health = { Position = "Top", Icons = { Mode = "Single" }, Number = { Enabled = true } } } })

-- ещё функции: esp:SetFeature("Box3D", true), esp:SetFeature("LookLine", true)
-- esp:Set({ Text = { Tool = true } })

-- временно выключить всё и вернуть:
-- esp:SetEnabled(false)
-- esp:SetEnabled(true)

-- всё меняется на лету:
-- esp:Set({ Box = { Rounding = 0.35, CornerLength = 0.4 } })
-- esp:Set({ Box = { Style = "Full" } })          -- обычный бокс
-- esp:Set({ Box = { CornerShape = "Cut" } })     -- или "Square", "Round"
-- esp:Set({ Box = { Fill = { Enabled = false } } })
-- esp:Set({ Box = { Color = Color3.fromRGB(255, 90, 140) } })
-- esp:Set({ Box = { Glow = { Enabled = false }, Fill = { Enabled = false } } })

-- esp:Set({ Skeleton = { Joints = { Enabled = true }, Thickness = 3 } })
-- esp:Set({ Highlight = { Pulse = { Enabled = true }, DepthMode = "Occluded" } })
-- esp:Set({ HealthBar = { Enabled = true }, Text = { Name = true, Distance = true } })

-- объекты в игре (подставьте свои имена):
-- local chests = esp:Group({
--     MaxDistance = 500,
--     Text = { Name = true, Distance = true },
--     Box = { Style = "Full", Color = Color3.fromRGB(255, 200, 70) },
-- })
-- chests:Watch(workspace.Chests, { Text = "Сундук" })
-- chests:Watch(workspace, {
--     Descendants = true,
--     Filter = function(object) return object:IsA("Model") and object.Name == "Chest" end,
-- })
-- chests:WatchTag("Chest")

-- esp:Destroy()
