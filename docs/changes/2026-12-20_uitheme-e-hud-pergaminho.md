# Kit Visual `UITheme` e Redesign do HUD de Proposta (Pergaminho & Dourado)

- **Data:** 2026-12-20
- **Referência de regras:** `contexto/Trato_Feito_Documentacao_Roteiro_v0_7.docx` (Seções 4.4, 4.10 e 4.14)
- **Skill aplicada:** `roblox-ui`

## Arquivos criados / alterados
- **`src/shared/Config/UITheme.luau`** *(novo)*: tema global reutilizável (`#F5EBD6` / `#EADBC0`, moldura `#C6923A` / `#8C5E22`, texto `#2E2118`, botões semânticos `#2E7AC0` / `#3E9B4F` / `#C43E3E`, barra de paciência em 4 faixas, slots `SliceCenter` prontos para arte 9-slice, helpers `applyPanelStyle`, `createOrnamentFrame`, `createBeveledButton`).
- **`src/shared/Types/PawnShopTypes.luau`**: tipos públicos seguros `OfferHistoryEntry`, `NegotiationState` e campos opcionais `negotiationState`, `isFinalWarning`, `queueCount`, `offerHistory` em `PublicOfferView`.
- **`src/server/Features/PawnShop/NpcQueueService.luau`**: helper `getQueueCount(player)`.
- **`src/server/Features/PawnShop/NegotiationService.luau`**: envio de `negotiationState`, `isFinalWarning`, `queueCount` e `offerHistory` (zero dado secreto).
- **`src/client/Features/PawnShop/PawnShopGuiController.luau`** *(Git + Studio, preservando `AuctionLiveCard`)*:
  - `ScreenGui` com `ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`, `ZIndexBehavior = Sibling`.
  - Janela `DealWindow` responsiva (`UIAspectRatioConstraint`, `UISizeConstraint`, `UIScale` pop-in).
  - Faixa dourada `TRATO FEITO — NEGOCIAÇÃO` + badge `Fila: X`.
  - Coluna esquerda: moldura dourada do item com nome no topo, preview 2D com **zoom ao clicar** e caixa **Estatísticas do Item** (3 colunas: `Valor Pedido`, `Condição`, `Avaliação`).
  - Coluna direita: retrato/emote + nome do cliente (**sem personalidade**), diálogo letra a letra com **pausa de `1,2 s`**, barra de paciência em **4 faixas** (**sem %**), bloco **Especialista** (`Aprendiz • 25 Moedas` ativo; `Júnior`/`Pleno` como `Em breve`), campo numérico + **`▲`/`▼`** + **`Enviar Contraproposta`**, **`Aceitar Proposta`** / **`Recusar Cliente`**, **histórico compacto** das ofertas e botão **`FECHAR`**.
  - Bloqueio de botões durante resposta/análise para evitar duplo clique.

## Verificação
- Sincronizado no Roblox Studio (`Edit`) com `syntaxOk = true`, `hasDealWindow = true` e `hasAuctionLive = true`.
- Basta parar e dar **Play** novamente para testar o novo HUD ao entrar atrás do balcão com um NPC na frente.
