import SwiftUI
import StoreKit
import ImageIO

struct PoseLibraryView: View {
    let poses: [Pose]
    let favorites: Set<String>
    let select: (Pose) -> Void
    let save: (Pose) -> Void
    @State private var query = ""
    @State private var savedOnly = false
    @State private var scene: Scene?
    private var filtered: [Pose] {
        poses.filter { pose in
            (!savedOnly || favorites.contains(pose.id)) &&
            (scene == nil || pose.scene.contains(scene!)) &&
            (query.isEmpty || pose.name.localizedCaseInsensitiveContains(query))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                Eyebrow(text: "A LITTLE INSPIRATION. ALL YOU.")
                Text("Find your next pose.").font(.system(size: 29, weight: .medium, design: .rounded)).tracking(-1)
                HStack {
                    Toggle("Saved", isOn: $savedOnly).toggleStyle(.button)
                    Spacer()
                    Menu {
                        Button("All settings") { scene = nil }
                        ForEach(Scene.allCases) { value in Button(value.rawValue) { scene = value } }
                    } label: { Label(scene?.rawValue ?? "All settings", systemImage: "line.3.horizontal.decrease") }
                }.font(.caption)
                if filtered.isEmpty {
                    ContentUnavailableView("Your inspiration starts here", systemImage: "heart", description: Text("Save a pose with the heart, or try another search."))
                }
                ForEach(filtered) { pose in
                    PoseRow(pose: pose, selected: false, saved: favorites.contains(pose.id), select: { select(pose) }, save: { save(pose) })
                }
            }.padding(20)
        }.searchable(text: $query, prompt: "Find a pose")
            .background(Theme.background).foregroundStyle(Theme.ink)
    }
}

struct GalleryView: View {
    @Environment(PhotoLibrary.self) private var library
    let open: (Shot) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Eyebrow(text: "LITTLE MOMENTS. WORTH KEEPING.")
                Text("Your gallery.").font(.system(size: 30, weight: .medium, design: .rounded)).tracking(-1)
                Text("Captured by you. Kept on your iPhone.").font(.caption).foregroundStyle(Theme.muted)
                if library.shots.isEmpty {
                    ContentUnavailableView("Your first moment is waiting", systemImage: "photo.on.rectangle", description: Text("Take a photo in the camera studio. It will appear here without the pose guide."))
                        .padding(.top, 65)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 15) {
                    ForEach(library.shots) { shot in
                        Button { open(shot) } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                ShotImage(shot: shot, maxPixelSize: 480).aspectRatio(3.0 / 4, contentMode: .fit).clipped().clipShape(RoundedRectangle(cornerRadius: 12))
                                Text(shot.pose).font(.caption.weight(.medium))
                                Text(shot.date, style: .date).font(.caption2).foregroundStyle(Theme.muted)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(20)
        }.background(Theme.background).foregroundStyle(Theme.ink)
    }
}

struct ShotImage: View {
    let shot: Shot
    var maxPixelSize = 1600
    @Environment(PhotoLibrary.self) private var library
    @State private var image: UIImage?
    @State private var failed = false
    var body: some View {
        ZStack {
            Theme.pale
            if let image { Image(uiImage: image).resizable().scaledToFit() }
            else if failed { Image(systemName: "photo.badge.exclamationmark").foregroundStyle(Theme.muted) }
            else { ProgressView() }
        }
        .task(id: shot.id) {
            do {
                let url = try await library.storage.url(for: shot)
                let maxSize = maxPixelSize
                image = await Task.detached(priority: .utility) {
                    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                          let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                            kCGImageSourceCreateThumbnailFromImageAlways: true,
                            kCGImageSourceCreateThumbnailWithTransform: true,
                            kCGImageSourceThumbnailMaxPixelSize: maxSize,
                            kCGImageSourceShouldCacheImmediately: true
                          ] as CFDictionary) else { return nil as UIImage? }
                    return UIImage(cgImage: cgImage)
                }.value
                failed = image == nil
            } catch { failed = true }
        }.accessibilityLabel("\(shot.pose), captured \(shot.date.formatted(date: .abbreviated, time: .omitted))")
    }
}

struct ShotDetail: View {
    let shot: Shot
    @Environment(PhotoLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var url: URL?
    @State private var exporting = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Eyebrow(text: "A MOMENT WORTH KEEPING")
                    Text("That’s a keeper.").font(.system(size: 32, weight: .medium, design: .rounded))
                    ShotImage(shot: shot).aspectRatio(3.0 / 4, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 16))
                    HStack {
                        Button {
                            exporting = true
                            Task { await library.exportToPhotos(shot); exporting = false }
                        } label: { Label(exporting ? "Saving…" : "Save to Photos", systemImage: "square.and.arrow.down") }
                            .buttonStyle(.borderedProminent).tint(Theme.lime).foregroundStyle(Theme.ink).disabled(exporting)
                        Spacer()
                        if let url { ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") } }
                    }.font(.caption)
                    Text("Your original is in CamBud. Save a copy to Photos before removing the app.").font(.caption2).foregroundStyle(Theme.muted)
                }.padding(22)
            }.background(Theme.background)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
                .task { url = try? await library.storage.url(for: shot) }
                .alert("Your photos", isPresented: Binding(get: { library.message != nil }, set: { if !$0 { library.message = nil } })) {
                    Button("OK") { library.message = nil }
                } message: { Text(library.message ?? "") }
        }.foregroundStyle(Theme.ink)
    }
}

