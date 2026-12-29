# Execução sem repetição: cada prova roda uma vez — Design

**Data:** 2026-12-28
**Status:** aprovado (2026-12-28)
**Autor:** mantenedor do framework (decisões) · Claude (redação e análise)
**Origem:** pedido do dono em 2026-12-28: atacar as causas do desperdício na execução, com os papéis como estão. Continua `2026-12-28-fim-da-serie-design.md`.

## 1. Intenção

A task chega à execução com regras, critérios e arquivos decididos. O tempo dela tem de ir para escrever, e não para provar de novo o que já está provado.

## 2. O que foi medido

Sessenta sessões de papel, em duas instâncias (uma Python com banco, outra Java), contando rodadas de teste de mais de 40 s: 1.096 min só de teste.

| Fato | Dado |
|---|---|
| Rodado à mão pelos papéis | 537 min (49%) |
| Dentro disso, pelo revisor, em arquivos já provados e nos ataques dele | cerca de 180 min |
| `verifica-red` repetido na mesma sessão | 119 min |
| Caso mais claro | 7 linhas num arquivo de teste refizeram a prova dos 11 da task: 25 min depois de outros 25 |
| Rodada feita só para copiar o motivo das falhas para o relatório | 13 min |
| Cobertura ligada no comando da prova | 71 s contra 36 s, nos mesmos 30 casos, dois pares |

Limites: parte do que roda à mão é trabalho útil, e a divisão não foi medida; duas instâncias, numa máquina só.

## 3. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
1. Retocar um teste, ou o documento da task, não refaz a prova dos outros.
2. A prova diz quais casos falharam e por quê, sem rodar de novo.
3. Erro de ambiente aparece no primeiro arquivo.
4. Cada papel sabe o que roda à mão e o que é do script.

**Não-objetivos**
- Juntar papéis; mudar gates, escopo ou o completo do fim da série; deixar mais rápida a suíte de um projeto.

**Anti-objetivos**
- Prova reaproveitada quando mudou o que o teste usa.
- RED aceito sem ter falhado.

## 4. Abordagens

| | O que muda | Troca | Escolha |
|---|---|---|---|
| A | só os contratos | o retoque segue refazendo tudo | parte da escolha |
| B | A + prova achada pelo conteúdo | dependência que não cita o arquivo escapa até o completo | **Escolhida pelo dono** |
| C | juntar `testes` e `dev` | perde o isolamento: o teste malfeito deixa de ser pego por outro | Descartada pelo dono |

## 5. Desenho

### 5.1 Prova pelo conteúdo
- A prova segue guardada pelo commit (RED) e pela árvore (GREEN), e essa consulta vem primeiro. Só o que ela não acha é procurado pelo **conteúdo**.
- **Conteúdo de um arquivo:** ele, mais toda a árvore do commit, menos a documentação (`docs/`, `agentic/projeto/`) e menos os outros testes **independentes** da mesma prova.
- **Independente:** está na lista de arquivos a provar, a linguagem dele obriga a citar o arquivo para reusar o que está nele (Python, JavaScript, TypeScript, Dart, Java) e nenhum outro arquivo da árvore, fora a documentação, tem o nome dele. Na dúvida, conta como dependência.
- Teste que cita `docs/` ou `agentic/projeto/` leva a documentação no conteúdo. Quando a produção, a configuração ou um apoio a cita, todos levam. `"/docs"`, entre aspas, é rota, e não a pasta.
- O documento da task (`agentic/projeto/**/tasks/`) muda a cada papel: só entra no conteúdo do teste que cita `agentic/projeto/`.
- Se a busca do git falha, não há conteúdo, e tudo roda.
- Prova pela suíte inteira segue só por commit.
- Código de produção, configuração e apoio de teste entram sempre: mudou, prova de novo.
- A assinatura do caminho de prova continua na chave. `AGENTIC_RED_SEM_CACHE=1` e `AGENTIC_VERIFY_SEM_CACHE=1` refazem tudo.

### 5.2 Casos e motivos
- O `red-junit.sh` imprime cada caso que falhou, com a primeira linha do motivo, lidos do JUnit que o comando gravou.
- O texto que o teste imprime (CDATA) não é marca: um caso que passou e imprimiu `<failure` não vira RED. Defeito anterior a este desenho, incluído a pedido do dono.
- O `verifica-red.sh` junta isso, por arquivo de teste, em `agentic/.estado/red-casos.txt`, também dos arquivos reaproveitados. Sem relatório por caso, vai o fim da saída.
- O relatório do `testes` aponta para esse arquivo, e ninguém roda de novo para preenchê-lo.

### 5.3 Ambiente
- Se o primeiro arquivo de um executor não roda caso nenhum (126) ou o comando não existe (127), os outros dele não rodam. A mensagem diz quantos ficaram e repete a saída.

### 5.4 O que cada papel roda
| Papel | À mão | Pelo script |
|---|---|---|
| `testes` | só os casos novos ou retocados | `verifica-red.sh`, uma vez, depois da autoconferência e do commit |
| `dev` | só os casos que está fazendo passar e, uma vez, os de impacto que a task não cita | `verify.sh --rapido`: no PR por intent, na entrega; fora dele, no laço, como já era |
| `revisor` | os ataques dele e o que o script não provou (`degradado:`, lista da correção) | `verify.sh --revisor`; `já provado` basta |

- Teste existente afetado não roda antes do RED: o código não mudou, e ele passa. O `testes` lê e aponta o conflito com a spec.
- Prova longa roda sem `timeout`. Interrompida, o que já foi provado fica guardado.
- O comando da prova roda sem cobertura; ela fica no completo.

### 5.5 Correção depois da revisão
- Só passa pelo `testes` se faltar teste ou ele estiver errado; o resto vai direto ao `dev`.
- Volta para a sessão que fez o trabalho, se ela ainda estiver aberta, com o brief da rodada; encerrada, é despacho novo.

## 6. Como isso se prova
- Uma série de testes por item, antes do código: retoque num arquivo, no documento, no apoio, em produção; teste citado por outro; linguagem fora da lista; caso e motivo; primeiro arquivo sem caso.
- Num clone, a sequência real do caso das 7 linhas: das 11 chaves, muda só a do arquivo emendado (conferido em 2026-12-28, comparando as chaves, sem rodar os testes do projeto; calcular as 11 levou 4 s).
- Coerência: cada regra nos dois lados.

## 7. Limites aceitos
- Teste que depende de outro sem citá-lo (o de arquitetura que varre as classes, a segunda classe de um arquivo Java, a pasta `docs` montada por partes) pode ficar com prova antiga até o completo.
- Teste instável pode aparecer só no completo, porque o revisor não o roda de novo.
