import SwiftUI

@main
struct CossistantAdminIOSApp: App {
  @State private var model = AdminAppModel()

  var body: some Scene {
    WindowGroup {
      AppRootView()
        .environment(model)
    }
  }
}
