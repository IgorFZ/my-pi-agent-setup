# Pi Agent Setup

Configuração versionada do Pi Agent, com suporte a execução isolada via Docker,
busca web própria (SearXNG), visão computacional (Z.AI GLM-4.6V-Flash) e skills customizáveis.

## Estrutura

```
pi-agent-setup/
├── config/
│   ├── settings.json            # Preferências do Pi (versionável)
│   ├── models.json               # Config de provedores (apiKey via $DEEPSEEK_API_KEY)
│   ├── extensions/
│   │   ├── web-search.ts         # Busca web via SearXNG local
│   │   └── vision.ts             # Análise de imagens via Z.AI GLM-4.6V-Flash
│   ├── skills/
│   │   └── skill-creator/        # Skill da Anthropic para criar/avaliar skills
│   └── searxng/
│       └── settings.yml.example  # Config base do SearXNG (copie para settings.yml)
├── docker/
│   ├── Dockerfile
│   ├── entrypoint.sh
│   └── docker-compose.yml        # Pi Agent + SearXNG
├── scripts/
│   ├── bootstrap.sh              # Setup local rápido (sem Docker)
│   └── pi-full.sh                # Wrapper para rodar Pi com todos os built-ins
├── AGENTS.md                     # Regras para o Pi neste repositório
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
| `SEARXNG_URL` | Não | URL do SearXNG (padrão: `http://searxng:8080`) |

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
