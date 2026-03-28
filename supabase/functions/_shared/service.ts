import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { generateObject } from "npm:ai";
import { createDeepSeek } from "npm:@ai-sdk/deepseek";
import {
  GeneratedMindMapSchema,
  MindMapPatchDraftSchema,
  type GeneratedMindMap,
  type MindMapPatch,
  type MindMapPatchDraft,
} from "./contracts.ts";
import { repairStructuredJsonText } from "./ai_json_repair.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const DEEPSEEK_API_KEY = Deno.env.get("DEEPSEEK_API_KEY") ?? "";

const deepseek = createDeepSeek({
  apiKey: DEEPSEEK_API_KEY,
});

export function json(body: unknown, init: ResponseInit = {}) {
  return new Response(JSON.stringify(body), {
    ...init,
    headers: {
      "content-type": "application/json",
      ...(init.headers ?? {}),
    },
  });
}

export class HttpError extends Error {
  status: number;

  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

export async function withHandler(req: Request, handler: (context: AuthedContext) => Promise<unknown>) {
  try {
    const context = await requireAuth(req);
    const result = await handler(context);
    return json(result);
  } catch (error) {
    if (error instanceof HttpError) {
      return json({ error: error.message }, { status: error.status });
    }

    console.error(error);
    return json({ error: String(error) }, { status: 500 });
  }
}

type AuthedContext = {
  userId: string;
  authHeader: string;
  body: any;
  client: SupabaseClient;
};

type AiContextNode = {
  id: string;
  parentId: string | null;
  kind: string;
  title: string;
  summary: string;
  importance: number;
};

function compactDocumentForAI(document: any, focusNodeId?: string) {
  const nodes: AiContextNode[] = Array.isArray(document.nodes)
    ? document.nodes.map((node: any) => ({
      id: String(node.id),
      parentId: node.parent_id ? String(node.parent_id) : null,
      kind: String(node.kind),
      title: String(node.title ?? ""),
      summary: String(node.summary ?? ""),
      importance: Number(node.importance ?? 0.5),
    }))
    : [];

  const edges = Array.isArray(document.edges)
    ? document.edges.map((edge: any) => ({
      from: String(edge.from),
      to: String(edge.to),
      relation: String(edge.relation),
    }))
    : [];

  if (!focusNodeId) {
    return {
      mapId: document.id,
      title: document.title,
      version: document.version,
      rootNodeId: document.root_node_id,
      nodes,
      edges,
    };
  }

  const childMap = new Map<string, string[]>();
  for (const node of nodes) {
    if (!node.parentId) continue;
    const siblings = childMap.get(node.parentId) ?? [];
    siblings.push(node.id);
    childMap.set(node.parentId, siblings);
  }

  const subtreeIds = new Set<string>();
  const queue = [focusNodeId];
  while (queue.length > 0) {
    const current = queue.shift();
    if (!current || subtreeIds.has(current)) continue;
    subtreeIds.add(current);
    for (const childId of childMap.get(current) ?? []) {
      queue.push(childId);
    }
  }

  return {
    mapId: document.id,
    title: document.title,
    version: document.version,
    rootNodeId: document.root_node_id,
    focusNodeId,
    nodes: nodes.filter((node) => subtreeIds.has(node.id) || node.id === focusNodeId),
    edges: edges.filter((edge) => subtreeIds.has(edge.from) && subtreeIds.has(edge.to)),
  };
}

export async function requireAuth(req: Request): Promise<AuthedContext> {
  const authHeader = req.headers.get("authorization");
  if (!authHeader) {
    throw new HttpError(401, "Missing authorization header");
  }

  if (!SUPABASE_URL || !SUPABASE_ANON_KEY || !SUPABASE_SERVICE_ROLE_KEY) {
    throw new HttpError(500, "Supabase environment variables are not configured");
  }

  const token = authHeader.replace(/^Bearer\s+/i, "");
  const anonClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    auth: { persistSession: false },
  });

  const { data, error } = await anonClient.auth.getUser(token);
  if (error || !data.user) {
    throw new HttpError(401, "Invalid or expired session");
  }

  const client = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false },
  });

  const body = req.method === "GET" ? {} : await req.json().catch(() => ({}));

  return {
    userId: data.user.id,
    authHeader,
    body,
    client,
  };
}

