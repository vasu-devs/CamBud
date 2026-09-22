import SwiftUI

struct CameraScreen: View {
    @Bindable var camera: CameraModel
    let poses: [RankedPose]
    let selected: Pose
    let scene: Scene
    @Binding var manualScene: Scene?
    let processing: Bool
    let select: (Pose) -> Void
    let capture: (Int) -> Void
    let openPlans: () -> Void
    @Environment(PurchaseStore.self) private var store
    @Environment(PoseReferenceStore.self) private var references
    @State private var grid = false
    @State private var guide = true
    @State private var ghost = true
    @State private var mirrored = false
    @State private var guideSize = 1.0
    @State private var opacity = 0.38
    @State private var timer = 3
    @State private var controls = false
    @State private var offset = CGSize.zero
    @State private var dragStart = CGSize.zero
    @State private var stableFeedback = PoseFeedback.waiting
    @State private var lastHaptic = Date.distantPast

    var body: some View {
        GeometryReader { geometry in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    topBar.padding(.horizontal, 20).padding(.vertical, 12)
                    viewfinder
                        .frame(width: geometry.size.width - 20, height: (geometry.size.width - 20) * 4 / 3)
                        .padding(.horizontal, 10)
                    guidance.padding(.horizontal, 23).padding(.top, 17)
                    captureBar.padding(.vertical, 17)
                    poseStrip.padding(.bottom, 16)
                }
            }.background(Color(hex: "141A17"))
        }
        .foregroundStyle(.white)
        .sheet(isPresented: $controls) { adjustments }
        .onChange(of: controls) { _, shown in if shown { camera.cancelCountdown() } }
        .onChange(of: camera.body) { _, body in
            stableFeedback = PoseMatcher.evaluate(body: body, pose: selected, mirrored: mirrored, reference: references.targets[selected.id])
            if stableFeedback.aligned, Date().timeIntervalSince(lastHaptic) > 8 {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                lastHaptic = Date()
            }
        }
        .onChange(of: selected.id) { _, _ in offset = .zero; dragStart = .zero; stableFeedback = .waiting }
    }
    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("CAMBUD STUDIO").font(.system(size: 10, weight: .semibold)).tracking(2)
                Text(camera.running ? "Your moment is happening." : "Find your light. Make a moment.")
                    .font(.system(size: 10)).foregroundStyle(.white.opacity(0.45))
            }
            Spacer()
            Button(action: openPlans) {
                Label(store.isPro ? "Unlimited" : "\(store.wallet.balance)", systemImage: "sparkles")
                    .font(.caption.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 9)
                    .background(.white.opacity(0.08), in: Capsule()).foregroundStyle(Theme.lime)
            }.accessibilityLabel("Photo credit balance")
        }
    }
    private var viewfinder: some View {
        GeometryReader { geometry in
            ZStack {
                RadialGradient(colors: [Color(hex: "526048"), Color(hex: "273126")], center: .center, startRadius: 10, endRadius: 420)
                // Keep the preview layer attached throughout session startup.
                CameraPreview(session: camera.engine.session, front: camera.front).opacity(camera.running ? 1 : 0)
                if !camera.running {
                    PoseSilhouette(pose: selected).padding(.top, 30).padding(.bottom, 12).opacity(0.95)
                }
                if grid { CompositionGrid().allowsHitTesting(false) }
                if guide && camera.running {
                    HumanPoseGuide(pose: selected, outline: ghost)
                        .frame(width: geometry.size.width * 0.9, height: geometry.size.height * 0.9)
                        .scaleEffect(x: mirrored != camera.front ? -guideSize : guideSize, y: guideSize)
                        .opacity(opacity).offset(offset)
                        .gesture(DragGesture().onChanged { value in
                            offset = CGSize(width: min(geometry.size.width * 0.3, max(-geometry.size.width * 0.3, dragStart.width + value.translation.width)),
                                            height: min(geometry.size.height * 0.2, max(-geometry.size.height * 0.2, dragStart.height + value.translation.height)))
                        }.onEnded { _ in dragStart = offset })
                }
                VStack {
                    HStack {
                        Menu {
                            Button("Auto-detect scene") { manualScene = nil }
                            ForEach(Scene.allCases) { value in Button(value.rawValue) { manualScene = value } }
                        } label: {
                            Label(manualScene != nil ? scene.rawValue : camera.reading.scene != nil ? "Auto · \(scene.rawValue)" : "Choose scene", systemImage: scene.symbol)
                                .font(.system(size: 10, weight: .medium)).padding(10).background(.black.opacity(0.28), in: Capsule())
                        }.accessibilityIdentifier("scene-selector")
                        Spacer()
                        Button { controls = true } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44).background(.black.opacity(0.25), in: Circle()) }.accessibilityLabel("Guide controls")
                    }
                    Spacer()
                    if !camera.running {
                        Button { Task { await camera.start() } } label: {
                            Label(camera.starting ? "Opening camera…" : "Enable camera", systemImage: "camera")
                                .font(.subheadline.weight(.semibold)).padding(.horizontal, 22).padding(.vertical, 14)
                                .background(Theme.lime, in: Capsule()).foregroundStyle(Theme.ink)
                        }.disabled(camera.starting).accessibilityIdentifier("enable-camera")
                        Text("POSE PREVIEW · YOUR CAMERA IS OFF").font(.system(size: 7, weight: .medium)).tracking(1.1).padding(.top, 5)
                    }
                    HStack {
                        Label(camera.running ? "ON-DEVICE COACH" : "\(selected.collection.rawValue.uppercased()) COLLECTION", systemImage: camera.running ? "viewfinder" : "sparkles")
                            .font(.system(size: 8, weight: .semibold)).tracking(1)
                        Spacer()
                        Button { guide.toggle() } label: { Image(systemName: guide ? "person.crop.rectangle" : "person.crop.rectangle.badge.xmark").frame(width: 44, height: 44) }.accessibilityLabel("Toggle human pose guide")
                    }.padding(.top, 13)
                }.padding(15)
                if camera.countdown > 0 {
                    Text("\(camera.countdown)").font(.system(size: 98, weight: .light, design: .rounded))
                        .shadow(radius: 20).accessibilityLabel("Capturing in \(camera.countdown) seconds")
                }
                if camera.capturing || processing { ProgressView().tint(.white).scaleEffect(1.5) }
            }.clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
        }
    }
    private var guidance: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Circle().fill(stableFeedback.aligned ? Theme.lime : .white.opacity(0.35)).frame(width: 5, height: 5)
                Text(camera.running ? stableFeedback.title : selected.name).font(.system(size: 17, weight: .medium, design: .rounded))
                Spacer()
                if camera.running { Text("LIVE").font(.system(size: 8, weight: .semibold)).tracking(1.5).foregroundStyle(Theme.lime) }
            }
            Text(camera.running ? stableFeedback.detail : selected.tip).font(.system(size: 11)).lineSpacing(3)
                .foregroundStyle(.white.opacity(0.55)).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
            if camera.running {
                ProgressView(value: stableFeedback.progress).tint(Theme.lime).padding(.top, 5)
                    .accessibilityLabel("Approximate guide alignment")
                Text(camera.reading.light).font(.system(size: 9)).foregroundStyle(.white.opacity(0.4))
            }
        }.animation(.easeOut(duration: 0.25), value: stableFeedback)
    }
    private var captureBar: some View {
        HStack(spacing: 46) {
            Button { timer = timer == 0 ? 3 : timer == 3 ? 10 : 0 } label: {
                VStack(spacing: 7) { Image(systemName: "timer").font(.title3); Text(timer == 0 ? "Off" : "\(timer)s").font(.system(size: 9)) }
                    .frame(width: 48, height: 50)
            }.accessibilityLabel("Timer \(timer) seconds")
            Button { capture(timer) } label: {
                Circle().fill(Theme.lime).frame(width: 64, height: 64).padding(5).overlay(Circle().stroke(.white.opacity(0.65), lineWidth: 1.5))
            }.disabled(!camera.running || camera.countdown > 0 || camera.capturing || processing)
                .accessibilityLabel("Take photo").accessibilityIdentifier("capture-photo")
            Button { Task { await camera.flip() } } label: {
                VStack(spacing: 7) { Image(systemName: "arrow.triangle.2.circlepath.camera").font(.title3); Text("Flip").font(.system(size: 9)) }
                    .frame(width: 48, height: 50)
            }.disabled(!camera.running || camera.capturing).accessibilityLabel("Switch camera")
        }.foregroundStyle(.white.opacity(0.7)).frame(maxWidth: .infinity)
    }
    private var poseStrip: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("FOR THIS MOMENT").font(.system(size: 8, weight: .semibold)).tracking(1.5).foregroundStyle(.white.opacity(0.45))
                Spacer()
                Text("\(poses.count) ideas").font(.system(size: 9)).foregroundStyle(.white.opacity(0.4))
            }.padding(.horizontal, 23)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 11) {
                    ForEach(poses) { candidate in
                        Button { select(candidate.pose) } label: {
                            VStack(spacing: 7) {
                                PoseSilhouette(pose: candidate.pose).frame(width: 74, height: 94)
                                    .background(Color(hex: candidate.pose.color), in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected.id == candidate.id ? Theme.lime : .clear, lineWidth: 2))
                                Text(candidate.pose.name).font(.system(size: 8)).lineLimit(1).frame(width: 82)
                            }
                        }.buttonStyle(.plain).accessibilityLabel("Select \(candidate.pose.name)")
                    }
                }.padding(.horizontal, 23)
            }
        }
    }
    private var adjustments: some View {
        NavigationStack {
            Form {
                Section("Your guide") {
                    Toggle("Show human guide", isOn: $guide)
                    Toggle("Silhouette mode", isOn: $ghost)
                    Toggle("Mirror pose", isOn: $mirrored)
                    Toggle("Composition grid", isOn: $grid)
                    VStack(alignment: .leading) { Text("Visibility"); Slider(value: $opacity, in: 0.15...0.75) }
                    VStack(alignment: .leading) { Text("Size"); Slider(value: $guideSize, in: 0.65...1.2) }
                    Button("Reset guide") { guideSize = 1; opacity = 0.38; offset = .zero; dragStart = .zero; mirrored = false }
                }
                Section { Text("Drag the guide to frame yourself. The live coach compares joint positions, never attractiveness or body shape. Adapt every pose to your comfort.").font(.caption).foregroundStyle(.secondary) }
                if camera.running { Button("Turn camera off", role: .destructive) { camera.stop(); controls = false } }
            }.navigationTitle("Make it yours").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { controls = false } } }
        }.presentationDetents([.medium, .large]).tint(Theme.ink)
    }
}
