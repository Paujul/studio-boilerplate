--!strict
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Networker = require(ReplicatedStorage.Packages.Networker)

local BAR_WIDTH = 400
local ZONE_WIDTH = 68
local INDICATOR_WIDTH = 6
local SUCCESSES_NEEDED = 3
local BASE_SPEED = 160 -- pixels per second
local SPEED_BOOST = 50 -- added to speed per successful catch

local isOpen = false

local CoffeeMachineMinigame = {}

local networker = Networker.client.new("CoffeeMachine", CoffeeMachineMinigame)

type GameScope = typeof(Fusion.scoped(Fusion))

type MountOptions = {
	onWin: ((reset: () -> ()) -> ())?,
	onClose: (() -> ())?,
	initialStatus: string?,
	hintText: string?,
}

-- Builds and mounts the minigame UI into `parent`.
-- Returns a cleanup function that disconnects all connections (call before doCleanup on the scope).
function CoffeeMachineMinigame.mount(scope: GameScope, parent: Instance, opts: MountOptions): () -> ()
	local initialStatus = opts.initialStatus or "Press [Space] or click to catch!"
	local hintText = opts.hintText or "[Space] or click panel"

	-- Animation state (plain vars, updated each frame)
	local indX = 0
	local moveDir = 1
	local speed = BASE_SPEED
	local zoneX = math.random(0, BAR_WIDTH - ZONE_WIDTH)
	local successes = 0
	local finished = false
	local isAuto = false
	local prevInZone = false

	-- Reactive state
	local indPos = scope:Value(UDim2.fromOffset(0, 0))
	local zonePos = scope:Value(UDim2.fromOffset(zoneX, 0))
	local successCount = scope:Value(0)
	local statusText = scope:Value(initialStatus)
	local panelVisible = scope:Value(true)
	local autoEnabled = scope:Value(false)

	-- Build one dot Frame per required success (color is reactive)
	local dotFrames: { Instance } = {}
	for i = 1, SUCCESSES_NEEDED do
		local color = scope:Computed(function(use)
			return if use(successCount) >= i then Color3.fromRGB(85, 215, 85) else Color3.fromRGB(48, 48, 58)
		end)
		table.insert(
			dotFrames,
			scope:New("Frame")({
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = color,
				[Fusion.Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
				},
			})
		)
	end

	local dotsChildren: { Instance } = {
		scope:New("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),
	}
	for _, frame in dotFrames do
		table.insert(dotsChildren, frame)
	end

	local connections: { RBXScriptConnection } = {}

	local function reset()
		successes = 0
		speed = BASE_SPEED
		indX = 0
		moveDir = 1
		zoneX = math.random(0, BAR_WIDTH - ZONE_WIDTH)
		successCount:set(0)
		zonePos:set(UDim2.fromOffset(zoneX, 0))
		statusText:set(initialStatus)
		finished = false
	end

	local function tryCatch()
		if finished then
			return
		end
		local inZone = indX >= zoneX and (indX + INDICATOR_WIDTH) <= (zoneX + ZONE_WIDTH)

		if inZone then
			successes += 1
			successCount:set(successes)

			if successes >= SUCCESSES_NEEDED then
				statusText:set("Perfect brew!  +100 Coins")
				finished = true
				if opts.onWin then
					opts.onWin(reset)
				end
			else
				speed += SPEED_BOOST
				zoneX = math.random(0, BAR_WIDTH - ZONE_WIDTH)
				zonePos:set(UDim2.fromOffset(zoneX, 0))
				statusText:set("Nice! Keep going!")
			end
		else
			successes = 0
			speed = BASE_SPEED
			successCount:set(0)
			zoneX = math.random(0, BAR_WIDTH - ZONE_WIDTH)
			zonePos:set(UDim2.fromOffset(zoneX, 0))
			statusText:set("Missed! Try again!")
			task.delay(1.2, function()
				if not finished then
					statusText:set(initialStatus)
				end
			end)
		end
	end

	-- Build UI
	scope:New("Frame")({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.5,
		Visible = panelVisible,
		Parent = parent,
		[Fusion.Children] = {
			scope:New("TextButton")({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(520, 220),
				BackgroundColor3 = Color3.fromRGB(18, 18, 26),
				Text = "",
				AutoButtonColor = false,
				[Fusion.OnEvent("Activated")] = tryCatch,
				[Fusion.Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
					scope:New("UIStroke")({
						Color = Color3.fromRGB(234, 233, 231),
						Thickness = 2,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					}),
					-- Auto button
					scope:New("TextButton")({
						Name = "AutoButton",
						AnchorPoint = Vector2.new(0, 0),
						Position = UDim2.fromOffset(12, 12),
						Size = UDim2.fromOffset(46, 28),
						BackgroundColor3 = scope:Computed(function(use)
							return if use(autoEnabled) then Color3.fromRGB(55, 195, 65) else Color3.fromRGB(50, 50, 65)
						end),
						Text = "Auto",
						TextColor3 = Color3.fromRGB(220, 220, 230),
						TextSize = 13,
						Font = Enum.Font.FredokaOne,
						AutoButtonColor = false,
						ZIndex = 2,
						[Fusion.OnEvent("Activated")] = function()
							isAuto = not isAuto
							autoEnabled:set(isAuto)
							if not isAuto then
								prevInZone = false
							end
						end,
						[Fusion.Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
						},
					}),
					-- Close button
					scope:New("TextButton")({
						Name = "CloseButton",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, -12, 0, 12),
						Size = UDim2.fromOffset(28, 28),
						BackgroundColor3 = Color3.fromRGB(162, 17, 17),
						Text = "X",
						TextColor3 = Color3.fromRGB(200, 200, 210),
						TextScaled = true,
						Font = Enum.Font.FredokaOne,
						TextXAlignment = Enum.TextXAlignment.Center,
						TextYAlignment = Enum.TextYAlignment.Center,
						AutoButtonColor = false,
						ZIndex = 2,
						[Fusion.OnEvent("Activated")] = function()
							panelVisible:set(false)
							if opts.onClose then
								opts.onClose()
							end
						end,
						[Fusion.Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
						},
					}),
					-- Title
					scope:New("TextLabel")({
						Size = UDim2.new(1, 0, 0, 44),
						Position = UDim2.fromOffset(0, 10),
						BackgroundTransparency = 1,
						Text = "Make Coffee!",
						TextColor3 = Color3.fromRGB(230, 185, 100),
						TextSize = 22,
						Font = Enum.Font.FredokaOne,
						TextXAlignment = Enum.TextXAlignment.Center,
					}),
					-- Progress dots
					scope:New("Frame")({
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 60),
						Size = UDim2.fromOffset(120, 22),
						BackgroundTransparency = 1,
						[Fusion.Children] = dotsChildren,
					}),
					-- Gauge bar
					scope:New("Frame")({
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 96),
						Size = UDim2.fromOffset(BAR_WIDTH, 32),
						BackgroundColor3 = Color3.fromRGB(35, 35, 45),
						ClipsDescendants = true,
						[Fusion.Children] = {
							scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }),
							-- Sweet-spot zone
							scope:New("Frame")({
								Position = zonePos,
								Size = UDim2.fromOffset(ZONE_WIDTH, 32),
								BackgroundColor3 = Color3.fromRGB(55, 195, 65),
								BackgroundTransparency = 0.2,
							}),
							-- Moving indicator
							scope:New("Frame")({
								Position = indPos,
								Size = UDim2.fromOffset(INDICATOR_WIDTH, 32),
								BackgroundColor3 = Color3.fromRGB(255, 255, 255),
							}),
						},
					}),
					-- Status / feedback text
					scope:New("TextLabel")({
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 144),
						Size = UDim2.fromOffset(440, 30),
						BackgroundTransparency = 1,
						Text = statusText,
						TextColor3 = Color3.fromRGB(200, 200, 210),
						TextSize = 16,
						Font = Enum.Font.FredokaOne,
						TextXAlignment = Enum.TextXAlignment.Center,
					}),
					-- Hint
					scope:New("TextLabel")({
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 182),
						Size = UDim2.fromOffset(440, 22),
						BackgroundTransparency = 1,
						Text = hintText,
						TextColor3 = Color3.fromRGB(110, 110, 125),
						TextSize = 13,
						Font = Enum.Font.FredokaOne,
						TextXAlignment = Enum.TextXAlignment.Center,
					}),
				},
			}),
		},
	})

	-- Heartbeat: advance indicator and bounce at edges
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt)
			if finished then
				return
			end
			indX = indX + moveDir * speed * dt
			if indX >= BAR_WIDTH - INDICATOR_WIDTH then
				indX = BAR_WIDTH - INDICATOR_WIDTH
				moveDir = -1
			elseif indX <= 0 then
				indX = 0
				moveDir = 1
			end
			indPos:set(UDim2.fromOffset(math.floor(indX), 0))
			if isAuto then
				local inZone = indX >= zoneX and (indX + INDICATOR_WIDTH) <= (zoneX + ZONE_WIDTH)
				if inZone and not prevInZone then
					tryCatch()
				end
				prevInZone = inZone
			end
		end)
	)

	-- Space to catch
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Space then
				tryCatch()
			end
		end)
	)

	return function()
		for _, conn in connections do
			conn:Disconnect()
		end
	end
