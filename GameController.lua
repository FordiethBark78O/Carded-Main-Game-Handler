local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for CardDisplayGui template
local cardDisplayGui = playerGui:WaitForChild("CardDisplayGui")
local cardTemplate = cardDisplayGui:WaitForChild("ImageButton")
local whooshSound = cardDisplayGui:WaitForChild("Whoosh")
local selectSound = cardDisplayGui:WaitForChild("Select")
local deselectSound = cardDisplayGui:WaitForChild("Deselect")

-- Wait for modules to load
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GridManager = require(Modules:WaitForChild("GridManager"))
local GameRules = require(Modules:WaitForChild("GameRules"))

-- Hand Management
local Hand = {}
local SelectedCardIndex = nil
local MAX_HAND_SIZE = 9
local cardButtons = {}

-- Game state
local gridManager = GridManager.new()
local totalEnergy = 0
local currentRound = 0
local placementsThisRound = 0

-- Round settings
local CARDS_TO_DRAW_PER_ROUND = 2


local screenGui = Instance.new("ScreenGui")
screenGui.Name = "CardedGameGUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

-- Grid Frame
local CELL_SIZE = 70
local CELL_PADDING = 10
local GRID_SIZE = 8

local gridFrame = Instance.new("Frame")
gridFrame.Name = "GridFrame"
gridFrame.Size = UDim2.new(0, (CELL_SIZE + CELL_PADDING) * GRID_SIZE + CELL_PADDING, 0, (CELL_SIZE + CELL_PADDING) * GRID_SIZE + CELL_PADDING)
gridFrame.Position = UDim2.new(0.5, -gridFrame.Size.X.Offset/2, 0.5, -gridFrame.Size.Y.Offset/2 - 50)
gridFrame.AnchorPoint = Vector2.new(0.5, 0.5)
gridFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
gridFrame.BorderSizePixel = 2
gridFrame.BorderColor3 = Color3.fromRGB(100, 100, 100)
gridFrame.Parent = screenGui

-- Energy Display
local energyLabel = Instance.new("TextLabel")
energyLabel.Size = UDim2.new(0, 250, 0, 60)
energyLabel.Position = UDim2.new(0.5, -125, 0, 20)
energyLabel.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
energyLabel.BorderSizePixel = 2
energyLabel.Text = "? Energy: 0"
energyLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
energyLabel.Font = Enum.Font.GothamBold
energyLabel.TextSize = 28
energyLabel.Parent = screenGui

-- Round Info Display
local roundLabel = Instance.new("TextLabel")
roundLabel.Size = UDim2.new(0, 250, 0, 40)
roundLabel.Position = UDim2.new(0.5, 150, 0, 30)
roundLabel.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
roundLabel.BorderSizePixel = 2
roundLabel.Text = "Round 1 | Placements: 0"
roundLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
roundLabel.Font = Enum.Font.GothamBold
roundLabel.TextSize = 18
roundLabel.Parent = screenGui

-- End Round Button
local endRoundButton = Instance.new("TextButton")
endRoundButton.Size = UDim2.new(0, 150, 0, 50)
endRoundButton.Position = UDim2.new(0.5, 150, 0, 80)
endRoundButton.BackgroundColor3 = Color3.fromRGB(200, 100, 100)
endRoundButton.BorderSizePixel = 2
endRoundButton.Text = "End Round"
endRoundButton.TextColor3 = Color3.fromRGB(255, 255, 255)
endRoundButton.Font = Enum.Font.GothamBold
endRoundButton.TextSize = 20
endRoundButton.Parent = screenGui

-- Cards will be placed directly on screenGui (no container frame)

-- Create grid cells
local gridCells = {}

for x = 1, GRID_SIZE do
	gridCells[x] = {}
	for y = 1, GRID_SIZE do
		local cell = Instance.new("TextButton")
		cell.Name = "Cell_" .. x .. "_" .. y
		cell.Size = UDim2.new(0, CELL_SIZE, 0, CELL_SIZE)
		cell.Position = UDim2.new(0, CELL_PADDING + (x - 1) * (CELL_SIZE + CELL_PADDING), 0, CELL_PADDING + (y - 1) * (CELL_SIZE + CELL_PADDING))
		cell.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
		cell.BorderSizePixel = 2
		cell.BorderColor3 = Color3.fromRGB(80, 80, 80)
		cell.Text = ""
		cell.TextColor3 = Color3.fromRGB(255, 255, 255)
		cell.Font = Enum.Font.GothamBold
		cell.TextSize = 36
		cell.Parent = gridFrame

		gridCells[x][y] = cell

		cell.MouseButton1Click:Connect(function()
			onCellClick(x, y)
		end)
	end
end


function hoverCard(btn)
	if btn:GetAttribute("IsSelected") then return end

	local baseX = btn:GetAttribute("BaseX")
	local baseY = btn:GetAttribute("BaseY")
	local rotation = btn:GetAttribute("Rotation")
	local angleRad = math.rad(rotation)

	local liftDistance = 80 * 0.2  -- 20% of select lift
	local liftX = math.sin(angleRad) * liftDistance
	local liftY = -math.cos(angleRad) * liftDistance

	local hoverPosition = UDim2.new(0, baseX + liftX, 0, baseY + liftY)

	local tweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(btn, tweenInfo, {Position = hoverPosition})
	tween:Play()
