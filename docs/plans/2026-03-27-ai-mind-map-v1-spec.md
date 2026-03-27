# AI Mind Map V1 Implementation Spec

**Project:** SparkEvo  
**Date:** 2026-03-27  
**Status:** Drafted for implementation

## 1. Goal

Build an AI-driven mind map system for iOS where:

- the user submits a daily thought on the sparking page,
- Supabase triggers backend processing and persists map state,
- DeepSeek expands the thought into a structured graph using Vercel AI SDK,
- the detail page renders the graph as an interactive canvas-based mind map,
- the user can chat with AI about a selected node or about the entire map,
- the user can add nodes from prompts,
- the user can delete nodes,
- AI can automatically rebalance the layout after every edit in v1.

This spec assumes:

- iOS frontend is SwiftUI,
- Supabase is the system of record,
- AI generation runs in a Node runtime worker using Vercel AI SDK and the official DeepSeek provider,
- Supabase Edge Functions are used for authenticated ingress, job creation, and orchestration.

## 2. Product Scope

### 2.1 V1 Features

- Initial map generation from one daily text input.
- Hybrid graph output: idea expansion + action planning.
- Canvas-based mind map view on iOS.
- Node tap interactions:
  - edit node via AI chat,
  - add child node from prompt,
  - delete node.
- Full text chat over the entire map.
- AI auto-rebalancing of layout after every successful edit.
- Realtime updates to the client via Supabase Realtime.
- Operation log and versioning for conflict detection and undo support.

### 2.2 Explicit Non-Goals for V1

- Multi-user collaborative editing.
- Freeform arbitrary edge creation between unrelated nodes from the client.
- Rich media nodes.
- Offline-first editing.

## 3. Core Decisions

### 3.1 Graph Model

Use a normalized graph model with:

- `mind_maps` as the document header,
- `mind_map_nodes` as individual nodes,
- `mind_map_edges` as relationships,
- `mind_map_operations` as the append-only mutation log,
- `mind_map_jobs` as async generation/edit jobs,
- `mind_map_chat_messages` as whole-map and node-scoped chat history.

### 3.2 Mutation Model

AI must never rewrite the full map directly.  
AI returns a typed list of operations against a known `base_version`.

Allowed operation categories:

- `add_node`
- `update_node`
- `delete_node`
- `move_node`
- `reorder_children`
- `update_edge`
- `rebalance_layout`

### 3.3 Layout Model

The persisted layout is canonical server state.

- The client renders node positions from the database.
- Every successful structural mutation triggers AI-assisted layout rebalance.
- The rebalance step returns new positions only, not semantic node changes.
- The client may animate from old coordinates to new coordinates.

### 3.4 Full Map Chat

Whole-map chat is a first-class feature in v1.

- Chat can be scoped to:
  - a specific node,
  - the entire map.
- Whole-map chat can produce:
  - explanations,
  - new branches,
  - action extraction,
  - cleanup,
  - restructuring.
- Chat responses can optionally include executable operations.

## 4. User Flows

### 4.1 Initial Generation

1. User submits text on the sparking page.
2. iOS calls authenticated Supabase Edge Function `create-mind-map`.
3. Edge Function creates:
   - `journal_entries` row,
   - `mind_maps` row with `status='queued'`,
   - `mind_map_jobs` row with `job_type='initial_generate'`.
4. Edge Function returns `map_id` and `job_id`.
5. AI worker consumes the job, generates graph operations, applies them transactionally, runs layout rebalance, sets `mind_maps.status='ready'`.
6. iOS detail page subscribes to map changes and renders when ready.

### 4.2 Node AI Edit

1. User taps a node.
2. User enters chat prompt, for example: "make this more actionable and split it into 3 concrete tasks".
3. iOS calls Edge Function `mind-map-node-chat`.
4. Edge Function creates `mind_map_chat_messages` and a `mind_map_jobs` row with `job_type='node_chat_edit'`.
5. AI worker loads local graph context and returns operations.
6. Backend validates operations, applies them, runs layout rebalance, appends assistant chat message.

### 4.3 Add Node from Prompt

