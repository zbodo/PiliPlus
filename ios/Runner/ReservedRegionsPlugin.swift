import Flutter
import UIKit

/// 读取 iPhone Duo（iOS 27.1+）的 reserved regions，目前只用来拿屏下摄像头区域，
/// 让界面元素避让。其他设备或系统版本一律返回空列表。
///
/// 坐标为 Flutter 逻辑像素，与 `MediaQuery.size` 同一坐标系。
final class ReservedRegionsPlugin: NSObject, FlutterPlugin {
  private static let channelName = "com.example.piliplus/reserved_regions"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(ReservedRegionsPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "occlusions" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard #available(iOS 27.1, *) else {
      result([])
      return
    }
    guard let view = Self.rootView() else {
      result([])
      return
    }
    let regions = view.reservedRegions(kind: .occlusion)
      .filter { $0.isActive && $0.frame.width > 0 && $0.frame.height > 0 }
      .map { [$0.frame.minX, $0.frame.minY, $0.frame.maxX, $0.frame.maxY] }
    result(regions)
  }

  private static func rootView() -> UIView? {
    for scene in UIApplication.shared.connectedScenes {
      guard let windowScene = scene as? UIWindowScene else { continue }
      if let view = windowScene.windows.first(where: { $0.isKeyWindow })?
        .rootViewController?.view
      {
        return view
      }
    }
    return nil
  }
}
