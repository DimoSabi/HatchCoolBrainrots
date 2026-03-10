local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local petDataModule = require(ReplicatedStorage.Modules.PetData)
local mutationDataModule = require(ReplicatedStorage.Modules.MutationData)

local dataStore
if game.GameId ~= 0 then
	dataStore = DataStoreService:GetDataStore("BrainrotHatchIdle_PlayerData_V7")
end

local syncPetDataRemote = ReplicatedStorage.Remotes.SyncPetData

local DEFAULT_DATA = {
	Cash = 0,
	Pets = {},
	EquippedLimit = 3,
	SelectedEggId = "StarterEgg",
	AutoHatchEnabled = false,
	RecentHatches = {},
	DiscoveredVariants = {},
	AchievementFlags = {},
	ClaimedCollectionMilestones = {},
}

local sessionData = {}

local DataService = {}
_G.DataService = DataService

local function deepCopy(tbl)
	local copy = {}
	for k, v in pairs(tbl) do
		if type(v) == "table" then
			copy[k] = deepCopy(v)
		else
			copy[k] = v
		end
	end
	return copy
end

local function getVariantKey(petId, mutationName)
	return tostring(petId) .. "::" .. tostring(mutationName or "Normal")
end

local function getPetPower(pet)
	local info = petDataModule[pet.PetId]
	if not info then
		return 0
	end

	local base = info.BaseIncomeMultiplier or info.IncomeMultiplier or 0
	local mutationName = pet.Mutation or "Normal"
	local mutationInfo = mutationDataModule[mutationName]
	local mutationMult = mutationInfo and mutationInfo.IncomeMultiplier or 1

	return base * mutationMult
end

local rarityRank = {
	Common = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Secret = 5,
}

local function sortPetsArray(pets)
	table.sort(pets, function(a, b)
		local aPower = getPetPower(a)
		local bPower = getPetPower(b)

		if a.Equipped ~= b.Equipped then
			return a.Equipped == true
		end

		if a.Locked ~= b.Locked then
			return a.Locked == true
		end

		if aPower ~= bPower then
			return aPower > bPower
		end

		local aInfo = petDataModule[a.PetId]
		local bInfo = petDataModule[b.PetId]
		local aRarity = aInfo and rarityRank[aInfo.Rarity] or 0
		local bRarity = bInfo and rarityRank[bInfo.Rarity] or 0

		if aRarity ~= bRarity then
			return aRarity > bRarity
		end

		return (a.Uid or "") < (b.Uid or "")
	end)
end

local function pushRecentHatch(profile, petId, mutationName)
	profile.RecentHatches = profile.RecentHatches or {}
	table.insert(profile.RecentHatches, 1, {
		PetId = petId,
		Mutation = mutationName or "Normal",
	})

	while #profile.RecentHatches > 5 do
		table.remove(profile.RecentHatches, #profile.RecentHatches)
	end
end

local function markDiscoveredVariant(profile, petId, mutationName)
	profile.DiscoveredVariants = profile.DiscoveredVariants or {}
	profile.DiscoveredVariants[getVariantKey(petId, mutationName)] = true
end

function DataService:GetProfile(player)
	return sessionData[player]
end

function DataService:GetCash(player)
	local profile = sessionData[player]
	if not profile then return 0 end
	return profile.Cash or 0
end

function DataService:SetCash(player, amount)
	local profile = sessionData[player]
	if not profile then return end

	profile.Cash = math.max(0, math.floor(amount))

	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats and leaderstats:FindFirstChild("Cash") then
		leaderstats.Cash.Value = profile.Cash
	end
end

function DataService:AddCash(player, amount)
	local current = DataService:GetCash(player)
	DataService:SetCash(player, current + amount)
end

function DataService:GetIncomeMultiplier(player)
	local profile = sessionData[player]
	if not profile then return 1 end

	local multiplier = 1
	for _, pet in ipairs(profile.Pets) do
		if pet.Equipped then
			local petInfo = petDataModule[pet.PetId]
			if petInfo then
				local base = petInfo.BaseIncomeMultiplier or petInfo.IncomeMultiplier or 1
				local mutationName = pet.Mutation or "Normal"
				local mutationInfo = mutationDataModule[mutationName]
				local mutationMult = mutationInfo and mutationInfo.IncomeMultiplier or 1
				multiplier *= (base * mutationMult)
			end
		end
	end

	return multiplier
end

function DataService:AddPet(player, petId, mutationName)
	local profile = sessionData[player]
	if not profile then return nil end

	local uid = tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999))

	local petEntry = {
		Uid = uid,
		PetId = petId,
		Mutation = mutationName or "Normal",
		Equipped = false,
		Locked = false,
	}

	table.insert(profile.Pets, petEntry)
	pushRecentHatch(profile, petId, petEntry.Mutation)
	markDiscoveredVariant(profile, petId, petEntry.Mutation)
	sortPetsArray(profile.Pets)

	return petEntry
end

function DataService:EquipPet(player, petUid)
	local profile = sessionData[player]
	if not profile then return false, "No profile" end

	local equippedCount = 0
	for _, pet in ipairs(profile.Pets) do
		if pet.Equipped then
			equippedCount += 1
		end
	end

	local currentLimit = profile.EquippedLimit or 3
	if equippedCount >= currentLimit then
		return false, "Equip limit reached"
	end

	for _, pet in ipairs(profile.Pets) do
		if pet.Uid == petUid then
			pet.Equipped = true
			sortPetsArray(profile.Pets)
			return true
		end
	end

	return false, "Pet not found"
