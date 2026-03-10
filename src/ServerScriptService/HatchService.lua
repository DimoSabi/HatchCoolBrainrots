local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EggData = require(ReplicatedStorage.Modules.EggData)
local PetData = require(ReplicatedStorage.Modules.PetData)
local MutationData = require(ReplicatedStorage.Modules.MutationData)

local requestHatchRemote = ReplicatedStorage.Remotes.RequestHatch
local requestMultiHatchRemote = ReplicatedStorage.Remotes.RequestMultiHatch
local hatchResultRemote = ReplicatedStorage.Remotes.HatchResult
local requestEquipRemote = ReplicatedStorage.Remotes.RequestEquipPet
local requestUnequipRemote = ReplicatedStorage.Remotes.RequestUnequipPet
local requestBestEquipRemote = ReplicatedStorage.Remotes.RequestBestEquip
local requestDeleteWorstRemote = ReplicatedStorage.Remotes.RequestDeleteWorst
local requestDeleteByRarityRemote = ReplicatedStorage.Remotes.RequestDeleteByRarity
local requestDeleteSelectedRaritiesRemote = ReplicatedStorage.Remotes.RequestDeleteSelectedRarities
local requestTogglePetLockRemote = ReplicatedStorage.Remotes.RequestTogglePetLock
local requestUnequipAllRemote = ReplicatedStorage.Remotes.RequestUnequipAll
local requestLockAllEquippedRemote = ReplicatedStorage.Remotes.RequestLockAllEquipped

local mutationOrder = {
	"Normal",
	"Gold",
	"Candy",
	"Radioactive",
	"Vulcanic",
	"Diamond",
	"Rainbow",
}

local function rollMutation()
	local totalWeight = 0
	for _, mutationName in ipairs(mutationOrder) do
		local info = MutationData[mutationName]
		if info then
			totalWeight += info.Weight or 0
		end
	end

	local roll = math.random(1, totalWeight)
	local current = 0

	for _, mutationName in ipairs(mutationOrder) do
		local info = MutationData[mutationName]
		if info then
			current += info.Weight or 0
			if roll <= current then
				return mutationName
			end
		end
	end

	return "Normal"
end

local function getLuckAdjustedDrops(player, eggInfo)
	local drops = {}

	for _, drop in ipairs(eggInfo.Drops) do
		table.insert(drops, {
			PetId = drop.PetId,
			Weight = drop.Weight,
		})
	end

	if _G.MonetizationService and _G.MonetizationService:OwnsDoubleLuck(player) then
		for _, drop in ipairs(drops) do
			local petInfo = PetData[drop.PetId]
			if petInfo then
				if petInfo.Rarity == "Legendary" then
					drop.Weight = math.floor(drop.Weight * 2)
				elseif petInfo.Rarity == "Secret" then
					drop.Weight = math.floor(drop.Weight * 2)
				elseif petInfo.Rarity == "Epic" then
					drop.Weight = math.floor(drop.Weight * 1.5)
				end
			end
		end
	end

	return drops
end

local function rollPetFromEgg(player, eggInfo)
	local drops = getLuckAdjustedDrops(player, eggInfo)

	local totalWeight = 0
	for _, entry in ipairs(drops) do
		totalWeight += entry.Weight
	end

	local roll = math.random(1, totalWeight)
	local current = 0

	for _, entry in ipairs(drops) do
		current += entry.Weight
		if roll <= current then
			return entry.PetId
		end
	end

	return drops[1].PetId
end

