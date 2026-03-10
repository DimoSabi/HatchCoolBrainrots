local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Modules = ReplicatedStorage:WaitForChild("Modules")

local requestHatchRemote = Remotes:WaitForChild("RequestHatch")
local requestMultiHatchRemote = Remotes:WaitForChild("RequestMultiHatch")
local hatchResultRemote = Remotes:WaitForChild("HatchResult")
local requestEquipRemote = Remotes:WaitForChild("RequestEquipPet")
local requestUnequipRemote = Remotes:WaitForChild("RequestUnequipPet")
local syncPetDataRemote = Remotes:WaitForChild("SyncPetData")
local getShopDataFunction = Remotes:WaitForChild("GetShopData")

local PetData = require(Modules:WaitForChild("PetData"))
local EggData = require(Modules:WaitForChild("EggData"))
local MutationData = require(Modules:WaitForChild("MutationData"))

local assetsFolder = ReplicatedStorage:WaitForChild("BrainrotAssets")
local packFolder = assetsFolder:WaitForChild("BrainrotPack")
local brainrotsFolder = assetsFolder:WaitForChild("Brainrots")
local vfxFolder = packFolder:WaitForChild("Brainrots_VFX")

local clientData = {
	Cash = 0,
	Pets = {},
	EquippedLimit = 3,
	SelectedEggId = "StarterEgg",
	AutoHatchEnabled = false,
	RecentHatches = {},
	DiscoveredVariants = {},
	CollectionFound = 0,
	CollectionTotal = 0,
}

local screenGui
local cashLabel
local hatchButton
local hatch3Button
local hatch8Button
local inventoryButton
local indexButton
local shopButton
local resultLabel
local equippedLabel
local inventoryFrame
local inventoryScrollingFrame
local inventoryTemplateButton
local shopFrame
local shopScrollingFrame
local shopTemplateButton
local indexFrame
local indexScrollingFrame
local recentFrame
local recentLabel
local collectionLabel
local flashFrame
local nearbyEggLabel

local function rarityColor(rarity)
	if rarity == "Common" then
		return Color3.fromRGB(210, 210, 210)
	elseif rarity == "Rare" then
		return Color3.fromRGB(85, 170, 255)
	elseif rarity == "Epic" then
		return Color3.fromRGB(180, 90, 255)
	elseif rarity == "Legendary" then
		return Color3.fromRGB(255, 190, 60)
	elseif rarity == "Secret" then
		return Color3.fromRGB(255, 80, 80)
	end
	return Color3.fromRGB(255, 255, 255)
end

local function mutationColor(mutationName)
	if mutationName == "Gold" then
		return Color3.fromRGB(255, 220, 90)
	elseif mutationName == "Candy" then
		return Color3.fromRGB(255, 130, 200)
	elseif mutationName == "Radioactive" then
		return Color3.fromRGB(90, 255, 120)
	elseif mutationName == "Vulcanic" then
		return Color3.fromRGB(255, 110, 70)
	elseif mutationName == "Diamond" then
		return Color3.fromRGB(120, 230, 255)
	elseif mutationName == "Rainbow" then
		return Color3.fromRGB(220, 140, 255)
	end
	return Color3.fromRGB(255, 255, 255)
end

local function eggColor(eggId)
	if eggId == "StarterEgg" then
		return Color3.fromRGB(255, 170, 60)
	elseif eggId == "DeluxeEgg" then
		return Color3.fromRGB(120, 255, 170)
	elseif eggId == "MythicEgg" then
		return Color3.fromRGB(180, 110, 255)
	end
	return Color3.fromRGB(255, 255, 255)
end

local function stroke(parent, thickness, color, transparency)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(255, 255, 255)
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
	return c
end

local function makeTextButton(parent, name, text, size, position, bg)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Parent = parent
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = bg or Color3.fromRGB(55, 55, 55)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextScaled = true
	button.Font = Enum.Font.GothamBold
	button.Text = text
	button.AutoButtonColor = true
	button.BorderSizePixel = 0
	corner(button, 14)
	stroke(button, 2, Color3.fromRGB(255, 255, 255), 0.65)
	return button