end

function DataService:UnequipPet(player, petUid)
	local profile = sessionData[player]
	if not profile then return false, "No profile" end

	for _, pet in ipairs(profile.Pets) do
		if pet.Uid == petUid then
			pet.Equipped = false
			sortPetsArray(profile.Pets)
			return true
		end
	end

	return false, "Pet not found"
end

function DataService:BestEquipPets(player)
	local profile = sessionData[player]
	if not profile then return false, "No profile" end

	for _, pet in ipairs(profile.Pets) do
		pet.Equipped = false
	end

	local sortedPets = {}
	for _, pet in ipairs(profile.Pets) do
		table.insert(sortedPets, pet)
	end

	table.sort(sortedPets, function(a, b)
		return getPetPower(a) > getPetPower(b)
	end)

	local limit = profile.EquippedLimit or 3
	for i = 1, math.min(limit, #sortedPets) do
		sortedPets[i].Equipped = true
	end

	sortPetsArray(profile.Pets)
	return true
end

function DataService:TogglePetLock(player, petUid)
	local profile = sessionData[player]
	if not profile then return false, "No profile" end

	for _, pet in ipairs(profile.Pets) do
		if pet.Uid == petUid then
			pet.Locked = not pet.Locked
			sortPetsArray(profile.Pets)
			return true, pet.Locked
		end
	end

	return false, "Pet not found"
end

function DataService:SetSelectedEgg(player, eggId)
	local profile = sessionData[player]
	if not profile then return end
	profile.SelectedEggId = eggId
end

function DataService:GetSelectedEgg(player)
	local profile = sessionData[player]
	if not profile then return "StarterEgg" end
	return profile.SelectedEggId or "StarterEgg"
end

function DataService:SetAutoHatchEnabled(player, enabled)
	local profile = sessionData[player]
	if not profile then return end
	profile.AutoHatchEnabled = enabled and true or false
end

function DataService:GetAutoHatchEnabled(player)
	local profile = sessionData[player]
	if not profile then return false end
	return profile.AutoHatchEnabled == true
end

function DataService:GetCollectionStats(player)
	local profile = sessionData[player]
	if not profile then
		return 0, 0
	end

	local foundCount = 0
	local totalCount = 0

	for petId, _ in pairs(petDataModule) do
		for mutationName, _ in pairs(mutationDataModule) do
			totalCount += 1
			if profile.DiscoveredVariants and profile.DiscoveredVariants[getVariantKey(petId, mutationName)] then
				foundCount += 1
			end
		end
	end

	return foundCount, totalCount
end

function DataService:SyncToClient(player)
	local profile = sessionData[player]
	if not profile then return end

	sortPetsArray(profile.Pets)
	local foundCount, totalCount = self:GetCollectionStats(player)

	syncPetDataRemote:FireClient(player, {
		Cash = profile.Cash,
		Pets = profile.Pets,
		EquippedLimit = profile.EquippedLimit,
		SelectedEggId = profile.SelectedEggId,
		AutoHatchEnabled = profile.AutoHatchEnabled,
		RecentHatches = profile.RecentHatches or {},
		DiscoveredVariants = profile.DiscoveredVariants or {},
		CollectionFound = foundCount,
		CollectionTotal = totalCount,
	})
end

local function createLeaderstats(player, cashAmount)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Value = cashAmount or 0
	cash.Parent = leaderstats
end

local function loadPlayerData(player)
	local data = nil

	if dataStore then
		local key = "Player_" .. player.UserId
		local success, err = pcall(function()
			data = dataStore:GetAsync(key)
		end)

		if not success then
			warn("Failed to load data for", player.Name, err)
		end
	end

	if type(data) ~= "table" then
		data = deepCopy(DEFAULT_DATA)
	end

	if type(data.Pets) ~= "table" then
		data.Pets = {}
	end
	if type(data.EquippedLimit) ~= "number" then
		data.EquippedLimit = 3
	end
	if type(data.SelectedEggId) ~= "string" then
		data.SelectedEggId = "StarterEgg"
	end
	if type(data.AutoHatchEnabled) ~= "boolean" then
		data.AutoHatchEnabled = false
	end
	if type(data.RecentHatches) ~= "table" then
		data.RecentHatches = {}
	end
	if type(data.DiscoveredVariants) ~= "table" then
		data.DiscoveredVariants = {}
	end

	for _, pet in ipairs(data.Pets) do
		if type(pet.Locked) ~= "boolean" then
			pet.Locked = false
		end
		if type(pet.Mutation) ~= "string" then
			pet.Mutation = "Normal"
		end
	end

	if _G.MonetizationService then
		data.EquippedLimit = _G.MonetizationService:GetEquippedLimit(player)
	end

	sortPetsArray(data.Pets)

	sessionData[player] = data
	createLeaderstats(player, data.Cash or 0)

	task.defer(function()
		DataService:SyncToClient(player)
	end)
end

local function savePlayerData(player)
	local profile = sessionData[player]
	if not profile then return end
	if not dataStore then return end

	local key = "Player_" .. player.UserId

	local success, err = pcall(function()
		dataStore:SetAsync(key, profile)
	end)

	if not success then
		warn("Failed to save data for", player.Name, err)
	end
end

Players.PlayerAdded:Connect(loadPlayerData)

Players.PlayerRemoving:Connect(function(player)
	savePlayerData(player)
	sessionData[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		savePlayerData(player)
	end
end)