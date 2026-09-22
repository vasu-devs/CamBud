# CamBud for iPhone

Private native SwiftUI camera app, targeting iOS 17+. A sage-and-cream editorial discovery screen leads into a dark camera studio with photographic human pose guides, on-device scene recognition, joint-based coaching, and photo-credit packs.

**Status: native implementation prepared, not yet compiled or device-verified.** Development took place on Windows; XcodeBuildMCP returned `spawn xcrun ENOENT`. The owner requested no build charges. No hosted build, paid AI request, public deployment, TestFlight upload, or App Store submission was run. See [verification](docs/VERIFICATION.md).

## Native features

- Eight original AI-generated human references: four Women and four Men, with walking, editorial, turned and seated poses. Collections are selected by the user; no gender inference. Full photographic reference or translucent silhouette; drag, resize, mirror and change opacity.
- AVFoundation rear/front cameras, portrait JPEG capture, camera permission recovery, grid and 0/3/10-second timer. Guides never enter the captured JPEG. Camera stops when leaving the studio or backgrounding.
- Apple Vision body tracking at most 5 Hz, scene classification at most once every 2 seconds, light advice and manual scene override. Approximate pose feedback uses torso-normalized joint geometry, visibility checks and mirror handling. Reference images are analyzed with the same detector; curated landmarks are the fallback. Calibration and performance still need real-device validation.
- Scene/style ranking, seated-only choices, favorites, search, local gallery, Photos export and system sharing.
- StoreKit 2: 10 welcome photos, consumable 50/200 photo packs, and a one-time Studio unlock for unlimited **on-device** captures. Display prices come from Apple. The checked-in StoreKit prices are local test examples, not approved production prices.
- Keychain credit journal: verified transaction grants, duplicate-delivery protection, revocation tombstones, charge only after gallery save, and recovery if interrupted between save and debit. Consumable balance is local to one device; account-based recovery is a release requirement before a wider paid launch.
- Optional Jev typed pose selection with a confidence/margin gate and a configurable OpenAI reasoning fallback. Both are **off by default**, including a zero provider-call budget. No camera frames or joint coordinates are uploaded. The private gateway is development infrastructure, not a deployed production backend.

## Build and test on an owned Mac

Install Xcode with an iPhone Simulator runtime and [XcodeGen](https://github.com/yonaskolb/XcodeGen). From the repository root:

```sh
bash scripts/test-ios.sh
```

This generates `ios/CamBud.xcodeproj`, compiles and runs the unit, StoreKit and UI tests, and saves logs and screenshot attachments in `ios/build/*.xcresult`. It does not rent a Mac or invoke hosted CI. Set `CAMBUD_SIMULATOR_ID` to choose an existing simulator. Inspect the result bundle in Xcode; any compiler/test errors must be resolved before claiming a working native build.

For a physical iPhone, open the generated project, choose a unique bundle ID and your signing team, then Run. For local purchase testing, the CamBud run scheme references `ios/Config/CamBud.storekit`. Remove the local StoreKit configuration when testing real sandbox App Store products. See [device and release checks](docs/IPHONE-RELEASE.md).

The GitHub workflow is **manual-only** and targets `[self-hosted, macOS, cambud-ios]`. It was not dispatched. No hosted runner or artifact-storage upload is configured.

## Local checks and companion preview

Node 22+, no package installation required:

```sh
npm test
npm run check
npm start
```

The browser companion at `http://localhost:4173` previews the shared artwork, editable guides and sample capture. It is **not an iOS simulator** and does not validate the native app. Browser scene selection is manual; lighting is measured locally. The preview's Pro button only unlocks the collection for that browser session and never charges money. Download preview photos before clearing site data.

## Optional private AI integration

See [the Jev integration](docs/AI-DECISIONS.md) for the validated API contract, offline defaults, privacy boundary and production gaps. Provider keys stay server-side. The app contains no live endpoint or embedded provider credentials. Do not enable spending switches until separately authorized.

## Project map

- `ios/Sources`: native UI, camera/Vision pipeline, reference calibration, credit wallet, StoreKit, gallery and optional decision client.
- `ios/Resources`: app icon, eight transparent human references, privacy manifest and catalog.
- `ios/Tests`, `ios/UITests`, `ios/Config`: prepared native tests and local StoreKit configuration.
- `server`: private decision gateway and Jev/reasoning adapters; paid calls disabled by default.
- `web`: dependency-free companion preview using identical pose metadata/artwork.
- `tests`: executable local catalog, image, crop, decision/fallback, gateway and no-hosted-build tests.

## Creative sources

The September 2026 collection draws on natural movement and candid editorial direction, not a claimed live popularity ranking. [Research and asset provenance](docs/CREATIVE-DIRECTION.md) includes source links, artwork limitations and the image-generation manifest.

The browser-only forest sample is from [Unsplash](https://images.unsplash.com/photo-1441974231531-c6227db76b6e), under its [license](https://unsplash.com/license). The preview loads DM Sans and Manrope from Google Fonts with system fallbacks. Native typography uses system fonts. The app icon was created in code; human pose references were generated with the built-in Imagegen tool.
