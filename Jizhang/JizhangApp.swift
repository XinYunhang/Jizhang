import SwiftUI

@main
struct JizhangApp: App {
    @State private var store = LedgerStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(store)
                .preferredColorScheme(store.settings.appearanceMode.colorScheme)
        }
    }
}
