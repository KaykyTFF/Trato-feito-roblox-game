# Roblox Teste

Projeto organizado em arquitetura modular por **feature** (camadas `Server`, `Client` e `Shared`), pronto para **Rojo + Git**, com `--!strict`, `Logger`, `Janitor`, `Validation`, `Remotes` centralizado e `DataStoreService` isolado.

## Árvore de Pastas

```text
roblox-teste/
├── default.project.json
├── .gitignore
├── README.md
├── CONTRIBUTING.md
├── selene.toml
├── stylua.toml
└── src/
    ├── server/                              -> ServerScriptService.Server
    │   ├── Main.server.luau                 # Bootstrap mínimo (ordem explícita no Loader)
    │   ├── Core/
    │   │   ├── Loader.luau                  # Init() -> Start() com xpcall + Logger
    │   │   ├── Validation.luau              # Validação de tipo, intervalo, alvo e rate limit
    │   │   └── DataStoreService.luau        # DataStore isolado (pcall, backoff, lock, BindToClose)
    │   └── Features/
    │       ├── Combat/
    │       │   └── CombatService.luau
    │       └── Mannequin/
    │           └── MannequinService.luau
    │
    ├── client/                              -> StarterPlayer.StarterPlayerScripts.Client
    │   ├── Main.client.luau                 # Bootstrap mínimo (ordem explícita no Loader)
    │   ├── Core/
    │   │   └── Loader.luau                  # Init() -> Start() com xpcall + Logger
    │   ├── Features/
    │   │   └── Mannequin/
    │   │       └── HitboxDebugController.luau
    │   └── UI/
    │
    └── shared/                              -> ReplicatedStorage.Shared
        ├── Config/
        │   ├── Environment.luau             # DEV / PROD + flags de debug
        │   └── Constants.luau               # Constantes globais
        ├── Types/
        │   └── Types.luau                   # Tipos --!strict compartilhados
        ├── Modules/
        │   ├── Logger.luau                  # info / warn / error controlado por Environment
        │   └── Janitor.luau                 # Limpeza de conexões e instâncias
        ├── Remotes/
        │   └── Remotes.luau                 # Único ponto de acesso aos Remotes
        └── Features/
            ├── Combat/
            │   └── CombatConfig.luau
            └── Mannequin/
                ├── MannequinConfig.luau
                └── HitboxUtil.luau
```

## Serviços do Studio fora de `src/`
- `ReplicatedStorage.Assets/{Characters,VFX,UI}` — assets separados do código.
- `ReplicatedStorage.Remotes/` — instâncias de `RemoteEvent`/`RemoteFunction` gerenciadas por `Shared.Remotes.Remotes`.
- `ServerStorage/{Templates,ServerModules}` — recursos exclusivos do servidor.
- `Workspace/{Entities,Map,Effects}` — entidades (`Mannequin` com tag `Mannequin`), mapa e efeitos.

## Convenções
Consulte [CONTRIBUTING.md](CONTRIBUTING.md) para padrões de nomenclatura, `--!strict`, segurança e confiabilidade.
