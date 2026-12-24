import Flutter
import UIKit

final class NativeColorPicker: NSObject, UIColorPickerViewControllerDelegate,
  UIAdaptivePresentationControllerDelegate, FlutterStreamHandler
{
  private let events: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var picker: UIColorPickerViewController?
  private var pickerID: Int?
  private var reply: FlutterResult?
  private var lastColor: Int?

  var isPresented: Bool { picker != nil }

  init(_ messenger: FlutterBinaryMessenger) {
    events = FlutterEventChannel(name: "native_color_picker_events", binaryMessenger: messenger)
    super.init()
    events.setStreamHandler(self)
  }

  func onListen(withArguments arguments: Any?, eventSink sink: @escaping FlutterEventSink)
    -> FlutterError?
  {
    self.sink = sink
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func open(from root: UIViewController, arguments: [String: Any], result: @escaping FlutterResult)
  {
    let controller = UIColorPickerViewController()
    let initial = arguments["color"] as? Int ?? 0xFFFF_FFFF
    let rgba = [16, 8, 0, 24].map { CGFloat((initial >> $0) & 255) / 255 }
    controller.supportsAlpha = arguments["alpha"] as? Bool ?? false
    controller.selectedColor = UIColor(red: rgba[0], green: rgba[1], blue: rgba[2], alpha: rgba[3])
    controller.delegate = self
    pickerID = arguments["pickerId"] as? Int
    if pickerID != nil {
      controller.title = "Color Settings"
      controller.modalPresentationStyle = .pageSheet
      if let sheet = controller.sheetPresentationController {
        sheet.prefersGrabberVisible = true
        sheet.detents = [.custom { $0.maximumDetentValue * 0.83 }, .large()]
      }
    }
    controller.presentationController?.delegate = self
    picker = controller
    lastColor = initial
    reply = result
    root.present(controller, animated: true)
  }

  func colorPickerViewController(
    _ viewController: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool
  ) {
    guard picker === viewController, let pickerID, let value = argb(color), value != lastColor
    else {
      return
    }
    lastColor = value
    sink?(["pickerId": pickerID, "color": value])
  }

  func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
    finish(viewController)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    if let controller = presentationController.presentedViewController
      as? UIColorPickerViewController
    {
      finish(controller)
    }
  }

  private func finish(_ controller: UIColorPickerViewController) {
    guard picker === controller, let result = reply else { return }
    let finalColor = argb(controller.selectedColor) ?? lastColor
    picker = nil
    pickerID = nil
    lastColor = nil
    reply = nil
    result(finalColor)
  }

  private func argb(_ color: UIColor) -> Int? {
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
    return [a, r, g, b].reduce(0) { ($0 << 8) | Int((min(1, max(0, $1)) * 255).rounded()) }
  }
}
