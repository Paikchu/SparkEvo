import { json, requireAuth } from '../_shared/mindMapJobs.ts';

Deno.serve(async (req) => {
  try {
    await requireAuth(req);
    const payload = await req.json();

    return json({
      ok: true,
      message: 'Node chat job accepted.',
      input: payload,
    });
  } catch (error) {
    if (error instanceof Response) return error;
    return json({ ok: false, error: String(error) }, { status: 500 });
  }
});