end

function unhoverCard(btn)
	if btn:GetAttribute("IsSelected") then return end

	local baseX = btn:GetAttribute("BaseX")
	local baseY = btn:GetAttribute("BaseY")
	local basePosition = UDim2.new(0, baseX, 0, baseY)

	local tweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(btn, tweenInfo, {Position = basePosition})
	tween:Play()
end


function drawCards(count)
	local drawn = 0
	local newCardIndices = {}

	for i = 1, count do
		if #Hand >= MAX_HAND_SIZE then
			print("Hand is full! Cannot draw more cards.")
			break
		end

		local card = math.random(1, 9)
		table.insert(Hand, card)
		drawn = drawn + 1
		table.insert(newCardIndices, #Hand)
	end

	print("Drew " .. drawn .. " card(s)")
	updateHandDisplay()

	-- Animate new cards with elastic entry
	for i, cardIndex in ipairs(newCardIndices) do
		task.delay((i - 1) * 0.1, function()
			animateCardEntry(cardIndex)
		end)
	end

	return drawn
end

function animateCardEntry(index)
	local btn = cardButtons[index]
	if not btn then return end

	local baseX = btn:GetAttribute("BaseX")
	local baseY = btn:GetAttribute("BaseY")
	local finalPosition = UDim2.new(0, baseX, 0, baseY)

	-- Start from below (just 200 pixels down)
	btn.Position = UDim2.new(0, baseX, 0, baseY + 200)

	-- Play both whoosh and select sounds together
	whooshSound:Play()
	selectSound:Play()

	-- Elastic animation that slows near the end
	local tweenInfo = TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
	local tween = TweenService:Create(btn, tweenInfo, {Position = finalPosition})
	tween:Play()
end

function updateHandDisplay()
	-- Clear existing card buttons
	for _, child in ipairs(screenGui:GetChildren()) do
		if child.Name:match("^CardButton_") then
			child:Destroy()
		end
	end
	cardButtons = {}

	local numCards = #Hand
	if numCards == 0 then
		return
	end

	-- Card settings (1:1 aspect ratio, large size)
	local cardSize = 150
	local rotationPerCard = 4

	-- Fan center position at bottom of screen
	local centerX = screenGui.AbsoluteSize.X / 2
	local centerY = screenGui.AbsoluteSize.Y * 3 + 50

	-- Calculate total angle span
	local totalFanAngle = (numCards - 1) * rotationPerCard

	for i, cardValue in ipairs(Hand) do
		-- Clone card from template
		local btn = cardTemplate:Clone()
		btn.Name = "CardButton_" .. i
		btn.Size = UDim2.new(0, cardSize, 0, cardSize)
		btn.Visible = true
		btn.ZIndex = i

		-- Calculate rotation for this card centered around middle
		local rotation = -(totalFanAngle / 2) + (i - 1) * rotationPerCard
		btn.Rotation = rotation

		-- Calculate position along arc with larger radius for spacing
		local angleRad = math.rad(rotation)
		local radius = 1250
		local xPos = centerX + math.sin(angleRad) * radius
		local yPos = centerY - math.cos(angleRad) * radius

		-- Store base position and angle
		btn:SetAttribute("BaseX", xPos)
		btn:SetAttribute("BaseY", yPos)
		btn:SetAttribute("Rotation", rotation)
		btn:SetAttribute("CardIndex", i)

		local basePosition = UDim2.new(0, xPos, 0, yPos)
		btn.Position = basePosition
		btn.AnchorPoint = Vector2.new(0.5, 0.5)

		-- Update the TextLabel with card number
		local textLabel = btn:FindFirstChildOfClass("TextLabel")
		if textLabel then
			textLabel.Text = tostring(cardValue)
			textLabel.ZIndex = i + 1
		end

		-- Set initial color
		btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

		btn.Parent = screenGui
		cardButtons[i] = btn

		-- Hover sound effect
		btn.MouseEnter:Connect(function()
			whooshSound:Play()
			hoverCard(btn)
		end)

		btn.MouseLeave:Connect(function()
			unhoverCard(btn)
		end)


		-- Selection toggle with sound effects and animations
		btn.MouseButton1Click:Connect(function()
			local clickedIndex = btn:GetAttribute("CardIndex")

			if SelectedCardIndex == clickedIndex then
				-- Deselect current card
				deselectCard(clickedIndex)
			elseif SelectedCardIndex ~= nil then
				-- Switch selection: deselect old, select new simultaneously
				local oldIndex = SelectedCardIndex
				SelectedCardIndex = clickedIndex

				-- Play both animations simultaneously
				task.spawn(function()
					deselectCard(oldIndex, true)
				end)
				task.spawn(function()
					selectCard(clickedIndex)
				end)
			else
				-- Select new card
				SelectedCardIndex = clickedIndex
				selectCard(clickedIndex)
			end
		end)
	end
end

function selectCard(index)
	local btn = cardButtons[index]
	if not btn then return end
	
	btn:SetAttribute("IsSelected", true)


	local baseX = btn:GetAttribute("BaseX")
	local baseY = btn:GetAttribute("BaseY")
	local rotation = btn:GetAttribute("Rotation")
	local angleRad = math.rad(rotation)

	-- Visual feedback
	btn.BackgroundColor3 = Color3.fromRGB(100, 200, 100)

	-- Play select sound
	selectSound:Play()

	-- Move card up in local direction (facing direction)
	local liftDistance = 80
	local liftX = math.sin(angleRad) * liftDistance
	local liftY = -math.cos(angleRad) * liftDistance
	local liftedPosition = UDim2.new(0, baseX + liftX, 0, baseY + liftY)

	-- Smooth animation with Quad Out easing
	local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(btn, tweenInfo, {Position = liftedPosition})
	tween:Play()
end

function deselectCard(index, skipStateUpdate)
	local btn = cardButtons[index]
	if not btn then return end
	
	btn:SetAttribute("IsSelected", false)


	local baseX = btn:GetAttribute("BaseX")
	local baseY = btn:GetAttribute("BaseY")
	local basePosition = UDim2.new(0, baseX, 0, baseY)

	-- Visual feedback
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)

	-- Play deselect sound
	deselectSound:Play()

	-- Return card to base position with smooth animation
	local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(btn, tweenInfo, {Position = basePosition})
	tween:Play()

	-- Update state if not switching
	if not skipStateUpdate then
		SelectedCardIndex = nil
	end
