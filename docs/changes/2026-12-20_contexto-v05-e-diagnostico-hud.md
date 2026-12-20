# Análise do Contexto v0.5 e Diagnóstico do HUD Central

- **Data:** 2026-12-20
- **Relacionado a:** commit `babb073` (HUD central) e substituição de `contexto/Trato_Feito_Documentacao_Roteiro_v0.4.docx` por `contexto/Trato_Feito_Documentacao_Roteiro_v0_5.docx`

## 1. Por que o novo HUD central não apareceu no Studio
O commit `babb073` foi enviado para o GitHub e aplicado no `Edit`, mas o **Roblox Studio (Team Create)** passou a ter outra versão de `StarterPlayer.StarterPlayerScripts.Client.Features.PawnShop.PawnShopGuiController`:
- **No Studio (`Edit` e `Client` em Play Mode):** `37.633` bytes (`423` linhas), contendo **47 referências a `Auction`/`Leilão`** (`AuctionController`, `Auctions`, `AuctionTypes`, `AuctionLiveCard`, botão `Leilão`).
- **Posição atual do `OfferCard` no Studio:** `{0.5, 0}, {1, -16}` (`560×258`), sem `OfferBackdrop` e sem `RARITY_META`.
- **Ação tomada:** **não** sobrescrevemos o Studio para evitar perder o trabalho de **Leilão** que está lá.

## 2. Principais decisões da Documentação v0.5
1. **Ciclo de tempo:** 1 dia de jogo = **15 minutos reais** (`900s`); aluguel a cada **7 dias ativos online** (~1h45min), contando na virada `23:59 → 00:00`.
2. **Negociação sem limite de rodadas:** encerra apenas por aceite, recusa ou esgotamento da barra de paciência. Cada contraproposta sempre gasta um pouco de paciência.
3. **Carência e pausa:** 30 s de carência inicial na paciência; se o **NPC sair da hitbox dele**, a negociação **pausa** (não encerra na hora).
4. **Hitboxes de atendimento (Seção 4.10):** `npcHitbox` e `counterHitbox` (não são zonas do mundo), com validação obrigatória no servidor.
5. **Conversa natural (Seção 4.14):** pausa fixa de **1,2 s** antes da resposta do NPC, texto letra a letra e 4 faixas de cor na barra de paciência.
6. **O que NUNCA aparece no HUD de proposta:**
   - Valor real, autenticidade e preço mínimo.
   - **Cor de raridade antes da avaliação ou compra** (revelada só após avaliar/comprar).
   - **Personalidade como rótulo**.
   - **Paciência em número (%)**.
   - **Limite de rodadas**.
7. **Zonas e anti-estagnação (Seção 4.7):** 4 mecanismos aprovados (lucro limitado, melhorias travadas em zonas pagas, itens/compradores raros exclusivos e metas/reputação).

## 3. Pontos de atenção no Output do Studio
- `Remote event invocation queue exhausted for ReplicatedStorage.Remotes.PawnClockUpdated` (ainda sem `OnClientEvent` conectado no cliente).
- Itens soltos pré-existentes no Studio (`Workspace.Walk` e `Workspace.Hammer System`) continuam gerando avisos/erros.

## 4. Próximos passos pendentes
- Alinhar se o código de **Leilão (`Auctions`)** do Studio deve ser trazido para o Git (lembrando que na v0.5 ele está fora do MVP).
- Reaplicar o **HUD central** preservando (ou separando) o módulo de Leilão e ajustando para as regras da **v0.5** (sem rodadas, sem número de paciência, sem rótulo de personalidade, sem cor de raridade antes da avaliação/compra).
