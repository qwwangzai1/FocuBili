import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focubili/core/router/app_router.dart';
import 'package:focubili/features/search/search_page.dart';
import 'package:focubili/models/playback_queue.dart';
import 'package:focubili/models/video_preview.dart';
import 'package:focubili/services/bilibili_service.dart';

/// 为外部搜索入口测试提供固定结果并记录请求关键词。
class _FakeSearchService implements BilibiliService {
  _FakeSearchService(this.video, this.result);

  final VideoPreview video;
  final VideoSearchResult result;
  final List<String> searchRequests = <String>[];
  final List<String> lookupRequests = <String>[];

  @override
  Future<VideoPreview> lookupVideo(String input) async {
    lookupRequests.add(input);
    return video;
  }

  @override
  Future<VideoSearchPage> searchVideos(
    String keyword, {
    int page = 1,
    VideoSearchFilter filter = const VideoSearchFilter(),
  }) async {
    searchRequests.add(keyword);
    return VideoSearchPage(
      results: <VideoSearchResult>[result],
      page: page,
      totalPages: 1,
    );
  }

  @override
  Future<List<String>> suggestKeywords(String input) async => const <String>[];
}

VideoPreview _video(String bvid) {
  return VideoPreview(
    bvid: bvid,
    cid: 778899,
    title: '晴天',
    ownerName: '周杰伦',
    duration: const Duration(minutes: 4),
    parts: const <VideoPart>[
      VideoPart(
        pageNumber: 1,
        cid: 778899,
        title: '晴天',
        duration: Duration(minutes: 4),
      ),
    ],
  );
}

VideoSearchResult _result(String bvid) {
  return VideoSearchResult(
    bvid: bvid,
    title: '晴天',
    ownerName: '周杰伦',
    duration: const Duration(minutes: 4),
    thumbnailUrl: '',
    publishedAt: DateTime(2026, 7, 25),
    playCount: 563000,
    danmakuCount: 1692,
    episodeCountText: '全1集',
  );
}

void main() {
  const String bvid = 'BV1GJ411x7h8';

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets('外部控制器可提交搜索并以听视频模式播放第一条结果', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final _FakeSearchService service = _FakeSearchService(
      _video(bvid),
      _result(bvid),
    );
    final SearchPageController controller = SearchPageController();
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: (RouteSettings settings) {
          if (settings.name == AppRoutes.player) {
            final request = settings.arguments! as ListeningLaunchRequest;
            final VideoPreview video = request.video;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => Scaffold(body: Text('player:${video.bvid}')),
            );
          }
          return AppRouter.onGenerateRoute(settings);
        },
        home: SearchPage(service: service, controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(await controller.search('周杰伦'), isTrue);
    await tester.pumpAndSettle();
    expect(service.searchRequests, <String>['周杰伦']);
    final TextField input = tester.widget<TextField>(
      find.byKey(const Key('search-input-field')),
    );
    expect(input.controller?.text, '周杰伦');
    expect(find.text('晴天'), findsWidgets);

    expect(await controller.playFirst('晴天'), isTrue);
    await tester.pumpAndSettle();
    expect(service.searchRequests, <String>['周杰伦', '晴天']);
    expect(find.text('player:$bvid'), findsOneWidget);
  });

  testWidgets('空白查询不会触发网络请求', (tester) async {
    final _FakeSearchService service = _FakeSearchService(
      _video(bvid),
      _result(bvid),
    );
    final SearchPageController controller = SearchPageController();
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: SearchPage(service: service, controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(await controller.search('   '), isFalse);
    expect(await controller.playFirst(''), isFalse);
    expect(service.searchRequests, isEmpty);
  });
}
