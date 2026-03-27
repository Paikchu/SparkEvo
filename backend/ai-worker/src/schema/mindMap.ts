import { z } from 'zod';

export const MindMapNodeKindSchema = z.enum([
  'root',
  'idea',
  'insight',
  'question',
  'action',
  'task',
  'risk',
  'note',
]);

export const MindMapEdgeRelationSchema = z.enum([
  'expands',
  'supports',
  'questions',
  'leads_to',
  'depends_on',
  'contradicts',
]);

export const NodePositionSchema = z.object({
  x: z.number().finite(),
  y: z.number().finite(),
});

export const NodeStyleSchema = z.object({
  color: z.string().min(1).max(32),
  icon: z.string().min(1).max(64),
});

export const MindMapOperationSchema = z.discriminatedUnion('type', [
  z.object({
    type: z.literal('add_node'),
    tempId: z.string().min(1),
    parentId: z.string().uuid().nullable(),
    kind: MindMapNodeKindSchema,
    title: z.string().min(1).max(160),
    summary: z.string().max(2000).default(''),
    relationFromParent: MindMapEdgeRelationSchema.default('expands'),
    style: NodeStyleSchema,
    importance: z.number().min(0).max(1).default(0.5),
    position: NodePositionSchema.optional(),
    metadata: z.record(z.string(), z.unknown()).default({}),
  }),
  z.object({
    type: z.literal('update_node'),
    nodeId: z.string().uuid(),
    changes: z.object({
      kind: MindMapNodeKindSchema.optional(),
      title: z.string().min(1).max(160).optional(),
      summary: z.string().max(2000).optional(),
      style: NodeStyleSchema.partial().optional(),
      importance: z.number().min(0).max(1).optional(),
      metadata: z.record(z.string(), z.unknown()).optional(),
    }),
  }),
  z.object({
    type: z.literal('delete_node'),
    nodeId: z.string().uuid(),
    cascade: z.boolean().default(true),
  }),
  z.object({
    type: z.literal('move_node'),
    nodeId: z.string().uuid(),
    newParentId: z.string().uuid().nullable().optional(),
    position: NodePositionSchema.optional(),
  }),
  z.object({
    type: z.literal('rebalance_layout'),
    positions: z.array(z.object({
      nodeId: z.string().uuid(),
      x: z.number().finite(),
      y: z.number().finite(),
    })).min(1),
    strategy: z.enum(['radial', 'hierarchical', 'hybrid']),
  }),
]);

export const MindMapPatchSchema = z.object({
  mapId: z.string().uuid(),
  baseVersion: z.number().int().min(0),
  scope: z.enum(['initial_generate', 'node_edit', 'map_edit', 'layout_only']),
  assistantMessage: z.string().max(12000),
  operations: z.array(MindMapOperationSchema).max(200),
});

export type MindMapPatch = z.infer<typeof MindMapPatchSchema>;
