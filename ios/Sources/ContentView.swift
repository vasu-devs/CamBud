import SwiftUI

enum AppTab { case discover, camera, gallery }
enum AppSheet: String, Identifiable { case pro, help; var id: String { rawValue } }

struct ContentView: View {
    let poses: [Pose]
    @Environment(PurchaseStore.self) private var store
    @Environment(PhotoLibrary.self) private var library
    @Environment(CloudCoach.self) private var cloud
    @Environment(\.scenePhase) private var scenePhase
    @State private var camera = CameraModel()
    @State private var tab = AppTab.discover
    @State private var selected: Pose
    @State private var manualScene: Scene?
    @State private var collection = PoseCollection.all
    @State private var mood = PoseMood.effortless
    @State private var seatedOnly = false
    @State private var sheet: AppSheet?
    @State private var shot: Shot?
    @State private var capturePose = ""
    @State private var captureScene = ""
    @State private var debitCapture = true
    @State private var processing = false
    @State private var recent: [String] = []
    @AppStorage("savedPoseIDs") private var savedIDs = ""

    init(poses: [Pose]) { self.poses = poses; _selected = State(initialValue: poses[0]) }
    private var scene: Scene { manualScene ?? camera.reading.scene ?? .outdoors }
    private var favorites: Set<String> { Set(savedIDs.split(separator: ",").map(String.init)) }
    private var localRanked: [RankedPose] { PoseRanker.rank(poses, scene: scene, collection: collection, mood: mood, seatedOnly: seatedOnly, recent: recent) }
    private var decisionContext: DecisionContext { DecisionContext(scene: scene.rawValue, collection: collection.rawValue, mood: mood.rawValue, seatedOnly: seatedOnly, recent: recent) }
    private var decisionKey: String { "\(scene.rawValue)|\(collection.rawValue)|\(mood.rawValue)|\(seatedOnly)|\(recent)|\(cloud.enabled)|\(tab)|\(scenePhase)" }
    private var ranked: [RankedPose] {
        let local = localRanked
        guard cloud.enabled, cloud.context == decisionContext, let id = cloud.suggestion?.poseId, let match = local.first(where: { $0.id == id }) else { return local }
        return [match] + local.filter { $0.id != id }
    }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                DiscoverView(poses: poses, collection: $collection, mood: $mood, seatedOnly: $seatedOnly,
                             favorites: favorites, select: select, save: toggleFavorite)
                    .toolbar { toolbar }
            }.tabItem { Label("Discover", systemImage: "sparkles") }.tag(AppTab.discover)
            CameraScreen(camera: camera, poses: ranked, selected: selected, scene: scene, manualScene: $manualScene,
                         processing: processing, select: select, capture: capture, openPlans: { sheet = .pro })
                .tabItem { Label("Camera", systemImage: "camera.aperture") }.tag(AppTab.camera)
            NavigationStack { GalleryView { shot = $0 }.toolbar { toolbar } }
                .tabItem { Label("My moments", systemImage: "square.stack") }.tag(AppTab.gallery)
        }
        .toolbarBackground(tab == .camera ? Color(hex: "141A17") : Theme.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .tint(tab == .camera ? Theme.lime : Theme.ink)
        .task(id: decisionKey) {
            cloud.clear()
            guard cloud.enabled, tab == .camera, scenePhase == .active else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            await cloud.suggest(decisionContext, candidates: localRanked.map(\.pose))
        }
        .sheet(item: $sheet) { destination in
            switch destination { case .pro: ProView(); case .help: HelpView() }
        }
        .sheet(item: $shot) { ShotDetail(shot: $0) }
        .onChange(of: tab) { _, value in if value != .camera { camera.stop() } }
        .onChange(of: scenePhase) { _, value in
            if value != .active { camera.stop() }
            else { store.wallet.load(); Task { await store.refreshEntitlements() } }
        }
        .onChange(of: sheet) { _, value in if value != nil { camera.cancelCountdown() } }
        .onChange(of: shot) { _, value in if value != nil { camera.stop() } }
        .onChange(of: manualScene) { _, _ in camera.cancelCountdown() }
        .onChange(of: collection) { _, _ in
            camera.cancelCountdown()
            if let pose = ranked.first(where: { !$0.pose.premium || store.hasPoseAccess })?.pose { selected = pose }
        }
        .onChange(of: store.hasPoseAccess) { _, access in
            if !access && selected.premium, let free = poses.first(where: { !$0.premium }) { selected = free }
        }
        .onChange(of: camera.captureData) { _, data in
            guard let data, !processing else { return }
            persistCapture(data)
        }
        .alert("Camera", isPresented: Binding(get: { camera.message != nil }, set: { if !$0 { camera.message = nil } })) {
            if camera.needsSettings { Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } } }
            Button("OK", role: .cancel) { camera.message = nil }
        } message: { Text(camera.message ?? "") }
        .alert("Your photos", isPresented: Binding(get: { library.message != nil && shot == nil }, set: { if !$0 { library.message = nil } })) {
            if camera.captureData != nil { Button("Retry saving") { if let data = camera.captureData { persistCapture(data) } } }
            Button("OK", role: .cancel) { library.message = nil }
        } message: { Text(library.message ?? "") }
    }
    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            HStack(spacing: 6) {
                Image(systemName: "camera.aperture").foregroundStyle(Theme.ink).padding(7).background(Theme.lime, in: RoundedRectangle(cornerRadius: 10))
                Text("cambud").font(.system(size: 25, weight: .semibold, design: .rounded)).tracking(-1)
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { sheet = .pro } label: {
                Label(store.isPro ? "Studio" : "\(store.wallet.balance) credits", systemImage: "sparkles")
                    .font(.caption.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 9).background(Theme.lime, in: Capsule())
            }.accessibilityIdentifier("credit-wallet")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { sheet = .help } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("How CamBud works")
        }
    }
    private func capture(_ seconds: Int) {
        guard !processing, !camera.capturing, camera.countdown == 0 else { return }
        guard library.loaded else { library.message = "Your gallery is still opening. Try again in a moment."; return }
        if let data = camera.captureData { persistCapture(data); return }
        guard !selected.premium || store.hasPoseAccess else { sheet = .pro; return }
        do { try store.wallet.reconcile(library.shots) }
        catch { store.wallet.message = error.localizedDescription; sheet = .pro; return }
        guard store.canCapture else { sheet = .pro; return }
        capturePose = selected.name; captureScene = scene.rawValue; debitCapture = !store.isPro
        camera.capture(after: seconds)
    }
    private func persistCapture(_ data: Data) {
        guard !processing else { return }
        processing = true
        Task {
            if let saved = await library.save(data, pose: capturePose, scene: captureScene, creditCharged: debitCapture) {
                if debitCapture {
                    do { try store.wallet.charge(shot: saved.id) }
                    catch { store.wallet.message = "Photo saved. Open your wallet to recover before your next capture." }
                }
                shot = saved
                camera.captureData = nil
            }
            processing = false
        }
    }
    private func select(_ pose: Pose) {
        guard !pose.premium || store.hasPoseAccess else { sheet = .pro; return }
        guard !camera.capturing && !processing else { return }
        camera.cancelCountdown(); selected = pose; tab = .camera
        recent = Array(([pose.id] + recent.filter { $0 != pose.id }).prefix(3))
    }
    private func toggleFavorite(_ pose: Pose) {
        var ids = favorites
        if ids.contains(pose.id) { ids.remove(pose.id) } else { ids.insert(pose.id) }
        savedIDs = ids.sorted().joined(separator: ",")
    }
}

struct Eyebrow: View {
    let text: String
    var body: some View { Text(text).font(.system(size: 9, weight: .semibold)).tracking(1.8).foregroundStyle(Theme.muted) }
}

struct PoseRow: View {
    let pose: Pose
    let selected: Bool
    let saved: Bool
    let select: () -> Void
    let save: () -> Void
    var body: some View {
        HStack(spacing: 13) {
            Button(action: select) {
                HStack(spacing: 14) {
                    PoseSilhouette(pose: pose).frame(width: 79, height: 100).background(Color(hex: pose.color), in: RoundedRectangle(cornerRadius: 9))
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pose.mood.uppercased()).font(.system(size: 8, weight: .medium)).foregroundStyle(Theme.muted)
                        Text(pose.name).font(.subheadline.weight(.medium))
                        Text(selected ? "Guide selected ✓" : "Try this pose →").font(.caption2).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button(action: save) { Image(systemName: saved ? "heart.fill" : "heart").frame(width: 44, height: 44).foregroundStyle(Theme.muted) }.accessibilityLabel("Save \(pose.name)")
        }.padding(9).background(selected ? Theme.pale : .white, in: RoundedRectangle(cornerRadius: 12))
    }
}
