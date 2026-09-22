# Verification — 22 September 2026

## Executed locally on Windows

- `npm test`: **16 tests passed**. Covers shared pose catalog, all eight RGBA assets, StoreKit configuration IDs, private-only workflow, scene relevance/free choices, crop/light behavior, preference constraints, strict context validation, Jev confidence/probability validation, ambiguous-decision reasoning fallback, refusal/timeout handling, caching, provider-call cap and authenticated local HTTP gateway.
- Tests use mocked providers. No Jev or OpenAI inference request was made. The HTTP integration test binds an ephemeral localhost port and shuts down its server in a finally block.
- `npm run check`: JavaScript syntax checks for web UI/catalog/core, static preview server, private gateway and decision engine passed.
- Browser artwork inspection: the updated studio uses a real human alpha silhouette; the library renders photographic human references. Men's collection contains the four intended male references. No browser console errors observed. This checks shared art and the companion browser, not SwiftUI.
- Earlier companion checks exercised a three-second sample capture, clean sample image, gallery persistence across reload, favorite persistence, lighting advice, guide controls and 390 × 844 mobile layout. These did not use a physical camera.

## Prepared but not executed

- Native Swift compilation, XcodeGen generation, XCTest, StoreKitTest and native UI screenshot tests.
- Simulator and physical iPhone launch; actual AVFoundation capture; device permissions/interruption handling; Vision inference and alignment accuracy; front/rear orientation; battery/thermal behavior; Photos export; accessibility and Dynamic Type.
- Real StoreKit purchases, refund/revocation, restore and Apple sandbox product delivery. Local test prices are illustrative only.
- Live Jev/reasoning latency and recommendation quality; no paid providers were configured.

XcodeBuildMCP simulator discovery failed with `spawn xcrun ENOENT`. There is no Mac/Xcode in this workspace. The owner requested build preparation without charges, so no hosted macOS runner was dispatched. The manual workflow targets an owner-controlled self-hosted Mac only and uploads no billed artifacts.

## Evidence boundary

The native app remains **uncompiled and unverified on iPhone**. Source review and Node/browser checks cannot establish that SwiftUI compiles or that hardware works. The prepared Mac script must produce a successful xcresult, and the physical-device acceptance checks in IPHONE-RELEASE.md must pass before treating this as a usable iPhone release.
