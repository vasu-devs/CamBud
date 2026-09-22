import SwiftUI

@main
struct CamBudApp: App {
    @State private var store = PurchaseStore()
    @State private var library = PhotoLibrary()
    @State private var cloud = CloudCoach()
    private let catalog = Result { try CompositionCatalog.load() }

    var body: some SwiftUI.Scene {
        WindowGroup {
            Group {
                switch catalog {
                case .success(let catalog): ContentView(catalog: catalog)
                case .failure:
                    ContentUnavailableView("Pose collection unavailable", systemImage: "exclamationmark.triangle", description: Text("Please reinstall CamBud or contact support. Your existing photos have not been deleted."))
                }
            }
            .environment(store)
            .environment(library)
            .environment(cloud)
            .environment(store.wallet)
            .tint(Theme.ink)
            .preferredColorScheme(.light)
            .task {
                await library.load()
                do { try store.wallet.reconcile(library.shots) } catch { store.wallet.message = error.localizedDescription }
                await store.load()
            }
        }
    }
}

enum Theme {
    static let background = Color(hex: "F8F9F3")
    static let ink = Color(hex: "304332")
    static let muted = Color(hex: "7C876F")
    static let lime = Color(hex: "D6E9A6")
    static let pale = Color(hex: "EFF3E5")
}

extension Color {
    init(hex: String) {
        let value = UInt64(hex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0
        self.init(.sRGB, red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255, opacity: 1)
    }
}
