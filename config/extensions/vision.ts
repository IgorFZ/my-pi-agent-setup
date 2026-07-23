import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { readFileSync } from "node:fs";
import { statSync } from "node:fs";

const ZAI_BASE_URL = process.env.ZAI_BASE_URL || "https://api.z.ai/api/paas/v4";
const ZAI_API_KEY = process.env.ZAI_API_KEY || "";
const ZAI_VISION_MODEL = process.env.ZAI_VISION_MODEL || "GLM-4.6V-Flash";

// Formatos de imagem suportados pelo GLM-4V-Flash
const SUPPORTED_MIME: Record<string, string> = {
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".webp": "image/webp",
  ".gif": "image/gif",
};

interface ZaiResponse {
  choices?: Array<{
    message?: {
      content?: string;
    };
  }>;
  error?: {
    message: string;
    code?: string;
  };
}

export default function (pi: ExtensionAPI) {
  pi.registerTool({
    name: "vision",
    label: "Vision (Z.AI GLM-4.6V-Flash)",
    description:
      "Analisa imagens usando o modelo de visão GLM-4.6V-Flash da Z.AI (Zhipu AI). " +
      "Aceite caminhos de arquivos de imagem (.png, .jpg, .webp, .gif) e retorna " +
      "uma descrição ou resposta baseada em um prompt. Útil para OCR, descrição de " +
      "capturas de tela, análise de gráficos, extração de texto de imagens, etc.",
    promptSnippet:
      "vision(imagePath, prompt?) — analisa imagem via GLM-4.6V-Flash da Z.AI",
    promptGuidelines:
      "Use vision para analisar capturas de tela, extrair texto de imagens (OCR), " +
      "descrever gráficos/diagramas, ou qualquer tarefa que envolva entender " +
      "conteúdo visual. Sempre use vision quando o usuário fornecer um arquivo " +
      "de imagem para análise.",
    parameters: Type.Object({
      imagePath: Type.String({
        description: "Caminho para o arquivo de imagem (.png, .jpg, .webp, .gif)",
      }),
      prompt: Type.Optional(
        Type.String({
          description:
            "Pergunta ou instrução sobre a imagem (padrão: 'Descreva esta imagem em detalhes')",
        }),
      ),
    }),
    async execute(toolCallId, params, signal, onUpdate, ctx) {
      const { imagePath, prompt } = params;
      const question = prompt || "Descreva esta imagem em detalhes";

      if (!ZAI_API_KEY) {
        return {
          content: [
            {
              type: "text",
              text:
                "ZAI_API_KEY não configurada. Defina a variável de ambiente " +
                "ZAI_API_KEY no docker-compose.yml ou no .env.",
            },
          ],
          details: { error: "missing_api_key" },
        };
      }

      // Detecta extensão e MIME type
      const ext = imagePath.toLowerCase().slice(imagePath.lastIndexOf("."));
      const mimeType = SUPPORTED_MIME[ext];
      if (!mimeType) {
        return {
          content: [
            {
              type: "text",
              text:
                `Formato de imagem não suportado: "${ext}". ` +
                `Formatos aceitos: ${Object.keys(SUPPORTED_MIME).join(", ")}`,
            },
          ],
          details: { error: "unsupported_format", extension: ext },
        };
      }

      // Verifica tamanho (limite típico: 20MB)
      let imageData: Buffer;
      try {
        const stats = statSync(imagePath);
        if (stats.size > 20 * 1024 * 1024) {
          return {
            content: [
              {
                type: "text",
                text: `Imagem muito grande (${(stats.size / 1024 / 1024).toFixed(1)}MB). Limite: 20MB.`,
              },
            ],
            details: { error: "image_too_large", size: stats.size },
          };
        }
        imageData = readFileSync(imagePath);
      } catch (err) {
        return {
          content: [
            {
              type: "text",
              text: `Não foi possível ler o arquivo: "${imagePath}". ${String(err)}`,
            },
          ],
          details: { error: "read_error", path: imagePath },
        };
      }

      const base64Image = imageData.toString("base64");
      const dataUrl = `data:${mimeType};base64,${base64Image}`;

      const body = {
        model: ZAI_VISION_MODEL,
        messages: [
          {
            role: "user" as const,
            content: [
              { type: "text", text: question },
              {
                type: "image_url",
                image_url: { url: dataUrl },
              },
            ],
          },
        ],
        max_tokens: 1024,
        temperature: 0.1,
      };

      const url = `${ZAI_BASE_URL}/chat/completions`;

      let res: Response;
      try {
        res = await fetch(url, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${ZAI_API_KEY}`,
          },
          body: JSON.stringify(body),
          signal,
        });
      } catch (err) {
        return {
          content: [
            {
              type: "text",
              text:
                `Erro de conexão com a Z.AI API (${url}). ` +
                `Verifique se ZAI_API_KEY está correta e se há conectividade. ` +
                `Erro: ${String(err)}`,
            },
          ],
          details: { error: "connection_error" },
        };
      }

      if (!res.ok) {
        const errText = await res.text().catch(() => "erro desconhecido");
        return {
          content: [
            {
              type: "text",
              text: `Z.AI API respondeu com status ${res.status}: ${errText}`,
            },
          ],
          details: { status: res.status, body: errText },
        };
      }

      const data = (await res.json()) as ZaiResponse;

      if (data.error) {
        return {
          content: [
            {
              type: "text",
              text: `Erro da Z.AI API: ${data.error.message} (código: ${data.error.code || "N/A"})`,
            },
          ],
          details: { error: data.error },
        };
      }

      const text = data.choices?.[0]?.message?.content || "(sem resposta)";

      return {
        content: [{ type: "text", text }],
        details: { model: ZAI_VISION_MODEL, usage: "unknown" },
      };
    },
  });
}
