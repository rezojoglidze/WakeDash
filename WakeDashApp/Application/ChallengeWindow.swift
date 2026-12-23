import ChallengeFeature
import SwiftUI
import UIKit
import WakeDashCore

/// Shows the challenge in its own window above everything else.
///
/// A `fullScreenCover` can't be presented while the editor sheet or a confirmation dialog is open, and an
/// alarm that rings at that moment must not be left without its challenge.
final class ChallengeWindow {
    private let makeView: (ChallengeRequest) -> ChallengeView
    private var window: UIWindow?
    private var shownID: UUID?

    init(makeView: @escaping (ChallengeRequest) -> ChallengeView) {
        self.makeView = makeView
    }

    func show(_ request: ChallengeRequest?) {
        guard request?.id != shownID else { return }
        guard let request else { return hide() }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }

        shownID = request.id
        scene.keyWindow?.endEditing(true)
        let isNew = window == nil
        let window = window ?? UIWindow(windowScene: scene)
        window.windowLevel = .normal + 1
        window.overrideUserInterfaceStyle = .dark
        let controller = UIHostingController(rootView: makeView(request))
        controller.view.backgroundColor = .black
        controller.view.accessibilityViewIsModal = true
        window.rootViewController = controller
        self.window = window
        guard isNew else { return }
        window.alpha = 0
        window.makeKeyAndVisible()
        UIView.animate(withDuration: 0.35) { window.alpha = 1 }
    }

    private func hide() {
        shownID = nil
        UIApplication.shared.isIdleTimerDisabled = false
        guard let window else { return }
        self.window = nil
        UIView.animate(withDuration: 0.35) {
            window.alpha = 0
        } completion: { _ in
            window.isHidden = true
            window.rootViewController = nil
        }
    }
}
