import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focubili/services/siri_shortcut_service.dart';

/// 记录 Siri 平台通道上由 Dart 发往原生侧的调用。
void _mockNativeCalls(List<MethodCall> calls, {Object? pending}) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(const MethodChannel('focubili/siri'), (
        MethodCall call,
      ) async {
        calls.add(call);
        if (call.method == 'getPendingRequest') return pending;
        return null;
      });
}

/// 模拟原生插件在应用运行期间主动推送一条 Siri 请求。
Future<void> _pushNativeRequest(Map<String, Object?> arguments) async {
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
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('focubili/siri'), null);
  });

  test('解析搜索和播放请求并拒绝无效负载', () {
    final SiriShortcutRequest? search = SiriShortcutRequest.tryParse(
      <String, Object?>{'id': 'a', 'action': 'search', 'query': ' 晴天 '},
    );
    expect(search?.id, 'a');
    expect(search?.action, SiriShortcutAction.search);
    expect(search?.query, '晴天');

    final SiriShortcutRequest? play = SiriShortcutRequest.tryParse(
      <String, Object?>{'action': 'play', 'query': '周杰伦'},
    );
    expect(play?.id, 'play:周杰伦');
    expect(play?.action, SiriShortcutAction.play);

    expect(SiriShortcutRequest.tryParse(null), isNull);
    expect(SiriShortcutRequest.tryParse('search'), isNull);
    expect(
      SiriShortcutRequest.tryParse(<String, Object?>{
        'action': 'unknown',
        'query': '晴天',
      }),
      isNull,
    );
    expect(
      SiriShortcutRequest.tryParse(<String, Object?>{
        'action': 'search',
        'query': '   ',
      }),
      isNull,
    );
  });

  test('运行期推送按请求标识去重并向原生确认', () async {
    final List<MethodCall> calls = <MethodCall>[];
    _mockNativeCalls(calls);
    final SiriShortcutService service = SiriShortcutService();
    addTearDown(service.dispose);
    final List<SiriShortcutRequest> received = <SiriShortcutRequest>[];
    service.setHandler(received.add);

    const Map<String, Object?> payload = <String, Object?>{
      'id': 'request-1',
      'action': 'play',
      'query': '晴天',
    };
    await _pushNativeRequest(payload);
    await _pushNativeRequest(payload);
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(1));
    expect(received.single.action, SiriShortcutAction.play);
    expect(received.single.query, '晴天');
    expect(
      calls.where(
        (MethodCall call) =>
            call.method == 'clearPendingRequest' &&
            call.arguments == 'request-1',
      ),
      hasLength(2),
    );
  });

  test('启动或恢复时读取并消费原生暂存的请求', () async {
    final List<MethodCall> calls = <MethodCall>[];
    _mockNativeCalls(
      calls,
      pending: <String, Object?>{
        'id': 'pending-1',
        'action': 'search',
        'query': '周杰伦',
      },
    );
    final SiriShortcutService service = SiriShortcutService();
    addTearDown(service.dispose);
    final List<SiriShortcutRequest> received = <SiriShortcutRequest>[];
    service.setHandler(received.add);

    await service.takePendingRequest();
    await service.takePendingRequest();

    expect(received, hasLength(1));
    expect(received.single.action, SiriShortcutAction.search);
    expect(received.single.query, '周杰伦');
    expect(
      calls.where((MethodCall call) => call.method == 'getPendingRequest'),
      hasLength(2),
    );
    // 重复读取同一待处理请求时只分发一次，但仍会确认清理。
    expect(
      calls.where((MethodCall call) => call.method == 'clearPendingRequest'),
      hasLength(2),
    );
  });

  test('原生通道未注册时安全忽略', () async {
    final SiriShortcutService service = SiriShortcutService();
    addTearDown(service.dispose);
    service.setHandler((_) {});
    await expectLater(service.takePendingRequest(), completes);
  });
}
