import { applyPatch, generatePatch, getDocument, HttpError, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ body, client, userId }) => {
    const mapId = String(body.mapId ?? "").trim();
    const nodeId = String(body.nodeId ?? "").trim();
    const prompt = String(body.prompt ?? "").trim();
    if (!mapId || !nodeId || !prompt) {
      throw new HttpError(400, "mapId, nodeId, and prompt are required");
    }

    const document = await getDocument(client, userId, mapId);
    const draft = await generatePatch({
      mode: "node",
      prompt,
      document,
      nodeId,
    });

    return await applyPatch({
      client,
      userId,
      mapId,
      prompt,
      scope: "node_edit",
      nodeId,
      draft,
      baseVersion: document.version,
    });
  }));
