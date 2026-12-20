# Cidade Detalhada Baseada na Referência (`Workspace.Map.ReferenceCity`)

- **Data:** 2026-12-20
- **Local:** Roblox Studio (`Edit`) — `Workspace.Map.ReferenceCity` (~1.454 instâncias)
- **Preservado intacto:** loja do jogador (`Counter`, paredes, `ShopZones`), `SpawnLocation`, `AuctionDistrict` e `Workspace.Car`.

## Estrutura criada
1. **Subúrbio (`Suburb`):** avenida principal com faixas amarelas e trilhos de bonde, ruas transversais, casas e lojinhas com toldos listrados, barracas de mercado, postes com `PointLight`, árvores, caminho de terra e o **lote inicial dourado** (`StarterGoldenPlot`) com borda neon e balcão.
2. **Canal e Pontes (`CanalAndBridges`):** canal com paredes de tijolo, água translúcida, barcos a remo com proa e bordas, 3 pontes de pedra com balaustradas e o **arco monumental de entrada** (`GrandCenterBridge`).
3. **Centro (`Downtown`):** boulevard com **bonde vintage** (`VintageTram`), prédios de 2 a 3 andares com cornijas e toldos, praça de mercado com 5 barracas, passeio junto ao canal e a **Torre do Relógio** (`ClockTower`) com mostradores iluminados e pináculo escalonado em ardósia.
4. **Distrito Nobre (`NobleDistrict`):** platô rochoso elevado (`Y = 26`) com vegetação e balaustrada, **escadaria monumental** (`GrandStaircase`), fonte de mármore (`NobleFountain`), **Prefeitura clássica com colunas, frontão e cúpula** (`NobleTownHall`) e mansões laterais.
5. **Cenário Costeiro e Iluminação (`Backdrop` + `Lighting`):** baía oceânica ao norte, colinas costeiras em cunha, falésia oeste com dois edifícios clássicos e iluminação quente de tarde (`ClockTime = 14.8`, `Atmosphere`, `CityColorGrade`).

## Pendências / ajustes opcionais
- `Workspace.Car` ficou posicionado sobre a borda do canal/ponte leste — pode ser reposicionado na avenida.
- Salvar uma nova versão na nuvem no Studio quando estiver satisfeito com a composição.
- Conectar os `Zone` bounds de `Suburb`, `Downtown` e `NobleDistrict` ao futuro `ZoneService` (Fase 4 da `v0.6`).
