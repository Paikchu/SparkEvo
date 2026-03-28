import { applyPatch, generatePatch, getDocument, HttpError, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ body, client, userId }) => {
    const mapId = String(body.mapId ?? "").trim();
    const parentId = String(body.parentId ?? "").trim();
    const prompt = String(body.prompt ?? "").trim();
    if (!mapId || !parentId || !prompt) {
      throw new HttpError(400, "mapId, parentId, and prompt are required");
    }

    const document = await getDocument(client, userId, mapId);
    const draft = await generatePatch({
      mode: "add_child",
      prompt,
      document,
      nodeId: parentId,
    });

    return await applyPatch({
      client,
      userId,
      mapId,
      prompt,
      scope: "node_edit",
      nodeId: parentId,
      draft,
      baseVersion: document.version,
    });
  }));
