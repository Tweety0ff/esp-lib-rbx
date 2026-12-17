local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/Tweety0ff/esp-lib-rbx/main/esp.lua"))()

-- игроки подсвечиваются сразу, красивый стиль стоит по умолчанию
local esp = ESP.new()

-- всё меняется на лету:
-- esp:Set({ Box = { Rounding = 0.35, CornerLength = 0.4 } })
-- esp:Set({ Box = { Style = "Full" } })
-- esp:Set({ Box = { Color = Color3.fromRGB(255, 90, 140) } })
-- esp:Set({ Box = { Glow = { Enabled = false }, Fill = { Enabled = false } } })

-- объекты в игре (подставьте свои имена):
-- local chests = esp:Group({
--     MaxDistance = 500,
--     Box = { Style = "Full", Color = Color3.fromRGB(255, 200, 70) },
-- })
-- chests:Watch(workspace.Chests, { Text = "Сундук" })
-- chests:Watch(workspace, {
--     Descendants = true,
--     Filter = function(object) return object:IsA("Model") and object.Name == "Chest" end,
-- })
-- chests:WatchTag("Chest")

-- esp:Destroy()
