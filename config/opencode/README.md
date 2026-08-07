# Config do OpenCode

`opencode.json` é sincronizado para `~/.config/opencode/opencode.json` por
`scripts/wire-agents.sh`. Este repositório é a fonte da verdade — edite aqui,
não no `~/.config`.

## Por que o bloco `mcp` mora aqui

O `ai-memory install-mcp --client opencode --apply` sabe escrever esse bloco
sozinho, mas ele editaria o `~/.config/opencode/opencode.json` por fora do git,
e a próxima sincronização sobrescreveria a mudança. Mantendo o bloco versionado
aqui, o arquivo tem um único dono.

O plugin de ciclo de vida (`~/.config/opencode/plugins/ai-memory.ts`) é
diferente: é um arquivo separado, gerado pelo `install-hooks`, e não colide com
este config.

## Provedor

Usa `@ai-sdk/openai-compatible` apontado para a API do DeepSeek, com a chave
lida do ambiente (`{env:DEEPSEEK_API_KEY}`) — a chave nunca entra no arquivo.

Os limites de contexto/saída espelham `config/models.json`, que é o que o Pi
usa. Os dois agentes conversam com o mesmo modelo pelo mesmo endpoint; a
diferença é só o harness.

Note o `/v1` no `baseURL`: o `@ai-sdk/openai-compatible` concatena
`/chat/completions` no final, então o caminho precisa da versão. O
`config/models.json` do Pi usa `https://api.deepseek.com` sem `/v1` porque o Pi
monta a rota de forma diferente.

## Modelos

- `model` — DeepSeek V4 Pro, usado no loop principal.
- `small_model` — DeepSeek V4 Flash, usado em tarefas auxiliares (títulos de
  sessão, sumarização), onde o pro seria desperdício.
