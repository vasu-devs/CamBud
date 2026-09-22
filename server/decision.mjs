import { poses, scenes } from '../web/core.js';

const collections = ['All', 'Women', 'Men'];
const moods = ['Effortless', 'Editorial', 'Playful'];
const allowed = ['scene', 'collection', 'mood', 'seatedOnly', 'recent'];
export function validateState(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input) || Object.keys(input).some(k => !allowed.includes(k))) throw new Error('Invalid context');
  if (!scenes.includes(input.scene) || !collections.includes(input.collection) || !moods.includes(input.mood) || typeof input.seatedOnly !== 'boolean') throw new Error('Invalid context');
  if (!Array.isArray(input.recent) || input.recent.length > 3 || input.recent.some(id => !poses.some(p => p.id === id))) throw new Error('Invalid recent poses');
  return { scene: input.scene, collection: input.collection, mood: input.mood, seatedOnly: input.seatedOnly, recent: [...new Set(input.recent)] };
}

export function rankLocally(state) {
  return poses.filter(p => (state.collection === 'All' || p.collection === state.collection) && (!state.seatedOnly || p.seated))
    .map(p => ({ pose: p, score: (p.scene.includes(state.scene) ? .55 : .15) + (p.mood === state.mood ? .25 : .05) + .15 - (state.recent.includes(p.id) ? .18 : 0) }))
    .sort((a, b) => b.score - a.score || a.pose.id.localeCompare(b.pose.id));
}

export function acceptJev(answer, candidates) {
  const ids = candidates.map(p => p.id);
  if (answer?.type !== 'choice' || !ids.includes(answer.choice) || !Number.isFinite(answer.confidence) || answer.confidence < .75 || answer.confidence > 1) return null;
  const distribution = answer.probabilities;
  if (!distribution || Object.keys(distribution).length !== ids.length || Object.keys(distribution).some(id => !ids.includes(id))) return null;
  const values = ids.map(id => distribution[id]);
  if (values.some(v => !Number.isFinite(v) || v < 0 || v > 1) || Math.abs(values.reduce((a,b) => a+b, 0) - 1) > .02) return null;
  const bestOther = Math.max(0, ...ids.filter(id => id !== answer.choice).map(id => distribution[id]));
  return distribution[answer.choice] - bestOther >= .15 ? answer.choice : null;
}

async function postJSON(fetcher, url, key, body, timeout) {
  const response = await fetcher(url, { method: 'POST', redirect: 'error', headers: { 'content-type': 'application/json', authorization: `Bearer ${key}` }, body: JSON.stringify(body), signal: AbortSignal.timeout(timeout) });
  if (!response.ok) throw new Error('Provider unavailable');
  return response.json();
}

// Nothing reaches a provider unless the explicit paid switch, key and call allowance are present.
// Limits are per process, not a dollar guarantee. Production requires a durable account budget.
export function createDecisionEngine({ env = {}, fetcher = fetch, now = Date.now } = {}) {
  let calls = 0;
  const cache = new Map();
  const cap = Math.min(100, Math.max(0, Number(env.MAX_PROVIDER_CALLS ?? 0) || 0));
  const reserve = () => env.ALLOW_PAID_AI === 'true' && calls < cap && (++calls > 0);
  return async input => {
    const state = validateState(input);
    const candidates = rankLocally(state).map(x => x.pose);
    const fallback = { poseId: candidates[0].id, source: 'local', reason: 'Selected from your scene and style preferences.' };
    const key = JSON.stringify(state), cached = cache.get(key);
    if (cached && now() - cached.time < 60_000) return cached.value;
    let value = fallback;
    if (env.TYPESAFE_API_KEY && reserve()) {
      try {
        const reply = await postJSON(fetcher, 'https://api.typesafe.ai/v1/systemone', env.TYPESAFE_API_KEY, {
          model: env.JEV_MODEL || 'jev-latest', state: JSON.stringify(state),
          questions: { pose: { type: 'choice', instructions: 'Choose the most suitable comfortable photo pose for the stated setting and chosen style. Collection is a user preference. Do not infer identity or appearance.',
            criteria: Object.fromEntries(candidates.map(p => [p.id, `${p.name}; ${p.mood}; ${p.scene.join(', ')}; ${p.tip}`])) } }
        }, 1200);
        const poseId = acceptJev(reply.answers?.pose, candidates);
        if (poseId) value = { poseId, source: 'jev', reason: 'Suggested for your scene and chosen style.' };
        else if (env.ENABLE_REASONING === 'true' && env.OPENAI_API_KEY && env.REASONING_MODEL && reserve()) {
          const reasoned = await postJSON(fetcher, 'https://api.openai.com/v1/responses', env.OPENAI_API_KEY, {
            model: env.REASONING_MODEL, store: false, max_output_tokens: 1024, reasoning: { effort: 'low' },
            instructions: 'Choose one comfortable photo pose from the supplied catalog using only setting, style and recent choices. Do not infer identity. Do not invent poses.',
            input: JSON.stringify({ state, candidates: candidates.map(p => ({ id: p.id, tip: p.tip, scene: p.scene, mood: p.mood })) }),
            text: { format: { type: 'json_schema', name: 'pose_choice', strict: true, schema: { type: 'object', properties: { poseId: { type: 'string', enum: candidates.map(p => p.id) } }, required: ['poseId'], additionalProperties: false } } }
          }, 2500);
          if (reasoned.status === 'completed') {
            const content = reasoned.output?.filter(o => o.type === 'message').flatMap(o => o.content || []).filter(c => c.type === 'output_text').map(c => c.text).join('');
            const parsed = JSON.parse(content);
            if (candidates.some(p => p.id === parsed.poseId)) value = { poseId: parsed.poseId, source: 'reasoning', reason: 'A second look at your setting and chosen style.' };
          }
        }
      } catch { /* Keep the deterministic suggestion on timeout, refusal or malformed output. */ }
    }
    if (cache.size > 128) cache.delete(cache.keys().next().value);
    cache.set(key, { time: now(), value });
    return value;
  };
}