export async function listDocuments(client: SupabaseClient, userId: string) {
  const { data, error } = await client.rpc("list_mind_map_documents", {
    p_user_id: userId,
  });

  if (error) throw new HttpError(500, error.message);
  return { documents: data ?? [] };
}

export async function getDocument(client: SupabaseClient, userId: string, mapId: string) {
  const { data, error } = await client.rpc("get_mind_map_document", {
    p_user_id: userId,
    p_map_id: mapId,
  });

  if (error) throw new HttpError(500, error.message);
  if (!data) throw new HttpError(404, "Mind map not found");
  return data;
}

export async function generateMindMap(prompt: string): Promise<GeneratedMindMap> {
  if (!DEEPSEEK_API_KEY) {
    throw new HttpError(500, "DEEPSEEK_API_KEY is not configured");
  }

  const { object } = await generateObject({
    model: deepseek("deepseek-chat"),
    schema: GeneratedMindMapSchema,
    experimental_repairText: repairStructuredJsonText,
    system: [
      "You generate editable mind maps for an iOS client.",
      "Return only a structure that matches the schema exactly.",
      "You must create exactly one root node.",
      "The title must be concise, specific, and usable as a home screen card title.",
      "The rootSummary must be a single concise summary paragraph suitable for a home screen card.",
      "Do not use generic titles like Untitled, New Mind Map, Brainstorm, or Idea Map.",
      "Keep the graph between 3 and 20 nodes.",
      "Every non-root node must have a valid parentId.",
      "Use only the allowed node kinds, edge relations, colors, and fields.",
      "Do not emit extra keys, prose, markdown, or explanations.",
    ].join(" "),
    prompt: [
      "Create a concise, actionable mind map from this spark.",
      "Write a short product-quality title and a root summary that can be shown directly in the iOS home card.",
      "Aim for 4 to 8 first-level branches and at most 3 total levels.",
      `Spark: ${prompt}`,
    ].join("\n"),
  });

  return object;
}

export async function generatePatch(args: {
  mode: "map" | "node" | "add_child";
  prompt: string;
  document: any;
  nodeId?: string;
}): Promise<MindMapPatchDraft> {
  if (!DEEPSEEK_API_KEY) {
    throw new HttpError(500, "DEEPSEEK_API_KEY is not configured");
  }

  const modePrompt = args.mode === "map"
    ? "Edit the full map."
    : args.mode === "node"
    ? `Edit only the selected node or its subtree. Selected node id: ${args.nodeId}`
    : `Add exactly one child node under parent id ${args.nodeId}. Only emit one add_node operation.`;

  const context = compactDocumentForAI(args.document, args.mode === "node" || args.mode === "add_child" ? args.nodeId : undefined);
  const prompt = [
    modePrompt,
    `User instruction: ${args.prompt}`,
    "Return a JSON object with this exact shape:",
    JSON.stringify({
      assistantMessage: "Short assistant summary",
      operations: [
        {
          type: args.mode === "add_child" ? "add_node" : "update_node",
        },
      ],
    }),
    "Rules:",
    "- assistantMessage must be a short plain sentence.",
    "- operations must only use add_node, update_node, or delete_node.",
    "- For add_node, include parentId, kind, title, summary, relationFromParent, style, importance.",
    "- For update_node, include nodeId and only the fields that actually change.",
    "- For delete_node, include nodeId and cascade.",
    "- Do not emit markdown or explanation outside JSON.",
    "Mind map context JSON:",
    JSON.stringify(context),
  ].join("\n\n");

  let lastError: unknown;
  for (let attempt = 0; attempt < 2; attempt += 1) {
    try {
      const { object } = await generateObject({
        model: deepseek("deepseek-chat"),
        schema: MindMapPatchDraftSchema,
        experimental_repairText: repairStructuredJsonText,
        system: [
          "You edit a persisted mind map for an iOS client.",
          "Return only schema-valid JSON.",
          "Allowed operations are add_node, update_node, delete_node.",
          "Do not emit move, layout, reorder, or unknown operations.",
          "Never delete the root node.",
          "Use only node ids present in the provided context for update_node or delete_node.",
          "For add_node, parentId must be an existing UUID from the provided context.",
          "Keep responses minimal and deterministic.",
          attempt === 1 ? "If you are unsure, return exactly one conservative update_node or add_node operation that still satisfies the request." : "",
        ].filter(Boolean).join(" "),
        prompt,
      });

      return object;
    } catch (error) {
      lastError = error;
      console.error("generatePatch attempt failed", attempt + 1, error);
    }
  }

  throw lastError;
}