end

function updateGridDisplay()
	for x = 1, GRID_SIZE do
		for y = 1, GRID_SIZE do
			local value = gridManager:GetValue(x, y)
			local cell = gridCells[x][y]

			if value then
				cell.Text = tostring(value)
				cell.BackgroundColor3 = Color3.fromRGB(80, 120, 200)
			else
				cell.Text = ""
				cell.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
			end
		end
	end
end

function updateEnergyDisplay()
	energyLabel.Text = "? Energy: " .. math.floor(totalEnergy)
end

function updateRoundDisplay()
	roundLabel.Text = string.format("Round %d | Placements: %d", currentRound, placementsThisRound)
end

function startNewRound()
	currentRound = currentRound + 1
	placementsThisRound = 0

	print("\n========== ROUND " .. currentRound .. " START ==========")
	print("You can place any number of cards this round (0-9).")
	print("Drawing " .. CARDS_TO_DRAW_PER_ROUND .. " cards...")

	drawCards(CARDS_TO_DRAW_PER_ROUND)
	updateRoundDisplay()
end

function endRound()
	print("\n========== ROUND " .. currentRound .. " END ==========")
	print("Placements made: " .. placementsThisRound)
	print("Total Energy: " .. totalEnergy)

	-- Start next round
	startNewRound()
end


function onCellClick(x, y)
	if not SelectedCardIndex then
		print("No card selected!")
		return
	end

	if gridManager:IsOccupied(x, y) then
		print("Cell already occupied!")
		return
	end

	-- Store indices before removal for animation
	local remainingIndices = {}
	for i = 1, #Hand do
		if i ~= SelectedCardIndex then
			table.insert(remainingIndices, i)
		end
	end

	-- Use card from hand
	local cardValue = Hand[SelectedCardIndex]
	table.remove(Hand, SelectedCardIndex)
	SelectedCardIndex = nil
	updateHandDisplay()

	-- Animate remaining cards with elastic entry (reposition animation)
	for i, _ in ipairs(Hand) do
		task.delay((i - 1) * 0.08, function()
			animateCardEntry(i)
		end)
	end

	if not cardValue then
		print("Failed to use card!")
		return
	end

	-- Place the tile
	gridManager:PlaceNumber(x, y, cardValue)
	placementsThisRound = placementsThisRound + 1

	updateGridDisplay()
	updateRoundDisplay()

	-- Detect reactions
	local reactions = GameRules.DetectReactions(gridManager, x, y)

	-- Process reactions
	print("\n=== REACTIONS ===")
	for i, reaction in ipairs(reactions) do
		local valuesStr = table.concat(reaction.Values, "-")
		print(string.format("%d. %s: [%s] ? %d energy", i, reaction.Type, valuesStr, reaction.Energy))
		totalEnergy = totalEnergy + reaction.Energy
	end
	print("Total Energy: " .. totalEnergy)
	print("Placements this round: " .. placementsThisRound)
	print("================\n")

	updateEnergyDisplay()
end

-- End Round Button Handler
endRoundButton.MouseButton1Click:Connect(function()
	endRound()
end)



print("=== CARDED GAME ===")
print("Round System:")
print("- Place any number of cards per round (0-9)")
print("- Draw " .. CARDS_TO_DRAW_PER_ROUND .. " cards at the start of each round")
print("- Click 'End Round' to finish and start the next round")
print("\nStarting game...")


drawCards(2)
startNewRound()