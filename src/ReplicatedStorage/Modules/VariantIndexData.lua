local PetData = require(script.Parent.PetData)
local MutationData = require(script.Parent.MutationData)

local mutationOrder = {
	"Normal",
	"Gold",
	"Candy",
	"Radioactive",
	"Vulcanic",
	"Diamond",
	"Rainbow",
}

local VariantIndexData = {}

for petId, petInfo in pairs(PetData) do
	VariantIndexData[petId] = {}

	for _, mutationName in ipairs(mutationOrder) do
		local mutationInfo = MutationData[mutationName]
		VariantIndexData[petId][mutationName] = {
			PetId = petId,
			PetName = petInfo.DisplayName,
			Rarity = petInfo.Rarity,
			ModelName = petInfo.ModelName,
			Mutation = mutationName,
			MutationDisplayName = mutationInfo and mutationInfo.DisplayName or mutationName,
		}
	end
end

return VariantIndexData