import Flutter
import MessageUI
import UIKit

final class Controls: NSObject, MFMailComposeViewControllerDelegate {
  private var reply: FlutterResult?
  private let colors: NativeColorPicker
  private let channel: FlutterMethodChannel

  init(_ messenger: FlutterBinaryMessenger) {
    colors = NativeColorPicker(messenger)
    channel = FlutterMethodChannel(name: "led/controls", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, reply in self?.handle(call, reply) }
  }

  private func handle(_ call: FlutterMethodCall, _ callback: @escaping FlutterResult) {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first {
      $0.activationState == .foregroundActive
    }
    guard let root = scene?.keyWindow?.rootViewController, reply == nil, !colors.isPresented,
      root.viewIfLoaded?.window != nil, root.presentedViewController == nil,
      let args = call.arguments as? [String: Any]
    else {
      callback(FlutterError(code: "unavailable", message: "Please try again.", details: nil))
      return
    }
    switch call.method {
    case "pickColor":
      colors.open(from: root, arguments: args, result: callback)
    case "support":
      guard MFMailComposeViewController.canSendMail() else {
        callback(
          FlutterError(
            code: "mail", message: "Set up Apple Mail to send your message.", details: nil))
        return
      }
      let mail = MFMailComposeViewController()
      mail.mailComposeDelegate = self
      mail.setToRecipients([args["to"] as? String ?? ""])
      mail.setSubject("LED Remote support")
      mail.setMessageBody(args["body"] as? String ?? "", isHTML: false)
      reply = callback
      root.present(mail, animated: true)
    default: callback(FlutterMethodNotImplemented)
    }
  }

  func mailComposeController(
    _ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult,
    error: Error?
  ) {
    controller.dismiss(animated: true)
    if result == .failed || error != nil {
      reply?(
        FlutterError(
          code: "mail", message: error?.localizedDescription ?? "Unable to send email.",
          details: nil))
    } else {
      reply?(result == .sent)
    }
    reply = nil
  }
}
