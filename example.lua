local ESP = loadstring(game:HttpGet("https://raw.githubusercontent.com/Tweety0ff/esp-lib-rbx/main/esp.lua"))()

local esp = ESP.new({
    Box = {
        Style = "Corners",
        CornerRadius = 8,
        Thickness = 2,
        Gradient = {
            Enabled = true,
            Colors = { Color3.fromRGB(100, 220, 255), Color3.fromRGB(190, 110, 255) },
            Speed = 90,
        },
        Glow = { Enabled = true },
        Fill = { Enabled = true, Gradient = { Enabled = true } },
    },
})

-- всё меняется на лету:
-- esp:Set({ Box = { Style = "Full", CornerRadius = 0 } })
-- esp:Set({ Box = { Gradient = { Enabled = false }, Color = Color3.fromRGB(255, 80, 80) } })
-- esp:Set({ Box = { Rainbow = { Enabled = true } } })
-- esp:Set({ VisibleCheck = { Enabled = true } })
-- esp:Add(workspace.SomeNPC)
-- esp:Destroy()
