# Jev and optional reasoning

The live camera loop runs locally: AVFoundation → Apple Vision multi-person observations → stabilized group composition and approximate joint coaching (at most 5 Hz). Scene/light sampling runs every two seconds. Neither depends on a network response.

The separate decision path chooses between group layouts. The iPhone first constrains candidates to the stable detected people count and ranks their scene match. In an explicitly provisioned Debug build, a user can opt into a private decision service; requests are debounced and limited to one per 20 seconds. Late/cancelled replies are discarded. Eligible cloud replies can replace the arrangement after a stable scene/count change. The request is cancelled when a countdown starts, the camera leaves the foreground or consent is disabled; late replies are discarded.

## Provider contract

[TypeSafe's quickstart](https://docs.typesafe.ai/introduction/quickstart) documents `POST https://api.typesafe.ai/v1/systemone`, a serialized state, `jev-latest`, and a typed `choice` question with candidate criteria. CamBud sends only scene category, detected people count and up to three recent arrangement IDs. Candidate descriptions come from the server-owned catalog. No photo, video, joint coordinates, identity or arbitrary user prompt is accepted.

Jev replies must identify an eligible arrangement, confidence ≥ 0.75, a complete finite probability distribution, and a margin ≥ 0.15 over the next option. These thresholds are initial engineering defaults that need evaluation; [TypeSafe explains confidence as a distribution statistic](https://docs.typesafe.ai/confidence), not proof a recommendation is correct.

An ambiguous valid response can invoke an optional OpenAI Responses-compatible reasoning model. `REASONING_MODEL` must be set explicitly; no premium model is silently selected. The adapter uses low reasoning effort, strict JSON-schema output constrained to the eligible arrangement IDs, `store:false`, a 1,024-output-token limit and a 2.5-second timeout. See [structured outputs](https://developers.openai.com/api/docs/guides/structured-outputs) and [reasoning](https://developers.openai.com/api/docs/guides/reasoning). Incomplete output, refusal, invalid IDs and errors retain the local choice. A failed Jev request falls directly back to local ranking instead of triggering a second billable request.

## Zero-spend defaults

`.env.example` has `ALLOW_PAID_AI=false`, `MAX_PROVIDER_CALLS=0`, `ENABLE_REASONING=false` and blank keys/model/token. Nothing was enabled or called during development. Tests inject mock HTTP responses. A local gateway request returns deterministic ranking even when paid providers are disabled.

To inspect the gateway locally, copy the example to an ignored `.env`, set a development-only random token of at least 32 characters, keep all paid switches disabled, and run `npm run gateway`. It binds to `127.0.0.1:4174`. Requests require Bearer authentication and `POST /v1/pose` with JSON. Maximum body size is 4 KiB, one request per second globally. No request payloads/keys are logged. Test servers are closed in `finally` blocks.

The native Debug client accepts an operator-provisioned HTTPS `CAMBUD_GATEWAY_URL` ending in `/v1/pose` and `CAMBUD_GATEWAY_SESSION` through the Xcode scheme environment. Neither is checked in. Only when both exist does the Help screen offer cloud consent. Release builds have no endpoint/token. Do not embed the private development token or provider keys in a shipping app.

## Before enabling beyond private development

- Replace the shared development token with authenticated, short-lived user sessions; add per-account authorization and rate limits.
- Add durable, atomic spend budgets and provider dashboard limits. The current global provider-call counter/cache resets on process restart; it is not a dollar cap or distributed billing system.
- Evaluate scene/pose decisions and latency on a real corpus. Pin a validated Jev version rather than allowing `jev-latest` to drift in a release.
- Choose the reasoning model and an owner-approved budget. A timeout can still be billable at a provider. Do not enable paid calls under the current no-charge instruction.
- Provide HTTPS deployment, privacy disclosures and data-retention terms before asking real users to opt in. Keep the image-free boundary unless separately redesigned and consented.

No backend has been deployed. This integration is prepared source plus tested fallback behavior, not a claim of a live AI service.

## Current context contract

The JSON request is {"scene":"City","peopleCount":3,"recent":[]}. Responses contain planId, source and reason. The chosen plan must exist in the shared composition catalog and have exactly peopleCount slots. No photographic references are used.
