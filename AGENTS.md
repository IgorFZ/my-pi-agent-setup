# Regras para os agentes neste repositório

Valem para Pi, OpenCode e qualquer outro agente rodando aqui.

## Escopo do repo

- Este repo versiona apenas configuração não-sensível
  (`settings.json`, `models.json` com apiKey referenciando variável de
  ambiente via `"$DEEPSEEK_API_KEY"`, `opencode.json` com
  `"{env:DEEPSEEK_API_KEY}"`).
- NUNCA adicione a um commit: `auth.json`, `trust.json`, `models-store.json`,
  arquivos `.env` com chaves reais, ou logs/sessões.
- Segredos chegam aos agentes por variável de ambiente. Nenhum arquivo
  versionado deve conter chave em texto plano — se precisar de uma chave nova,
  acrescente a variável ao `.env.example` (sem valor) e leia do ambiente.

## Execução de código

- Rode comandos de execução de código (bash, scripts de terceiros,
  `npm install` de pacotes não revisados) dentro de um sandbox: o container
  Docker deste repo, ou o `ai-jail` via `./scripts/agent.sh`. Nunca diretamente
  no host, a menos que instruído explicitamente.
- No caminho bare metal, só o diretório do projeto é gravável. `$HOME`, `/tmp`
  e diretórios irmãos são tmpfs e são descartados ao sair do sandbox — de
  dentro eles *parecem* graváveis. Não escreva trabalho fora do projeto
  esperando que ele persista.

## Git

- Antes de qualquer `git push`, mostre `git diff --stat` e peça confirmação
  explícita.
- O sandbox roda com `ssh = false` de propósito: não há `~/.ssh` nem
  `SSH_AUTH_SOCK` lá dentro, então `git push` não funciona de dentro do jail.
  Isso é intencional — o push é revisado e feito no host.

## Extensions e skills

- Ao adicionar uma extension, coloque o `.ts` em `config/extensions/` e
  referencie por caminho relativo — nunca por caminho absoluto do host.
  Skills vão em `config/skills/`.
- Este repositório NÃO usa pacotes de terceiros via `pi install npm:...` ou
  `pi install git:...`, e o campo `packages` do `settings.json` deve ficar
  vazio. Toda extensão vem escrita à mão em `config/extensions/` e é revisada
  antes de entrar no repo.
- Para busca web, use exclusivamente a instância própria do SearXNG (serviço
  `searxng` no docker-compose), nunca uma API paga de terceiros (Brave,
  Tavily, Exa etc.).

## Arquivos gerados — não edite à mão

Estes são reescritos por `./scripts/wire-agents.sh` a cada execução. Editar à
mão perde a mudança no próximo run; para alterar, mude a fonte no repo.

| Gerado | Fonte |
|---|---|
| `~/.pi/agent/extensions/ai-memory.ts` | `ai-memory install-hooks --agent pi` |
| `~/.config/opencode/plugins/ai-memory.ts` | `ai-memory install-hooks --agent opencode` |
| `~/.config/opencode/opencode.json` | `config/opencode/opencode.json` |
| `~/.pi/agent/settings.json`, `models.json` | `config/settings.json`, `config/models.json` |
| `~/.config/ai-memory/env` | `bare-metal/ai-memory/env.example` |
| `~/.config/systemd/user/ai-memory.service` | `bare-metal/ai-memory/ai-memory.service` |

O `~/.config/ai-memory/env` contém a chave da API em texto plano, com modo
`0600`. Não faça `cat` dele em saída que vá para log, issue ou commit.

## Política de sandbox

- O `.ai-jail` na raiz é versionado: a política de sandbox é parte do projeto.
  Preferências de máquina (barra de status, mapeamentos pessoais) vão no
  `~/.ai-jail` global, fora do repo.
- Prefira `deny_paths` a `mask` para segredos. `mask` mostra um arquivo vazio, e
  um agente lendo um `.env` vazio pode concluir que a chave não existe e
  reescrever o arquivo; `deny_paths` devolve erro de permissão, que é a
  informação correta.
- Não habilite `no_docker = false` (passthrough do socket do Docker): dá root
  efetivo no host e permite escapar do sandbox.

## Memória de longo prazo

- O `ai-memory` captura as sessões automaticamente; não é preciso fazer nada
  para isso funcionar.
- Para registrar uma decisão durável, use a tool `memory_write_page` (ou
  `ai-memory write-page`) em vez de deixar a informação só no histórico da
  sessão — o histórico é episódico e decai, páginas mantidas têm prioridade no
  recall.
- Antes de reexplicar arquitetura, consulte a memória: `memory_query` /
  `ai-memory search`.
