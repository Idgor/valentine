import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {}

@objc(LEDViewController)
final class LEDViewController: FlutterViewController {
  private var didShowIntro = false

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !didShowIntro, let window = view.window, let scene = window.windowScene,
      let image = UIImage(named: "LaunchImage")
    else { return }
    didShowIntro = true
    let intro = LaunchIntro(frame: window.bounds, image: image)
    window.addSubview(intro)
    intro.startWhenActive(scene)
  }
}

private final class LaunchIntro: UIView {
  private let logo: UIImageView

  init(frame: CGRect, image: UIImage) {
    logo = UIImageView(image: image)
    super.init(frame: frame)
    autoresizingMask = [.flexibleWidth, .flexibleHeight]
    backgroundColor = UIColor(red: 11 / 255, green: 13 / 255, blue: 20 / 255, alpha: 1)
    logo.center = CGPoint(x: bounds.midX, y: bounds.midY)
    logo.autoresizingMask = [
      .flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin,
    ]
    addSubview(logo)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  func startWhenActive(_ scene: UIWindowScene) {
    if scene.activationState == .foregroundActive {
      start()
    } else {
      NotificationCenter.default.addObserver(
        self, selector: #selector(activated(_:)), name: UIScene.didActivateNotification,
        object: scene)
    }
  }

  @objc private func activated(_ notification: Notification) {
    NotificationCenter.default.removeObserver(
      self, name: UIScene.didActivateNotification, object: notification.object)
    start()
  }

  private func start() {
    guard let image = logo.image, let window else {
      removeFromSuperview()
      return
    }
    window.bringSubviewToFront(self)
    let ring = CALayer()
    ring.frame = logo.bounds
    ring.contents = image.cgImage
    ring.contentsScale = image.scale

    let halo = CAGradientLayer()
    halo.frame = ring.bounds
    halo.type = .radial
    halo.startPoint = CGPoint(x: 0.5, y: 0.5)
    halo.endPoint = CGPoint(x: 1, y: 1)
    let transparent = UIColor.clear.cgColor
    let opaque = UIColor.white.cgColor
    halo.colors = [transparent, opaque, opaque, transparent]
    halo.locations = [0.46, 0.56, 0.95, 1]
    ring.mask = halo
    logo.layer.addSublayer(ring)

    let reduced = UIAccessibility.isReduceMotionEnabled
    let duration = reduced ? 1.0 : 1.35
    let shine = CAGradientLayer()
    shine.frame = ring.bounds
    let band = CAShapeLayer()
    band.frame = shine.bounds
    let inset = band.bounds.width * 0.16
    band.path = UIBezierPath(ovalIn: band.bounds.insetBy(dx: inset, dy: inset)).cgPath
    band.fillColor = nil
    band.strokeColor = opaque
    band.lineWidth = band.bounds.width * 0.10
    shine.mask = band
    if reduced {
      shine.backgroundColor = UIColor.white.withAlphaComponent(0.48).cgColor
    } else {
      shine.type = .conic
      shine.startPoint = CGPoint(x: 0.5, y: 0.5)
      shine.endPoint = CGPoint(x: 0.5, y: 0)
      let clear = UIColor.white.withAlphaComponent(0).cgColor
      shine.colors = [clear, clear, UIColor.white.cgColor, clear]
      shine.locations = [0, 0.80, 0.98, 1]
    }
    shine.opacity = 0
    ring.addSublayer(shine)

    let glow = CAKeyframeAnimation(keyPath: "opacity")
    glow.values = [0, 1, 1, 0]
    glow.keyTimes = reduced ? [0, 0.45, 0.55, 1] : [0, 0.15, 0.8, 1]
    glow.duration = duration
    CATransaction.begin()
    CATransaction.setCompletionBlock { [weak self] in
      guard let self else { return }
      UIView.animate(withDuration: 0.16) {
        self.alpha = 0
      } completion: { _ in
        self.removeFromSuperview()
      }
    }
    shine.add(glow, forKey: "highlight")
    if !reduced {
      let turn = CABasicAnimation(keyPath: "transform.rotation.z")
      turn.fromValue = 0
      turn.toValue = Double.pi * 2
      turn.duration = duration
      turn.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
      ring.add(turn, forKey: "spectrum")
    }

    CATransaction.commit()
  }
}
