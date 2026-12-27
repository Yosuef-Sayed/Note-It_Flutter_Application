import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    open(connectionOptions.urlContexts)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    open(URLContexts)
  }

  /// A tap on a widget: noteit://open/task/ID. The scheme isn't registered,
  /// so only the app's own widgets can send one.
  private func open(_ contexts: Set<UIOpenURLContext>) {
    guard let url = contexts.first?.url, url.scheme == "noteit", url.host == "open" else { return }
    LaunchActions.queue(url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
  }
}
