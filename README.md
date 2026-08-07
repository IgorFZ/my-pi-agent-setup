# Pi Agent Setup

Configuração versionada de agentes de código, com busca web própria (SearXNG),
visão computacional (Z.AI GLM-4.6V-Flash) e skills customizáveis.

Dois agentes, dois modos de execução:

| | Agente | Isolamento | Memória de longo prazo |
|---|---|---|---|
| **Docker** | Pi | Container | — |
| **Bare metal** | Pi ou OpenCode | [ai-jail](https://github.com/akitaonrails/ai-jail) (bwrap + Landlock + seccomp) | [ai-memory](https://github.com/akitaonrails/ai-memory) |

O caminho Docker é o mais simples e continua igual. O caminho bare metal roda
o agente direto no host, confinado pelo `ai-jail` ao diretório do projeto, e
compartilha memória entre Pi e OpenCode via `ai-memory` — dá para sair do Pi no
meio de uma tarefa, abrir o OpenCode no mesmo diretório e continuar sem
reexplicar nada.

## Estrutura

```
pi-agent-setup/
├── config/
│   ├── settings.json             # Preferências do Pi (versionável)
│   ├── models.json               # Provedores do Pi (apiKey via $DEEPSEEK_API_KEY)
│   ├── extensions/
│   │   ├── web-search.ts         # Busca web via SearXNG local
│   │   └── vision.ts             # Análise de imagens via Z.AI GLM-4.6V-Flash
│   ├── skills/
│   │   └── skill-creator/        # Skill da Anthropic para criar/avaliar skills
│   ├── opencode/
│   │   └── opencode.json         # Config do OpenCode (DeepSeek + MCP ai-memory)
│   └── searxng/
│       └── settings.yml.example  # Config base do SearXNG (copie para settings.yml)
├── docker/                       # --- caminho Docker ---
│   ├── Dockerfile
│   ├── entrypoint.sh
│   └── docker-compose.yml        # Pi Agent + SearXNG
├── bare-metal/                   # --- caminho bare metal ---
│   ├── ai-jail/
│   │   ├── global.ai-jail.example    # Template do ~/.ai-jail
│   │   └── project.ai-jail.example   # Template de .ai-jail para outros repos
│   └── ai-memory/
│       ├── env.example           # Ambiente do servidor (LLM de consolidação)
│       └── ai-memory.service     # Unit systemd de usuário
├── scripts/
│   ├── bootstrap.sh              # Setup local mínimo (só sincroniza config do Pi)
│   ├── pi-full.sh                # Pi local, sem sandbox e sem memória
│   ├── host-prereqs.sh           # [sudo] bubblewrap + perfil AppArmor
│   ├── install-bare-metal.sh     # Instala ai-jail, ai-memory e OpenCode
│   ├── ai-memory-up.sh           # Sobe o servidor de memória
│   ├── wire-agents.sh            # Conecta Pi e OpenCode à memória
│   ├── agent.sh                  # Roda agente sandboxed + com memória
│   └── doctor.sh                 # Diagnóstico do caminho bare metal
├── .ai-jail                      # Política de sandbox deste repo (versionada)
├── AGENTS.md                     # Regras para os agentes neste repositório
├── .env.example
└── .gitignore
```

## Uso com Docker (isolado)

1. Copie `.env.example` para `docker/.env` e preencha suas chaves:
   ```bash
   cp .env.example docker/.env
   # Edite docker/.env com suas chaves reais
   ```

2. Execute:
   ```bash
   docker compose -f docker/docker-compose.yml run --rm pi-agent
   ```

### Variáveis de ambiente

| Variável | Necessária | Descrição |
|---|---|---|
| `DEEPSEEK_API_KEY` | Sim | Chave da API DeepSeek (modelo principal) |
| `ZAI_API_KEY` | Não | Chave da API Z.AI (Zhipu) para a tool `vision` |
| `ZAI_VISION_MODEL` | Não | Modelo de visão (padrão: `GLM-4.6V-Flash`) |
| `ZAI_BASE_URL` | Não | Base URL da API Z.AI (padrão: `https://api.z.ai/api/paas/v4`) |
| `SEARXNG_URL` | Não | URL do SearXNG. No container: `http://searxng:8080`. No host: `http://localhost:8081` (o compose publica `8081:8080`) |

O servidor `ai-memory` não lê o `docker/.env` — ele lê
`~/.config/ai-memory/env`, renderizado por `scripts/ai-memory-up.sh` a partir de
`bare-metal/ai-memory/env.example`, reaproveitando a mesma `DEEPSEEK_API_KEY`.

## Uso local direto

```bash
./scripts/bootstrap.sh
```

Depois rode `pi` e faça login no DeepSeek, ou exporte `DEEPSEEK_API_KEY`.

Para busca web funcionar, suba o SearXNG:

```bash
cp config/searxng/settings.yml.example config/searxng/settings.yml
sed -i "s|ultrasecretkey|$(openssl rand -hex 32)|" config/searxng/settings.yml
docker compose -f docker/docker-compose.yml up -d searxng
```

Rode com todos os built-ins:

```bash
./scripts/pi-full.sh
```

Sem sandbox e sem memória. Para isso, use o caminho abaixo.

## Uso bare metal (ai-jail + ai-memory)

Roda Pi ou OpenCode direto no host, confinado pelo `ai-jail` e com memória de
longo prazo compartilhada pelo `ai-memory`.

### Instalação

```bash
# 1. Pré-requisitos de host. Único passo que precisa de root.
sudo ./scripts/host-prereqs.sh

# 2. Instala ai-jail, ai-memory e OpenCode em ~/.local (sem root)
./scripts/install-bare-metal.sh

# 3. Sobe o servidor de memória (serviço systemd de usuário)
./scripts/ai-memory-up.sh

# 4. Conecta Pi e OpenCode à memória
./scripts/wire-agents.sh

# 5. Confere tudo
./scripts/doctor.sh
```

> **Ubuntu 24.04+ / Debian 13+:** o passo 1 não é opcional. Essas distros ligam
> `kernel.apparmor_restrict_unprivileged_userns=1`, que bloqueia a criação de
> user namespace sem privilégio — o mecanismo que o `bwrap` usa para montar o
> sandbox. Sem isso o `ai-jail` falha com `bwrap: setting up uid map:
> Permission denied`. O script instala um perfil AppArmor que libera a
> permissão **apenas** para o `/usr/bin/bwrap`, em vez de desligar a restrição
> para todo o sistema.

### Rodando

```bash
cd /caminho/do/projeto

./scripts/agent.sh pi              # Pi, sandboxed, com memória
./scripts/agent.sh opencode        # OpenCode, mesma memória
./scripts/agent.sh                 # retoma o workstream mais recente
./scripts/agent.sh pi --dry-run-jail   # mostra os mounts sem executar
```

Atalho genérico: `scripts/ai-env` é linkado para `~/.local/bin/ai-env` pelo
`install-bare-metal.sh`, então funciona de qualquer diretório e shell:

```bash
ai-env opencode                # OpenCode, sandboxed, com memória
ai-env pi                      # Pi, mesma coisa
ai-env                         # retoma o workstream mais recente
ai-env doctor                  # diagnóstico do caminho bare metal
ai-env mem "consulta"          # busca na memória de longo prazo
ai-env logs -f                 # log do servidor de memória
ai-env update                  # atualiza toolchain + integrações
ai-env searxng up|down|status  # sobe/derruba/verifica o SearXNG
```

O **diretório atual é o projeto**, e é a única coisa montada read-write dentro
do sandbox. Diretórios irmãos, `$HOME` e `/tmp` são tmpfs e desaparecem ao
sair — de dentro do sandbox eles parecem graváveis, então trabalho escrito
fora do projeto é perdido sem aviso. Para expor mais alguma coisa, use
`rw_maps` no `.ai-jail` do projeto.

### Memória entre agentes

O `agent.sh` roda `ai-jail ai-memory run <harness>`. A ordem importa: o
`ai-jail` fica por fora para que o launcher e o agente filho caiam no mesmo
sandbox. `ai-memory run` sozinho não cria sandbox nenhum.

Ao encerrar uma sessão, o `ai-memory` consolida as observações em páginas de um
wiki markdown versionado em git, e entrega um handoff ao próximo agente antes do
primeiro prompt. Trocar de Pi para OpenCode no mesmo diretório continua o mesmo
workstream.

```bash
ai-memory search "como a autenticação funciona"   # consulta a memória
ai-memory show                                    # projetos e sessões
ai-memory bootstrap                               # pré-carrega repo já existente
ai-memory status                                  # saúde, contagens, provedores
./scripts/ai-memory-up.sh --status                # estado do serviço
```

Wiki no navegador: **http://127.0.0.1:49374/web**

O servidor escuta só em loopback, por isso não usa token de auth. Se você for
expor a porta, habilite auth — ver `bare-metal/ai-memory/env.example`.

Para o serviço sobreviver ao logout:

```bash
sudo loginctl enable-linger $USER
```

### LLM de consolidação

O `ai-memory` precisa de um LLM para transformar observações cruas em páginas do
wiki. Este setup reaproveita o DeepSeek que já é o provedor principal, via
endpoint OpenAI-compatible — nenhuma API paga nova entra no setup. Usa o modelo
`flash` porque consolidação é sumarização frequente, não raciocínio profundo.

Para mudar modelo, ativar embeddings ou habilitar auth, edite
`bare-metal/ai-memory/env.example` e rode `./scripts/ai-memory-up.sh` de novo.

### Segredos dentro do sandbox

O `.ai-jail` deste repo usa `deny_paths` (erro de permissão) e não `mask`
(arquivo vazio) para `.env`, `docker/.env`, `config/auth.json` e afins. Um
agente lendo um `.env` vazio pode concluir que a chave não existe e tentar
"consertar" reescrevendo o arquivo; um erro de permissão informa corretamente
que o caminho existe e é proibido.

As chaves chegam aos agentes por variável de ambiente — o `agent.sh` exporta a
partir do `docker/.env`, e nem `config/models.json` nem
`config/opencode/opencode.json` guardam segredo em texto.

Levando o setup para outro projeto:

```bash
cp bare-metal/ai-jail/project.ai-jail.example /caminho/do/projeto/.ai-jail
```

E, opcionalmente, as preferências globais de sandbox:

```bash
cp bare-metal/ai-jail/global.ai-jail.example ~/.ai-jail
```

### Atualizando

```bash
./scripts/install-bare-metal.sh    # ai-jail, ai-memory e OpenCode
./scripts/wire-agents.sh           # regenera as integrações na versão nova
```

## OpenCode (segundo agente)

Alternativa ao Pi no caminho bare metal, usando o mesmo modelo, o mesmo endpoint
e a mesma memória — a diferença é só o harness.

A config versionada fica em `config/opencode/opencode.json` e é sincronizada
para `~/.config/opencode/opencode.json` pelo `wire-agents.sh`. **Este repo é a
fonte da verdade**: edite aqui, não no `~/.config`.

Ela define o provedor DeepSeek via `@ai-sdk/openai-compatible` (chave lida do
ambiente, nunca no arquivo), os dois modelos, e o bloco `mcp.ai-memory` que
expõe as tools de memória. Detalhes e o porquê de cada escolha em
`config/opencode/README.md`.

Arquivos gerados pelo `ai-memory` — não edite à mão, são reescritos a cada
`wire-agents.sh`:

| Arquivo | Papel |
|---|---|
| `~/.pi/agent/extensions/ai-memory.ts` | Captura de ciclo de vida do Pi + ponte das tools MCP (o Pi não lê `mcp.json`) |
| `~/.config/opencode/plugins/ai-memory.ts` | Plugin de ciclo de vida do OpenCode |

## Extensions

Extensions ficam em `config/extensions/` e são copiadas para o container
automaticamente pelo entrypoint.

### web_search — busca web via SearXNG

Busca na web usando uma instância própria do SearXNG (metabuscador open source,
auto-hospedado, sem API paga de terceiros).

- **Tool:** `web_search(query, limit?)`
- **Requer:** serviço `searxng` rodando (docker-compose)

### vision — análise de imagens via Z.AI GLM-4.6V-Flash

Analisa imagens usando o modelo de visão GLM-4.6V-Flash da Z.AI (Zhipu AI).
Suporta .png, .jpg, .webp, .gif. Útil para OCR, descrição de capturas de tela,
análise de gráficos, extração de texto de imagens.

- **Tool:** `vision(imagePath, prompt?)`
- **Requer:** `ZAI_API_KEY` configurada no `.env`

### Adicionar novas extensions

Coloque o arquivo `.ts` em `config/extensions/`. O entrypoint copia para
`/root/.pi/agent/extensions/` automaticamente ao iniciar o container.
Rebuild da imagem não é necessário — só recriar o container.

## Skills

Skills são pacotes de capacidade que o Pi carrega sob demanda. No container,
skills ficam em `config/skills/` e são copiadas para `/root/.pi/agent/skills/`
automaticamente.

Skill incluída:

- **skill-creator** — Cria, modifica e avalia skills (Anthropic). Use
  `/skill:skill-creator` para criar uma nova skill do zero.

Para adicionar uma nova skill, copie o diretório para `config/skills/` e
recrie o container (`docker compose run`).
