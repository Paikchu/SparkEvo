import {
  assert,
  assertEquals,
  assertThrows,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  GeneratedMindMapSchema,
  MindMapPatchSchema,
} from "../_shared/contracts.ts";

Deno.test("GeneratedMindMapSchema accepts a valid fixed brain map payload", () => {
  const result = GeneratedMindMapSchema.safeParse({
    title: "Launch AI journaling",
    rootSummary: "Turn sparks into structured plans.",
    nodes: [
      {
        id: "root",
        parentId: null,
        kind: "root",
        title: "Launch AI journaling",
        summary: "Turn sparks into structured plans.",
        relationFromParent: null,
        style: { color: "indigo", icon: "brain.head.profile" },
        importance: 1,
      },
      {
        id: "branch-1",
        parentId: "root",
        kind: "idea",
        title: "Core workflow",
        summary: "Capture, expand, and edit ideas.",
        relationFromParent: "expands",
        style: { color: "sky", icon: "lightbulb" },
        importance: 0.8,
      },
    ],
  });

  assert(result.success);
  if (result.success) {
    assertEquals(result.data.nodes.length, 2);
  }
});

Deno.test("MindMapPatchSchema rejects unsupported operation types", () => {
  assertThrows(() =>
    MindMapPatchSchema.parse({
      mapId: "11111111-1111-1111-1111-111111111111",
      baseVersion: 4,
      scope: "map_edit",
      assistantMessage: "Moved a node.",
      operations: [
        {
          type: "moveNode",
          nodeId: "22222222-2222-2222-2222-222222222222",
        },
      ],
    })
  );
});

Deno.test("GeneratedMindMapSchema rejects empty title and rootSummary", () => {
  assertThrows(() =>
    GeneratedMindMapSchema.parse({
      title: "",
      rootSummary: "",
      nodes: [
        {
          id: "root",
          parentId: null,
          kind: "root",
          title: "Root",
          summary: "Summary",
          relationFromParent: null,
          style: { color: "indigo", icon: "brain.head.profile" },
          importance: 1,
        },
        {
          id: "branch-1",
          parentId: "root",
          kind: "idea",
          title: "Branch",
          summary: "Branch summary",
          relationFromParent: "expands",
          style: { color: "sky", icon: "lightbulb" },
          importance: 0.7,
        },
        {
          id: "branch-2",
          parentId: "root",
          kind: "action",
          title: "Action",
          summary: "Action summary",
          relationFromParent: "leads_to",
          style: { color: "mint", icon: "checkmark.circle" },
          importance: 0.8,
        },
      ],
    })
  );
});
