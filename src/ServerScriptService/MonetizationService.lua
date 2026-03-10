local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local getShopDataFunction = remotesFolder:WaitForChild("GetShopData")

local GAMEPASSES = {
	DoubleCash = 1741187032,
	ExtraEquip = 1742970474,
	FastWalk = 1741232840,
	DoubleLuck = 1741189000,
	AutoHatch = 1741418647,
	VIP = 1741148965,
	EightHatch = 0, -- replace with your real 8x hatch gamepass id
}

local SHOP_ITEMS = {
	{
		Id = "DoubleCash",
		DisplayName = "x2 Cash",
		Description = "Doubles all passive cash income.",
		GamepassId = GAMEPASSES.DoubleCash,
	},
	{
		Id = "DoubleLuck",
		DisplayName = "x2 Luck",
		Description = "Doubles rare egg luck.",
		GamepassId = GAMEPASSES.DoubleLuck,
	},
	{
		Id = "ExtraEquip",
		DisplayName = "+2 Pet Equip",
		Description = "Equip 2 more pets.",
		GamepassId = GAMEPASSES.ExtraEquip,
	},
	{
		Id = "AutoHatch",
		DisplayName = "Auto Hatch",
		Description = "Automatically hatches selected eggs.",
		GamepassId = GAMEPASSES.AutoHatch,
	},
	{
		Id = "VIP",
		DisplayName = "VIP",
		Description = "+25% passive cash and visible VIP badge.",
		GamepassId = GAMEPASSES.VIP,
	},
	{
		Id = "FastWalk",
		DisplayName = "Fast Walk",
		Description = "Move around faster.",
		GamepassId = GAMEPASSES.FastWalk,
	},
	{
		Id = "EightHatch",
		DisplayName = "8x Hatch",
		Description = "Unlocks 8x hatch button.",
		GamepassId = GAMEPASSES.EightHatch,
	},
}

local ownedCache = {}

local MonetizationService = {}
_G.MonetizationService = MonetizationService
_G.Gamepasses = GAMEPASSES

local function ensurePlayerCache(player)
	ownedCache[player] = ownedCache[player] or {}
	return ownedCache[player]
end

function MonetizationService:PlayerOwnsPass(player, gamepassId)
	if not player or not gamepassId or gamepassId <= 0 then
		return false
	end

	local cache = ensurePlayerCache(player)

	if cache[gamepassId] ~= nil then
		return cache[gamepassId]
	end

	local success, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamepassId)
	end)

	if success then
		cache[gamepassId] = result
		return result
	else
		warn("Failed to check gamepass ownership for", player.Name, gamepassId, result)
		cache[gamepassId] = false
		return false
	end
end

function MonetizationService:OwnsDoubleCash(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.DoubleCash)
end

function MonetizationService:OwnsExtraEquip(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.ExtraEquip)
end

function MonetizationService:OwnsFastWalk(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.FastWalk)
end

function MonetizationService:OwnsDoubleLuck(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.DoubleLuck)
end

function MonetizationService:OwnsAutoHatch(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.AutoHatch)
end

function MonetizationService:OwnsVIP(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.VIP)
end

function MonetizationService:OwnsEightHatch(player)
	return self:PlayerOwnsPass(player, GAMEPASSES.EightHatch)
end

function MonetizationService:GetEquippedLimit(player)
	if self:OwnsExtraEquip(player) then
		return 5
	end
	return 3
end

function MonetizationService:GetPassiveIncomeBonusMultiplier(player)
	local multiplier = 1
	if self:OwnsVIP(player) then
		multiplier *= 1.25
	end
	if self:OwnsDoubleCash(player) then
		multiplier *= 2
	end
	return multiplier
end

function MonetizationService:ApplyCharacterPerks(player, character)
	if not character then return end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	if self:OwnsFastWalk(player) then
		humanoid.WalkSpeed = 24
	else
		humanoid.WalkSpeed = 16
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamepassId, wasPurchased)
	if not player then return end

	if wasPurchased then
		local cache = ensurePlayerCache(player)
		cache[gamepassId] = true

		if _G.DataService then
			local profile = _G.DataService:GetProfile(player)
			if profile then
				profile.EquippedLimit = MonetizationService:GetEquippedLimit(player)
				_G.DataService:SyncToClient(player)
			end
		end

		local character = player.Character
		if character then
			MonetizationService:ApplyCharacterPerks(player, character)
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		task.wait(0.25)
		MonetizationService:ApplyCharacterPerks(player, character)
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	ownedCache[player] = nil
end)

getShopDataFunction.OnServerInvoke = function(player)
	return SHOP_ITEMS
end