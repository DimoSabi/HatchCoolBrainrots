local Players = game:GetService("Players")

local BASE_INCOME_PER_SECOND = 1

while true do
	task.wait(1)

	local dataService = _G.DataService
	if not dataService then
		continue
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local multiplier = dataService:GetIncomeMultiplier(player)
		local gain = BASE_INCOME_PER_SECOND * multiplier

		if _G.MonetizationService then
			gain *= _G.MonetizationService:GetPassiveIncomeBonusMultiplier(player)
		end

		dataService:AddCash(player, gain)
		dataService:SyncToClient(player)
	end
end