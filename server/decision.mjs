import { compositionCatalog, compositionOptions } from '../web/composition-core.js';
import { scenes } from '../web/core.js';
const allowed = ['scene', 'peopleCount', 'recent'];
export function validateState(input) {
  if (!input || typeof input !== 'object' || Array.isArray(input) || Object.keys(input).some(k => !allowed.includes(k))) throw new Error('Invalid context');
  if (![...scenes,'Unknown'].includes(input.scene) || !Number.isInteger(input.peopleCount) || input.peopleCount < 1 || input.peopleCount > 6) throw new Error('Invalid context');
  if (!Array.isArray(input.recent) || input.recent.length > 3 || input.recent.some(id => !compositionCatalog.layouts.some(p => p.id === id))) throw new Error('Invalid recent plans');
  return { scene: input.scene, peopleCount: input.peopleCount, recent: [...new Set(input.recent)] };
}
export function rankLocally(state) {
  return compositionOptions(state.scene === 'Unknown' ? null : state.scene, state.peopleCount)
    .map((pose,index) => ({ pose, score: 1 - index * .1 - (state.recent.includes(pose.id) ? .15 : 0) }))
    .sort((a,b) => b.score-a.score);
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
    const fallback = { planId: candidates[0].id, source: 'local', reason: 'Selected for your scene and detected group size.' };
    const key = JSON.stringify(state), cached = cache.get(key);
    if (cached && now() - cached.time < 60_000) return cached.value;
    let value = fallback;
    if (env.TYPESAFE_API_KEY && reserve()) {
      try {
        const reply = await postJSON(fetcher, 'https://api.typesafe.ai/v1/systemone', env.TYPESAFE_API_KEY, {
          model: env.JEV_MODEL || 'jev-latest', state: JSON.stringify(state),
          questions: { pose: { type: 'choice', instructions: 'Choose a comfortable group composition for the scene and detected number of people. Use only provided layouts. Do not infer identity or gender.',
            criteria: Object.fromEntries(candidates.map(p => [p.id, `${p.name}; ${p.scenes.join(', ')}; ${p.tip}`])) } }
        }, 1200);
        const planId = acceptJev(reply.answers?.pose, candidates);
        if (planId) value = { planId, source: 'jev', reason: 'Suggested for your scene and group size.' };
        else if (env.ENABLE_REASONING === 'true' && env.OPENAI_API_KEY && env.REASONING_MODEL && reserve()) {
          const reasoned = await postJSON(fetcher, 'https://api.openai.com/v1/responses', env.OPENAI_API_KEY, {
            model: env.REASONING_MODEL, store: false, max_output_tokens: 1024, reasoning: { effort: 'low' },
            instructions: 'Choose one group composition from the supplied layouts using scene, detected people count and recent choices. Do not invent positions or infer identity.',
            input: JSON.stringify({ state, candidates: candidates.map(p => ({ id: p.id, tip: p.tip, scenes: p.scenes, people: p.people })) }),
            text: { format: { type: 'json_schema', name: 'pose_choice', strict: true, schema: { type: 'object', properties: { planId: { type: 'string', enum: candidates.map(p => p.id) } }, required: ['planId'], additionalProperties: false } } }
          }, 2500);
          if (reasoned.status === 'completed') {
            const content = reasoned.output?.filter(o => o.type === 'message').flatMap(o => o.content || []).filter(c => c.type === 'output_text').map(c => c.text).join('');
            const parsed = JSON.parse(content);
            if (candidates.some(p => p.id === parsed.planId)) value = { planId: parsed.planId, source: 'reasoning', reason: 'A second look at your scene and group size.' };
          }
        }
      } catch { /* Keep the deterministic suggestion on timeout, refusal or malformed output. */ }
    }
    if (cache.size > 128) cache.delete(cache.keys().next().value);
    cache.set(key, { time: now(), value });
    return value;
  };
}
