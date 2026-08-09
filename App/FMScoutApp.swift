import SwiftUI

@main
struct FMScoutApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .frame(minWidth: 1100, minHeight: 700)
                .task { model.refresh() }
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified)
    }
}
