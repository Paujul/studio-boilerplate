local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Currency = require(ServerScriptService.Server.PlayerData.Currency)

require(ServerScriptService.Server.CoffeeMachine)

local function onPlayerAdded(player: Player)
	Currency.LoadProfile(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coin = Instance.new("IntValue")
	coin.Name = "Coin"
	coin.Value = Currency.GetBalance(player)
	coin.Parent = leaderstats
end

local function onPlayerRemoving(player: Player)
	Currency.ReleaseProfile(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

-- Handle players already in-game (e.g. during Studio testing)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
