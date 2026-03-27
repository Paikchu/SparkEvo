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

create policy "journal_entries_select_own" on public.journal_entries
for select using (auth.uid() = user_id);

create policy "journal_entries_insert_own" on public.journal_entries
for insert with check (auth.uid() = user_id);

create policy "mind_maps_select_own" on public.mind_maps
for select using (auth.uid() = user_id);

create policy "mind_maps_insert_own" on public.mind_maps
for insert with check (auth.uid() = user_id);

create policy "mind_maps_update_own" on public.mind_maps
for update using (auth.uid() = user_id);

create policy "mind_map_nodes_select_own" on public.mind_map_nodes
for select using (
  exists (
    select 1 from public.mind_maps mm
    where mm.id = mind_map_nodes.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_edges_select_own" on public.mind_map_edges
for select using (
  exists (
    select 1 from public.mind_maps mm
    where mm.id = mind_map_edges.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_jobs_select_own" on public.mind_map_jobs
for select using (
  exists (
    select 1 from public.mind_maps mm
    where mm.id = mind_map_jobs.map_id
      and mm.user_id = auth.uid()
  )
);

create policy "mind_map_chat_messages_select_own" on public.mind_map_chat_messages
for select using (
  exists (
    select 1 from public.mind_maps mm
    where mm.id = mind_map_chat_messages.map_id
      and mm.user_id = auth.uid()
  )
);
