# Pi Agent Setup

Configuração versionada do Pi Agent, com suporte a execução isolada via Docker.

## Estrutura

```
pi-agent-setup/
├── config/
│   ├── settings.json      # Preferências do Pi (versionável)
│   └── models.json         # Config de provedores (apiKey via variável de ambiente)
├── docker/
│   ├── Dockerfile
│   ├── entrypoint.sh
│   └── docker-compose.yml
├── scripts/
│   └── bootstrap.sh        # Setup local rápido (sem Docker)
├── AGENTS.md               # Regras para o Pi neste repositório
├── .env.example
└── .gitignore
```

## Uso local direto

```bash
./scripts/bootstrap.sh
```

Depois rode `pi` e faça login no DeepSeek, ou exporte `DEEPSEEK_API_KEY`.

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