1. User taps "Add Node" from a selected node.
2. User enters a prompt, for example: "add a risk branch for this idea".
3. iOS calls Edge Function `mind-map-add-node`.
4. Backend creates `job_type='add_node_from_prompt'`.
5. AI returns one or more `add_node` operations plus optional edges and positions.
6. Backend applies changes and rebalances layout.

### 4.4 Delete Node

1. User taps delete on a node.
2. If the node has descendants, the client shows a cascade delete confirmation.
3. iOS calls Edge Function `mind-map-delete-node`.
4. Backend writes a direct `delete_node` operation without LLM involvement.
5. Backend deletes descendants and edges in a transaction, increments version, triggers rebalance.

### 4.5 Whole Map Chat

1. User opens a map-level chat drawer.
2. User submits a prompt like:
   - "find the weakest branch and improve it"
   - "turn this whole map into a 7-day action plan"
   - "merge duplicate branches"
3. iOS calls Edge Function `mind-map-chat`.
4. Backend creates a `job_type='map_chat_edit'`.
5. AI worker loads compressed whole-map context and returns:
   - a natural language response,
   - zero or more operations.
6. Backend applies validated ops, rebalances layout, and saves the assistant reply.

## 5. Architecture

### 5.1 Components

- **iOS App**
  - SwiftUI views
  - canvas rendering
  - realtime subscriptions
  - chat UI

- **Supabase**
  - Postgres
  - Auth
  - Realtime
  - Edge Functions
  - Storage if future exports are needed

- **AI Worker**
  - TypeScript / Node runtime
  - Vercel AI SDK
  - `@ai-sdk/deepseek`
  - structured output validation with Zod

### 5.2 Why Split Edge Function and AI Worker

Supabase Edge Functions are used as the authenticated backend entrypoint and job orchestrator.  
The AI worker is separate because Vercel AI SDK and provider support are cleanest in a standard Node runtime, while Supabase remains the primary backend and persistence layer.

This split keeps:

- auth and data in Supabase,
- AI orchestration in a runtime optimized for the AI SDK,
- the system resilient to long-running generation and rebalance jobs.

### 5.3 Async Execution

- Public-facing requests should return quickly after job creation.
- AI processing runs asynchronously.
- If a job must continue after the HTTP response, Supabase Edge Functions may use background tasks. Official Supabase guidance supports `EdgeRuntime.waitUntil(...)`, but heavy long-running work should still be delegated to background workers.

## 6. Data Model

### 6.1 Node Kinds

- `root`
- `idea`
- `insight`
- `question`
- `action`
- `task`
- `risk`
- `note`

### 6.2 Edge Relations

- `expands`
- `supports`
- `questions`
- `leads_to`
- `depends_on`
- `contradicts`

### 6.3 Positioning

Persist absolute graph coordinates:

- `position_x`
- `position_y`

These coordinates are in map space, not screen space.

### 6.4 Ownership and Source

Every node and operation records:

- whether it came from `ai`, `user`, or `system`,
- who initiated the change,
- which version it targeted.

## 7. Exact Supabase Table SQL

