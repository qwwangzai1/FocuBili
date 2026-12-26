import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private func handlePlayback(_ activity: NSUserActivity) -> Bool {
    guard activity.activityType == "com.focubili.app.listen",
          let query = activity.userInfo?["query"] as? String,
          !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
    FocuBiliSiriBridge.enqueue(action: "play", query: query)
    return true
  }

  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    // 冷启动先暂存，让 Flutter 首次读取时就能拿到请求。
    for activity in connectionOptions.userActivities {
      if handlePlayback(activity) { break }
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    if !handlePlayback(userActivity) {
      super.scene(scene, continue: userActivity)
    }
  }
}
