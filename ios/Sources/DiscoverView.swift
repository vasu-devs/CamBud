import SwiftUI

struct DiscoverView: View {
    let poses: [Pose]
    @Binding var collection: PoseCollection
    @Binding var mood: PoseMood
    @Binding var seatedOnly: Bool
    let favorites: Set<String>
    let select: (Pose) -> Void
    let save: (Pose) -> Void
    @State private var savedOnly = false
    @State private var query = ""
    @State private var detail: Pose?
    @State private var pendingSelection: Pose?
    private var filtered: [Pose] {
        poses.filter { (collection == .all || $0.collection == collection) && (!savedOnly || favorites.contains($0.id)) && (!seatedOnly || $0.seated) && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 25) {
                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "YOUR EVERYDAY, BEAUTIFULLY FRAMED")
                    Text("A little direction.\nA lot of you.").font(.system(size: 37, weight: .regular, design: .serif)).tracking(-1.2)
                    Text("Human poses. Your personality. Better photos.").font(.system(size: 12)).foregroundStyle(Theme.muted)
                }.padding(.top, 15)
                if let featured = filtered.first {
                    Button { detail = featured } label: {
                        ZStack(alignment: .bottomLeading) {
                            Color(hex: "DFE5D4")
                            PoseSilhouette(pose: featured).frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 100).padding(.top, 12)
                            LinearGradient(colors: [.clear, Theme.ink.opacity(0.8)], startPoint: .center, endPoint: .bottom)
                            VStack(alignment: .leading, spacing: 8) {
                                Text("THE SEPTEMBER EDIT").font(.system(size: 8, weight: .semibold)).tracking(1.8)
                                Text("Less posing.\nMore living.").font(.system(size: 29, weight: .regular, design: .serif))
                                HStack { Text("Explore the candid collection"); Image(systemName: "arrow.up.right") }.font(.system(size: 10)).padding(.top, 2)
                            }.foregroundStyle(.white).padding(23)
                        }.frame(height: 275).clipShape(RoundedRectangle(cornerRadius: 23))
                    }.buttonStyle(.plain).accessibilityIdentifier("featured-pose")
                }
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Find your kind of moment").font(.system(size: 22, weight: .regular, design: .serif))
                        Text("Choose your style. All collections are open to everyone.").font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Button { savedOnly.toggle() } label: { Image(systemName: savedOnly ? "heart.fill" : "heart").frame(width: 44, height: 44) }.accessibilityLabel(savedOnly ? "Show all poses" : "Show saved poses")
                }
                Picker("Pose collection", selection: $collection) {
                    ForEach(PoseCollection.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).accessibilityIdentifier("pose-collection")
                HStack {
                    Menu { ForEach(PoseMood.allCases) { value in Button(value.rawValue) { mood = value } } } label: { Label(mood.rawValue, systemImage: "slider.horizontal.3") }
                    Spacer()
                    Toggle("Seated poses", isOn: $seatedOnly).toggleStyle(.button)
                }.font(.caption).foregroundStyle(Theme.muted)
                if filtered.isEmpty { ContentUnavailableView.search(text: query) }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 13), GridItem(.flexible(), spacing: 13)], spacing: 23) {
                    ForEach(filtered) { pose in
                        VStack(alignment: .leading, spacing: 8) {
                            ZStack(alignment: .topTrailing) {
                                Button { detail = pose } label: {
                                    PoseSilhouette(pose: pose).frame(maxWidth: .infinity).frame(height: 210)
                                        .background(Color(hex: pose.color), in: RoundedRectangle(cornerRadius: 16))
                                }.buttonStyle(.plain).accessibilityLabel("View \(pose.name)")
                                Button { save(pose) } label: {
                                    Image(systemName: favorites.contains(pose.id) ? "heart.fill" : "heart")
                                        .font(.system(size: 13)).frame(width: 44, height: 44).background(.white.opacity(0.55), in: Circle())
                                }.padding(5).accessibilityLabel("Save \(pose.name)")
                            }
                            Text(pose.mood.uppercased()).font(.system(size: 7, weight: .semibold)).tracking(1.3).foregroundStyle(Theme.muted)
                            Text(pose.name).font(.system(size: 16, weight: .regular, design: .serif))
                            Text(pose.tag).font(.system(size: 9)).foregroundStyle(Theme.muted)
                        }
                    }
                }
                Label("Inspired by current editorial photography. Curated September 2026.", systemImage: "sparkles").font(.system(size: 9)).foregroundStyle(Theme.muted).lineSpacing(3)
            }.padding(20)
        }.background(Theme.background).foregroundStyle(Theme.ink)
            .searchable(text: $query, prompt: "Find a pose")
            .sheet(item: $detail, onDismiss: {
                if let pose = pendingSelection { pendingSelection = nil; select(pose) }
            }) { pose in
                PoseDetailView(pose: pose) { pendingSelection = pose; detail = nil }
            }
    }
}

struct PoseDetailView: View {
    let pose: Pose
    let select: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    PoseSilhouette(pose: pose).frame(maxWidth: .infinity).frame(height: 360)
                        .background(Color(hex: pose.color), in: RoundedRectangle(cornerRadius: 23))
                    Eyebrow(text: "\(pose.collection.rawValue.uppercased()) · \(pose.mood.uppercased())")
                    Text(pose.name).font(.system(size: 34, weight: .regular, design: .serif))
                    Text(pose.subtitle).font(.subheadline).foregroundStyle(Theme.muted)
                    Label(pose.tip, systemImage: "figure.stand").font(.subheadline).lineSpacing(5)
                    HStack { ForEach(pose.scene) { Text($0.rawValue).font(.system(size: 9)).padding(8).background(Theme.pale, in: Capsule()) } }
                    Button { select() } label: {
                        HStack { Spacer(); Text("Use this pose"); Image(systemName: "arrow.right"); Spacer() }.padding(15)
                    }.background(Theme.lime, in: Capsule()).accessibilityIdentifier("use-pose")
                    Text("Pose reference created with AI. Follow the gesture, not someone else’s body shape.").font(.caption2).foregroundStyle(Theme.muted)
                }.padding(23)
            }.background(Theme.background).foregroundStyle(Theme.ink)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }
}