```sql
create extension if not exists pgcrypto;

create type public.mind_map_status as enum (
  'queued',
  'processing',
  'ready',
  'failed',
  'archived'
);

create type public.mind_map_job_type as enum (
  'initial_generate',
  'node_chat_edit',
  'map_chat_edit',
  'add_node_from_prompt',
  'rebalance_layout'
);

create type public.mind_map_job_status as enum (
  'queued',
  'processing',
  'completed',
  'failed',
  'canceled'
);

create type public.mind_map_node_kind as enum (
  'root',
  'idea',
  'insight',
  'question',
  'action',
  'task',
  'risk',
  'note'
);

create type public.mind_map_edge_relation as enum (
  'expands',
  'supports',
  'questions',
  'leads_to',
  'depends_on',
  'contradicts'
);

create type public.mind_map_actor_type as enum (
  'user',
  'ai',
  'system'
);

create type public.mind_map_chat_scope as enum (
  'map',
  'node'
);

create table public.journal_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  raw_text text not null check (char_length(raw_text) between 1 and 10000),
  created_at timestamptz not null default now()
);

create table public.mind_maps (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  source_entry_id uuid references public.journal_entries(id) on delete set null,
  title text not null default 'Untitled Mind Map',
  status public.mind_map_status not null default 'queued',
  version integer not null default 0,
  root_node_id uuid,
  last_rebalanced_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.mind_map_nodes (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references public.mind_maps(id) on delete cascade,
  parent_id uuid references public.mind_map_nodes(id) on delete cascade,
  kind public.mind_map_node_kind not null,
  title text not null check (char_length(title) between 1 and 160),
  summary text not null default '',
  position_x double precision not null default 0,
  position_y double precision not null default 0,
  color text not null default 'default',
  icon text not null default 'circle',
  importance real not null default 0.5 check (importance between 0 and 1),
  source public.mind_map_actor_type not null default 'ai',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.mind_map_edges (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references public.mind_maps(id) on delete cascade,
  from_node_id uuid not null references public.mind_map_nodes(id) on delete cascade,
  to_node_id uuid not null references public.mind_map_nodes(id) on delete cascade,
  relation public.mind_map_edge_relation not null default 'expands',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint mind_map_edges_no_self_edge check (from_node_id <> to_node_id),
  constraint mind_map_edges_unique unique (map_id, from_node_id, to_node_id)
);

create table public.mind_map_operations (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references public.mind_maps(id) on delete cascade,
  base_version integer not null,
  applied_version integer not null,
  actor_type public.mind_map_actor_type not null,
  actor_user_id uuid references auth.users(id) on delete set null,
  operation_json jsonb not null,
  created_at timestamptz not null default now(),
  constraint mind_map_operations_version_check check (applied_version > base_version)
);

create table public.mind_map_jobs (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references public.mind_maps(id) on delete cascade,
  job_type public.mind_map_job_type not null,
  status public.mind_map_job_status not null default 'queued',
  requested_by uuid references auth.users(id) on delete set null,
  base_version integer not null default 0,
  input_json jsonb not null default '{}'::jsonb,
  result_json jsonb,
  error_message text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.mind_map_chat_messages (
  id uuid primary key default gen_random_uuid(),
  map_id uuid not null references public.mind_maps(id) on delete cascade,
  scope public.mind_map_chat_scope not null,
  node_id uuid references public.mind_map_nodes(id) on delete cascade,
  role text not null check (role in ('system', 'user', 'assistant')),
  content text not null,
  generated_operations jsonb,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint mind_map_chat_messages_scope_check check (
    (scope = 'map' and node_id is null) or
    (scope = 'node' and node_id is not null)
  )
);

create index idx_journal_entries_user_created_at
  on public.journal_entries (user_id, created_at desc);

create index idx_mind_maps_user_updated_at
  on public.mind_maps (user_id, updated_at desc);

create index idx_mind_map_nodes_map_parent
  on public.mind_map_nodes (map_id, parent_id);

create index idx_mind_map_nodes_map_kind
  on public.mind_map_nodes (map_id, kind);

create index idx_mind_map_edges_map
  on public.mind_map_edges (map_id);

create index idx_mind_map_jobs_map_status
  on public.mind_map_jobs (map_id, status, created_at desc);

create index idx_mind_map_chat_messages_map_scope_created
  on public.mind_map_chat_messages (map_id, scope, created_at asc);

create function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger set_updated_at_mind_maps
before update on public.mind_maps
for each row execute function public.set_updated_at();

create trigger set_updated_at_mind_map_nodes
before update on public.mind_map_nodes
for each row execute function public.set_updated_at();

create trigger set_updated_at_mind_map_jobs
before update on public.mind_map_jobs
for each row execute function public.set_updated_at();

alter table public.journal_entries enable row level security;
alter table public.mind_maps enable row level security;
alter table public.mind_map_nodes enable row level security;
alter table public.mind_map_edges enable row level security;
alter table public.mind_map_operations enable row level security;
alter table public.mind_map_jobs enable row level security;
alter table public.mind_map_chat_messages enable row level security;

create policy "journal_entries_select_own"
on public.journal_entries
for select
using (auth.uid() = user_id);

create policy "journal_entries_insert_own"
on public.journal_entries
for insert
with check (auth.uid() = user_id);

create policy "journal_entries_update_own"
on public.journal_entries
for update
using (auth.uid() = user_id);

create policy "journal_entries_delete_own"
on public.journal_entries
for delete
using (auth.uid() = user_id);

create policy "mind_maps_select_own"
on public.mind_maps
for select
using (auth.uid() = user_id);

create policy "mind_maps_insert_own"
on public.mind_maps
for insert
with check (auth.uid() = user_id);

create policy "mind_maps_update_own"
on public.mind_maps
for update
using (auth.uid() = user_id);

create policy "mind_maps_delete_own"
on public.mind_maps
for delete
using (auth.uid() = user_id);

create policy "mind_map_nodes_select_own"
on public.mind_map_nodes
for select
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_nodes.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_nodes_insert_own"
on public.mind_map_nodes
for insert
with check (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_nodes.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_nodes_update_own"
on public.mind_map_nodes
for update
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_nodes.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_nodes_delete_own"
on public.mind_map_nodes
for delete
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_nodes.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_edges_select_own"
on public.mind_map_edges
for select
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_edges.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_edges_insert_own"
on public.mind_map_edges
for insert
with check (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_edges.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_edges_update_own"
on public.mind_map_edges
for update
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_edges.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_edges_delete_own"
on public.mind_map_edges
for delete
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_edges.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_operations_select_own"
on public.mind_map_operations
for select
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_operations.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_jobs_select_own"
on public.mind_map_jobs
for select
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_jobs.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_jobs_insert_own"
on public.mind_map_jobs
for insert
with check (
  requested_by = auth.uid()
  and exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_jobs.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_chat_messages_select_own"
on public.mind_map_chat_messages
for select
using (
  exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_chat_messages.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_chat_messages_insert_own"
on public.mind_map_chat_messages
for insert
with check (
  created_by = auth.uid()
  and exists (
    select 1
    from public.mind_maps mm
    where mm.id = mind_map_chat_messages.map_id
      and mm.user_id = auth.uid()
  )
);
```

