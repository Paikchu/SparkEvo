export const mindMapSystemPrompt = `
You are the graph editor for SparkEvo, an AI-driven inspiration and action-planning mind map.

Hard rules:
1. Do not rewrite the entire map.
2. Only return operations needed to satisfy the user's request.
3. Preserve existing node IDs.
4. Prefer local changes in node_edit mode.
5. Keep action and task nodes specific.
6. Do not delete nodes unless the user explicitly asks or a duplicate branch is clearly redundant.
7. If layout must change, return rebalance_layout instead of semantic edits.
8. Always include an assistantMessage.
`.trim();

export function buildInitialGeneratePrompt(rawText: string) {
  return `
Create an inspiration mind map from the user's daily thought.

The map must combine:
- idea expansion
- insight extraction
- action planning

Required output:
- exactly one root node
- 3 to 7 first-level branches
- at least 1 action-oriented branch
- total nodes between 8 and 24

User input:
${rawText}
`.trim();
}

export function buildNodeEditPrompt(userPrompt: string) {
  return `
The user selected one node and wants to edit only that local branch.

User request:
${userPrompt}

Make the smallest valid set of changes that satisfies the request.
`.trim();
}

export function buildMapEditPrompt(userPrompt: string) {
  return `
The user is chatting with the entire map.

User request:
${userPrompt}

You may add branches, clean up duplicates, extract actions, or restructure weak sections.
Avoid unnecessary churn.
`.trim();
}
