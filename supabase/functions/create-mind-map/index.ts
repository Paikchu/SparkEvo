import { generateMindMap, HttpError, persistGeneratedMap, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ body, client, userId }) => {
    const prompt = String(body.prompt ?? "").trim();
    if (!prompt) {
      throw new HttpError(400, "prompt is required");
    }

    const generated = await generateMindMap(prompt);
    return await persistGeneratedMap({
      client,
      userId,
      prompt,
      generated,
    });
  }));