## 8. Exact TypeScript JSON Schema

Use Zod as the canonical validation layer between AI output and database writes.

```ts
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

export const ActorTypeSchema = z.enum(['user', 'ai', 'system']);

export const NodePositionSchema = z.object({
  x: z.number().finite(),
  y: z.number().finite(),
});

export const NodeStyleSchema = z.object({
  color: z.string().min(1).max(32),
  icon: z.string().min(1).max(64),
});

export const MindMapNodeSchema = z.object({
  id: z.string().uuid(),
  mapId: z.string().uuid(),
  parentId: z.string().uuid().nullable(),
  kind: MindMapNodeKindSchema,
  title: z.string().min(1).max(160),
  summary: z.string().max(2000),
  position: NodePositionSchema,
  style: NodeStyleSchema,
  importance: z.number().min(0).max(1),
  source: ActorTypeSchema,
  metadata: z.record(z.string(), z.unknown()).default({}),
  createdAt: z.string().datetime(),
  updatedAt: z.string().datetime(),
});

export const MindMapEdgeSchema = z.object({
  id: z.string().uuid(),
  mapId: z.string().uuid(),
  from: z.string().uuid(),
  to: z.string().uuid(),
  relation: MindMapEdgeRelationSchema,
  metadata: z.record(z.string(), z.unknown()).default({}),
  createdAt: z.string().datetime(),
});

export const AddNodeOperationSchema = z.object({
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
});

export const UpdateNodeOperationSchema = z.object({
  type: z.literal('update_node'),
  nodeId: z.string().uuid(),
  changes: z.object({
    kind: MindMapNodeKindSchema.optional(),
    title: z.string().min(1).max(160).optional(),
    summary: z.string().max(2000).optional(),
    style: NodeStyleSchema.partial().optional(),
    importance: z.number().min(0).max(1).optional(),
    metadata: z.record(z.string(), z.unknown()).optional(),
  }).refine((value) => Object.keys(value).length > 0, {
    message: 'changes must not be empty',
  }),
});

export const DeleteNodeOperationSchema = z.object({
  type: z.literal('delete_node'),
  nodeId: z.string().uuid(),
  cascade: z.boolean().default(true),
});

export const MoveNodeOperationSchema = z.object({
  type: z.literal('move_node'),
  nodeId: z.string().uuid(),
  newParentId: z.string().uuid().nullable().optional(),
  position: NodePositionSchema.optional(),
});

export const ReorderChildrenOperationSchema = z.object({
  type: z.literal('reorder_children'),
  parentId: z.string().uuid().nullable(),
  childIds: z.array(z.string().uuid()).min(1),
});

export const UpdateEdgeOperationSchema = z.object({
  type: z.literal('update_edge'),
  edgeId: z.string().uuid().optional(),
  from: z.string().uuid(),
  to: z.string().uuid(),
  relation: MindMapEdgeRelationSchema,
  metadata: z.record(z.string(), z.unknown()).default({}),
});

export const RebalanceLayoutOperationSchema = z.object({
  type: z.literal('rebalance_layout'),
  positions: z.array(z.object({
    nodeId: z.string().uuid(),
    x: z.number().finite(),
    y: z.number().finite(),
  })).min(1),
  strategy: z.enum(['radial', 'hierarchical', 'hybrid']),
});

export const MindMapOperationSchema = z.discriminatedUnion('type', [
  AddNodeOperationSchema,
  UpdateNodeOperationSchema,
  DeleteNodeOperationSchema,
  MoveNodeOperationSchema,
  ReorderChildrenOperationSchema,
  UpdateEdgeOperationSchema,
  RebalanceLayoutOperationSchema,
]);

export const MindMapPatchSchema = z.object({
  mapId: z.string().uuid(),
  baseVersion: z.number().int().min(0),
  scope: z.enum(['initial_generate', 'node_edit', 'map_edit', 'layout_only']),
  assistantMessage: z.string().max(12000),
  operations: z.array(MindMapOperationSchema).max(200),
});

export type MindMapPatch = z.infer<typeof MindMapPatchSchema>;
```

