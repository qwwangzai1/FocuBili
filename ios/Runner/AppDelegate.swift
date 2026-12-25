import AppIntents
import Flutter
import UIKit
import focubili_apple

/// 在 Runner 的 App Intents 与 focubili_apple 插件之间传递 Siri 请求。
/// 标准 UserDefaults 与通知在同一进程内共享，不依赖 App Group 或付费账号权限。
enum FocuBiliSiriBridge {
  static let notificationName = Notification.Name("focubili.siri.request")
  static let actionKey = "focubili.siri.pending.action"
  static let queryKey = "focubili.siri.pending.query"
  static let idKey = "focubili.siri.pending.id"

  /// 暂存最后一次请求并通知已经运行的 Flutter 插件读取。
  static func enqueue(action: String, query: String) {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    let requestId = UUID().uuidString
    let defaults = UserDefaults.standard
    defaults.set(action, forKey: actionKey)
    defaults.set(trimmed, forKey: queryKey)
    defaults.set(requestId, forKey: idKey)
    DispatchQueue.main.async {
      NotificationCenter.default.post(name: notificationName, object: nil)
    }
  }
}

/// 让 Siri / 快捷指令在焦点哔哩中搜索关键词并停留在搜索结果。
@available(iOS 16.0, *)
struct FocuBiliSearchIntent: AppIntent {
  static var title: LocalizedStringResource = "搜索视频"
  static var description = IntentDescription("在焦点哔哩中搜索视频。")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "关键词")
  var query: String

  init() {}

  init(query: String) {
    self.query = query
  }

  func perform() async throws -> some IntentResult {
    FocuBiliSiriBridge.enqueue(action: "search", query: query)
    return .result()
  }
}

/// 让 Siri / 快捷指令搜索关键词并直接播放第一条视频结果。
@available(iOS 16.0, *)
struct FocuBiliPlayIntent: AppIntent {
  static var title: LocalizedStringResource = "播放视频"
  static var description = IntentDescription("搜索并在焦点哔哩中直接播放第一条视频结果。")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "视频或歌曲")
  var query: String

  init() {}

  init(query: String) {
    self.query = query
  }

  func perform() async throws -> some IntentResult {
    FocuBiliSiriBridge.enqueue(action: "play", query: query)
    return .result()
  }
}

/// 注册可直接用语音唤起的 App Shortcuts，无需用户先到快捷指令 App 手动配置。
@available(iOS 16.0, *)
struct FocuBiliAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: FocuBiliSearchIntent(),
      phrases: [
        "用\(.applicationName)搜索\(\.$query)",
        "在\(.applicationName)搜索\(\.$query)",
      ],
      shortTitle: "搜索视频",
      systemImageName: "magnifyingglass"
    )
    AppShortcut(
      intent: FocuBiliPlayIntent(),
      phrases: [
        "用\(.applicationName)播放\(\.$query)",
        "在\(.applicationName)播放\(\.$query)",
        "用\(.applicationName)搜\(\.$query)并播放",
      ],
      shortTitle: "播放视频",
      systemImageName: "play.rectangle"
    )
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    FocuBiliSubscriptionScheduler.shared.register { engine in
      GeneratedPluginRegistrant.register(with: engine)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
