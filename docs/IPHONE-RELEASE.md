# Native build and release acceptance

## Build status

No native binary has been built. Windows has no Xcode/iOS SDK; the available XcodeBuildMCP server cannot spawn xcrun. The owner declined chargeable cloud builds. Run `bash scripts/test-ios.sh` on an owned Mac with Xcode and XcodeGen, inspect the xcresult, fix diagnostics, and retain the successful build/test evidence. The private manual GitHub workflow requires an already configured owner-controlled Mac runner; it was not run.

## Physical iPhone acceptance

- First-use consent, camera denied/restricted, Settings recovery, unavailable lens, interruption, background/foreground, tab switches and rapid camera toggling.
- Rear/front portrait preview, mirrored selfies, exact saved framing, clean full-resolution JPEG without the guide/grid/countdown. Test 0/3/10-second timers, rapid shutter presses, countdown cancellation and app backgrounding mid-capture.
- Pose calibration with varied clothing, mobility, body proportions, distance and lighting. Test all seven anonymous gesture rigs. Validate one, two, three and four-to-six people, partial occlusion, entrances/exits, two-second empty scenes and repeated identical readings. Occluded or low-confidence joints must not generate false alignment. Verify numbered left-to-right matching, mirrored selfies, position/scale errors and target freeze during countdown. Measure accuracy rather than treating an arbitrary threshold as proven.
- City/park/café/beach/indoor classification, unknown settings, two-reading stabilization and lighting estimates. Measure 5 Hz body analysis and 2-second scene inference for heat, battery and latency on the oldest supported iPhone.
- Full storage/save failure, retry without recapture or double charge, atomic gallery index, relaunch recovery, Photos permission refusal, sharing and local backup behavior.
- VoiceOver, largest Dynamic Type, smallest supported screen, contrast outdoors, reachable fixed shutter, scrollable guidance and shadow visibility controls. Ensure uniform silhouette scaling and no clipped controls. Native layouts have not yet had Simulator visual QA.

## StoreKit and money

The local test file defines 50 credits ($2.99), 200 credits ($7.99), and Studio ($29.99) as **example test prices only**. No live price or product was registered. Actual prices always come from StoreKit.

Register the three product IDs in App Store Connect only after selecting the production bundle ID. Test verified/unverified transactions, cancellation, approval pending, interrupted delivery, duplicate notifications, insufficient credits, refunds/revocation and restore. Unit/StoreKit tests are prepared but unexecuted. Also use Apple's sandbox on a physical device.

One credit means one successfully saved original in the CamBud gallery, not an export and not each shutter attempt. Welcome allowance is 10. All solo/group arrangements are available while credits remain; Studio removes the on-device capture limit. Neither includes paid cloud inference.

The Keychain ledger is device-local and not an authoritative multi-device account balance. Finished consumables are not restored by the Restore Studio action. Device loss/reset can lose the balance; refunded spent credits offset future grants. Before a commercial multi-device launch, add authenticated accounts, an atomic server credit ledger, App Store Server Notifications, receipt reconciliation, recovery/support policy and refund handling. Do not market cross-device consumable restore until implemented and tested.

## Optional cloud features

Jev/OpenAI adapters are present but disabled, unprovisioned and tested only with fakes. Production authentication, durable spend caps, deployment, latency/quality evaluation and a consent/privacy update are required before enabling. The current Release app contains no cloud configuration. The private development token is not a shippable authentication system. No live trend crawler or generative pose pipeline is deployed.

## Distribution boundary

Only a private GitHub source repository is authorized. No public website, App Store listing, TestFlight upload or financial agreement has been created. Signing, Apple membership, owner-approved production pricing, support/privacy URLs and App Review remain owner configuration after a proven native build.