## 9. Exact Swift Data Models for iOS Canvas

These models assume the iOS app fetches normalized graph payloads and renders them on top of a `Canvas` + `ZStack` interaction layer.

```swift
import Foundation
import CoreGraphics

enum MindMapStatus: String, Codable {
    case queued
    case processing
    case ready
    case failed
    case archived
}

enum MindMapNodeKind: String, Codable, CaseIterable {
    case root
    case idea
    case insight
    case question
    case action
    case task
    case risk
    case note
}

enum MindMapEdgeRelation: String, Codable {
    case expands
    case supports
    case questions
    case leadsTo = "leads_to"
    case dependsOn = "depends_on"
    case contradicts
}

enum MindMapActorType: String, Codable {
    case user
    case ai
    case system
}

struct MindMapPoint: Codable, Hashable {
    var x: CGFloat
    var y: CGFloat

    var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }
}

struct MindMapNodeStyle: Codable, Hashable {
    var color: String
    var icon: String
}

struct MindMapNode: Identifiable, Codable, Hashable {
    var id: UUID
    var mapId: UUID
    var parentId: UUID?
    var kind: MindMapNodeKind
    var title: String
    var summary: String
    var position: MindMapPoint
    var style: MindMapNodeStyle
    var importance: Double
    var source: MindMapActorType
    var metadata: [String: String]
    var createdAt: Date
    var updatedAt: Date
}

struct MindMapEdge: Identifiable, Codable, Hashable {
    var id: UUID
    var mapId: UUID
    var from: UUID
    var to: UUID
    var relation: MindMapEdgeRelation
    var createdAt: Date
}

struct MindMapDocument: Identifiable, Codable {
    var id: UUID
    var title: String
    var status: MindMapStatus
    var version: Int
    var rootNodeId: UUID?
    var nodes: [MindMapNode]
    var edges: [MindMapEdge]
    var updatedAt: Date
}

struct MindMapViewportState: Codable, Hashable {
    var scale: CGFloat = 1.0
    var translationX: CGFloat = 0
    var translationY: CGFloat = 0
}

enum MindMapChatScope: Equatable {
    case map
    case node(UUID)
}

struct MindMapChatMessage: Identifiable, Codable, Hashable {
    var id: UUID
    var mapId: UUID
    var scope: String
    var nodeId: UUID?
    var role: String
    var content: String
    var createdAt: Date
}

struct MindMapNodeScreenFrame: Hashable {
    var nodeId: UUID
    var frame: CGRect
}
```

