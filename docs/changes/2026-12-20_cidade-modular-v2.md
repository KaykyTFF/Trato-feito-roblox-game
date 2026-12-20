# Cidade Modular `Workspace.City` (5 Etapas, Baseada nas Referências)

- **Data:** 2026-12-20
- **Local:** Roblox Studio (`Edit`) — `Workspace.City` (~`1.646` instâncias)
- **Skill aplicada:** `roblox-world-building`
- **Substituiu:** `Workspace.Map.ReferenceCity` (protótipo anterior). **Preservado intacto:** loja do jogador, `ShopZones`, `SpawnLocation` e `AuctionDistrict`.

## Hierarquia criada
- `Workspace/City/Terrain`: terreno base do Subúrbio e Centro, falésia/platô rochoso do Distrito Nobre (`NOBLE_Y = 24`), encosta oeste, praia e baía costeira (`WATER_LEVEL_Y = -4`).
- `Workspace/City/Roads`: malha em grade múltipla de `8` studs (`ROAD_WIDTH = 24`, `SIDEWALK_WIDTH = 8`, `SIDEWALK_HEIGHT = 0.6`), meio-fio claro, faixas de pedestres com `CROSSWALK_LIFT = 0.03` (sem z-fighting) e **zero trilhos/bondes/carros**.
- `Workspace/City/Canal`: leito (`-7`), água translúcida (`-4`), margens de pedra, guarda-corpos de ferro e 3 pontes niveladas — incluindo a **Ponte Principal com arco radial de pedra** na entrada do Centro.
- `Workspace/City/Districts/{Suburb, Downtown, NobleDistrict}`:
  - **Subúrbio:** casas aconchegantes e lojinha com toldo listrado.
  - **Centro:** prédios de tijolo/pedra de 2–4 andares, `MarketPlaza` com barracas ao ar livre e `ClockTower` (mostradores iluminados e pináculo escalonado).
  - **Distrito Nobre:** `GrandStaircase` sólida (26 degraus), `FountainPlaza` com fonte de mármore de 3 níveis e prédios europeus/comerciais elegantes (bege e cinza-azulado, **sem mansão gigante**).
- `Workspace/City/Props`: postes clássicos (`PointLight` sem sombra pesada), bancos, canteiros floridos, barracas de feira e árvores estilizadas com variação natural de escala/rotação.
- `Workspace/City/Lots/{Suburb, Downtown, NobleDistrict}`: **7 lotes** nivelados e cercados de pedra com balcão reservado (`3` no Subúrbio, `2` no Centro, `2` no Distrito Nobre).
- `Lighting`: `LightingStyle = Soft`, dia ensolarado quente (`ClockTime = 14.2`), `Atmosphere` (`StartDistance = 120`), `Clouds` em `Terrain` e `CityColorGrade`.