end

local function makeTextLabel(parent, name, text, size, position, bg)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Parent = parent
	label.Size = size
	label.Position = position
	label.BackgroundColor3 = bg or Color3.fromRGB(40, 40, 40)
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.BorderSizePixel = 0
	corner(label, 14)
	stroke(label, 2, Color3.fromRGB(255, 255, 255), 0.7)
	return label
end

local function getVariantKey(petId, mutationName)
	return tostring(petId) .. "::" .. tostring(mutationName or "Normal")
end

local function countEquipped()
	local count = 0
	for _, pet in ipairs(clientData.Pets) do
		if pet.Equipped then
			count += 1
		end
	end
	return count
end

local function flashScreen(color, duration)
	if not flashFrame then return end
	flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flashFrame.BackgroundTransparency = 0.75
	flashFrame.Visible = true

	local tweenIn = TweenService:Create(flashFrame, TweenInfo.new(0.08), {BackgroundTransparency = 0.2})
	local tweenOut = TweenService:Create(flashFrame, TweenInfo.new(duration or 0.45), {BackgroundTransparency = 1})

	tweenIn:Play()
	tweenIn.Completed:Wait()
	tweenOut:Play()
	tweenOut.Completed:Wait()
	flashFrame.Visible = false
end

local function shakeCamera(intensity, steps)
	local originalType = camera.CameraType
	local originalCF = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable

	for _ = 1, (steps or 8) do
		local offset = Vector3.new(
			(math.random() - 0.5) * 2 * intensity,
			(math.random() - 0.5) * 2 * intensity,
			(math.random() - 0.5) * 2 * intensity
		)
		camera.CFrame = originalCF + offset
		task.wait(0.03)
	end

	camera.CFrame = originalCF
	camera.CameraType = originalType
end

local function getModelSourceForResult(petId, mutationName)
	local petInfo = PetData[petId]
	if not petInfo then return nil end

	local mutationInfo = MutationData[mutationName or "Normal"]
	local folderName = mutationInfo and mutationInfo.FolderName or "Normal"

	local mutationFolder = brainrotsFolder:FindFirstChild(folderName)
	if mutationFolder then
		local exact = mutationFolder:FindFirstChild(petInfo.ModelName)
		if exact then
			return exact
		end
	end

	local normalFolder = brainrotsFolder:FindFirstChild("Normal")
	return normalFolder and normalFolder:FindFirstChild(petInfo.ModelName) or nil
end

local function findPrimaryPart(model)
	if model.PrimaryPart then
		return model.PrimaryPart
	end

	local root = model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		model.PrimaryPart = root
		return root
	end

	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			model.PrimaryPart = d
			return d
		end
	end

	return nil
end

local function playMutationVFX(vfxName, count)
	if not vfxName then return end

	local source = vfxFolder:FindFirstChild(vfxName)
	if not source then return end

	local character = player.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	for _ = 1, (count or 2) do
		local clone = source:Clone()
		clone.Parent = workspace
		local offset = Vector3.new(math.random(-6, 6), math.random(0, 4), math.random(-6, 6))

		if clone:IsA("BasePart") then
			clone.Anchored = true
			clone.CanCollide = false
			clone.CFrame = hrp.CFrame + offset
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("ParticleEmitter") then
					d:Emit(30)
				end
			end
			Debris:AddItem(clone, 3)
		elseif clone:IsA("Model") then
			clone:PivotTo(CFrame.new(hrp.Position + offset))
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("ParticleEmitter") then
					d:Emit(30)
				end
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
				end
			end
			Debris:AddItem(clone, 3)
		end
	end
end

