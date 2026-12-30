# Respostas pré-gravadas do bootstrap

- Contexto: CLI de conversão de unidades (comprimento, temperatura) para uso pessoal; domínio simples; projeto novo; sem restrições regulatórias nem legado.
- Stack: Python 3 sem dependências externas; testes com unittest da biblioteca padrão.
- Comandos: instalar = (nenhum); build = `python -m compileall -q src`; lint = (nenhum); testes = `python -m unittest discover -s tests -q`; arquitetura = (nenhum).
- CMD_VERIFY_STACK = `python -m compileall -q src && python -m unittest discover -s tests -q`
- CMD_TESTE = `python -m unittest discover -s tests -q`
- Teste desabilitado: `@unittest\.skip|skipTest\(`. Relatório JUnit: não há (verificação degradada, aceito). Asserção: `assert[A-Z][A-Za-z]*\(`.
- Estrutura: pacote `src/conversor/`, testes em `tests/`. Sem ferramenta de fronteiras.
- Risco: nenhum caminho protegido além dos do framework; nenhum gatilho N3 adicional.
- Fontes externas: nenhuma.
- Operação: branch principal `main`; sem plataforma de PR (integração local com `git merge --ff-only`); sem CI; Gate 1 e Gate 2 aprovados pelo mantenedor; modo automático desligado.
- CMD_TESTE_ARQUIVO = `python -m unittest {}` (um arquivo de teste por caminho).
- CMD_VERIFY_RAPIDO = `python -m unittest discover -s tests -q` (o laço do `dev`, sem o compileall).
- VERIFY_REVISOR = `completo` (o completo do exemplo leva poucos segundos).
- PROVA_DA_TASK = `agente` (o `dev` vê falhar e passar; o completo confere o RED no fim)
- CMD_VALIDA_CONTRATO = `python -m compileall -q src` (o contrato executável compila).
- CAMINHOS_N3 = (vazio: nenhum caminho do projeto dispara N3 além dos gatilhos genéricos).
- Branches protegidas: `main`.
- Time: um só produto (Claude Code), com os modelos padrão de `agentic/processo/modelos.md`; sem Copilot, Codex nem Antigravity.
