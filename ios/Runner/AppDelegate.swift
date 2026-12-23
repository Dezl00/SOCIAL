import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NasaqGlass") {
      registrar.register(GlassFactory(), withId: "nasaq/glass")
    }
  }
}

private final class GlassFactory: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64,
              arguments args: Any?) -> FlutterPlatformView {
    GlassSurface(frame, dark: (args as? [String: Any])?["dark"] as? Bool ?? false)
  }
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private final class GlassSurface: NSObject, FlutterPlatformView {
  private let surface: UIVisualEffectView
  init(_ frame: CGRect, dark: Bool) {
    let effect: UIVisualEffect?
    if #available(iOS 26.0, *), !UIAccessibility.isReduceTransparencyEnabled {
      effect = UIGlassEffect(style: .regular)
    } else {
      effect = nil
    }
    surface = UIVisualEffectView(effect: effect)
    super.init()
    surface.frame = frame
    surface.overrideUserInterfaceStyle = dark ? .dark : .light
    if effect == nil { surface.backgroundColor = dark ? .black : .white }
    surface.layer.cornerRadius = 28
    surface.clipsToBounds = true
    surface.isUserInteractionEnabled = false
    surface.accessibilityElementsHidden = true
  }
  func view() -> UIView { surface }
}
