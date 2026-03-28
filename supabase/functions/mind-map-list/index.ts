import { listDocuments, withHandler } from "../_shared/service.ts";

Deno.serve((req) =>
  withHandler(req, async ({ client, userId }) => {
    return await listDocuments(client, userId);
  }));
