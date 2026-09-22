import SwiftUI

enum AppTab { case camera, gallery }
enum AppSheet: String, Identifiable { case pro, help; var id: String { rawValue } }

struct ContentView: View {
    @Environment(PurchaseStore.self) private var store
    @Environment(PhotoLibrary.self) private var library
    @Environment(CloudCoach.self) private var cloud
    @Environment(\.scenePhase) private var scenePhase
    @State private var camera = CameraModel()
    @State private var coach: CompositionCoach
    @State private var tab = AppTab.camera
    @State private var sheet: AppSheet?
    @State private var shot: Shot?
    @State private var processing = false
    @State private var capturePose = ""
    @State private var captureScene = ""
    @State private var debitCapture = true
    init(catalog: CompositionCatalog) { _coach = State(initialValue: CompositionCoach(catalog: catalog)) }
    private var mayRunCamera: Bool { tab == .camera && scenePhase == .active && sheet == nil && shot == nil }
    private var frozen: Bool { camera.countdown > 0 || camera.capturing || processing }
    private var decisionContext: DecisionContext { DecisionContext(scene: coach.scene?.rawValue ?? "Unknown", peopleCount: max(1, min(6, coach.detectedPeople)), recent: []) }
    private var decisionKey: String { "\(decisionContext)|\(cloud.enabled)|\(mayRunCamera)|\(frozen)" }

    var body: some View {
        TabView(selection: $tab) {
            CameraScreen(camera: camera, coach: coach, processing: processing, capture: capture,
                         openPlans: { sheet = .pro }, openHelp: { sheet = .help })
                .tabItem { Label("Camera", systemImage: "camera.aperture") }.tag(AppTab.camera)
            NavigationStack {
                GalleryView { shot = $0 }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) { Text("cambud").font(.title2.weight(.semibold)) }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button { sheet = .pro } label: { Label(store.isPro ? "Studio" : "\(store.wallet.balance) credits", systemImage: "sparkles") }.accessibilityIdentifier("credit-wallet")
                        }
                    }
            }.tabItem { Label("My moments", systemImage: "square.stack") }.tag(AppTab.gallery)
        }
        .toolbarBackground(tab == .camera ? Color(hex: "141A17") : Theme.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .tint(tab == .camera ? Theme.lime : Theme.ink)
        .task(id: mayRunCamera) {
            if mayRunCamera { await camera.start() } else { camera.stop(); coach.reset() }
        }
        .task(id: decisionKey) {
            cloud.clear()
            guard mayRunCamera, !frozen, cloud.enabled, coach.detectedPeople > 0, coach.detectedPeople <= 6 else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            let context = decisionContext
            await cloud.suggest(context, candidates: coach.catalog.plans(people: context.peopleCount, scene: coach.scene))
            guard !Task.isCancelled, !frozen, decisionContext == context, let suggestion = cloud.suggestion else { return }
            coach.applySuggestion(suggestion.planId)
        }
        .sheet(item: $sheet) { destination in
            switch destination { case .pro: ProView(); case .help: HelpView() }
        }
        .sheet(item: $shot) { ShotDetail(shot: $0) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.wallet.load(); Task { await store.refreshEntitlements() } }
        }
        .onChange(of: camera.running) { _, running in if !running { coach.reset() } }
        // Repeated equal readings still count toward stabilization and person loss.
        .onChange(of: camera.bodySequence) { _, _ in coach.update(body: camera.body, front: camera.front, frozen: frozen) }
        .onChange(of: camera.readingSequence) { _, _ in coach.updateScene(camera.reading.scene, frozen: frozen) }
        .onChange(of: frozen) { _, held in
            if !held { coach.update(body: camera.body, front: camera.front, frozen: false) }
        }
        .onChange(of: camera.captureData) { _, data in if let data, !processing { persistCapture(data) } }
        .alert("Camera", isPresented: Binding(get: { camera.message != nil }, set: { if !$0 { camera.message = nil } })) {
            if camera.needsSettings { Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } } }
            Button("OK", role: .cancel) { camera.message = nil }
        } message: { Text(camera.message ?? "") }
        .alert("Your photos", isPresented: Binding(get: { library.message != nil && shot == nil }, set: { if !$0 { library.message = nil } })) {
            if camera.captureData != nil { Button("Retry saving") { if let data = camera.captureData { persistCapture(data) } } }
            Button("OK", role: .cancel) { library.message = nil }
        } message: { Text(library.message ?? "") }
    }
    private func capture(_ seconds: Int) {
        guard !processing, !camera.capturing, camera.countdown == 0 else { return }
        guard library.loaded else { library.message = "Your gallery is still opening. Try again in a moment."; return }
        if let data = camera.captureData { persistCapture(data); return }
        do { try store.wallet.reconcile(library.shots) }
        catch { store.wallet.message = error.localizedDescription; sheet = .pro; return }
        guard store.canCapture else { sheet = .pro; return }
        capturePose = coach.plan.name; captureScene = coach.scene?.rawValue ?? "Auto scene"; debitCapture = !store.isPro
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
                shot = saved; camera.captureData = nil
            }
            processing = false
        }
    }
}
struct Eyebrow: View {
    let text: String
    var body: some View { Text(text).font(.system(size: 9, weight: .semibold)).tracking(1.8).foregroundStyle(Theme.muted) }
}