struct ProView: View {
    @Environment(PurchaseStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Image(systemName: "sparkles").font(.system(size: 32, weight: .light)).padding(22).background(Theme.lime, in: RoundedRectangle(cornerRadius: 22))
                    Eyebrow(text: "MORE MOMENTS, BEAUTIFULLY YOURS")
                    Text("Make room for\nsomething lovely.").font(.system(size: 36, weight: .regular, design: .serif)).tracking(-1)
                    Text(store.isPro ? "Studio is yours. Unlimited on-device photos." : "\(store.wallet.balance) photo credits ready for your next moment.")
                        .font(.subheadline).foregroundStyle(Theme.muted).accessibilityIdentifier("wallet-balance")
                    Text("Start with 10 welcome photos. One credit is used only after a photo saves to your CamBud gallery. Browsing, coaching, failed captures and exports cost no credits.").font(.caption).lineSpacing(4).foregroundStyle(Theme.muted)
                    if let message = store.wallet.message {
                        Label(message, systemImage: "exclamationmark.circle").font(.caption)
                        Button("Recover wallet") { store.wallet.load() }
                    }
                    if store.isPro {
                        Label("CamBud Studio unlocked", systemImage: "checkmark.seal.fill").font(.headline)
                    } else {
                        plan("50 moments", subtitle: "50 saved photos · all pose guides", id: "com.cambud.photos.50")
                        plan("200 moments", subtitle: "200 saved photos · all pose guides", id: "com.cambud.photos.200")
                        plan("CamBud Studio", subtitle: "Unlimited on-device photos · one-time purchase", id: PurchaseStore.productID)
                    }
                    if store.loading || store.busy { ProgressView() }
                    if store.products.isEmpty && !store.loading {
                        Text("App Store prices are unavailable. No purchase can be made until Apple returns a price.").font(.caption).foregroundStyle(Theme.muted)
                        Button("Reload prices") { Task { await store.load() } }
                    }
                    Button("Restore Studio purchase") { Task { await store.restore() } }.font(.caption).disabled(store.busy)
                    Text("Photo packs are consumables. Their balance stays on this iPhone and cannot be restored on another device. Studio is a restorable one-time purchase. Cloud AI is not included in these plans.").font(.caption2).lineSpacing(4).foregroundStyle(Theme.muted)
                    Text("Billed to your Apple Account at the price shown. No subscription. No payment occurs when a price is unavailable.").font(.caption2).foregroundStyle(Theme.muted)
                }.padding(26)
            }.background(Theme.background)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
                .task { if store.products.isEmpty { await store.load() } }
                .alert("Your purchase", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
                    Button("OK") { store.message = nil }
                } message: { Text(store.message ?? "") }
        }.foregroundStyle(Theme.ink)
    }
    private func plan(_ title: String, subtitle: String, id: String) -> some View {
        let product = store.products.first { $0.id == id }
        return Button { if let product { Task { await store.purchase(product) } } } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(title).font(.system(size: 23, weight: .regular, design: .serif))
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text(product?.displayPrice ?? "Unavailable").font(.subheadline.weight(.semibold))
            }.padding(20).background(id == PurchaseStore.productID ? Theme.lime : .white, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.ink.opacity(0.1)))
        }.buttonStyle(.plain).disabled(product == nil || store.busy || !store.wallet.ready).accessibilityIdentifier(id)
    }
}
struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(CloudCoach.self) private var cloud
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    Eyebrow(text: "YOUR POCKET-SIZED PHOTOGRAPHER")
                    Text("A good photo.\nWithout the guesswork.").font(.system(size: 32, weight: .medium, design: .rounded))
                    step("01", "Find your setting", "Enable your camera. CamBud checks your surroundings and lighting on your iPhone. You can choose a setting yourself if the suggestion feels off.")
                    step("02", "Make the pose your own", "Pick a pose, move and resize the silhouette, and step into the guide. Mirror it if that feels more natural. Adapt every movement to your comfort.")
                    step("03", "Keep the moment", "Set a timer and capture. Guides never appear in your photo. Save a copy to Photos or share it from your gallery.")
                    Label("Private by design", systemImage: "checkmark.shield").font(.headline)
                    if cloud.configured {
                        Toggle("Cloud pose suggestions", isOn: Binding(get: { cloud.enabled }, set: { cloud.enabled = $0; cloud.clear() }))
                        Text("Optional: send your scene category, chosen collection, mood and recent pose IDs to our private service and its AI providers. No photos, video or joint coordinates leave your phone. Turn off at any time. On-device coaching continues offline.").font(.caption).foregroundStyle(Theme.muted)
                    }
                    Text("No account, no advertising trackers, no photo uploads. Your photos are stored in CamBud on this iPhone and may be included in your normal device backup. Camera access stops when you leave the camera screen or background the app. Only photos you explicitly export are added to Photos.").font(.caption).lineSpacing(5).foregroundStyle(Theme.muted)
                    Text("Scene suggestions are an estimate, not a guarantee. The guide compares approximate joint positions for coaching. Women and Men are collections you choose; CamBud never infers your gender. References are AI-created and editorially curated, not a live popularity feed.").font(.caption).lineSpacing(5).foregroundStyle(Theme.muted)
                }.padding(25)
            }.background(Theme.background)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }.foregroundStyle(Theme.ink)
    }
    private func step(_ number: String, _ title: String, _ description: String) -> some View {
        HStack(alignment: .top, spacing: 17) {
            Text(number).font(.caption).foregroundStyle(Theme.muted).padding(.top, 3)
            VStack(alignment: .leading, spacing: 9) {
                Text(title).font(.headline)
                Text(description).font(.subheadline).lineSpacing(4).foregroundStyle(Theme.muted)
            }
        }
    }
}
