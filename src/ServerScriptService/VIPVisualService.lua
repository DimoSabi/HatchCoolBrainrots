local Players = game:GetService("Players")

local function removeExistingVIPTag(character)
	local head = character and character:FindFirstChild("Head")
	if not head then return end

	local old = head:FindFirstChild("VIPTag")
	if old then
		old:Destroy()
	end
end

local function addVIPTag(character)
	local head = character and character:FindFirstChild("Head")
	if not head then return end

	removeExistingVIPTag(character)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "VIPTag"
	billboard.Size = UDim2.new(0, 100, 0, 30)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = head

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 0
	label.BackgroundColor3 = Color3.fromRGB(255, 215, 80)
	label.TextColor3 = Color3.fromRGB(50, 30, 0)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "VIP"
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		task.wait(0.5)

		if _G.MonetizationService and _G.MonetizationService:OwnsVIP(player) then
			addVIPTag(character)
		else
			removeExistingVIPTag(character)
		end
	end)
end)

for _, player in ipairs(Players:GetPlayers()) do
	if player.Character then
		task.spawn(function()
			task.wait(0.5)
			if _G.MonetizationService and _G.MonetizationService:OwnsVIP(player) then
				addVIPTag(player.Character)
			end
		end)
	end
end