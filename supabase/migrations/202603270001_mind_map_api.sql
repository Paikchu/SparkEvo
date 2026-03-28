create or replace function public.build_mind_map_document(p_map_id uuid)
returns jsonb
language sql
stable
as $$
  select jsonb_build_object(
    'id', mm.id,
    'title', mm.title,
    'status', mm.status,
    'version', mm.version,
    'root_node_id', mm.root_node_id,
    'nodes', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', n.id,
          'map_id', n.map_id,
          'parent_id', n.parent_id,
          'kind', n.kind,
          'title', n.title,
          'summary', n.summary,
          'position', jsonb_build_object('x', n.position_x, 'y', n.position_y),
          'style', jsonb_build_object('color', n.color, 'icon', n.icon),
          'importance', n.importance,
          'source', n.source,
          'metadata', n.metadata,
          'created_at', n.created_at,
          'updated_at', n.updated_at
        )
        order by n.created_at asc, n.id asc
      )
      from public.mind_map_nodes n
      where n.map_id = mm.id
    ), '[]'::jsonb),
    'edges', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', e.id,
          'map_id', e.map_id,
          'from', e.from_node_id,
          'to', e.to_node_id,
          'relation', e.relation,
          'created_at', e.created_at
        )
        order by e.created_at asc, e.id asc
      )
      from public.mind_map_edges e
      where e.map_id = mm.id
    ), '[]'::jsonb),
    'chat_messages', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', c.id,
          'map_id', c.map_id,
          'scope', c.scope,
          'node_id', c.node_id,
          'role', c.role,
          'content', c.content,
          'created_at', c.created_at
        )
        order by c.created_at asc, c.id asc
      )
      from public.mind_map_chat_messages c
      where c.map_id = mm.id
    ), '[]'::jsonb),
    'created_at', mm.created_at,
    'updated_at', mm.updated_at
  )
  from public.mind_maps mm
  where mm.id = p_map_id;
$$;

create or replace function public.list_mind_map_documents(p_user_id uuid)
returns jsonb
language sql
stable
as $$
  select coalesce(
    jsonb_agg(public.build_mind_map_document(mm.id) order by mm.updated_at desc),
    '[]'::jsonb
  )
  from public.mind_maps mm
  where mm.user_id = p_user_id;
$$;

create or replace function public.get_mind_map_document(p_user_id uuid, p_map_id uuid)
returns jsonb
language plpgsql
stable
as $$
begin
  if not exists (
    select 1
    from public.mind_maps
    where id = p_map_id
      and user_id = p_user_id
  ) then
    return null;
  end if;

  return public.build_mind_map_document(p_map_id);
end;
$$;

create or replace function public.create_generated_mind_map(
  p_user_id uuid,
  p_prompt text,
  p_title text,
  p_nodes jsonb,
  p_edges jsonb,
  p_assistant_message text default ''
)
returns jsonb
language plpgsql
as $$
declare
  v_map_id uuid := gen_random_uuid();
  v_root_node_id uuid;
  v_node jsonb;
  v_edge jsonb;
begin
  insert into public.mind_maps (
    id,
    user_id,
    title,
    status,
    version,
    root_node_id,
    last_rebalanced_at
  ) values (
    v_map_id,
    p_user_id,
    p_title,
    'ready',
    1,
    null,
    now()
  );

  for v_node in
    select value from jsonb_array_elements(p_nodes)
  loop
    insert into public.mind_map_nodes (
      id,
      map_id,
      parent_id,
      kind,
      title,
      summary,
      position_x,
      position_y,
      color,
      icon,
      importance,
      source,
      metadata
    ) values (
      (v_node->>'id')::uuid,
      v_map_id,
      nullif(v_node->>'parent_id', '')::uuid,
      (v_node->>'kind')::public.mind_map_node_kind,
      v_node->>'title',
      coalesce(v_node->>'summary', ''),
      0,
      0,
      coalesce(v_node->>'color', 'slate'),
      coalesce(v_node->>'icon', 'circle'),
      coalesce((v_node->>'importance')::real, 0.5),
      'ai',
      coalesce(v_node->'metadata', '{}'::jsonb)
    );

    if v_node->>'kind' = 'root' then
      v_root_node_id := (v_node->>'id')::uuid;
    end if;
  end loop;

  if v_root_node_id is null then
    raise exception 'missing_root_node';
  end if;

  update public.mind_maps
  set root_node_id = v_root_node_id
  where id = v_map_id;

  for v_edge in
    select value from jsonb_array_elements(p_edges)
  loop
    insert into public.mind_map_edges (
      id,
      map_id,
      from_node_id,
      to_node_id,
      relation
    ) values (
      gen_random_uuid(),
      v_map_id,
      (v_edge->>'from_node_id')::uuid,
      (v_edge->>'to_node_id')::uuid,
      (v_edge->>'relation')::public.mind_map_edge_relation
    );
  end loop;

  insert into public.mind_map_chat_messages (
    id,
    map_id,
    scope,
    node_id,
    role,
    content,
    created_by
  ) values (
    gen_random_uuid(),
    v_map_id,
    'map',
    null,
    'user',
    p_prompt,
    p_user_id
  );

  if coalesce(trim(p_assistant_message), '') <> '' then
    insert into public.mind_map_chat_messages (
      id,
      map_id,
      scope,
      node_id,
      role,
      content
    ) values (
      gen_random_uuid(),
      v_map_id,
      'map',
      null,
      'assistant',
      p_assistant_message
    );
  end if;

  return public.build_mind_map_document(v_map_id);