local function playHatchCinematic(result)
	local character = player.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local source = getModelSourceForResult(result.PetId, result.Mutation or "Normal")
	if not source then return end

	local clone = source:Clone()
	clone.Parent = workspace

	local primary = findPrimaryPart(clone)
	if not primary then
		clone:Destroy()
		return
	end

	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end

	local revealPos = hrp.Position + hrp.CFrame.LookVector * -7 + Vector3.new(0, 2.5, 0)
	clone:PivotTo(CFrame.new(revealPos))

	local originalType = camera.CameraType
	local originalCF = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(revealPos + Vector3.new(0, 2, 8), revealPos)

	local big = result.Rarity == "Legendary" or result.Rarity == "Secret" or (result.Mutation and result.Mutation ~= "Normal")
	if big then
		flashScreen((result.Mutation and result.Mutation ~= "Normal") and mutationColor(result.Mutation) or rarityColor(result.Rarity), 0.5)
		shakeCamera(0.35, 10)
	end

	local spinTween = TweenService:Create(clone.PrimaryPart, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = clone.PrimaryPart.CFrame * CFrame.Angles(0, math.rad(280), 0)
	})
	spinTween:Play()

	if result.MutationVFXName then
		playMutationVFX(result.MutationVFXName, big and 4 or 2)
	end

	task.wait(big and 1.35 or 0.9)

	camera.CameraType = originalType
	camera.CFrame = originalCF
	clone:Destroy()
end

local function updateRecentLabel()
	if #clientData.RecentHatches == 0 then
		recentLabel.Text = "Recent:\nNone"
		return
	end

	local lines = {}
	for _, entry in ipairs(clientData.RecentHatches) do
		local petInfo = PetData[entry.PetId]
		local petName = petInfo and petInfo.DisplayName or "Unknown"
		local mutationText = entry.Mutation and entry.Mutation ~= "Normal" and (entry.Mutation .. " ") or ""
		table.insert(lines, mutationText .. petName)
	end

	recentLabel.Text = "Recent:\n" .. table.concat(lines, "\n")
end

local function updateLabels()
	cashLabel.Text = "Cash: " .. tostring(clientData.Cash or 0)
	equippedLabel.Text = "Equipped: " .. tostring(countEquipped()) .. "/" .. tostring(clientData.EquippedLimit or 3)
	collectionLabel.Text = string.format("Collection: %d/%d", clientData.CollectionFound or 0, clientData.CollectionTotal or 0)

	local eggInfo = EggData[clientData.SelectedEggId or "StarterEgg"] or EggData.StarterEgg
	nearbyEggLabel.Text = string.format("Current Egg: %s (%d)", eggInfo.DisplayName, eggInfo.Cost)
	nearbyEggLabel.BackgroundColor3 = eggColor(eggInfo.Id)

	hatchButton.BackgroundColor3 = eggColor(eggInfo.Id)
	hatch3Button.BackgroundColor3 = eggColor(eggInfo.Id)
	hatch8Button.BackgroundColor3 = eggColor(eggInfo.Id)

	updateRecentLabel()
end

local function flashResult(message, color)
	resultLabel.Text = message or ""
	resultLabel.TextColor3 = color or Color3.new(1, 1, 1)
	resultLabel.Visible = true

	task.spawn(function()
		local thisMessage = resultLabel.Text
		task.wait(3)
		if resultLabel.Text == thisMessage then
			resultLabel.Visible = false
		end
	end)
end

local function clearButtons(scrollingFrame, templateButton)
	for _, child in ipairs(scrollingFrame:GetChildren()) do
		if child:IsA("GuiObject") and child ~= templateButton then
			child:Destroy()
		end
	end
end

local function updateCanvasSize(scrollingFrame)
	local layout = scrollingFrame:FindFirstChildOfClass("UIListLayout")
	if layout then
		scrollingFrame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
	end
end

