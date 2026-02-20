local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ProfileService = require(ServerScriptService.ServerPackages.ProfileService)

local PROFILE_TEMPLATE = {
	Balance = 0,
}

local ProfileStore = ProfileService.GetProfileStore("PlayerData", PROFILE_TEMPLATE)

local Profiles = {}

local Currency = {}

local function syncLeaderstats(player: Player, balance: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local coin = leaderstats:FindFirstChild("Coin")
		if coin then
			coin.Value = balance
		end
	end
end

function Currency.LoadProfile(player: Player)
	local profile = ProfileStore:LoadProfileAsync("Player_" .. player.UserId)
	if profile then
		profile:AddUserId(player.UserId)
		profile:Reconcile()
		profile:ListenToRelease(function()
			Profiles[player] = nil
			player:Kick("Your data was released. Please rejoin.")
		end)
		if player:IsDescendantOf(Players) then
			Profiles[player] = profile
		else
			profile:Release()
		end
	else
		player:Kick("Unable to load your data. Please rejoin.")
	end
end

function Currency.ReleaseProfile(player: Player)
	local profile = Profiles[player]
	if profile then
		profile:Release()
	end
end

function Currency.GetBalance(player: Player): number
	local profile = Profiles[player]
	return if profile then profile.Data.Balance else 0
end

function Currency.AddBalance(player: Player, amount: number)
	local profile = Profiles[player]
	if not profile then return end
	profile.Data.Balance += amount
	syncLeaderstats(player, profile.Data.Balance)
end

function Currency.SetBalance(player: Player, amount: number)
	local profile = Profiles[player]
	if not profile then return end
	profile.Data.Balance = amount
	syncLeaderstats(player, profile.Data.Balance)
end

return Currency
