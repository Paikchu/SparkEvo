function unwrapStructuredPayload(value: unknown): string | null {
  if (value && typeof value === "object") {
    const record = value as Record<string, unknown>;

    if (record.object && typeof record.object === "object") {
      return JSON.stringify(record.object);
    }

    if (record.data && typeof record.data === "object") {
      return JSON.stringify(record.data);
    }
  }

  return null;
}

function findBalancedObjectSlice(text: string): string | null {
  const start = text.indexOf("{");
  if (start === -1) return null;

  let depth = 0;
  let inString = false;
  let escaped = false;

  for (let index = start; index < text.length; index += 1) {
    const character = text[index];

    if (escaped) {
      escaped = false;
      continue;
    }

    if (character === "\\") {
      escaped = true;
      continue;
    }

    if (character === "\"") {
      inString = !inString;
      continue;
    }

    if (inString) continue;

    if (character === "{") depth += 1;
    if (character === "}") depth -= 1;

    if (depth === 0) {
      return text.slice(start, index + 1);
    }
  }

  return null;
}

export function extractStructuredJsonCandidate(text: string): string | null {
  const candidates = [
    text.trim(),
    ...Array.from(
      text.matchAll(/```(?:json)?\s*([\s\S]*?)```/gi),
      (match) => match[1].trim(),
    ),
  ];

  const balanced = findBalancedObjectSlice(text);
  if (balanced) {
    candidates.push(balanced.trim());
  }

  for (const candidate of candidates) {
    if (!candidate) continue;

    try {
      const parsed = JSON.parse(candidate);
      const unwrapped = unwrapStructuredPayload(parsed);
      return unwrapped ?? candidate;
    } catch {
      continue;
    }
  }

  return null;
}

export async function repairStructuredJsonText(
  { text }: { text: string; error: unknown },
): Promise<string | null> {
  return extractStructuredJsonCandidate(text);
}
