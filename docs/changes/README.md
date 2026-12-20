# Registro de Mudanças (`docs/changes/`)

Este diretório guarda o histórico prático das alterações feitas no projeto **Trato Feito**.

## Regra de organização
- **Mudanças grandes** (nova feature, redesign de HUD, mudança de arquitetura ou nova versão de documentação): ganham um arquivo próprio no formato `YYYY-MM-DD_<tema-curto>.md`.
- **Mudanças pequenas** (correção pontual, ajuste de número, texto ou refatoração curta): **não** geram arquivo separado na hora — são acumuladas e salvas juntas em um arquivo de lote (ex.: `YYYY-MM-DD_lote-ajustes.md`).

## Conteúdo mínimo de cada arquivo
1. **Data e commit(s) relacionado(s)**
2. **O que mudou** (arquivos afetados)
3. **Como testar / validar**
4. **Pendências ou conflitos encontrados** (ex.: divergência entre Git local e Roblox Studio)