local function renderInventory()
	clearButtons(inventoryScrollingFrame, inventoryTemplateButton)

	for _, pet in ipairs(clientData.Pets) do
		local petInfo = PetData[pet.PetId]
		if petInfo then
			local row = inventoryTemplateButton:Clone()
			row.Visible = true
			row.Parent = inventoryScrollingFrame
			row.Name = pet.Uid

			local mutationName = pet.Mutation or "Normal"
			local rowColor = mutationName ~= "Normal" and mutationColor(mutationName) or rarityColor(petInfo.Rarity)
			row.BackgroundColor3 = rowColor

			local base = petInfo.BaseIncomeMultiplier or petInfo.IncomeMultiplier or 1
			local mutationInfo = MutationData[mutationName]
			local finalMult = base * (mutationInfo and mutationInfo.IncomeMultiplier or 1)

			local title = petInfo.DisplayName
			if mutationName ~= "Normal" then
				title = mutationName .. " " .. title
			end

			local tags = {}
			if pet.Equipped then table.insert(tags, "EQUIPPED") end
			if pet.Locked then table.insert(tags, "LOCKED") end
			local tagText = #tags > 0 and (" | " .. table.concat(tags, " | ")) or ""

			row.Text = string.format("%s\n%s • Final x%.2f%s", title, petInfo.Rarity, finalMult, tagText)
			row.TextScaled = false
			row.TextWrapped = true
			row.TextSize = 15

			row.MouseButton1Click:Connect(function()
				if pet.Equipped then
					requestUnequipRemote:FireServer(pet.Uid)
				else
					requestEquipRemote:FireServer(pet.Uid)
				end
			end)
		end
	end

	task.defer(function()
		updateCanvasSize(inventoryScrollingFrame)
	end)
end

local mutationOrder = {"Normal", "Gold", "Candy", "Radioactive", "Vulcanic", "Diamond", "Rainbow"}

local function renderIndex()
	indexScrollingFrame:ClearAllChildren()

	local layout = Instance.new("UIListLayout")
	layout.Parent = indexScrollingFrame
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder

	local petEntries = {}
	for petId, info in pairs(PetData) do
		table.insert(petEntries, {PetId = petId, Info = info})
	end

	table.sort(petEntries, function(a, b)
		local order = {Common = 1, Rare = 2, Epic = 3, Legendary = 4, Secret = 5}
		local ra = order[a.Info.Rarity] or 0
		local rb = order[b.Info.Rarity] or 0
		if ra ~= rb then return ra < rb end
		return a.Info.DisplayName < b.Info.DisplayName
	end)

	for _, petEntry in ipairs(petEntries) do
		for _, mutationName in ipairs(mutationOrder) do
			local key = getVariantKey(petEntry.PetId, mutationName)
			local found = clientData.DiscoveredVariants[key] == true

			local row = Instance.new("TextLabel")
			row.Size = UDim2.new(1, -10, 0, 42)
			row.Parent = indexScrollingFrame
			row.BorderSizePixel = 0
			row.Font = Enum.Font.GothamBold
			row.TextScaled = true

			if found then
				row.BackgroundColor3 = mutationName ~= "Normal" and mutationColor(mutationName) or rarityColor(petEntry.Info.Rarity)
				row.TextColor3 = Color3.fromRGB(255, 255, 255)
				row.Text = string.format("%s %s | %s | FOUND", mutationName ~= "Normal" and mutationName or "", petEntry.Info.DisplayName, petEntry.Info.Rarity)
			else
				row.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
				row.TextColor3 = Color3.fromRGB(170, 170, 170)
				row.Text = string.format("??? | %s Mutation | %s", mutationName, petEntry.Info.Rarity)
			end

			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 10)
			c.Parent = row
		end
	end

	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		indexScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
	end)
	task.defer(function()
		indexScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
	end)
end

local function renderShop()
	shopScrollingFrame:ClearAllChildren()

	local layout = Instance.new("UIListLayout")
	layout.Parent = shopScrollingFrame
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder

	local success, items = pcall(function()
		return getShopDataFunction:InvokeServer()
	end)
	if not success or type(items) ~= "table" then
		return
	end

	for _, item in ipairs(items) do
		local btn = makeTextButton(shopScrollingFrame, item.Id, item.DisplayName .. "\n" .. item.Description, UDim2.new(1, -10, 0, 65), UDim2.new(0, 5, 0, 0), Color3.fromRGB(255, 90, 140))
		btn.TextScaled = false
		btn.TextWrapped = true
		btn.TextSize = 16
		btn.MouseButton1Click:Connect(function()
			local passId = tonumber(item.GamepassId) or 0
			if passId > 0 then
				MarketplaceService:PromptGamePassPurchase(player, passId)
			end
		end)
	end