### 9.1 Recommended View Model Responsibilities

`MindMapViewModel` should own:

- current `MindMapDocument`,
- selected node,
- viewport state,
- loading and job states,
- chat thread state,
- optimistic animation state for layout changes.

### 9.2 Rendering Guidance

- Use `Canvas` to draw all edges.
- Use `ZStack` to place tappable nodes using the persisted map coordinates.
- Apply zoom and pan transforms at the container level.
- Animate rebalanced node positions with a spring animation to avoid jumpy updates.

## 10. Exact AI Prompt Contract for DeepSeek Through Vercel AI SDK

### 10.1 Model Choice

Use the official AI SDK DeepSeek provider:

```ts
import { generateObject } from 'ai';
import { deepseek } from '@ai-sdk/deepseek';
```

Recommended default:

```ts
const model = deepseek('deepseek-chat');
```

If a reasoning-heavy branch planner is needed, use a reasoning-capable DeepSeek model separately for map-level restructuring. Keep the default generation path stable and deterministic first.

### 10.2 Non-Negotiable Prompt Rules

The model must be told:

- never rewrite the entire map,
- only emit valid operations,
- keep user intent,
- preserve stable IDs for existing nodes,
- avoid deleting nodes unless clearly necessary or explicitly requested,
- keep edits local for node-scoped prompts,
- keep whole-map edits coherent for map-scoped prompts,
- always include a human-readable assistant message.

### 10.3 Context Shapes

#### Node-Scoped Edit Input

```ts
const NodeScopedInputSchema = z.object({
  mapId: z.string().uuid(),
  baseVersion: z.number().int().min(0),
  mode: z.literal('node_edit'),
  userPrompt: z.string().min(1),
  selectedNode: z.object({
    id: z.string().uuid(),
    title: z.string(),
    summary: z.string(),
    kind: MindMapNodeKindSchema,
    parentId: z.string().uuid().nullable(),
  }),
  parentNode: z.object({
    id: z.string().uuid(),
    title: z.string(),
    summary: z.string(),
    kind: MindMapNodeKindSchema,
  }).nullable(),
  childNodes: z.array(z.object({
    id: z.string().uuid(),
    title: z.string(),
    summary: z.string(),
    kind: MindMapNodeKindSchema,
  })).max(20),
  siblingNodes: z.array(z.object({
    id: z.string().uuid(),
    title: z.string(),
    summary: z.string(),
    kind: MindMapNodeKindSchema,
  })).max(20),
});
```

#### Whole-Map Edit Input

```ts
const WholeMapInputSchema = z.object({
  mapId: z.string().uuid(),
  baseVersion: z.number().int().min(0),
  mode: z.literal('map_edit'),
  userPrompt: z.string().min(1),
  mapTitle: z.string(),
  rootNodeId: z.string().uuid().nullable(),
  summary: z.object({
    nodeCount: z.number().int(),
    edgeCount: z.number().int(),
    dominantThemes: z.array(z.string()).max(12),
    actionNodeCount: z.number().int(),
    unresolvedQuestionCount: z.number().int(),
  }),
  nodes: z.array(z.object({
    id: z.string().uuid(),
    parentId: z.string().uuid().nullable(),
    title: z.string(),
    summary: z.string(),
    kind: MindMapNodeKindSchema,
    importance: z.number().min(0).max(1),
  })).max(200),
  edges: z.array(z.object({
    from: z.string().uuid(),
    to: z.string().uuid(),
    relation: MindMapEdgeRelationSchema,
  })).max(300),
});
```

### 10.4 System Prompt

