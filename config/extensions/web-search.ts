import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

// Aponta pro serviço searxng do docker-compose por padrão;
// se você rodar o Pi fora do container, use http://localhost:8080
// (supondo que subiu o serviço searxng isolado via docker compose).
const SEARXNG_URL = process.env.SEARXNG_URL || "http://localhost:8080";

interface SearxngResult {
  title: string;
  url: string;
  content?: string;
}

export default function (pi: ExtensionAPI) {
  pi.registerTool({
    name: "web_search",
    label: "Web Search (SearXNG)",
    description:
      "Busca na web usando uma instância própria do SearXNG (metabuscador " +
      "open source, auto-hospedado, sem chave de API de terceiros).",
    promptSnippet: "web_search(query, limit?) - busca na web via SearXNG local",
    promptGuidelines:
      "Use web_search quando precisar de informação atual, verificar algo " +
      "que pode ter mudado, ou não tiver certeza de um fato.",
    parameters: Type.Object({
      query: Type.String({ description: "Termo de busca" }),
      limit: Type.Optional(
        Type.Number({ description: "Número máximo de resultados (padrão 5)" }),
      ),
    }),
    async execute(toolCallId, params, signal, onUpdate, ctx) {
      const limit = params.limit ?? 5;
      const url = `${SEARXNG_URL}/search?q=${encodeURIComponent(params.query)}&format=json`;

      let res: Response;
      try {
        res = await fetch(url, { signal });
      } catch (err) {
        return {
          content: [
            {
              type: "text",
              text:
                `Não consegui conectar no SearXNG em ${SEARXNG_URL}. ` +
                `Verifique se o serviço está no ar: ` +
                `docker compose -f docker/docker-compose.yml up -d searxng`,
            },
          ],
          details: { error: String(err) },
        };
      }

      if (!res.ok) {
        return {
          content: [
            { type: "text", text: `SearXNG respondeu com status ${res.status}.` },
          ],
          details: { status: res.status },
        };
      }

      const data = (await res.json()) as { results?: SearxngResult[] };
      const results = (data.results ?? []).slice(0, limit);

      if (results.length === 0) {
        return {
          content: [{ type: "text", text: "Nenhum resultado encontrado." }],
          details: { query: params.query, count: 0 },
        };
      }

      const text = results
        .map(
          (r, i) =>
            `${i + 1}. ${r.title}\n   ${r.url}\n   ${(r.content ?? "").slice(0, 300)}`,
        )
        .join("\n\n");

      return {
        content: [{ type: "text", text }],
        details: { query: params.query, count: results.length },
      };
    },
  });
}