import Flutter
import UIKit
import FirebaseCore
import FirebaseAnalytics
import FirebaseCrashlytics

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let hasConfig = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
    if hasConfig && FirebaseApp.app() == nil {
      FirebaseApp.configure()
    }
    GeneratedPluginRegistrant.register(with: self)
    if let registrar = registrar(forPlugin: "LinkBankTelemetry") {
      FlutterMethodChannel(name: "linkbank/telemetry", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          let available = hasConfig && FirebaseApp.app() != nil
          if call.method == "available" {
            result(available)
            return
          }
          guard available else {
            result(FlutterError(code: "unavailable", message: "Firebase is not configured", details: nil))
            return
          }
          switch call.method {
          case "analyticsEnabled":
            let enabled = call.arguments as? Bool ?? false
            Analytics.setAnalyticsCollectionEnabled(enabled)
            if !enabled { Analytics.resetAnalyticsData() }
          case "crashEnabled":
            let enabled = call.arguments as? Bool ?? false
            let crash = Crashlytics.crashlytics()
            // Kept by the SDK across launches, so a crash before Flutter
            // starts is still reported next time.
            crash.setCrashlyticsCollectionEnabled(enabled)
            if !enabled { crash.deleteUnsentReports() }
          case "event":
            if let name = call.arguments as? String {
              Analytics.logEvent(name, parameters: nil)
            }
          case "dartError":
            if let error = call.arguments as? [String: Any] {
              let model = ExceptionModel(
                name: error["type"] as? String ?? "FlutterError",
                reason: "Unhandled Flutter error"
              )
              model.stackTrace = (error["frames"] as? [[String: Any]] ?? []).compactMap {
                guard let symbol = $0["symbol"] as? String, let file = $0["file"] as? String,
                      let line = $0["line"] as? Int else { return nil }
                return StackFrame(symbol: symbol, file: file, line: line)
              }
              Crashlytics.crashlytics().record(exceptionModel: model)
            }
          default:
            result(FlutterMethodNotImplemented)
            return
          }
          result(nil)
        }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