local function hatchEggForPlayer(player, eggId, silent)
	local dataService = _G.DataService
	if not dataService then
		return false, "Data service unavailable"
	end

	local eggInfo = EggData[eggId]
	if not eggInfo then
		return false, "Invalid egg"
	end

	local cash = dataService:GetCash(player)
	if cash < eggInfo.Cost then
		if not silent then
			hatchResultRemote:FireClient(player, {
				Success = false,
				Message = "Not enough cash!",
				EggId = eggId,
			})
		end
		return false, "Not enough cash"
	end

	dataService:SetCash(player, cash - eggInfo.Cost)

	local petId = rollPetFromEgg(player, eggInfo)
	local mutationName = rollMutation()
	local petEntry = dataService:AddPet(player, petId, mutationName)
	local petInfo = PetData[petId]
	local mutationInfo = MutationData[mutationName]

	if _G.AchievementService then
		_G.AchievementService:ProcessHatch(player, petId, petInfo and petInfo.Rarity or "Unknown", mutationName)
	end

	dataService:SyncToClient(player)

	if not silent then
		hatchResultRemote:FireClient(player, {
			Success = true,
			PetUid = petEntry and petEntry.Uid or "",
			PetId = petId,
			PetName = petInfo and petInfo.DisplayName or petId,
			Rarity = petInfo and petInfo.Rarity or "Unknown",
			Mutation = mutationName,
			MutationDisplayName = mutationInfo and mutationInfo.DisplayName or mutationName,
			MutationVFXName = mutationInfo and mutationInfo.VFXName or nil,
			EggId = eggId,
			EggName = eggInfo.DisplayName,
			Message = ((mutationName ~= "Normal") and (mutationName .. " ") or "") .. "You hatched " .. (petInfo and petInfo.DisplayName or petId) .. "!",
		})
	end

	return true, {
		PetId = petId,
		PetName = petInfo and petInfo.DisplayName or petId,
		Rarity = petInfo and petInfo.Rarity or "Unknown",
		Mutation = mutationName,
		MutationVFXName = mutationInfo and mutationInfo.VFXName or nil,
	}
end

local function doMultiHatch(player, eggId, count)
	local results = {}
	local successCount = 0

	for _ = 1, count do
		local success, result = hatchEggForPlayer(player, eggId, true)
		if success then
			successCount += 1
			table.insert(results, result)
		else
			break
		end
	end

	local dataService = _G.DataService
	if dataService then
		dataService:SyncToClient(player)
	end

	hatchResultRemote:FireClient(player, {
		Success = successCount > 0,
		MultiHatch = true,
		Count = successCount,
		Results = results,
		Message = successCount > 0 and ("Hatched x" .. successCount .. "!") or "Not enough cash!",
	})
end

requestHatchRemote.OnServerEvent:Connect(function(player, payload)
	local dataService = _G.DataService
	if not dataService then return end

	local eggId = "StarterEgg"

	if type(payload) == "table" then
		if type(payload.EggId) == "string" then
			eggId = payload.EggId
		end

		if type(payload.SelectOnly) == "boolean" and payload.SelectOnly == true then
			if EggData[eggId] then
				dataService:SetSelectedEgg(player, eggId)
				dataService:SyncToClient(player)
			end
			return
		end

		if type(payload.AutoHatchEnabled) == "boolean" then
			local canAuto = _G.MonetizationService and _G.MonetizationService:OwnsAutoHatch(player)
			if canAuto then
				dataService:SetAutoHatchEnabled(player, payload.AutoHatchEnabled)
				dataService:SyncToClient(player)
			else
				hatchResultRemote:FireClient(player, {
					Success = false,
					Message = "You need Auto Hatch to use that!",
				})
			end
			return
		end
	else
		if type(payload) == "string" then
			eggId = payload
		end
	end

	if EggData[eggId] then
		dataService:SetSelectedEgg(player, eggId)
	end

	hatchEggForPlayer(player, eggId, false)
end)

requestMultiHatchRemote.OnServerEvent:Connect(function(player, payload)
	if type(payload) ~= "table" then return end

	local eggId = payload.EggId or "StarterEgg"
	local count = tonumber(payload.Count) or 1

	if count == 8 then
		local canUseEight = _G.MonetizationService and _G.MonetizationService:OwnsEightHatch(player)
		if not canUseEight then
			hatchResultRemote:FireClient(player, {
				Success = false,
				Message = "You need the 8x Hatch gamepass!",
				PromptGamepassId = _G.Gamepasses and _G.Gamepasses.EightHatch or 0,
			})
			return
		end
	elseif count ~= 3 then
		return
	end

	doMultiHatch(player, eggId, count)
end)

