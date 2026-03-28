import {
  assertEquals,
} from "https://deno.land/std@0.224.0/assert/mod.ts";
import { extractStructuredJsonCandidate } from "../_shared/ai_json_repair.ts";

Deno.test("extractStructuredJsonCandidate returns fenced json body", () => {
  const input = [
    "Here is the result:",
    "```json",
    '{"title":"Workout App","nodes":[]}',
    "```",
  ].join("\n");

  assertEquals(
    extractStructuredJsonCandidate(input),
    '{"title":"Workout App","nodes":[]}',
  );
});

Deno.test("extractStructuredJsonCandidate unwraps object payloads nested under object key", () => {
  const input = '{"object":{"title":"Workout App","nodes":[]}}';

  assertEquals(
    extractStructuredJsonCandidate(input),
    '{"title":"Workout App","nodes":[]}',
  );
});

Deno.test("extractStructuredJsonCandidate extracts first balanced object from mixed text", () => {
  const input = 'result: {"title":"Workout App","nodes":[]} done';

  assertEquals(
    extractStructuredJsonCandidate(input),
    '{"title":"Workout App","nodes":[]}',
  );
});
