import { applyPatch, generatePatch, getDocument, HttpError, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ body, client, userId }) => {
    const mapId = String(body.mapId ?? "").trim();
    const prompt = String(body.prompt ?? "").trim();
    if (!mapId || !prompt) {
      throw new HttpError(400, "mapId and prompt are required");
    }

    const document = await getDocument(client, userId, mapId);
    const draft = await generatePatch({
      mode: "map",
      prompt,
      document,
    });

    return await applyPatch({
      client,
      userId,
      mapId,
      prompt,
      scope: "map_edit",
      draft,
      baseVersion: document.version,
    });
  }));
