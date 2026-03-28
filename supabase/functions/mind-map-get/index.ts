import { getDocument, HttpError, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ body, client, userId }) => {
    const mapId = String(body.mapId ?? "").trim();
    if (!mapId) {
      throw new HttpError(400, "mapId is required");
    }

    return {
      document: await getDocument(client, userId, mapId),
    };
  }));
