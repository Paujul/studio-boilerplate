--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local CoffeeMachineMinigame = require(script.Parent.CoffeeMachineMinigame)

return {
	fusion = Fusion,
	story = function(props: { target: GuiObject })
		local scope = Fusion.scoped(Fusion)

		local cleanup = CoffeeMachineMinigame.mount(scope, props.target, {
			onWin = function(reset)
				task.delay(2, reset)
			end,
		})

		return function()
			cleanup()
			Fusion.doCleanup(scope)
		end
	end,
}
