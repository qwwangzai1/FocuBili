import Foundation
import Intents

// 仅解析 Siri 传入的名称。搜索、过滤和播放都在主应用中进行。
final class IntentHandler: INExtension, INPlayMediaIntentHandling {
  override func handler(for intent: INIntent) -> Any? {
    intent is INPlayMediaIntent ? self : nil
  }

  private func query(for intent: INPlayMediaIntent) -> String? {
    let search = intent.mediaSearch
    let item = intent.mediaItems?.first
    func clean(_ value: String?) -> String? {
      guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines),
            !text.isEmpty else { return nil }
      return text
    }
    // resolve 后 Siri 可能只传回已解析的媒体项。
    if let identifier = item?.identifier, identifier.hasPrefix("listen:") {
      return clean(String(identifier.dropFirst("listen:".count)))
    }
    let artist = clean(search?.artistName) ?? clean(item?.artist)
    guard let title = clean(search?.mediaName) ?? clean(item?.title)
      ?? clean(search?.albumName) else { return artist }
    if let artist = artist, !title.localizedCaseInsensitiveContains(artist) {
      return artist + " " + title
    }
    return title
  }

  func resolveMediaItems(for intent: INPlayMediaIntent,
                         with completion: @escaping ([INPlayMediaMediaItemResolutionResult]) -> Void) {
    guard let query = query(for: intent) else {
      completion([.needsValue()])
      return
    }
    let item = INMediaItem(identifier: "listen:" + query, title: query,
                           type: .song, artwork: nil)
    completion(INPlayMediaMediaItemResolutionResult.successes(with: [item]))
  }

  func handle(intent: INPlayMediaIntent,
              completion: @escaping (INPlayMediaIntentResponse) -> Void) {
    guard let query = query(for: intent) else {
      completion(INPlayMediaIntentResponse(code: .failure, userActivity: nil))
      return
    }
    let activity = NSUserActivity(activityType: "com.focubili.app.listen")
    activity.userInfo = ["query": query]
    completion(INPlayMediaIntentResponse(code: .continueInApp, userActivity: activity))
  }
}
