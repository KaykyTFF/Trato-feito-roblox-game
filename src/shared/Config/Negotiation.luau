--!strict

-- Todos os pesos e parâmetros da negociação e do ciclo de dias centralizados aqui.
local Negotiation = {
	MAX_ROUNDS = 4,
	MAX_TOLERANCE = 100,

	-- Regras de cálculo da tolerância (comparando offer / askingPrice e offer / minAcceptPrice)
	TOLERANCE = {
		OFFENSIVE_RATIO_THRESHOLD = 0.65, -- abaixo de 65% do mínimo = ofensiva
		LOW_RATIO_THRESHOLD = 0.9,        -- abaixo de 90% do mínimo = baixa
		FAIR_RATIO_THRESHOLD = 1.0,       -- >= 100% do mínimo = justa/generosa

		OFFENSIVE_LOSS = 34,
		LOW_LOSS = 18,
		SLIGHT_LOSS = 6,
		GENEROUS_GAIN = 8,
	},

	-- Regras de contraproposta do NPC
	NPC_CONCESSION_RATE_MIN = 0.35, -- cede de 35% a 60% da distância até o mínimo
	NPC_CONCESSION_RATE_MAX = 0.6,

	-- Multiplicadores por condição do item
	CONDITION_MULTIPLIERS = {
		Damaged = 0.65,
		Worn = 0.85,
		Good = 1.0,
		Mint = 1.25,
	},

	-- Fator aplicado ao valor real quando o item é falsificado
	FAKE_VALUE_MULTIPLIER = 0.18,

	-- Regras de revenda direta no estoque
	MARKET_SALE_MIN_MULTIPLIER = 1.08,
	MARKET_SALE_MAX_MULTIPLIER = 1.32,

	-- Ciclo global de dia/noite e contador pessoal de aluguel (doc v0.4)
	WORLD_DAY_DURATION_SECONDS = 300, -- 5 min reais por ciclo 00:00 -> 24:00 (ajustável)
	RENT_CYCLE_ACTIVE_DAYS = 7,       -- aluguel cobrado a cada 7 dias ativos do jogador
	FIRST_ZONE_RENT_FREE = true,      -- Subúrbio não cobra aluguel

	-- Queda de tolerância por tempo de espera após NPC chegar ao balcão
	PATIENCE_GRACE_PERIOD_SECONDS = 30, -- carência fora da zona antes da paciência começar a cair
	PATIENCE_DECAY_PER_SECOND = 1.6,    -- ~45-60s após a carência antes de ir embora
	PATIENCE_UPDATE_INTERVAL_SECONDS = 1.0,

	-- Ciclo de dias e economia
	DAILY_RENT_BASE = 80,
	DAILY_RENT_PER_DAY = 25,
	DAILY_GOAL_BASE = 250,
	DAILY_GOAL_PER_DAY = 90,
	DEALS_PER_DAY_BASE = 5,

	-- Fila natural de clientes na loja (spawn sob demanda, zero NPC errante no mapa)
	CUSTOMER_ARRIVAL_INTERVAL_MIN = 6,
	CUSTOMER_ARRIVAL_INTERVAL_MAX = 11,
	NEXT_CUSTOMER_DELAY_SECONDS = 1.2,
	NPC_SPAWN_OFFSET_X = 16,
	NPC_DESPAWN_DELAY_SECONDS = 3.5,
	QUEUE_SLOT_SPACING = 3.8,

	-- Reputação
	REP_GAIN_FAIR_DEAL = 6,
	REP_GAIN_SALE = 4,
	REP_LOSS_WALK_AWAY = 3,
}

return table.freeze(Negotiation)
