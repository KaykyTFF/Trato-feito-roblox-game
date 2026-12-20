--!strict

local TweenService = game:GetService("TweenService")

-- Kit visual global do "Trato Feito" (pergaminho + moldura bronze/dourada).
-- Todos os valores ficam centralizados aqui para reaproveitar em Estoque, Upgrades, Aluguel e Resumo.
local COLORS = table.freeze({
	-- Fundos de pergaminho / creme
	PANEL_BG = Color3.fromRGB(245, 235, 214),       -- #F5EBD6
	PANEL_BG_ALT = Color3.fromRGB(234, 219, 192),   -- #EADBC0
	CARD_INNER = Color3.fromRGB(251, 244, 230),     -- #FBF4E6
	CARD_DARK = Color3.fromRGB(64, 45, 28),         -- fundo placa nome/especialista
	BACKDROP = Color3.fromRGB(20, 14, 10),

	-- Molduras bronze / dourado envelhecido
	GOLD_FRAME = Color3.fromRGB(198, 146, 58),      -- #C6923A
	GOLD_HIGHLIGHT = Color3.fromRGB(232, 193, 110), -- #E8C16E
	BRONZE_DARK = Color3.fromRGB(140, 94, 34),      -- #8C5E22
	INNER_BORDER = Color3.fromRGB(196, 168, 126),

	-- Textos de alto contraste
	TEXT_PRIMARY = Color3.fromRGB(46, 33, 24),      -- #2E2118
	TEXT_MUTED = Color3.fromRGB(107, 83, 64),       -- #6B5340
	TEXT_ON_DARK = Color3.fromRGB(255, 248, 232),
	TEXT_GOLD = Color3.fromRGB(252, 224, 146),

	-- Botões semânticos
	BTN_COUNTER = Color3.fromRGB(46, 122, 192),     -- #2E7AC0 (azul)
	BTN_ACCEPT = Color3.fromRGB(62, 155, 79),       -- #3E9B4F (verde)
	BTN_REJECT = Color3.fromRGB(196, 62, 62),       -- #C43E3E (vermelho)
	BTN_EXPERT = Color3.fromRGB(126, 86, 158),      -- #7E569E (roxo suave)
	BTN_EXPERT_ALT = Color3.fromRGB(158, 114, 44),  -- dourado escuro
	BTN_LOCKED = Color3.fromRGB(138, 127, 115),     -- desabilitado / em breve
	BTN_NEUTRAL = Color3.fromRGB(224, 206, 174),

	-- Barra de paciência (4 faixas visuais — SEM exibir porcentagem/número)
	PATIENCE_GREEN = Color3.fromRGB(63, 166, 87),
	PATIENCE_YELLOW = Color3.fromRGB(227, 169, 50),
	PATIENCE_RED = Color3.fromRGB(201, 65, 58),
	PATIENCE_EMPTY = Color3.fromRGB(92, 67, 59),
	PATIENCE_TRACK = Color3.fromRGB(58, 48, 44),

	-- Raridade (EXIBIR SOMENTE APÓS AVALIAÇÃO OU COMPRA — Seção 4.9/4.14)
	RARITY_HIDDEN = Color3.fromRGB(140, 124, 104),
	RARITY_COMMON = Color3.fromRGB(140, 146, 158),
	RARITY_UNCOMMON = Color3.fromRGB(68, 168, 100),
	RARITY_RARE = Color3.fromRGB(62, 134, 214),
	RARITY_EPIC = Color3.fromRGB(148, 86, 204),
	RARITY_LEGENDARY = Color3.fromRGB(218, 162, 42),

	-- Condição (sem fator numérico secreto)
	COND_DAMAGED = Color3.fromRGB(196, 68, 62),
	COND_WORN = Color3.fromRGB(198, 134, 42),
	COND_GOOD = Color3.fromRGB(62, 150, 86),
	COND_MINT = Color3.fromRGB(48, 134, 198),

	-- Veredito do especialista
	VERDICT_AUTH = Color3.fromRGB(68, 198, 112),
	VERDICT_FAKE = Color3.fromRGB(238, 92, 86),
	VERDICT_WARN = Color3.fromRGB(242, 190, 74),
	VERDICT_NONE = Color3.fromRGB(220, 210, 192),
})

