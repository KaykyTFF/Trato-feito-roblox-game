--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type PersonalityDefinition = PawnShopTypes.PersonalityDefinition

local Personalities: { [PawnShopTypes.PersonalityId]: PersonalityDefinition } = {
	Greedy = {
		id = "Greedy",
		name = "Ganancioso",
		askMarkupMin = 1.25,
		askMarkupMax = 1.55,
		minAcceptRatioMin = 0.85,
		minAcceptRatioMax = 0.96,
		valueKnowledge = 0.82,
		initialTolerance = 75,
		lowballSensitivity = 1.35,
		generousRecovery = 5,
		dialogues = {
			greeting = { "Isso aqui vale ouro, não aceito migalhas.", "Sei muito bem o tesouro que tenho nas mãos." },
			counter = { "Ainda está baixo demais. Chegue mais perto do meu preço.", "Você precisa melhorar bem essa oferta." },
			lowball = { "Está me insultando com esse valor?", "Não vim aqui fazer caridade." },
			accept = { "Finalmente um valor decente. Fechado.", "Tudo bem, negócio fechado." },
			walkAway = { "Perda de tempo. Vou procurar outra loja.", "Esquece, prefiro guardar comigo." },
			reject = { "Sua perda!", "Alguém vai pagar o que vale." },
		},
	},

	Desperate = {
		id = "Desperate",
		name = "Desesperado",
		askMarkupMin = 0.82,
		askMarkupMax = 1.05,
		minAcceptRatioMin = 0.55,
		minAcceptRatioMax = 0.72,
		valueKnowledge = 0.45,
		initialTolerance = 95,
		lowballSensitivity = 0.7,
		generousRecovery = 12,
		dialogues = {
			greeting = { "Preciso de dinheiro hoje mesmo. Faz um preço bom?", "Estou com pressa, me ajuda fechando rápido." },
			counter = { "Não dá para subir um pouquinho? Preciso pagar minhas contas.", "Aceito baixar, só me ajude nisso." },
			lowball = { "Caramba, aí fica difícil até para mim...", "Por favor, oferece algo um pouco mais justo." },
			accept = { "Obrigado! Salvou meu dia!", "Fechado, pega o item e o dinheiro é meu!" },
			walkAway = { "Não consigo vender tão barato assim...", "Vou tentar vender em outro lugar." },
			reject = { "Entendo, obrigado mesmo assim.", "Que pena..." },
		},
	},

	Naive = {
		id = "Naive",
		name = "Ingênuo",
		askMarkupMin = 0.75,
		askMarkupMax = 1.2,
		minAcceptRatioMin = 0.58,
		minAcceptRatioMax = 0.78,
		valueKnowledge = 0.25,
		initialTolerance = 100,
		lowballSensitivity = 0.8,
		generousRecovery = 10,
		dialogues = {
			greeting = { "Achei isso no porão, não faço ideia de quanto vale.", "Meu tio deixou isso comigo. Você compra?" },
			counter = { "Ah, é? E que tal esse valor aqui no meio?", "Parece justo... talvez um pouco mais?" },
			lowball = { "Ué, achei que valia mais que isso...", "Isso não parece muito certo..." },
			accept = { "Se você diz que é bom, fechado!", "Ótimo, parece um bom acordo!" },
			walkAway = { "Acho que vou pesquisar na internet antes.", "Melhor levar para casa por enquanto." },
			reject = { "Tudo bem, sem problema!", "Valeu por olhar!" },
		},
	},

	Clever = {
		id = "Clever",
		name = "Esperto",
		askMarkupMin = 1.08,
		askMarkupMax = 1.32,
		minAcceptRatioMin = 0.78,
		minAcceptRatioMax = 0.9,
		valueKnowledge = 0.95,
		initialTolerance = 85,
		lowballSensitivity = 1.15,
		generousRecovery = 8,
		dialogues = {
			greeting = { "Pesquisei o mercado antes de vir. Vamos negociar.", "Conheço a cotação atual dessa peça." },
			counter = { "Matematicamente, ainda consigo margem melhor aqui.", "Vamos encontrar um ponto de equilíbrio real." },
			lowball = { "Esse preço está bem abaixo do mercado.", "Nós dois sabemos que vale mais do que isso." },
			accept = { "Negócio limpo e inteligente. Fechado.", "Justo para os dois lados." },
			walkAway = { "Os números não fecham. Até mais.", "Prefiro vender para quem pague valor justo." },
			reject = { "Tranquilo, faz parte do jogo.", "Quem sabe na próxima." },
		},
	},

	Suspicious = {
		id = "Suspicious",
		name = "Desconfiado",
		askMarkupMin = 1.12,
		askMarkupMax = 1.4,
		minAcceptRatioMin = 0.8,
		minAcceptRatioMax = 0.92,
		valueKnowledge = 0.7,
		initialTolerance = 65,
		lowballSensitivity = 1.5,
		generousRecovery = 6,
		dialogues = {
			greeting = { "Espero que você seja honesto comigo.", "Já me enganaram antes, então vou ficar atento." },
			counter = { "Hmm... não sei se posso confiar nessa oferta.", "Me prova que está jogando limpo." },
			lowball = { "Sabia! Está tentando passar a perna em mim!", "Era isso que eu temia..." },
			accept = { "Está bem... acho que dá para confiar.", "Fechado. Só espero não me arrepender." },
			walkAway = { "Não confio nesse lugar. Vou embora.", "Esquece, estou saindo." },
			reject = { "Tanto faz.", "Já desconfiava." },
		},
	},
}

return table.freeze(Personalities)
