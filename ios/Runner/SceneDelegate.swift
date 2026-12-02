import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    guard let url = URLContexts.first?.url else { return }
    NativeBridge.shared.handle(url: url)
  }
}