local FONTS = table.freeze({
	TITLE = Enum.Font.GothamBlack,
	SUBTITLE = Enum.Font.GothamBold,
	BODY = Enum.Font.GothamMedium,
	BODY_REGULAR = Enum.Font.Gotham,
	NUMBER = Enum.Font.GothamBlack,
})

local RADII = table.freeze({
	WINDOW = 14,
	PANEL = 10,
	CARD = 8,
	BUTTON = 7,
	PILL = 6,
})

local TIMING = table.freeze({
	POP_IN = 0.22,
	HOVER = 0.12,
	BAR = 0.24,
	NPC_RESPONSE_PAUSE_SECONDS = 1.2,
	TYPEWRITER_CHAR_DELAY = 0.02,
})

-- Arte final 9-slice enviada para o Roblox Asset Server (PNGs transparentes em assets/ui/).
local ASSETS = table.freeze({
	panelFrame = table.freeze({
		image = "rbxassetid://136511877898165", -- 1014x640
		sliceCenter = Rect.new(135, 135, 879, 505),
		sliceScale = 0.36,
	}),
	headerRibbon = table.freeze({
		image = "rbxassetid://80772269245890", -- 1024x477 (Fit para preservar arabesco!)
		sliceCenter = Rect.new(180, 130, 844, 347),
		sliceScale = 1.0,
	}),
	itemFrame = table.freeze({
		image = "rbxassetid://105331348045183", -- 888x673
		sliceCenter = Rect.new(125, 125, 763, 548),
		sliceScale = 0.34,
	}),
	buttonBevel = table.freeze({
		image = "rbxassetid://84891195006568", -- 1018x332 (branco/cinza p/ tingir via ImageColor3!)
		sliceCenter = Rect.new(100, 80, 918, 252),
		sliceScale = 0.22,
	}),
})

export type NineSliceSlot = {
	image: string,
	sliceCenter: Rect,
	sliceScale: number,
}

local UITheme = {
	COLORS = COLORS,
	FONTS = FONTS,
	RADII = RADII,
	TIMING = TIMING,
	ASSETS = ASSETS,
}

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.fromRGB(255, 255, 255), amount)
end

local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.fromRGB(0, 0, 0), amount)
end

function UITheme.addCorner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

function UITheme.addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Aplica textura 9-slice se o asset estiver preenchido; para headerRibbon usa Fit (preserva arabesco).
function UITheme.applyNineSliceOverlay(parent: GuiObject, slot: NineSliceSlot, zIndex: number?, fitMode: boolean?): ImageLabel?
	if slot.image == "" then
		return nil
	end
	local img = Instance.new("ImageLabel")
	img.Name = "NineSliceArt"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = slot.image
	if fitMode then
		img.ScaleType = Enum.ScaleType.Fit
	else
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = slot.sliceCenter
		img.SliceScale = slot.sliceScale
	end
	img.ZIndex = zIndex or parent.ZIndex
	img.Parent = parent
	return img
end

-- Estilo padrão de painel pergaminho com gradiente sutil e borda bronze/dourada.
function UITheme.applyPanelStyle(
	frame: Frame,
	bgTop: Color3?,
	bgBottom: Color3?,
	borderColor: Color3?,
	radius: number?,
	borderThickness: number?
)
	frame.BackgroundColor3 = bgTop or COLORS.PANEL_BG
	frame.BorderSizePixel = 0
	UITheme.addCorner(frame, radius or RADII.PANEL)
	UITheme.addStroke(frame, borderColor or COLORS.GOLD_FRAME, borderThickness or 2.0, 0)

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, bgTop or COLORS.PANEL_BG),
		ColorSequenceKeypoint.new(1, bgBottom or COLORS.PANEL_BG_ALT),
	})
	grad.Parent = frame
end

