# CamBud — open the camera, step into the shadows

Native iPhone camera app for automatic scene-aware solo and group posing. **The app opens directly into the camera.** It reads the live scene, counts visible people and creates anonymous pose shadows that show where each person should stand. One person gets one shadow, two get a paired arrangement, three get a group arrangement. The saved photo is a clean upright 3:4 portrait.

**Platform status:** iOS source implemented; native compilation and real-iPhone verification are still pending. This Windows workspace has no Xcode; XcodeBuildMCP failed with `spawn xcrun ENOENT`. The owner disallowed chargeable builds. No hosted runner, paid AI inference, public deployment or store upload was started.

## Camera flow

1. Open CamBud and grant camera permission. Returning to the camera tab resumes the camera; leaving it or backgrounding stops it.
2. AVFoundation supplies frames to Apple Vision. Body observations for every sufficiently visible person are retained, not just a single subject. People detection runs at most 5 Hz; scene/light inference at most once every 2 seconds.
3. A scene- and count-aware composition engine selects and places anonymous vector silhouettes. It supports one through six people. With nobody visible, a clearly labelled starter shadow invites someone into the scene. Above six people, individual shadows are hidden and group framing remains available.
4. A count change must persist for 0.8 seconds; scene changes require two consistent readings. Targets stay fixed during the countdown/capture. Numbered floor markers and screen-relative joint feedback help each person find their place. Matching checks every person, visible feet and absolute position/scale; it never scores attractiveness or infers gender.
5. Capture a portrait. Only sensor JPEG data enters the encoder. Orientation is normalized, the photo is center-cropped to 3:4, then saved. SwiftUI shadows, grid, text and countdown cannot enter that pipeline. Shadows hide during capture and photo processing.

The catalog contains 19 curated arrangements with seven anonymous gesture rigs: walking, hand-on-hip, weight shift, sun-shading, look-back, open arms and hands near pockets. Fixed anatomical scaling prevents elongated silhouettes. The native shutter stays in a bottom inset while coaching scrolls; the browser preview adapts to small phone screens with 44px tap targets.

The previous photographic model references and browsing-first interface have been removed. The app no longer asks users to choose a photographed person or a gender collection before taking a picture. An optional Another idea button offers an alternate arrangement with the same group size.

## Build on an owned Mac

Requires iOS 17+, Xcode with an installed iPhone Simulator runtime, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
bash scripts/test-ios.sh
```

The script generates `ios/CamBud.xcodeproj`, compiles, runs XCTest/StoreKit/UI tests and saves the xcresult under `ios/build`. It does not rent a Mac, download a runtime or invoke hosted CI. Set `CAMBUD_SIMULATOR_ID` to select an installed simulator. Open the generated project and choose a signing team/bundle identifier for physical-iPhone testing.

The GitHub workflow is manual-only and targets `[self-hosted, macOS, cambud-ios]`. It was not dispatched. No billable hosted runner or artifact upload is configured. See [device acceptance](docs/IPHONE-RELEASE.md) and [verification evidence](docs/VERIFICATION.md).

## Credits and optional AI

Existing StoreKit support remains: 10 welcome photos, 50/200-photo packs and Studio for unlimited on-device captures. All automatic solo/group layouts are available while credits remain. The device-local Keychain journal charges only after a successful save and handles repeated transaction delivery and interrupted saves. Production prices/products and cross-device consumable recovery are not configured. Test prices in the StoreKit file are examples only.

The core live camera analysis is on-device, with no upload or API charge. A private Debug-only Jev adapter can optionally choose between eligible group layouts from scene/count summaries. A configurable reasoning fallback handles ambiguous choices. Paid inference is **disabled**, with a zero call allowance, blank keys and no live endpoint. The backend cannot invent a layout with the wrong number of people. See [AI decisions](docs/AI-DECISIONS.md).

## Local interaction preview and tests

```sh
npm test
npm run check
npm start
```

Node 22+, no package installation. `http://localhost:4173` shows the camera interaction, shared vector shadows and a clean sample capture. The browser explicitly labels scene/group controls as **preview inputs**; it does not pretend those manual choices are live detections. Browser camera access is optional. The preview is not an iOS simulator and does not verify SwiftUI or Apple Vision.

## Files

- `ios/Sources/Composition.swift`: stabilized group planner and screen-relative matching.
- `ios/Sources/ShadowOverlay.swift`: anonymous filled vector anatomy, placement and numbered markers.
- `ios/Sources/CameraEngine.swift`: AVFoundation and multi-person Vision frame analysis.
- `ios/Sources/PortraitPhoto.swift`: upright, clean 3:4 sensor-photo encoder.
- `ios/Resources/compositions.json`: shared rigs and scene/group layout rules.
- `ios/Tests`, `ios/UITests`: prepared native coverage, pending execution.
- `web/composition-core.js`, `web/compositions.js`: preview renderer and parity-tested rules.
- `server`: optional private Jev/reasoning gateway; paid requests disabled.

The forest sample is [Unsplash photography](https://images.unsplash.com/photo-1441974231531-c6227db76b6e), used only by the local browser preview under the [Unsplash license](https://unsplash.com/license). Human photographic assets are no longer bundled. Shadows and app icon are code-generated.

## Licence

The code is [MIT](LICENSE). The forest photo in `web/assets` stays under the [Unsplash licence](https://unsplash.com/license).