end

function CoffeeMachineMinigame.openMinigame(_self)
	if isOpen then
		return
	end
	isOpen = true

	local player = game:GetService("Players").LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	-- Freeze the character for the duration of the minigame
	local character = player.Character
	local humanoid = if character then character:FindFirstChildWhichIsA("Humanoid") else nil
	local savedWalkSpeed = if humanoid then humanoid.WalkSpeed else 16
	local savedJumpPower = if humanoid then humanoid.JumpPower else 50
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end

	local scope = Fusion.scoped(Fusion)

	-- Forward-declared so finish() and the ESC handler can reference each other
	local mountCleanup: (() -> ())?
	local escConn: RBXScriptConnection

	local finished = false
	local function finish(claim: boolean)
		if finished then
			return
		end
		finished = true
		if mountCleanup then
			mountCleanup()
		end
		escConn:Disconnect()
		if humanoid then
			humanoid.WalkSpeed = savedWalkSpeed
			humanoid.JumpPower = savedJumpPower
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		task.delay(0.7, function()
			isOpen = false
			Fusion.doCleanup(scope)
			if claim then
				networker:fire("ClaimReward")
			end
		end)
	end

	local screenGui = scope:New("ScreenGui")({
		Name = "CoffeeMachineMinigame",
		ResetOnSpawn = false,
		DisplayOrder = 10,
		IgnoreGuiInset = true,
		Parent = playerGui,
	})

	mountCleanup = CoffeeMachineMinigame.mount(scope, screenGui, {
		onWin = function(_reset)
			finish(true)
		end,
		onClose = function()
			finish(false)
		end,
		initialStatus = "Press [Space] or tap to catch!",
		hintText = "[Esc] to cancel",
	})

	-- Escape to cancel (game-only; not part of the shared component)
	escConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			finish(false)
		end
	end)
end

return CoffeeMachineMinigame
