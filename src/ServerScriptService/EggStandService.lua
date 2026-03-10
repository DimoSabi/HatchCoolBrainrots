local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EggData = require(ReplicatedStorage.Modules.EggData)
local EggModelData = require(ReplicatedStorage.Modules.EggModelData)

local assetsFolder = ReplicatedStorage:FindFirstChild("BrainrotAssets")
local brainrotPack = assetsFolder and assetsFolder:FindFirstChild("BrainrotPack")

local standsFolder = Workspace:FindFirstChild("EggStands")
if not standsFolder then
	standsFolder = Instance.new("Folder")
	standsFolder.Name = "EggStands"
	standsFolder.Parent = Workspace
end

standsFolder:ClearAllChildren()

local standPositions = {
	StarterEgg = Vector3.new(-16, 3, 0),
	DeluxeEgg = Vector3.new(0, 3, 0),
	MythicEgg = Vector3.new(16, 3, 0),
}

local function findPrimaryPart(model)
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local pp = model:FindFirstChild("HumanoidRootPart")
	if pp and pp:IsA("BasePart") then
		model.PrimaryPart = pp
		return pp
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			model.PrimaryPart = d
			return d
		end
	end
	return nil
end

local function addPromptAndBillboard(targetPart, eggId)
	local eggInfo = EggData[eggId]
	if not eggInfo then return end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HatchPrompt"
	prompt.ActionText = "Hatch"
	prompt.ObjectText = eggInfo.DisplayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("EggId", eggId)
	prompt.Parent = targetPart

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "EggBillboard"
	billboard.Size = UDim2.new(0, 220, 0, 70)
	billboard.StudsOffset = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = targetPart

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
	label.BackgroundTransparency = 0.15
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = eggInfo.DisplayName .. "\nCost: " .. tostring(eggInfo.Cost)
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
end

local function makeFallbackStand(eggId, pos)
	local part = Instance.new("Part")
	part.Name = eggId .. "_Stand"
	part.Size = Vector3.new(6, 6, 6)
	part.Anchored = true
	part.Position = pos
	part.Color = Color3.fromRGB(150, 150, 255)
	part.Parent = standsFolder
	addPromptAndBillboard(part, eggId)
end

for eggId, pos in pairs(standPositions) do
	local modelName = EggModelData[eggId] and EggModelData[eggId].ModelName
	local spawned = false

	if brainrotPack and modelName then
		local source = brainrotPack:FindFirstChild(modelName, true)
		if source and source:IsA("Model") then
			local clone = source:Clone()
			clone.Name = eggId .. "_Stand"
			clone.Parent = standsFolder

			local primary = findPrimaryPart(clone)
			if primary then
				for _, d in ipairs(clone:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = true
					end
				end
				clone:PivotTo(CFrame.new(pos))
				addPromptAndBillboard(primary, eggId)
				spawned = true
			else
				clone:Destroy()
			end
		end
	end

	if not spawned then
		makeFallbackStand(eggId, pos)
	end
end