end;
$$;

create or replace function public.apply_mind_map_patch(
  p_user_id uuid,
  p_map_id uuid,
  p_base_version integer,
  p_scope text,
  p_node_scope_id uuid default null,
  p_user_prompt text default '',
  p_assistant_message text default '',
  p_operations jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
as $$
declare
  v_current_version integer;
  v_root_node_id uuid;
  v_operation jsonb;
  v_operation_type text;
begin
  select version, root_node_id
  into v_current_version, v_root_node_id
  from public.mind_maps
  where id = p_map_id
    and user_id = p_user_id
  for update;

  if not found then
    raise exception 'mind_map_not_found';
  end if;

  if v_current_version <> p_base_version then
    raise exception 'version_conflict';
  end if;

  if coalesce(trim(p_user_prompt), '') <> '' then
    insert into public.mind_map_chat_messages (
      id,
      map_id,
      scope,
      node_id,
      role,
      content,
      created_by
    ) values (
      gen_random_uuid(),
      p_map_id,
      case when p_node_scope_id is null then 'map' else 'node' end,
      p_node_scope_id,
      'user',
      p_user_prompt,
      p_user_id
    );
  end if;

  for v_operation in
    select value from jsonb_array_elements(p_operations)
  loop
    v_operation_type := v_operation->>'type';

    if v_operation_type = 'add_node' then
      insert into public.mind_map_nodes (
        id,
        map_id,
        parent_id,
        kind,
        title,
        summary,
        position_x,
        position_y,
        color,
        icon,
        importance,
        source,
        metadata
      ) values (
        (v_operation->>'temp_id')::uuid,
        p_map_id,
        nullif(v_operation->>'parent_id', '')::uuid,
        (v_operation->>'kind')::public.mind_map_node_kind,
        v_operation->>'title',
        coalesce(v_operation->>'summary', ''),
        0,
        0,
        coalesce(v_operation->'style'->>'color', 'slate'),
        coalesce(v_operation->'style'->>'icon', 'circle'),
        coalesce((v_operation->>'importance')::real, 0.5),
        'ai',
        '{}'::jsonb
      );

      if nullif(v_operation->>'parent_id', '') is not null then
        insert into public.mind_map_edges (
          id,
          map_id,
          from_node_id,
          to_node_id,
          relation
        ) values (
          gen_random_uuid(),
          p_map_id,
          (v_operation->>'parent_id')::uuid,
          (v_operation->>'temp_id')::uuid,
          (v_operation->>'relation_from_parent')::public.mind_map_edge_relation
        );
      end if;
    elsif v_operation_type = 'update_node' then
      update public.mind_map_nodes
      set
        title = coalesce(v_operation->>'title', title),
        summary = coalesce(v_operation->>'summary', summary),
        kind = coalesce((v_operation->>'kind')::public.mind_map_node_kind, kind),
        color = coalesce(v_operation->'style'->>'color', color),
        icon = coalesce(v_operation->'style'->>'icon', icon),
        importance = coalesce((v_operation->>'importance')::real, importance)
      where id = (v_operation->>'node_id')::uuid
        and map_id = p_map_id;
    elsif v_operation_type = 'delete_node' then
      if (v_operation->>'node_id')::uuid = v_root_node_id then
        raise exception 'cannot_delete_root';
      end if;

      delete from public.mind_map_nodes
      where id = (v_operation->>'node_id')::uuid
        and map_id = p_map_id;
    else
      raise exception 'unsupported_operation_type';
    end if;
  end loop;

  update public.mind_maps
  set
    version = version + 1,
    status = 'ready',
    last_rebalanced_at = now()
  where id = p_map_id;

  if coalesce(trim(p_assistant_message), '') <> '' then
    insert into public.mind_map_chat_messages (
      id,
      map_id,
      scope,
      node_id,
      role,
      content
    ) values (
      gen_random_uuid(),
      p_map_id,
      case when p_node_scope_id is null then 'map' else 'node' end,
      p_node_scope_id,
      'assistant',
      p_assistant_message
    );
  end if;

  insert into public.mind_map_operations (
    id,
    map_id,
    base_version,
    applied_version,
    actor_type,
    actor_user_id,
    operation_json
  ) values (
    gen_random_uuid(),
    p_map_id,
    p_base_version,
    p_base_version + 1,
    'ai',
    p_user_id,
    jsonb_build_object(
      'scope', p_scope,
      'operations', p_operations,
      'assistant_message', p_assistant_message
    )
  );

  return public.build_mind_map_document(p_map_id);
end;
$$;
