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
      (
        case
          when p_node_scope_id is null then 'map'
          else 'node'
        end
      )::public.mind_map_chat_scope,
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
      (
        case
          when p_node_scope_id is null then 'map'
          else 'node'
        end
      )::public.mind_map_chat_scope,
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
