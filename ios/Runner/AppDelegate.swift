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

  /// App Shortcut 短语不支持开放式实体参数，因此短语不包含参数，
  /// 由 Siri 在唤起后询问要搜索的关键词。
  @Parameter(title: "关键词", requestValueDialog: IntentDialog("你想搜索什么？"))
  var query: String

  init() {}

  static var parameterSummary: some ParameterSummary {
    Summary("搜索 \(\.$query)")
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

  /// 短语不包含参数，由 Siri 在唤起后询问歌曲或视频名称。
  @Parameter(title: "视频或歌曲", requestValueDialog: IntentDialog("你想播放什么？"))
  var query: String

  init() {}

  static var parameterSummary: some ParameterSummary {
    Summary("播放 \(\.$query)")
  }

  func perform() async throws -> some IntentResult {
    FocuBiliSiriBridge.enqueue(action: "play", query: query)
    return .result()
  }
}

/// 注册可直接用语音唤起的 App Shortcuts，无需用户先到快捷指令 App 手动配置。
/// 中文短语位于 ios/Runner/zh-Hans.lproj/AppShortcuts.strings。
@available(iOS 16.0, *)
struct FocuBiliAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: FocuBiliSearchIntent(),
      phrases: [
        "Search videos with \(.applicationName)",
        "Search with \(.applicationName)",
        "Search in \(.applicationName)",
        "Search for videos in \(.applicationName)",
      ],
      shortTitle: "搜索视频",
      systemImageName: "magnifyingglass"
    )
    AppShortcut(
      intent: FocuBiliPlayIntent(),
      phrases: [
        "Play a video with \(.applicationName)",
        "Play a song with \(.applicationName)",
        "Play music with \(.applicationName)",
        "Play a song in \(.applicationName)",
        "Search and play a song with \(.applicationName)",
        "Search and play with \(.applicationName)",
        "Play with \(.applicationName)",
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