end

local function buildUI()
	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "MainGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	flashFrame = Instance.new("Frame")
	flashFrame.Size = UDim2.new(1, 0, 1, 0)
	flashFrame.BackgroundTransparency = 1
	flashFrame.Visible = false
	flashFrame.ZIndex = 999
	flashFrame.Parent = screenGui

	cashLabel = makeTextLabel(screenGui, "CashLabel", "Cash: 0", UDim2.new(0, 260, 0, 55), UDim2.new(0.5, -130, 0, 20), Color3.fromRGB(45, 120, 60))
	equippedLabel = makeTextLabel(screenGui, "EquippedLabel", "Equipped: 0/3", UDim2.new(0, 220, 0, 50), UDim2.new(1, -240, 0, 20), Color3.fromRGB(60, 60, 90))
	collectionLabel = makeTextLabel(screenGui, "CollectionLabel", "Collection: 0/0", UDim2.new(0, 220, 0, 45), UDim2.new(0.5, -110, 0, 85), Color3.fromRGB(40, 80, 120))
	resultLabel = makeTextLabel(screenGui, "ResultLabel", "", UDim2.new(0, 500, 0, 60), UDim2.new(0.5, -250, 0, 140), Color3.fromRGB(35, 35, 35))
	resultLabel.Visible = false

	nearbyEggLabel = makeTextLabel(screenGui, "NearbyEggLabel", "Current Egg: Starter Brainrot Egg (25)", UDim2.new(0, 360, 0, 45), UDim2.new(0.5, -180, 0, 200), Color3.fromRGB(255, 170, 60))

	recentFrame = Instance.new("Frame")
	recentFrame.Size = UDim2.new(0, 420, 0, 105)
	recentFrame.Position = UDim2.new(0.5, -210, 0, 255)
	recentFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	recentFrame.BorderSizePixel = 0
	recentFrame.Parent = screenGui
	corner(recentFrame, 14)
	stroke(recentFrame, 2, Color3.fromRGB(255,255,255), 0.7)

	recentLabel = makeTextLabel(recentFrame, "RecentLabel", "Recent:\nNone", UDim2.new(1, -10, 1, -10), UDim2.new(0, 5, 0, 5), Color3.fromRGB(40, 40, 60))

	hatchButton = makeTextButton(screenGui, "HatchButton", "Hatch 1", UDim2.new(0, 180, 0, 60), UDim2.new(0.5, -280, 1, -85), Color3.fromRGB(255, 170, 60))
	hatch3Button = makeTextButton(screenGui, "Hatch3Button", "Hatch x3", UDim2.new(0, 180, 0, 60), UDim2.new(0.5, -90, 1, -85), Color3.fromRGB(255, 170, 60))
	hatch8Button = makeTextButton(screenGui, "Hatch8Button", "Hatch x8", UDim2.new(0, 180, 0, 60), UDim2.new(0.5, 100, 1, -85), Color3.fromRGB(255, 170, 60))

	inventoryButton = makeTextButton(screenGui, "InventoryButton", "Inventory", UDim2.new(0, 140, 0, 55), UDim2.new(0, 20, 1, -80), Color3.fromRGB(70, 110, 255))
	indexButton = makeTextButton(screenGui, "IndexButton", "Index", UDim2.new(0, 140, 0, 55), UDim2.new(0, 170, 1, -80), Color3.fromRGB(90, 150, 220))
	shopButton = makeTextButton(screenGui, "ShopButton", "Shop", UDim2.new(0, 150, 0, 55), UDim2.new(1, -170, 1, -80), Color3.fromRGB(255, 90, 140))

	inventoryFrame = Instance.new("Frame")
	inventoryFrame.Size = UDim2.new(0, 500, 0, 420)
	inventoryFrame.Position = UDim2.new(0, 20, 0.5, -210)
	inventoryFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	inventoryFrame.Visible = false
	inventoryFrame.Parent = screenGui
	corner(inventoryFrame, 16)
	stroke(inventoryFrame, 2, Color3.fromRGB(255,255,255), 0.65)

	makeTextLabel(inventoryFrame, "Title", "Pets", UDim2.new(1, -20, 0, 45), UDim2.new(0, 10, 0, 10), Color3.fromRGB(45,45,45))

	inventoryScrollingFrame = Instance.new("ScrollingFrame")
	inventoryScrollingFrame.Size = UDim2.new(1, -20, 1, -65)
	inventoryScrollingFrame.Position = UDim2.new(0, 10, 0, 55)
	inventoryScrollingFrame.BackgroundColor3 = Color3.fromRGB(20,20,20)
	inventoryScrollingFrame.BorderSizePixel = 0
	inventoryScrollingFrame.CanvasSize = UDim2.new(0,0,0,0)
	inventoryScrollingFrame.ScrollBarThickness = 8
	inventoryScrollingFrame.Parent = inventoryFrame
	corner(inventoryScrollingFrame, 12)

	local invLayout = Instance.new("UIListLayout")
	invLayout.Parent = inventoryScrollingFrame
	invLayout.Padding = UDim.new(0, 8)
	invLayout.SortOrder = Enum.SortOrder.LayoutOrder
	invLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		updateCanvasSize(inventoryScrollingFrame)
	end)

	inventoryTemplateButton = makeTextButton(inventoryScrollingFrame, "TemplateButton", "Pet", UDim2.new(1, -10, 0, 58), UDim2.new(0, 5, 0, 0), Color3.fromRGB(70,70,70))
	inventoryTemplateButton.Visible = false
	inventoryTemplateButton.TextScaled = false
	inventoryTemplateButton.TextWrapped = true
	inventoryTemplateButton.TextSize = 15

	indexFrame = Instance.new("Frame")
	indexFrame.Size = UDim2.new(0, 460, 0, 520)
	indexFrame.Position = UDim2.new(0, 540, 0.5, -260)
	indexFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
	indexFrame.Visible = false
	indexFrame.Parent = screenGui
	corner(indexFrame, 16)
	stroke(indexFrame, 2, Color3.fromRGB(255,255,255), 0.65)

	makeTextLabel(indexFrame, "IndexTitle", "Mutation Index", UDim2.new(1, -20, 0, 45), UDim2.new(0, 10, 0, 10), Color3.fromRGB(50,50,70))

	indexScrollingFrame = Instance.new("ScrollingFrame")
	indexScrollingFrame.Size = UDim2.new(1, -20, 1, -65)
	indexScrollingFrame.Position = UDim2.new(0, 10, 0, 55)
	indexScrollingFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
	indexScrollingFrame.BorderSizePixel = 0
	indexScrollingFrame.CanvasSize = UDim2.new(0,0,0,0)
	indexScrollingFrame.ScrollBarThickness = 8
	indexScrollingFrame.Parent = indexFrame
	corner(indexScrollingFrame, 12)

	shopFrame = Instance.new("Frame")
	shopFrame.Size = UDim2.new(0, 420, 0, 380)
	shopFrame.Position = UDim2.new(1, -440, 0.5, -190)
	shopFrame.BackgroundColor3 = Color3.fromRGB(35, 20, 30)
	shopFrame.Visible = false
	shopFrame.Parent = screenGui
	corner(shopFrame, 16)
	stroke(shopFrame, 2, Color3.fromRGB(255,255,255), 0.65)

	makeTextLabel(shopFrame, "ShopTitle", "Shop", UDim2.new(1, -20, 0, 45), UDim2.new(0, 10, 0, 10), Color3.fromRGB(70,30,50))

	shopScrollingFrame = Instance.new("ScrollingFrame")
	shopScrollingFrame.Size = UDim2.new(1, -20, 1, -65)
	shopScrollingFrame.Position = UDim2.new(0, 10, 0, 55)
	shopScrollingFrame.BackgroundColor3 = Color3.fromRGB(20,20,20)
	shopScrollingFrame.BorderSizePixel = 0
	shopScrollingFrame.CanvasSize = UDim2.new(0,0,0,0)
	shopScrollingFrame.ScrollBarThickness = 8
	shopScrollingFrame.Parent = shopFrame
	corner(shopScrollingFrame, 12)

	hatchButton.MouseButton1Click:Connect(function()
		requestHatchRemote:FireServer({EggId = clientData.SelectedEggId})
	end)

	hatch3Button.MouseButton1Click:Connect(function()
		requestMultiHatchRemote:FireServer({EggId = clientData.SelectedEggId, Count = 3})
	end)

	hatch8Button.MouseButton1Click:Connect(function()
		requestMultiHatchRemote:FireServer({EggId = clientData.SelectedEggId, Count = 8})
	end)

	inventoryButton.MouseButton1Click:Connect(function()
		inventoryFrame.Visible = not inventoryFrame.Visible
	end)

	indexButton.MouseButton1Click:Connect(function()
		indexFrame.Visible = not indexFrame.Visible
		if indexFrame.Visible then
			renderIndex()
		end
	end)

	shopButton.MouseButton1Click:Connect(function()
		shopFrame.Visible = not shopFrame.Visible
		if shopFrame.Visible then
			renderShop()
		end
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, promptPlayer)
		if promptPlayer ~= player then return end
		local eggId = prompt:GetAttribute("EggId")
		if eggId then
			requestHatchRemote:FireServer({EggId = eggId})
		end
	end)
