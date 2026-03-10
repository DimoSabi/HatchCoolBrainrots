local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local hatchResultRemote = ReplicatedStorage.Remotes.HatchResult

local BADGE_IDS = {
	FirstHatch = 0,      -- replace with real badge id
	FirstLegendary = 0,  -- replace with real badge id
	FirstMutation = 0,   -- replace with real badge id
	FirstSecret = 0,     -- replace with real badge id
}

local COLLECTION_MILESTONES = {
	[5] = 250,
	[10] = 1000,
	[15] = 5000,
}

local AchievementService = {}
_G.AchievementService = AchievementService

local function tryAwardBadge(player, badgeId)
	if not player or not badgeId or badgeId <= 0 then
		return
	end

	local success, ownsBadge = pcall(function()
		return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
	end)

	if success and not ownsBadge then
		pcall(function()
			BadgeService:AwardBadge(player.UserId, badgeId)
		end)
	end
end

local function sendSystemMessage(player, message)
	hatchResultRemote:FireClient(player, {
		System = true,
		Message = message,
	})
end

function AchievementService:ProcessHatch(player, petId, rarity, mutationName)
	local dataService = _G.DataService
	if not dataService then return end

	local profile = dataService:GetProfile(player)
	if not profile then return end

	profile.AchievementFlags = profile.AchievementFlags or {}
	profile.ClaimedCollectionMilestones = profile.ClaimedCollectionMilestones or {}

	local flags = profile.AchievementFlags
	local rewardToAdd = 0

	if not flags.FirstHatch then
		flags.FirstHatch = true
		rewardToAdd += 100
		sendSystemMessage(player, "Achievement: First Hatch! +100 Cash")
		tryAwardBadge(player, BADGE_IDS.FirstHatch)
	end

	if (rarity == "Legendary" or rarity == "Secret") and not flags.FirstLegendary then
		flags.FirstLegendary = true
		rewardToAdd += 500
		sendSystemMessage(player, "Achievement: First Legendary! +500 Cash")
		tryAwardBadge(player, BADGE_IDS.FirstLegendary)
	end

	if mutationName and mutationName ~= "Normal" and not flags.FirstMutation then
		flags.FirstMutation = true
		rewardToAdd += 750
		sendSystemMessage(player, "Achievement: First Mutation! +750 Cash")
		tryAwardBadge(player, BADGE_IDS.FirstMutation)
	end

	if rarity == "Secret" then
		tryAwardBadge(player, BADGE_IDS.FirstSecret)
		hatchResultRemote:FireAllClients({
			System = true,
			Broadcast = true,
			Message = player.Name .. " just pulled a SECRET pet!",
		})
	end

	local foundCount, _ = dataService:GetCollectionStats(player)
	for milestone, reward in pairs(COLLECTION_MILESTONES) do
		local key = tostring(milestone)
		if foundCount >= milestone and not profile.ClaimedCollectionMilestones[key] then
			profile.ClaimedCollectionMilestones[key] = true
			rewardToAdd += reward
			sendSystemMessage(player, "Collection Milestone: " .. milestone .. " discovered! +" .. reward .. " Cash")
		end
	end

	if rewardToAdd > 0 then
		dataService:AddCash(player, rewardToAdd)
	end
end