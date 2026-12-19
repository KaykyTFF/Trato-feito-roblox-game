--!strict

local HitboxUtil = {}

-- Retorna a BasePart chamada "Hitbox" dentro do modelo, se existir.
function HitboxUtil.getHitbox(model: Model): BasePart?
	local part = model:FindFirstChild("Hitbox")
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

-- Define a visibilidade da hitbox via atributo do modelo.
function HitboxUtil.setVisible(model: Model, visible: boolean)
	model:SetAttribute("ShowHitbox", visible)
end

-- Retorna todos os modelos distintos cujas hitboxes intersectam a caixa informada.
function HitboxUtil.getModelsInBox(cframe: CFrame, size: Vector3, overlapParams: OverlapParams?): { Model }
	local parts = workspace:GetPartBoundsInBox(cframe, size, overlapParams)
	local seen: { [Model]: boolean } = {}
	local result: { Model } = {}

	for _, part in ipairs(parts) do
		if part:GetAttribute("IsHitbox") then
			local model = part:FindFirstAncestorOfClass("Model")
			if model and not seen[model] then
				seen[model] = true
				table.insert(result, model)
			end
		end
	end

	return result
end

return HitboxUtil