-- Moldura ornamentada: usa PNG 9-slice quando disponível; fallback procedural caso vazio.
function UITheme.createOrnamentFrame(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	zIndex: number,
	slot: NineSliceSlot?
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = pos
	frame.ZIndex = zIndex

	if slot and slot.image ~= "" then
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		UITheme.applyNineSliceOverlay(frame, slot, zIndex, false)
	else
		UITheme.applyPanelStyle(frame, COLORS.CARD_INNER, COLORS.PANEL_BG_ALT, COLORS.BRONZE_DARK, RADII.PANEL, 2.5)
		local inner = Instance.new("Frame")
		inner.Name = "InnerTrim"
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.Size = UDim2.new(1, -6, 1, -6)
		inner.BackgroundTransparency = 1
		inner.ZIndex = zIndex
		UITheme.addCorner(inner, math.max(2, RADII.PANEL - 3))
		UITheme.addStroke(inner, COLORS.GOLD_HIGHLIGHT, 1.5, 0.15)
		inner.Parent = frame
	end

	frame.Parent = parent
	return frame
end

-- Botão chanfrado com arte 9-slice tingida por ImageColor3 + feedback de hover/press.
function UITheme.createBeveledButton(
	parent: Instance,
	name: string,
	text: string,
	size: UDim2,
	pos: UDim2,
	baseColor: Color3,
	textSize: number?,
	zIndex: number?,
	connectFn: ((RBXScriptConnection) -> ())?
): TextButton
	local z = zIndex or 12
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = text
	btn.Size = size
	btn.Position = pos
	btn.AutoButtonColor = false
	btn.Font = FONTS.SUBTITLE
	btn.TextSize = textSize or 14
	btn.TextColor3 = COLORS.TEXT_ON_DARK
	btn.BorderSizePixel = 0
	btn.ZIndex = z
	btn.Selectable = true

	local textStroke = Instance.new("UIStroke")
	textStroke.Color = darken(baseColor, 0.55)
	textStroke.Thickness = 1.4
	textStroke.Transparency = 0.2
	textStroke.Parent = btn

	local hoverColor = lighten(baseColor, 0.16)
	local pressColor = darken(baseColor, 0.14)

	local art: ImageLabel? = nil
	if ASSETS.buttonBevel.image ~= "" then
		btn.BackgroundTransparency = 1
		art = UITheme.applyNineSliceOverlay(btn, ASSETS.buttonBevel, z - 1, false)
		if art then
			art.ImageColor3 = baseColor
			art.ZIndex = z
		end
		-- Garante texto acima da imagem
		local lbl = Instance.new("TextLabel")
		lbl.Name = "ButtonLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = FONTS.SUBTITLE
		lbl.TextSize = textSize or 14
		lbl.TextColor3 = COLORS.TEXT_ON_DARK
		lbl.Text = text
		lbl.ZIndex = z + 1
		lbl.Parent = btn
		local ls = Instance.new("UIStroke")
		ls.Color = darken(baseColor, 0.55)
		ls.Thickness = 1.4
		ls.Transparency = 0.15
		ls.Parent = lbl
		btn.Text = ""
	else
		btn.BackgroundColor3 = baseColor
		UITheme.addCorner(btn, RADII.BUTTON)
		UITheme.addStroke(btn, darken(baseColor, 0.36), 2.0, 0)
	end

	local c1 = btn.MouseEnter:Connect(function()
		if btn.Active then
			if art then
				TweenService:Create(art, TweenInfo.new(TIMING.HOVER), { ImageColor3 = hoverColor }):Play()
			else
				TweenService:Create(btn, TweenInfo.new(TIMING.HOVER), { BackgroundColor3 = hoverColor }):Play()
			end
		end
	end)
	local c2 = btn.MouseLeave:Connect(function()
		if art then
			TweenService:Create(art, TweenInfo.new(TIMING.HOVER), { ImageColor3 = baseColor }):Play()
		else
			TweenService:Create(btn, TweenInfo.new(TIMING.HOVER), { BackgroundColor3 = baseColor }):Play()
		end
	end)
	local c3 = btn.MouseButton1Down:Connect(function()
		if btn.Active then
			if art then
				TweenService:Create(art, TweenInfo.new(0.06), { ImageColor3 = pressColor }):Play()
			else
				TweenService:Create(btn, TweenInfo.new(0.06), { BackgroundColor3 = pressColor }):Play()
			end
		end
	end)
	local c4 = btn.MouseButton1Up:Connect(function()
		if btn.Active then
			if art then
				TweenService:Create(art, TweenInfo.new(0.08), { ImageColor3 = hoverColor }):Play()
			else
				TweenService:Create(btn, TweenInfo.new(0.08), { BackgroundColor3 = hoverColor }):Play()
			end
		end
	end)
	if connectFn then
		connectFn(c1)
		connectFn(c2)
		connectFn(c3)
		connectFn(c4)
	end

	btn.Parent = parent
	return btn
end

return table.freeze(UITheme)
