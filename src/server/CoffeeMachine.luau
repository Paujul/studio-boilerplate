--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Networker = require(ReplicatedStorage.Packages.Networker)
local Currency = require(ServerScriptService.Server.PlayerData.Currency)

local REWARD_AMOUNT = 100
local COOLDOWN = 5 -- seconds between allowed triggers per player

local eligiblePlayers: { [Player]: boolean } = {}
local lastTriggered: { [Player]: number } = {}

local CoffeeMachineService = {}

function CoffeeMachineService.ClaimReward(_self: any, player: any)
	local p = player :: Player
	if not eligiblePlayers[p] then
		return
	end
	eligiblePlayers[p] = nil
	Currency.AddBalance(p, REWARD_AMOUNT)
end

local networker = Networker.server.new("CoffeeMachine", CoffeeMachineService, {
	CoffeeMachineService.ClaimReward,
})

local npc = Workspace.Models.Bar:WaitForChild("CoffeeMachine")
local prompt = npc.Attachment.ProximityPrompt :: ProximityPrompt

prompt.Triggered:Connect(function(player: Player)
	local now = os.clock()
	if lastTriggered[player] and (now - lastTriggered[player]) < COOLDOWN then
		return
	end
	lastTriggered[player] = now
	eligiblePlayers[player] = true
	networker:fire(player, "openMinigame")
end)

Players.PlayerRemoving:Connect(function(player: Player)
	eligiblePlayers[player] = nil
	lastTriggered[player] = nil
end)

return {}
