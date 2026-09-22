import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    guard let controller = mainFlutterWindow?.contentViewController as? FlutterViewController
    else { return }
    // 与安卓/ohos 侧同名通道：返回系统下载目录，供 Dart 解析默认保存位置。
    let channel = FlutterMethodChannel(
      name: "samples.flutter.dev/downloadplugin",
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "getDownloadsDirectory" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let path = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)
        .first?.path ?? NSHomeDirectory() + "/Downloads"
      result(path)
    }
  }
}
