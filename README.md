# Pi Agent Setup

Configuração versionada do Pi Agent, com suporte a execução isolada via Docker,
busca web própria (SearXNG) e skills customizáveis.

## Estrutura

```
pi-agent-setup/
├── config/
│   ├── settings.json          # Preferências do Pi (versionável)
│   ├── models.json             # Config de provedores (apiKey via $DEEPSEEK_API_KEY)
│   ├── extensions/
│   │   └── web-search.ts       # Extensão de busca web via SearXNG local
│   └── searxng/
│       └── settings.yml.example # Config base do SearXNG (copie para settings.yml)
├── docker/
│   ├── Dockerfile
│   ├── entrypoint.sh
│   └── docker-compose.yml      # Pi Agent + SearXNG
├── scripts/
│   ├── bootstrap.sh            # Setup local rápido (sem Docker)
│   └── pi-full.sh              # Wrapper para rodar Pi com todos os built-ins
├── .pi/
│   └── skills/                 # Skills do projeto (exemplo: example-skill/)
├── AGENTS.md                   # Regras para o Pi neste repositório
├── .env.example
└── .gitignore
```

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

## Uso com Docker (isolado)

1. Copie `.env.example` para `docker/.env` e preencha sua chave:
   ```bash
   cp .env.example docker/.env
   # Edite docker/.env com sua chave real
   ```

2. Execute:
   ```bash
   docker compose -f docker/docker-compose.yml run --rm pi-agent
   ```

## Skills

Skills são pacotes de capacidade que o Pi carrega sob demanda. Coloque suas
skills em `.pi/skills/` — cada skill é um diretório com um `SKILL.md`.

Exemplo em `.pi/skills/example-skill/SKILL.md`. Para criar uma nova:

```bash
mkdir -p .pi/skills/minha-skill
# Crie .pi/skills/minha-skill/SKILL.md com frontmatter + instruções
```

O Pi descobre skills automaticamente ao iniciar. Use `/skill:nome-da-skill`
para carregar explicitamente.

## Extensions

Extensions ficam em `config/extensions/`. Atualmente:

- **web_search**: busca web via SearXNG local (sem API paga de terceiros)

Para adicionar uma nova extension, coloque o arquivo `.ts` em
`config/extensions/` e referencie no `settings.json` ou deixe o entrypoint
copiá-la automaticamente.
