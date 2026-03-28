import { applyPatch, getDocument, HttpError, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ body, client, userId }) => {
    const mapId = String(body.mapId ?? "").trim();
    const nodeId = String(body.nodeId ?? "").trim();
    const prompt = String(body.prompt ?? "Delete the selected node.").trim();
    if (!mapId || !nodeId) {
      throw new HttpError(400, "mapId and nodeId are required");
    }

    const document = await getDocument(client, userId, mapId);
    if (document.root_node_id === nodeId) {
      throw new HttpError(400, "cannot_delete_root");
    }

    return await applyPatch({
      client,
      userId,
      mapId,
      prompt,
      scope: "node_edit",
      nodeId: null,
      draft: {
        assistantMessage: "Deleted that branch and refreshed the map structure.",
        operations: [{ type: "delete_node", nodeId, cascade: true }],
      },
      baseVersion: document.version,
    });
  }));
