export type MindMapJobType =
  | 'initial_generate'
  | 'node_chat_edit'
  | 'map_chat_edit'
  | 'add_node_from_prompt'
  | 'rebalance_layout';

export function json(body: unknown, init: ResponseInit = {}) {
  return new Response(JSON.stringify(body), {
    ...init,
    headers: {
      'content-type': 'application/json',
      ...(init.headers ?? {}),
    },
  });
}

export async function requireAuth(req: Request) {
  const authHeader = req.headers.get('authorization');
  if (!authHeader) {
    throw new Response('Missing authorization header', { status: 401 });
  }

  return authHeader;
}
