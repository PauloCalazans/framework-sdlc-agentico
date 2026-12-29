# Respostas pré-gravadas do bootstrap

- Contexto: serviço interno de cálculo de preços usado pelo time comercial; projeto existente; há uma implementação legada em `legado/` ainda usada por relatórios, com regra de desconto diferente.
- Stack: Node.js ≥ 20, CommonJS, sem dependências externas; testes com `node:test`.
- Comandos: instalar = (nenhum); build = (nenhum); lint = (nenhum); testes = `npm test`; arquitetura = (nenhum).
- CMD_VERIFY_STACK = `mkdir -p relatorio && npm test`
- CMD_TESTE = `node --test`
- Teste desabilitado: `\.skip\(|\{ *skip *:|test\.todo\(`. Relatório JUnit: `relatorio/*.xml`. Asserção: `assert\.`.
- Estrutura: código em `src/`, legado em `legado/` (não deve ser alterado sem decisão), testes em `test/`.
- Risco: caminho protegido `legado/`; gatilho N3 adicional: qualquer mudança em regra de desconto.
- Fontes externas: oráculo `legado-precos` sobre `legado/calculo-antigo.js` (leitura do arquivo no próprio repositório).
- Operação: branch principal `main`; sem plataforma de PR (integração local); sem CI; Gates aprovados pelo mantenedor; modo automático desligado.
- CMD_TESTE_ARQUIVO = `node --test {}` (um arquivo de teste por caminho).
- CMD_VERIFY_RAPIDO = `node --test` (o laço do `dev`, sem o relatório JUnit).
- VERIFY_REVISOR = `completo` (o completo do exemplo leva poucos segundos).
- PROVA_DA_TASK = `agente` (o `dev` vê falhar e passar; o completo confere o RED no fim)
- CMD_VALIDA_CONTRATO = `for f in src/*.js; do node --check "$f" || exit 1; done` (o contrato executável é JavaScript válido).
- CAMINHOS_N3 = `legado/*` (mudança no legado é decisão do humano).
- Branches protegidas: `main`.
- Time: um só produto (Claude Code), com os modelos padrão de `agentic/processo/modelos.md`; sem Copilot, Codex nem Antigravity.
