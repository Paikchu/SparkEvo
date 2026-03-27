import { generateObject } from 'ai';
import { deepseek } from '@ai-sdk/deepseek';
import { MindMapPatchSchema } from '../schema/mindMap';
import { buildInitialGeneratePrompt, buildMapEditPrompt, buildNodeEditPrompt, mindMapSystemPrompt } from '../prompts/mindMap';

type JobInput = {
  type: 'initial_generate' | 'node_chat_edit' | 'map_chat_edit';
  rawText?: string;
  userPrompt?: string;
  contextJson: unknown;
};

export async function processMindMapJob(input: JobInput) {
  const prompt =
    input.type === 'initial_generate'
      ? buildInitialGeneratePrompt(input.rawText ?? '')
      : input.type === 'node_chat_edit'
        ? buildNodeEditPrompt(input.userPrompt ?? '')
        : buildMapEditPrompt(input.userPrompt ?? '');

  const result = await generateObject({
    model: deepseek('deepseek-chat'),
    schema: MindMapPatchSchema,
    system: `${mindMapSystemPrompt}\n\nContext JSON:\n${JSON.stringify(input.contextJson)}`,
    prompt,
    temperature: 0.3,
  });

  return result.object;
}
