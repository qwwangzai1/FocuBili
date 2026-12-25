import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focubili/core/router/app_router.dart';
import 'package:focubili/features/focus/focus_timer_controller.dart';
import 'package:focubili/features/focus/focus_timer_scope.dart';
import 'package:focubili/features/search/search_page.dart';
import 'package:focubili/features/shell/main_shell.dart';

/// 记录主框架收到的 Siri 请求，避免测试访问真实网络。
class _RecordingSearchController extends SearchPageController {
  final List<String> searches = <String>[];
  final List<String> plays = <String>[];

  @override
  Future<bool> search(String query) async {
    searches.add(query);
    return true;
  }

  @override
  Future<bool> playFirst(String query) async {
    plays.add(query);
    return true;
  }
}

/// 以手机尺寸创建 iOS 精简首页主框架。
Future<FocusTimerController> _pumpIosCleanShell(
  WidgetTester tester, {
  SearchPageController? controller,
}) async {
  await tester.binding.setSurfaceSize(const Size(420, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final FocusTimerController focusController = FocusTimerController(
    tickInterval: const Duration(days: 1),
  );
  addTearDown(focusController.dispose);
  await focusController.initialize();
  await tester.pumpWidget(
    MaterialApp(
      onGenerateRoute: AppRouter.onGenerateRoute,
      home: FocusTimerScope(
        controller: focusController,
        child: MainShell(iosCleanHome: true, searchController: controller),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return focusController;
}

/// 触发运行中的原生 Siri 请求推送。
Future<void> _pushSiriRequest(Map<String, Object?> arguments) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'focubili/siri',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('onSiriRequest', arguments),
        ),
        (ByteData? _) {},
      );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('focubili/siri'), (
          MethodCall call,
        ) async {
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('focubili/siri'), null);
  });

  testWidgets('iOS 首页直接展示搜索框且不加载推荐首页', (tester) async {
    await _pumpIosCleanShell(tester);

    expect(find.byKey(const Key('search-input-field')), findsOneWidget);
    expect(find.byKey(const Key('search-profile-button')), findsOneWidget);
    expect(find.byKey(const Key('home-start-search')), findsNothing);
    expect(find.byKey(const Key('home-profile-button')), findsNothing);
    expect(find.byKey(const Key('search-back-button')), findsNothing);
  });

  testWidgets('搜索页右上角可进入我的并返回搜索', (tester) async {
    await _pumpIosCleanShell(tester);

    await tester.tap(find.byKey(const Key('search-profile-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-back-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-back-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-input-field')), findsOneWidget);
    expect(find.byKey(const Key('search-profile-button')), findsOneWidget);
  });

  testWidgets('横屏工作台只保留搜索和我的两个入口', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1067, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final FocusTimerController focusController = FocusTimerController(
      tickInterval: const Duration(days: 1),
    );
    addTearDown(focusController.dispose);
    await focusController.initialize();
    await tester.pumpWidget(
      MaterialApp(
        onGenerateRoute: AppRouter.onGenerateRoute,
        home: FocusTimerScope(
          controller: focusController,
          child: const MainShell(iosCleanHome: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder rail = find.byKey(const Key('workspace-navigation-rail'));
    expect(rail, findsOneWidget);
    expect(find.descendant(of: rail, matching: find.text('首页')), findsNothing);
    expect(
      find.descendant(of: rail, matching: find.text('搜索')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rail, matching: find.text('我的')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('workspace-navigation-open-about')),
      findsNothing,
    );
    expect(find.byKey(const Key('search-profile-button')), findsOneWidget);

    await tester.tap(find.descendant(of: rail, matching: find.text('我的')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-workspace-layout')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Siri 请求切回搜索页并执行搜索或播放', (tester) async {
    final _RecordingSearchController controller = _RecordingSearchController();
    await _pumpIosCleanShell(tester, controller: controller);

    await tester.tap(find.byKey(const Key('search-profile-button')));
    await tester.pumpAndSettle();
    await _pushSiriRequest(<String, Object?>{
      'id': 'req-play',
      'action': 'play',
      'query': '晴天',
    });
    await tester.pump();
    await tester.pumpAndSettle();

    expect(controller.plays, <String>['晴天']);
    expect(find.byKey(const Key('search-input-field')), findsOneWidget);

    await _pushSiriRequest(<String, Object?>{
      'id': 'req-search',
      'action': 'search',
      'query': '周杰伦',
    });
    await tester.pump();
    await tester.pumpAndSettle();
    expect(controller.searches, <String>['周杰伦']);
  });
}
