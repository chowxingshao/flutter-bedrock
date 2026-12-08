import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BedrockPrivacyScreen") {
      PrivacyScreen.shared.register(messenger: registrar.messenger())
    }
  }
}

/// Privacy screen (docs/security.md#privacy-screen): while enabled, covers
/// each scene's window with the launch screen when the scene deactivates, so
/// the app-switcher snapshot shows no content. Dart calls `enable` once, only
/// when ENABLE_PRIVACY_SCREEN is on. Lives here because a new Swift file
/// would need hand edits to project.pbxproj.
final class PrivacyScreen: NSObject {
  static let shared = PrivacyScreen()

  private var channel: FlutterMethodChannel?
  private var enabled = false
  private var covers: [ObjectIdentifier: UIView] = [:]

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "flutter_bedrock/privacy_screen", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "enable" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.enable()
      result(true)
    }
    self.channel = channel
  }

  private func enable() {
    guard !enabled else { return }
    enabled = true
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(sceneWillDeactivate(_:)),
      name: UIScene.willDeactivateNotification, object: nil)
    center.addObserver(
      self, selector: #selector(sceneDidActivate(_:)),
      name: UIScene.didActivateNotification, object: nil)
  }

  @objc private func sceneWillDeactivate(_ notification: Notification) {
    guard let scene = notification.object as? UIWindowScene,
      let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
    else { return }
    let key = ObjectIdentifier(scene)
    guard covers[key] == nil else { return }
    let cover = makeCover(frame: window.bounds)
    window.addSubview(cover)
    covers[key] = cover
  }

  @objc private func sceneDidActivate(_ notification: Notification) {
    guard let scene = notification.object as? UIScene else { return }
    covers.removeValue(forKey: ObjectIdentifier(scene))?.removeFromSuperview()
  }

  private func makeCover(frame: CGRect) -> UIView {
    let launch = UIStoryboard(name: "LaunchScreen", bundle: nil)
      .instantiateInitialViewController()?.view
    let cover = launch ?? UIView()
    if cover.backgroundColor == nil { cover.backgroundColor = .systemBackground }
    cover.frame = frame
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.accessibilityElementsHidden = true
    return cover
  }
}
