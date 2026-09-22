# Verification — 22 September 2026

## Executed locally on Windows

- `npm test`: **19 tests passed**. Covers native/browser catalog parity, one shadow per person across all five scene categories and one-to-six people, shape bounds, fixed anatomical aspect ratio, head/body and leg proportions, scene alternatives, StoreKit IDs, private-only workflow, upright crop/light behavior, strict group-size context, Jev confidence/probabilities, reasoning fallback/refusal/timeout, and authenticated local HTTP gateway.
- `npm run check`: JavaScript syntax checks passed.
- Provider tests use mocks. No Jev or OpenAI inference request was made. The HTTP integration test uses an ephemeral localhost port and closes the server in `finally`.
- Browser visual inspection at **390 × 844** and **375 × 667**: solo stroll and three-person editorial shadows retain normal proportions. The portrait framing stays 3:4, coaching wraps and the shutter remains visible on the small phone screen. Secondary controls and preview inputs remain reachable by scrolling. These are browser viewport checks, not Simulator evidence.
- A three-second sample capture from the three-person arrangement produced a clean upright forest photo with no silhouettes, floor numbers or interface elements. The earlier output dimension check measured 1200 × 1600. The final pass visually checked the result; the browser read-only dimension evaluation timed out and was not treated as successful.
- The browser uses explicit manual scene/group preview inputs and a forest sample. No real camera permission was granted during these checks, and browser scene/group detection is not implemented.

## Prepared but not executed

- Native Swift compilation, XcodeGen generation, XCTest, StoreKitTest and native UI tests. Added native coverage for stable counts, repeated readings, countdown freezing, all-person alignment, front-camera mapping, anatomical scaling, solid contour overlaps, clean sensor JPEG encoding and credit idempotency.
- Simulator and physical iPhone launch; AVFoundation capture; permissions/interruption handling; Vision classification/counting/alignment accuracy; front/rear orientation; battery/thermal behavior; Photos export; VoiceOver and Dynamic Type.
- Real StoreKit purchases, refunds, restore and Apple sandbox delivery. Test prices are illustrative only.
- Live Jev/reasoning latency and recommendation quality. No paid provider was configured.

XcodeBuildMCP simulator discovery failed with `spawn xcrun ENOENT`. There is no Mac/Xcode in this workspace. The owner requested preparation without charges, so no hosted macOS runner was dispatched. The manual workflow targets an owner-controlled self-hosted Mac only and uploads no billed artifacts.

## Evidence boundary

The native app remains **uncompiled and unverified on iPhone**. Source review and Node/browser checks cannot establish that SwiftUI compiles or hardware works. The prepared Mac script must produce a successful xcresult, and the physical-device checks in IPHONE-RELEASE.md must pass before treating this as a usable iPhone release. The catalog is a curated set of 19 arrangements using seven gesture rigs, not a live trend feed or an unconstrained generative pose model.
