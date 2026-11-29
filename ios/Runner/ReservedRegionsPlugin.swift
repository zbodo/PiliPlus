import Flutter
import UIKit

/// 读取 iPhone Duo（iOS 27.1+）的 reserved regions（occlusion）：
/// 屏下摄像头、状态栏/灵动岛（含实时活动展开后的尺寸）等被系统占用的区域。
/// 其他设备或系统版本一律返回空列表。
///
/// 坐标为 Flutter 逻辑像素，与 `MediaQuery.size` 同一坐标系；frame 已包含系统要求的 margins。
///
/// Apple 的文档说明：UIKit 会跟踪在 `layoutSubviews` 里读取过的区域，
/// 区域变化（例如实时活动展开/收起）时会再次触发布局。所以这里在根视图上放一个
/// 不可见的观察视图，在它的 `layoutSubviews` 里读区域，有变化就推送给 Dart。
final class ReservedRegionsPlugin: NSObject, FlutterPlugin {
  private static let channelName = "com.example.piliplus/reserved_regions"

  private let channel: FlutterMethodChannel
  private weak var observer: UIView?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(ReservedRegionsPlugin(channel: channel), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "occlusions":
      guard #available(iOS 27.1, *), let view = Self.rootView() else {
        result([])
        return
      }
      result(Self.occlusions(of: view))
    case "observe":
      // 开始监听区域变化；变化时通过 `changed` 推送给 Dart。
      guard #available(iOS 27.1, *), let view = Self.rootView() else {
        result(false)
        return
      }
      installObserver(on: view)
      result(true)
    case "cornerSafeArea":
      // 圆角适应后的安全区，返回 [top, left, bottom, right]。
      guard #available(iOS 26.0, *), let view = Self.rootView() else {
        result([0.0, 0.0, 0.0, 0.0])
        return
      }
      result(Self.cornerSafeAreaInsets(of: view))
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 27.1, *)
  private func installObserver(on root: UIView) {
    if observer?.superview === root { return }
    let view = RegionObserverView(frame: root.bounds)
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.isUserInteractionEnabled = false
    view.backgroundColor = .clear
    view.onChange = { [weak self] regions in
      self?.channel.invokeMethod("changed", arguments: regions)
    }
    root.addSubview(view)
    observer = view
  }

  @available(iOS 26.0, *)
  private static func cornerSafeAreaInsets(of view: UIView) -> [Double] {
    func insets(_ axis: UIView.LayoutRegion.AdaptivityAxis?) -> UIEdgeInsets {
      view.edgeInsets(for: .safeArea(cornerAdaptation: axis))
    }

    let h = insets(.horizontal)
    let v = insets(.vertical)
    return [
      max(h.top, v.top),
      max(h.left, v.left),
      max(h.bottom, v.bottom),
      max(h.right, v.right),
    ].map(Double.init)
  }

  @available(iOS 27.1, *)
  fileprivate static func occlusions(of view: UIView) -> [[Double]] {
    view.reservedRegions(kind: .occlusion)
      .filter { $0.isActive && $0.frame.width > 0 && $0.frame.height > 0 }
      .map { [$0.frame.minX, $0.frame.minY, $0.frame.maxX, $0.frame.maxY].map(Double.init) }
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

/// 不可见的观察视图：在 `layoutSubviews` 里读取 occlusion 区域，
/// UIKit 会在这些区域变化时重新布局它，从而得到变化通知。
@available(iOS 27.1, *)
private final class RegionObserverView: UIView {
  var onChange: (([[Double]]) -> Void)?
  private var last: [[Double]]?

  override func layoutSubviews() {
    super.layoutSubviews()
    let regions = ReservedRegionsPlugin.occlusions(of: self)
    guard regions != last else { return }
    last = regions
    onChange?(regions)
  }
}