export async function persistGeneratedMap(args: {
  client: SupabaseClient;
  userId: string;
  prompt: string;
  generated: GeneratedMindMap;
}) {
  const idMap = new Map<string, string>();
  for (const node of args.generated.nodes) {
    idMap.set(node.id, crypto.randomUUID());
  }

  const normalizedNodes = args.generated.nodes.map((node) => ({
    id: idMap.get(node.id),
    parent_id: node.parentId ? idMap.get(node.parentId) : null,
    kind: node.kind,
    title: node.title,
    summary: node.kind === "root" ? args.generated.rootSummary : node.summary,
    color: node.style.color,
    icon: node.style.icon,
    importance: node.importance,
    metadata: {},
  }));

  const normalizedEdges = args.generated.nodes
    .filter((node) => node.parentId !== null)
    .map((node) => ({
      from_node_id: idMap.get(node.parentId!),
      to_node_id: idMap.get(node.id),
      relation: node.relationFromParent ?? "expands",
    }));

  const { data, error } = await args.client.rpc("create_generated_mind_map", {
    p_user_id: args.userId,
    p_prompt: args.prompt,
    p_title: args.generated.title,
    p_nodes: normalizedNodes,
    p_edges: normalizedEdges,
    p_assistant_message: "I expanded your spark into a structured, editable mind map.",
  });

  if (error) throw new HttpError(500, error.message);
  return { document: data };
}

export async function applyPatch(args: {
  client: SupabaseClient;
  userId: string;
  mapId: string;
  prompt: string;
  scope: "node_edit" | "map_edit";
  nodeId?: string | null;
  draft: MindMapPatchDraft;
  baseVersion: number;
}) {
  const normalizedOperations = args.draft.operations.map((operation) => {
    if (operation.type === "add_node") {
      return {
        ...operation,
        temp_id: crypto.randomUUID(),
        parent_id: operation.parentId,
        relation_from_parent: operation.relationFromParent,
      };
    }

    if (operation.type === "update_node") {
      return {
        ...operation,
        node_id: operation.nodeId,
      };
    }

    return {
      ...operation,
      node_id: operation.nodeId,
    };
  });

  const patch: MindMapPatch = {
    mapId: args.mapId,
    baseVersion: args.baseVersion,
    scope: args.scope,
    assistantMessage: args.draft.assistantMessage,
    operations: normalizedOperations as MindMapPatch["operations"],
  };

  const { data, error } = await args.client.rpc("apply_mind_map_patch", {
    p_user_id: args.userId,
    p_map_id: args.mapId,
    p_base_version: args.baseVersion,
    p_scope: args.scope,
    p_node_scope_id: args.nodeId ?? null,
    p_user_prompt: args.prompt,
    p_assistant_message: args.draft.assistantMessage,
    p_operations: normalizedOperations,
  });

  if (error) {
    const status = error.message.includes("version_conflict") ? 409 : 500;
    throw new HttpError(status, error.message);
  }

  return {
    document: data,
    patch,
  };
}
