import SwiftUI
import UIKit

@main
struct WakeDashApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var environment = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootView(environment: environment)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Large titles in the display face. Only the text attributes, so bars keep the system's glass.
    ///
    /// Touching UIKit's appearance any earlier, in `App.init`, makes it settle on the default blue tint
    /// before the app's accent color is applied.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let font = UIFont.systemFont(ofSize: 31, weight: .bold, width: .expanded)
        UINavigationBar.appearance().largeTitleTextAttributes = [
            .font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: font),
        ]
        return true
    }
}
