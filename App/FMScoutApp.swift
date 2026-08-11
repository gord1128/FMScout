import SwiftUI

@main
struct FMScoutApp: App {
    @State private var model = AppModel()
    @State private var installer = ProbeInstaller()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .frame(minWidth: 1100, minHeight: 700)
                .task {
                    model.refresh()
                    // 덤프와 게임 실행을 지켜본다. 창을 닫아도 멈추지 않아야 해서
                    // 모델이 들고 있다 — 이 `task`는 시동만 건다.
                    model.startWatching()
                }
        }
        .defaultSize(width: 1440, height: 900)
        .windowToolbarStyle(.unified)

        // ⌘,는 이 씬이 준다. 시스템이 창을 하나로 관리하므로 두 번 눌러도 두 벌이 뜨지 않는다.
        Settings {
            SettingsView(model: model, installer: installer)
        }
    }
}
