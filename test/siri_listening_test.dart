import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focubili/features/search/search_page.dart';
import 'package:focubili/models/playback_queue.dart';
import 'package:focubili/models/video_preview.dart';
import 'package:focubili/core/router/app_router.dart';
import 'package:focubili/features/player/player_page.dart';
import 'search_content_filter_test.dart' show FilterPages, result;

class _Search extends FilterPages {
  String? keyword;
  final opened = <String>[];

  @override
  Future<VideoSearchPage> searchVideos(
    String keyword, {
    int page = 1,
    VideoSearchFilter filter = const VideoSearchFilter(),
  }) async {
    this.keyword = keyword;
    return VideoSearchPage(
      page: page,
      totalPages: 1,
      results: [
        result('第一项'),
        result('第二项', bvid: 'BV1xx411c7mD'),
      ],
    );
  }

  @override
  Future<VideoPreview> lookupVideo(String input) async {
    opened.add(input);
    return VideoPreview.placeholder();
  }
}

void main() {
  testWidgets('听视频只作用于点播路由，手动打开仍为视频', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final context = tester.element(find.byType(ScaffoldMessenger));
    final video = VideoPreview.placeholder();
    for (final args in <Object>[ListeningLaunchRequest(video), video]) {
      final route =
          AppRouter.onGenerateRoute(
                RouteSettings(name: AppRoutes.player, arguments: args),
              )
              as MaterialPageRoute<void>;
      final page = route.builder(context) as PlayerPage;
      expect(page.video, same(video));
      expect(page.initialAudioOnly, args is ListeningLaunchRequest);
      route.dispose();
    }
  });

  testWidgets('Siri 点播按原关键词查询，只打开第一项并请求听视频', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = SearchPageController();
    final service = _Search();
    Object? launch;
    await tester.pumpWidget(
      MaterialApp(
        home: SearchPage(controller: controller, service: service),
        onGenerateRoute: (settings) {
          launch = settings.arguments;
          return MaterialPageRoute<void>(builder: (_) => const SizedBox());
        },
      ),
    );
    await tester.pumpAndSettle();
    final request = controller.playFirst('  雨声 白噪音  ');
    await tester.pumpAndSettle();
    expect(await request, isTrue);
    expect(service.keyword, '雨声 白噪音');
    expect(service.opened, ['BV1GJ411x7h7']);
    expect(launch, isA<ListeningLaunchRequest>());
  });
}
