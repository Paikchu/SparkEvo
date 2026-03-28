import { z } from "npm:zod";

export const nodeKinds = [
  "root",
  "idea",
  "insight",
  "question",
  "action",
  "task",
  "risk",
  "note",
] as const;

export const edgeRelations = [
  "expands",
  "supports",
  "questions",
  "leads_to",
  "depends_on",
  "contradicts",
] as const;

export const styleColors = [
  "indigo",
  "sky",
  "mint",
  "amber",
  "rose",
  "slate",
] as const;

export const patchScopes = [
  "initial_generate",
  "node_edit",
  "map_edit",
] as const;

export const NodeKindSchema = z.enum(nodeKinds);
export const EdgeRelationSchema = z.enum(edgeRelations);

export const NodeStyleSchema = z.object({
  color: z.enum(styleColors),
  icon: z.string().min(1).max(80),
});

export const GeneratedNodeSchema = z.object({
  id: z.string().min(1).max(60),
  parentId: z.string().nullable(),
  kind: NodeKindSchema,
  title: z.string().min(1).max(160),
  summary: z.string().min(1).max(600),
  relationFromParent: EdgeRelationSchema.nullable(),
  style: NodeStyleSchema,
  importance: z.number().min(0).max(1),
});

export const GeneratedMindMapSchema = z.object({
  title: z.string().min(1).max(160),
  rootSummary: z.string().min(1).max(800),
  nodes: z.array(GeneratedNodeSchema).min(3).max(20),
}).superRefine((value, ctx) => {
  const roots = value.nodes.filter((node) => node.kind === "root");
  if (roots.length !== 1) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      message: "Exactly one root node is required.",
    });
  }

  const root = roots[0];
  if (!root) return;

  if (root.parentId !== null) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      message: "Root node cannot have a parent.",
    });
  }

  const idSet = new Set(value.nodes.map((node) => node.id));
  for (const node of value.nodes) {
    if (node.kind !== "root" && !node.parentId) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: `Node ${node.id} must have a parent.`,
      });
    }

    if (node.parentId && !idSet.has(node.parentId)) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: `Node ${node.id} references a missing parent.`,
      });
    }
  }
});

const AddNodeOperationSchema = z.object({
  type: z.literal("add_node"),
  tempId: z.string().min(1).max(60),
  parentId: z.string().uuid().nullable(),
  kind: NodeKindSchema.refine((value) => value !== "root", "Add-node operations cannot create a root node."),
  title: z.string().min(1).max(160),
  summary: z.string().min(1).max(600),
  relationFromParent: EdgeRelationSchema,
  style: NodeStyleSchema,
  importance: z.number().min(0).max(1),
});

const UpdateNodeOperationSchema = z.object({
  type: z.literal("update_node"),
  nodeId: z.string().uuid(),
  title: z.string().min(1).max(160).optional(),
  summary: z.string().min(1).max(600).optional(),
  kind: NodeKindSchema.optional(),
  style: NodeStyleSchema.optional(),
  importance: z.number().min(0).max(1).optional(),
}).refine((value) =>
  value.title !== undefined ||
  value.summary !== undefined ||
  value.kind !== undefined ||
  value.style !== undefined ||
  value.importance !== undefined, {
    message: "Update operations must change at least one field.",
  });

const DeleteNodeOperationSchema = z.object({
  type: z.literal("delete_node"),
  nodeId: z.string().uuid(),
  cascade: z.boolean(),
});

export const MindMapOperationSchema = z.discriminatedUnion("type", [
  AddNodeOperationSchema,
  UpdateNodeOperationSchema,
  DeleteNodeOperationSchema,
]);

export const MindMapPatchSchema = z.object({
  mapId: z.string().uuid(),
  baseVersion: z.number().int().nonnegative(),
  scope: z.enum(patchScopes),
  assistantMessage: z.string().min(1).max(1200),
  operations: z.array(MindMapOperationSchema).max(12),
});

export const MindMapPatchDraftSchema = z.object({
  assistantMessage: z.string().min(1).max(1200),
  operations: z.array(MindMapOperationSchema).max(12),
});

export type GeneratedMindMap = z.infer<typeof GeneratedMindMapSchema>;
export type MindMapPatch = z.infer<typeof MindMapPatchSchema>;
export type MindMapPatchDraft = z.infer<typeof MindMapPatchDraftSchema>;
