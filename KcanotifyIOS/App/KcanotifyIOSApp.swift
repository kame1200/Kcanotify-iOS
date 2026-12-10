import SwiftUI

@main
struct KcanotifyIOSApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            MainBrowserView(container: container)
                .preferredColorScheme(.dark)
        }
    }
}
