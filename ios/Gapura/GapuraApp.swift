import SwiftUI

@main
@MainActor
struct GapuraApp: App {
    @StateObject private var library = DeviceLibrary()

    var body: some Scene {
        WindowGroup {
            DeviceLibraryView(library: library)
                .tint(Color("AccentColor"))
        }
    }
}