```text
You are the graph editor for SparkEvo, an AI-driven inspiration and action-planning mind map.

You must return a structured patch for the existing map.

Hard rules:
1. Do not rewrite the entire map.
2. Only return operations that are necessary to satisfy the user's request.
3. Preserve existing node IDs. Only new nodes may use temporary IDs.
4. Prefer local changes for node_edit mode.
5. In map_edit mode, keep the graph coherent and avoid duplicate branches.
6. Do not delete nodes unless the user explicitly asks, or the node is a clear duplicate created by the same edit.
7. Keep titles concise and summaries informative.
8. Action and task nodes must be concrete, specific, and non-generic.
9. If layout should change, return a rebalance_layout operation rather than changing semantic content.
10. Always include a short assistantMessage for the user.
```

### 10.5 Prompt Template for Initial Generation

```text
Create an inspiration mind map from the user's daily thought.

The map must combine:
- idea expansion,
- insight extraction,
- action planning.

Required output characteristics:
- exactly one root node,
- 3 to 7 first-level branches,
- at least 1 action-oriented branch,
- total nodes between 8 and 24,
- concise node titles,
- no duplicate branches,
- practical and specific action nodes.

The user input is:
{{raw_text}}

Return only a patch with:
- assistantMessage
- operations

Use scope = initial_generate.
Because this is a new map, you may create the full initial graph with add_node operations and a final rebalance_layout operation.
```

### 10.6 Prompt Template for Node Chat Edit

```text
The user selected one node in an existing mind map and wants to modify that local branch.

User request:
{{user_prompt}}

You are given:
- the selected node,
- its parent,
- its children,
- its siblings.

Make only the minimum changes needed to satisfy the request.
Prefer updating the selected node and adding or refining its nearby children.
Do not modify unrelated distant branches.

Return only a patch with:
- assistantMessage
- operations

Use scope = node_edit.
If the structure changed, include a rebalance_layout operation.
```

### 10.7 Prompt Template for Whole-Map Chat

```text
The user is chatting with the entire map.

User request:
{{user_prompt}}

You are given a compressed representation of the whole graph.

You may:
- improve clarity,
- merge duplicates,
- add missing branches,
- extract action plans,
- reorganize weak sections.

Keep the graph readable.
Avoid unnecessary churn.
Preserve strong existing ideas.

Return only a patch with:
- assistantMessage
- operations

Use scope = map_edit.
If structure changed, include a rebalance_layout operation.
```

### 10.8 Vercel AI SDK Structured Output Example

```ts
import { generateObject } from 'ai';
import { deepseek } from '@ai-sdk/deepseek';
import { MindMapPatchSchema } from './schema';

export async function generateMindMapPatch(input: {
  system: string;
  prompt: string;
}) {
  const result = await generateObject({
    model: deepseek('deepseek-chat'),
    schema: MindMapPatchSchema,
    system: input.system,
    prompt: input.prompt,
    temperature: 0.3,
  });

  return result.object;
}
```

## 11. Applying Operations Safely

### 11.1 Validation Pipeline

1. Validate AI output with Zod.
2. Verify `mapId` and `baseVersion`.
3. Reject unknown node references.
4. Reject cycles unless explicitly supported later.
5. Convert temporary IDs into real UUIDs for inserted nodes.
6. Apply all operations in one transaction.
7. Increment `mind_maps.version`.
8. Persist the operation log.

### 11.2 Conflict Handling

If `baseVersion` does not match current map version:

- mark job as failed with `conflict`,
- optionally requeue once with fresh map context,
- do not partially apply.

## 12. Auto-Rebalancing in V1

This is in scope and should be implemented explicitly.

### 12.1 Trigger Rules

Run rebalance after:

- initial generation,
- node add,
- node delete,
- node move,
- any AI edit that changes branch structure,
- whole-map chat that changes graph structure.

### 12.2 Strategy

Use a deterministic hybrid layout:

- `radial` near the root for top-level readability,
- `hierarchical` within deeper action/task chains,
- preserve relative branch direction when possible.

### 12.3 Rebalance Contract

Layout rebalance should only move nodes. It must not:

