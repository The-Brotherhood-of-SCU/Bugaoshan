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
            "railOnLeft": false,
            "railWidth": 0.0,
            "backOrb": [Double](),
            "widePhone": false,
        ]
        guard let window = keyWindow(), let rootView = window.rootViewController?.view else {
            return payload
        }
        rootView.layoutIfNeeded()
        let bounds = rootView.bounds
        let insets = rootView.safeAreaInsets
        // Duo 内屏竖持时没有竖直栏，但它仍是“宽屏 iPhone”，不能套用
        // iPad 的左侧 NavigationRail；Home 需要回到系统底部标签栏。
        let shortSide = min(bounds.width, bounds.height)
        payload["widePhone"] =
            window.traitCollection.userInterfaceIdiom == .phone && shortSide >= 500

        #if compiler(>=6.4)
        if #available(iOS 27.1, *) {
            let edge = rootView.traitCollection.verticalBarEdge
            guard edge == .leading || edge == .trailing else { return payload }

            let leadingIsLeft =
                rootView.effectiveUserInterfaceLayoutDirection == .leftToRight
            let semanticOnLeft = (edge == .leading) == leadingIsLeft
            let sideDelta = insets.left - insets.right
            let railOnLeft = abs(sideDelta) > 0.5 ? sideDelta > 0 : semanticOnLeft
            let sideInset = railOnLeft ? insets.left : insets.right
            let railWidth: CGFloat = sideInset >= 48 ? sideInset : 84.0
            payload["railOnLeft"] = railOnLeft
            payload["railWidth"] = Double(railWidth)

            var orb: CGRect?
            if #available(iOS 27.2, *) {
                let region: UIView.LayoutRegion = edge == .trailing
                    ? .bar(onEdge: NSDirectionalRectEdge.trailing)
                    : .bar(onEdge: NSDirectionalRectEdge.leading)
                let frame = rootView.layoutGuide(for: region).layoutFrame
                if frame.width > 0 && frame.height > 0 &&
                    frame.minX >= 0 && frame.minY >= 0 &&
                    frame.maxX <= bounds.width + 0.5 &&
                    frame.maxY <= bounds.height + 0.5 {
                    let size = min(max(frame.width, 44.0), 48.0)
                    orb = CGRect(
                        x: frame.minX + (frame.width - size) / 2,
                        y: frame.minY,
                        width: size,
                        height: size
                    )
                }
            }

            if orb == nil {
                let size = 48.0
                var top = insets.top
                for region in rootView.reservedRegions(kind: .occlusion) where region.isActive {
                    let frame = region.frame
                    let inRail = railOnLeft
                        ? frame.minX >= -0.5 && frame.maxX <= railWidth + 0.5
                        : frame.minX >= bounds.width - railWidth - 0.5 &&
                            frame.maxX <= bounds.width + 0.5
                    if inRail && frame.maxY > top { top = frame.maxY }
                }
                if railWidth >= size && bounds.width >= railWidth {
                    let x = railOnLeft
                        ? (railWidth - size) / 2
                        : bounds.width - railWidth + (railWidth - size) / 2
                    orb = CGRect(x: x, y: top, width: size, height: size)
                }
            }
            if let orb {
                payload["backOrb"] = [
                    Double(orb.minX), Double(orb.minY),
                    Double(orb.width), Double(orb.height),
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
}