requestEquipRemote.OnServerEvent:Connect(function(player, petUid)
	local dataService = _G.DataService
	if not dataService then return end

	local success, msg = dataService:EquipPet(player, petUid)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = success and "Pet equipped!" or (msg or "Failed to equip"),
	})
end)

requestUnequipRemote.OnServerEvent:Connect(function(player, petUid)
	local dataService = _G.DataService
	if not dataService then return end

	local success, msg = dataService:UnequipPet(player, petUid)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = success and "Pet unequipped!" or (msg or "Failed to unequip"),
	})
end)

requestUnequipAllRemote.OnServerEvent:Connect(function(player)
	local dataService = _G.DataService
	if not dataService then return end

	local success, msg = dataService:UnequipAll(player)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = success and "All pets unequipped!" or (msg or "Failed to unequip all"),
	})
end)

requestLockAllEquippedRemote.OnServerEvent:Connect(function(player)
	local dataService = _G.DataService
	if not dataService then return end

	local success, count = dataService:LockAllEquipped(player)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = success and ("Locked " .. tostring(count or 0) .. " equipped pets!") or "Failed to lock equipped pets",
	})
end)

requestBestEquipRemote.OnServerEvent:Connect(function(player)
	local dataService = _G.DataService
	if not dataService then return end

	local success, msg = dataService:BestEquipPets(player)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = success and "Best pets equipped!" or (msg or "Failed to best equip"),
	})
end)

requestDeleteWorstRemote.OnServerEvent:Connect(function(player)
	local dataService = _G.DataService
	if not dataService then return end

	local success, result = dataService:DeleteWorstPet(player)
	dataService:SyncToClient(player)

	if success then
		local petInfo = result and PetData[result.PetId]
		hatchResultRemote:FireClient(player, {
			Success = true,
			Message = "Deleted worst pet: " .. (petInfo and petInfo.DisplayName or "Unknown"),
		})
	else
		hatchResultRemote:FireClient(player, {
			Success = false,
			Message = typeof(result) == "string" and result or "Failed to delete worst pet",
		})
	end
end)

requestDeleteByRarityRemote.OnServerEvent:Connect(function(player, rarityName)
	local dataService = _G.DataService
	if not dataService then return end
	if type(rarityName) ~= "string" then return end

	local success, msg = dataService:DeleteByRarity(player, rarityName)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = msg or "Delete by rarity finished",
	})
end)

requestDeleteSelectedRaritiesRemote.OnServerEvent:Connect(function(player, rarityList)
	local dataService = _G.DataService
	if not dataService then return end

	local success, msg = dataService:DeleteByRarities(player, rarityList)
	dataService:SyncToClient(player)

	hatchResultRemote:FireClient(player, {
		Success = success,
		Message = msg or "Delete selected rarities finished",
	})
end)

requestTogglePetLockRemote.OnServerEvent:Connect(function(player, petUid)
	local dataService = _G.DataService
	if not dataService then return end

	local success, result = dataService:TogglePetLock(player, petUid)
	dataService:SyncToClient(player)

	if success then
		hatchResultRemote:FireClient(player, {
			Success = true,
			Message = result and "Pet locked!" or "Pet unlocked!",
		})
	else
		hatchResultRemote:FireClient(player, {
			Success = false,
			Message = typeof(result) == "string" and result or "Failed to toggle lock",
		})
	end
end)

task.spawn(function()
	while true do
		task.wait(1)

		local dataService = _G.DataService
		if not dataService then
			continue
		end

		for _, player in ipairs(Players:GetPlayers()) do
			if _G.MonetizationService and _G.MonetizationService:OwnsAutoHatch(player) then
				if dataService:GetAutoHatchEnabled(player) then
					local selectedEggId = dataService:GetSelectedEgg(player)
					hatchEggForPlayer(player, selectedEggId, true)
				end
			end
		end
	end
end)