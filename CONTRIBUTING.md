# Convenções de Contribuição

Este documento define as convenções obrigatórias do projeto para manter o código limpo, seguro e previsível.

## Arquitetura
- **Camadas:** `Server` (`src/server`), `Client` (`src/client`) e `Shared` (`src/shared`).
- **Organização por feature:** cada domínio (ex.: `Combat`, `Mannequin`, `Inventory`) fica em `Features/<Nome>/` dentro da camada correspondente.
- **Bootstraps mínimos:** `Main.server.luau` e `Main.client.luau` apenas invocam o `Loader`. Toda a lógica fica em `ModuleScripts`.
- **Ordem de ciclo de vida:** todo módulo registrado no `Loader` pode expor `Init()` (sem yields longos, para conexões e setup) e `Start()` (executado via `task.spawn` após todos os `Init()`).

## Padrões de Código (Luau)
- Use `--!strict` no topo de todo `ModuleScript` sempre que possível e tipe funções públicas.
- **Nomenclatura:**
  - `PascalCase`: módulos, classes, pastas, serviços, controllers e tipos.
  - `camelCase`: variáveis locais e funções.
  - `MAIUSCULAS_COM_UNDERSCORE`: constantes.
- **Responsabilidade única:** cada módulo faz uma coisa bem feita, com API pública pequena e comentários curtos.
- **Sem números mágicos:** valores e balanceamento ficam em `Config/Constants.luau` ou `<Feature>Config.luau`.

## Segurança e Confiabilidade
- **Zero confiança no cliente:** toda entrada recebida pelo servidor deve passar por `Server/Core/Validation.luau` (tipo, intervalo, permissão e rate limit).
- **Remotes centralizados:** todo acesso a `RemoteEvent`/`RemoteFunction` deve passar por `Shared/Remotes/Remotes.luau`.
- **DataStore isolado:** apenas `Server/Core/DataStoreService.luau` conversa com `DataStoreService`, usando `pcall`, retry com backoff, session lock e `BindToClose`.
- **Logs:** use `Shared/Modules/Logger.luau` (`info`, `warn`, `error`) em vez de `print` solto.
- **Limpeza de memória:** registre conexões e instâncias temporárias em um `Janitor` (`Shared/Modules/Janitor.luau`).