- rename nodes,
- change summaries,
- add edges,
- delete edges.

### 12.4 Animation Requirement

The client should animate rebalance transitions over 0.2 to 0.35 seconds with a spring curve.

## 13. Full Map Chat in V1

This is also in scope and should be implemented explicitly.

### 13.1 Required Behaviors

- Show a chat timeline attached to the current map.
- Support user prompts that are explanatory or mutating.
- Assistant replies must always be saved, even when zero operations are produced.
- For mutating replies, persist both the reply text and the generated operations.

### 13.2 Prompt Classification

Before map-level generation, classify the prompt into one of:

- `explain_only`
- `expand_map`
- `refine_map`
- `action_plan`
- `cleanup_duplicates`
- `restructure`

If the prompt is `explain_only`, the AI may return zero operations.

## 14. Edge Functions and API Surface

Recommended Edge Functions:

- `create-mind-map`
- `mind-map-node-chat`
- `mind-map-chat`
- `mind-map-add-node`
- `mind-map-delete-node`
- `mind-map-fetch`

Each function should:

- validate auth,
- validate ownership,
- write request rows to Postgres,
- enqueue a job,
- return quickly.

## 15. Realtime Strategy

Use Supabase Realtime on:

- `mind_maps`
- `mind_map_nodes`
- `mind_map_edges`
- `mind_map_jobs`
- `mind_map_chat_messages`

Important current limitation from Supabase docs:

- Postgres Changes are processed on a single thread to preserve change order.

Implication:

- keep subscriptions narrow to one map at a time,
- avoid broad workspace-wide subscriptions,
- batch client refreshes when many node updates arrive during rebalance.

## 16. Security and RLS Notes

- The client must never use service-role credentials.
- All user-facing reads and writes go through authenticated Supabase clients.
- AI worker writes should use a privileged backend credential and bypass client RLS only on server-side infrastructure.
- Every AI mutation must verify map ownership before applying changes.

## 17. Failure States

### 17.1 Generation Failure

- `mind_maps.status = 'failed'`
- `mind_map_jobs.status = 'failed'`
- preserve the original journal entry
- allow retry

### 17.2 Partial Edit Failure

- do not apply any operation
- store error text in the job
- append an assistant error message only if user-facing

### 17.3 Layout Failure

- preserve semantic graph changes
- mark rebalance job failed
- fall back to previous coordinates
- allow manual retry of layout-only job

## 18. Recommended File Layout

```text
docs/plans/2026-03-27-ai-mind-map-v1-spec.md
supabase/migrations/20260327_mind_map_schema.sql
supabase/functions/create-mind-map/index.ts
supabase/functions/mind-map-node-chat/index.ts
supabase/functions/mind-map-chat/index.ts
supabase/functions/mind-map-add-node/index.ts
supabase/functions/mind-map-delete-node/index.ts
backend/ai-worker/src/schema/mindMap.ts
backend/ai-worker/src/prompts/mindMap.ts
backend/ai-worker/src/jobs/processMindMapJob.ts
SparkEvo/MindMap/MindMapModels.swift
SparkEvo/MindMap/MindMapViewModel.swift
SparkEvo/MindMap/MindMapCanvasView.swift
SparkEvo/MindMap/MindMapNodeView.swift
SparkEvo/MindMap/MindMapChatView.swift
```

## 19. Verified Technical Notes

This spec was written against current official documentation patterns as of 2026-03-27:

- Supabase Edge Functions support background tasks via `EdgeRuntime.waitUntil(...)`.
- Supabase recommends moving heavy long-running jobs to background workers.
- Supabase Realtime Postgres changes maintain ordered delivery and are processed on a single thread.
- Vercel AI SDK has an official DeepSeek provider via `@ai-sdk/deepseek`.

## 20. Implementation Recommendation

Implement in this order:

1. SQL schema and RLS.
2. Edge Functions for job creation.
3. AI worker with structured patch generation.
4. Transactional patch applier.
5. Initial iOS mind map rendering.
6. Node operations.
7. Whole-map chat.
8. Auto-rebalance animation and retry handling.

