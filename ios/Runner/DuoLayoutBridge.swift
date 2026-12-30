import Flutter
import UIKit

/// Exposes iPhone Duo layout traits and reserved regions to Flutter.
///
/// The system moves status, navigation and tab controls into a vertical rail
/// on iPhone Duo. Flutter has no public bindings for those traits, so the
/// native side reports them and Flutter adapts its own chrome and content.
enum DuoLayoutBridgeRegistration {
    static func register(with registrar: FlutterApplicationRegistrar) {
        let channel = FlutterMethodChannel(
            name: "bugaoshan/duo_layout",
            binaryMessenger: registrar.messenger()
        )
        channel.setMethodCallHandler { call, result in
            guard call.method == "getLayout" else {
                result(FlutterMethodNotImplemented)
                return
            }
            DispatchQueue.main.async {
                result(DuoLayoutMetricsProvider.snapshot())
            }
        }
    }
}

private enum DuoLayoutMetricsProvider {
    static func snapshot() -> [String: Any] {
        var payload: [String: Any] = [
            "verticalBarEdge": "none",
            "widePhone": false,
            "safeArea": [0.0, 0.0, 0.0, 0.0],
            "bounds": [0.0, 0.0],
            "barGuide": [Double](),
            "occlusion": [[Double]](),
            "division": [[Double]](),
        ]
        guard let window = keyWindow(), let rootView = window.rootViewController?.view else {
            return payload
        }
        rootView.layoutIfNeeded()
        let insets = rootView.safeAreaInsets
        let bounds = rootView.bounds
        payload["safeArea"] = [
            Double(insets.left), Double(insets.top),
            Double(insets.right), Double(insets.bottom),
        ]
        payload["bounds"] = [Double(bounds.width), Double(bounds.height)]
        // Duo 内屏竖持时没有竖直栏，但它仍是“宽屏 iPhone”，不能套用
        // iPad 的左侧 NavigationRail；Home 需要回到系统底部标签栏。
        let idiom = window.traitCollection.userInterfaceIdiom
        let shortSide = min(bounds.width, bounds.height)
        payload["widePhone"] = idiom == .phone && shortSide >= 500

        #if compiler(>=6.4)
        if #available(iOS 27.1, *) {
            let edge = rootView.traitCollection.verticalBarEdge
            let edgeName: String
            switch edge {
            case .leading:
                edgeName = "leading"
            case .trailing:
                edgeName = "trailing"
            default:
                edgeName = "none"
            }
            payload["verticalBarEdge"] = edgeName
            payload["occlusion"] = rootView.reservedRegions(kind: .occlusion).map(regionArray)
            payload["division"] = rootView.reservedRegions(kind: .division).map(regionArray)
            if #available(iOS 27.2, *), edge == .leading || edge == .trailing {
                let region: UIView.LayoutRegion = edge == .trailing
                    ? .bar(onEdge: NSDirectionalRectEdge.trailing)
                    : .bar(onEdge: NSDirectionalRectEdge.leading)
                let frame = rootView.layoutGuide(for: region).layoutFrame
                payload["barGuide"] = [
                    Double(frame.minX), Double(frame.minY),
                    Double(frame.width), Double(frame.height),
                ]
            }
        }
        #endif

        return payload
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap {
            $0 as? UIWindowScene
        }
        let windows = scenes.flatMap(\.windows)
        return windows.first(where: \.isKeyWindow) ?? windows.first
    }

    #if compiler(>=6.4)
    @available(iOS 27.1, *)
    private static func regionArray(_ region: UIView.ReservedRegion) -> [Double] {
        let frame = region.frame
        return [
            Double(frame.minX), Double(frame.minY),
            Double(frame.width), Double(frame.height),
            region.isActive ? 1.0 : 0.0,
        ]
    }
    #endif
}
