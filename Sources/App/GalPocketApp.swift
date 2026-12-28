import SwiftUI

@main
struct GalPocketApp: App {
    @StateObject private var store = GameLibraryStore()

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
