import UIKit
import Flutter
import GoogleMaps
import CoreLocation

/// iOS "significant location change" monitoring for technicians / working owners who are Online.
/// iOS relaunches the app in the background on moves of ~500 m even after it was swiped away or the
/// phone restarted; the Dart side (WorkerLocationService.resumeIfEnabled) then resumes normal updates.
final class SignificantLocationMonitor: NSObject, CLLocationManagerDelegate {
  static let shared = SignificantLocationMonitor()
  private static let enabledKey = "khidma_significant_location_enabled"
  private let manager = CLLocationManager()

  private override init() {
    super.init()
    manager.delegate = self
  }

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "khidma/significant_location", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start":
        self?.start()
        result(true)
      case "stop":
        self?.stop()
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    // Relaunched by iOS (or normal start) while sharing was on: keep monitoring.
    if UserDefaults.standard.bool(forKey: SignificantLocationMonitor.enabledKey) {
      start()
    }
  }

  func start() {
    guard CLLocationManager.significantLocationChangeMonitoringAvailable() else { return }
    UserDefaults.standard.set(true, forKey: SignificantLocationMonitor.enabledKey)
    manager.allowsBackgroundLocationUpdates = true
    manager.pausesLocationUpdatesAutomatically = false
    manager.startMonitoringSignificantLocationChanges()
  }

  func stop() {
    UserDefaults.standard.set(false, forKey: SignificantLocationMonitor.enabledKey)
    manager.stopMonitoringSignificantLocationChanges()
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    // Positions are sent by the Dart tracker that resumes on launch; nothing to do here.
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  
  override var window: UIWindow? {
    get {
      if let w = super.window {
        return w
      }
      if #available(iOS 13.0, *) {
        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
          return scene.windows.first { $0.isKeyWindow } ?? scene.windows.first
        }
      }
      return nil
    }
    set {
      super.window = newValue
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
   if #available(iOS 10.0, *) {
     UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
   }
   GMSServices.provideAPIKey("AIzaSyDNbeNlSQb8NyHK-z-JlVQWicssGnzyJms")
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SignificantLocationMonitor") {
      SignificantLocationMonitor.shared.register(messenger: registrar.messenger())
    }
  }
}
