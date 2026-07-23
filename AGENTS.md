# Regras para o Pi neste repositório

- Este repo versiona apenas configuração não-sensível do Pi Agent
  (settings.json, models.json com apiKey referenciando variável de
  ambiente via "$DEEPSEEK_API_KEY").
- NUNCA adicione a um commit: auth.json, trust.json, models-store.json,
  arquivos .env com chaves reais, ou logs/sessões.
- Rode comandos de execução de código (bash, scripts de terceiros,
  `npm install` de pacotes não revisados) dentro do container Docker
  deste repositório, nunca diretamente no host, a menos que instruído
  explicitamente.
- Antes de qualquer `git push`, mostre `git diff --stat` e peça
  confirmação explícita.
- Ao adicionar uma nova skill/extension, coloque o arquivo em
  `config/resources/` e referencie por caminho relativo no
  settings.json — nunca por caminho absoluto do host.
- Este repositório NÃO usa pacotes de terceiros via `pi install npm:...`
  ou `pi install git:...`, e o campo `packages` do settings.json deve
  ficar vazio. Toda extensão vem escrita à mão em `config/extensions/`
  e é revisada antes de entrar no repo.
- Para busca web, use exclusivamente a instância própria do SearXNG
  (serviço `searxng` no docker-compose), nunca uma API paga de
  terceiros (Brave, Tavily, Exa etc.).