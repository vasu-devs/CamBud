import SwiftUI

struct CameraScreen: View {
    @Bindable var camera: CameraModel
    @Bindable var coach: CompositionCoach
    let processing: Bool
    let capture: (Int) -> Void
    let openPlans: () -> Void
    let openHelp: () -> Void
    @Environment(PurchaseStore.self) private var store
    @State private var shadows = true
    @State private var grid = false
    @State private var opacity = 0.32
    @State private var timer = 3
    @State private var controls = false
    private var frozen: Bool { camera.countdown > 0 || camera.capturing || processing }

    var body: some View {
        GeometryReader { geometry in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    HStack {
                        HStack(spacing: 8) { Image(systemName: "camera.aperture").foregroundStyle(Theme.lime); Text("cambud").font(.system(size: 25, weight: .semibold, design: .rounded)) }
                        Spacer()
                        Button(action: openPlans) { Label(store.isPro ? "Studio" : "\(store.wallet.balance)", systemImage: "sparkles").font(.caption).padding(12).background(.white.opacity(0.08), in: Capsule()) }.accessibilityIdentifier("credit-wallet")
                        Button(action: openHelp) { Image(systemName: "questionmark.circle").frame(width: 44, height: 44) }.accessibilityLabel("How automatic guidance works")
                    }.padding(.horizontal, 20).padding(.top, 12)
                    viewfinder.frame(width: finderWidth(geometry.size), height: finderWidth(geometry.size) * 4 / 3)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Circle().fill(coach.feedback.aligned ? Theme.lime : .white.opacity(0.4)).frame(width: 6, height: 6)
                            Text(camera.running ? coach.feedback.title : "Your camera. A little direction.").font(.headline)
                            Spacer()
                        }
                        Text(camera.running ? coach.feedback.detail : "Point at your scene. CamBud finds the people and places a shadow for each person.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.65)).fixedSize(horizontal: false, vertical: true)
                        if camera.running { ProgressView(value: coach.feedback.progress).tint(Theme.lime).accessibilityLabel("Approximate group alignment") }
                    }.padding(.horizontal, 24)
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("AUTO COMPOSITION").font(.system(size: 8, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.lime)
                            Text(coach.plan.name).font(.subheadline)
                        }
                        Spacer()
                        Button { coach.anotherIdea() } label: { Label("Another idea", systemImage: "arrow.clockwise").font(.caption).padding(12).background(.white.opacity(0.07), in: Capsule()) }.disabled(frozen)
                    }.padding(20).background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18)).padding(.horizontal, 20).padding(.bottom, 20)
                }
            }.safeAreaInset(edge: .bottom, spacing: 0) { captureDock }
                .background(Color(hex: "141A17"))
        }.foregroundStyle(.white)
            .sheet(isPresented: $controls) { adjustments }
            .onChange(of: controls) { _, shown in if shown { camera.cancelCountdown() } }
    }
    private func finderWidth(_ size: CGSize) -> CGFloat {
        min(size.width - 20, max(200, (size.height - 290) * 0.75))
    }
    // Keep capture reachable while guidance scrolls, including large text sizes.
    private var captureDock: some View {
        VStack(spacing: 8) {
            HStack(spacing: 44) {
                Button { timer = timer == 0 ? 3 : timer == 3 ? 10 : 0 } label: {
                    VStack(spacing: 6) { Image(systemName: "timer").font(.title3); Text(timer == 0 ? "Off" : "\(timer)s").font(.caption2) }.frame(width: 48, height: 52)
                }.disabled(frozen).accessibilityLabel("Timer \(timer) seconds")
                Button { capture(timer) } label: {
                    Circle().fill(Theme.lime).frame(width: 64, height: 64).padding(5).overlay(Circle().stroke(.white.opacity(0.65), lineWidth: 1.5))
                }.disabled(!camera.running || frozen).accessibilityLabel("Take clean portrait photo").accessibilityIdentifier("capture-photo")
                Button { Task { await camera.flip() } } label: {
                    VStack(spacing: 6) { Image(systemName: "arrow.triangle.2.circlepath.camera").font(.title3); Text("Flip").font(.caption2) }.frame(width: 48, height: 52)
                }.disabled(!camera.running || frozen).accessibilityLabel("Switch camera")
            }
            Text("3:4 PORTRAIT  ·  SHADOWS NEVER SAVE").font(.system(size: 9, weight: .medium)).tracking(1.6).foregroundStyle(.white.opacity(0.4))
        }.frame(maxWidth: .infinity).padding(.top, 12).padding(.bottom, 10)
            .background(Color(hex: "141A17"))
    }
    private var viewfinder: some View {
        ZStack {
            Color(hex: "232D25")
            CameraPreview(session: camera.engine.session, front: camera.front).opacity(camera.running ? 1 : 0)
            if grid && camera.running && !camera.capturing && !processing { CompositionGrid() }
            if shadows && camera.running && !camera.capturing && !processing && coach.detectedPeople <= 6 {
                ShadowOverlay(plan: coach.plan, catalog: coach.catalog, opacity: opacity)
                    .animation(.easeInOut(duration: 0.4), value: coach.plan.id)
            }
            if !camera.running {
                VStack(spacing: 12) {
                    Image(systemName: "viewfinder").font(.system(size: 32, weight: .ultraLight)).foregroundStyle(Theme.lime)
                    Text(camera.starting ? "Opening your camera…" : "Your scene goes here").font(.title3)
                    Text("Automatic shadows for one, two, three—or more.").font(.caption).foregroundStyle(.white.opacity(0.55)).multilineTextAlignment(.center)
                    if !camera.starting {
                        Button { Task { await camera.start() } } label: { Label("Enable camera", systemImage: "camera").padding(14).background(Theme.lime, in: Capsule()).foregroundStyle(Theme.ink) }.accessibilityIdentifier("enable-camera")
                    }
                    Text("CAMERA OFF").font(.system(size: 8)).tracking(2).foregroundStyle(.white.opacity(0.4))
                }.padding(20)
            }
            VStack {
                HStack {
                    Label(coach.scene?.rawValue ?? "Reading scene", systemImage: coach.scene?.symbol ?? "viewfinder").font(.caption).padding(10).background(.black.opacity(0.3), in: Capsule())
                    Spacer()
                    Button { controls = true } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44).background(.black.opacity(0.3), in: Circle()) }.accessibilityLabel("Guide controls")
                }
                Spacer()
                if camera.running {
                    HStack {
                        Label(coach.countLabel, systemImage: "person.2").font(.caption).accessibilityIdentifier("detected-people")
                        Spacer()
                        Text(camera.reading.light.components(separatedBy: " · ").first ?? "").font(.caption2)
                    }.padding(10).background(.black.opacity(0.35), in: Capsule())
                }
            }.padding(14)
            if camera.countdown > 0 { Text("\(camera.countdown)").font(.system(size: 96, weight: .light)).shadow(radius: 18) }
            if camera.capturing || processing { ProgressView().tint(.white).scaleEffect(1.4) }
        }.clipShape(RoundedRectangle(cornerRadius: 24))
    }
    private var adjustments: some View {
        NavigationStack {
            Form {
                Section("Preview only") {
                    Toggle("Show pose shadows", isOn: $shadows)
                    Toggle("Composition grid", isOn: $grid)
                    VStack(alignment: .leading) { Text("Shadow visibility"); Slider(value: $opacity, in: 0.12...0.6) }
                }
                Section { Text("CamBud reads the scene and counts visible people on your iPhone. Numbered shadows suggest where to stand. Position estimates are approximate; adapt each pose comfortably. Shadows and markers are never drawn into the saved photo.").font(.subheadline) }
                Section { Text("If someone is missed, bring their shoulders and limbs into view. Arrangements settle briefly before changing, and stay fixed during the timer.").font(.subheadline) }
            }.navigationTitle("Your camera guide").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { controls = false } } }
        }.presentationDetents([.medium, .large]).tint(Theme.ink)
    }
}