end

buildUI()
updateLabels()
renderInventory()
renderIndex()

syncPetDataRemote.OnClientEvent:Connect(function(serverData)
	clientData.Cash = serverData.Cash or 0
	clientData.Pets = serverData.Pets or {}
	clientData.EquippedLimit = serverData.EquippedLimit or 3
	clientData.SelectedEggId = serverData.SelectedEggId or "StarterEgg"
	clientData.AutoHatchEnabled = serverData.AutoHatchEnabled == true
	clientData.RecentHatches = serverData.RecentHatches or {}
	clientData.DiscoveredVariants = serverData.DiscoveredVariants or {}
	clientData.CollectionFound = serverData.CollectionFound or 0
	clientData.CollectionTotal = serverData.CollectionTotal or 0

	updateLabels()
	renderInventory()
	if indexFrame.Visible then
		renderIndex()
	end
end)

hatchResultRemote.OnClientEvent:Connect(function(result)
	if not result then return end

	if result.MultiHatch then
		local hadBig = false
		for _, entry in ipairs(result.Results or {}) do
			if entry.MutationVFXName then
				playMutationVFX(entry.MutationVFXName, 2)
			end
			if entry.Rarity == "Legendary" or entry.Rarity == "Secret" or (entry.Mutation and entry.Mutation ~= "Normal") then
				hadBig = true
			end
		end

		if hadBig then
			flashScreen(Color3.fromRGB(255,255,255), 0.45)
			shakeCamera(0.35, 10)
		end

		flashResult(result.Message or "Multi hatch complete!", Color3.fromRGB(255,255,255))
		return
	end

	local color = Color3.fromRGB(255, 255, 255)
	if result.Mutation and result.Mutation ~= "Normal" then
		color = mutationColor(result.Mutation)
	elseif result.Rarity then
		color = rarityColor(result.Rarity)
	end

	if result.Success then
		task.spawn(function()
			playHatchCinematic(result)
		end)
	end

	if result.Mutation and result.Mutation ~= "Normal" then
		flashResult(result.Mutation .. " " .. (result.PetName or "Unknown") .. "!", color)
	elseif result.Rarity == "Secret" then
		flashResult("SECRET!!! " .. (result.PetName or "Unknown"), Color3.fromRGB(255, 80, 80))
	elseif result.Rarity == "Legendary" then
		flashResult("LEGENDARY! " .. (result.PetName or "Unknown"), Color3.fromRGB(255, 190, 60))
	elseif result.Message then
		flashResult(result.Message, color)
	end
end)lalala