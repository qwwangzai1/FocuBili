import 'dart:async';

import 'package:flutter/services.dart';

/// Siri 快捷指令请求的动作类型。
enum SiriShortcutAction { search, play }

/// 一条由 iOS App Intents 传入的搜索或直接播放请求。
class SiriShortcutRequest {
  const SiriShortcutRequest({
    required this.id,
    required this.action,
    required this.query,
  });

  /// 原生侧生成的请求标识，用于对重复投递进行去重。
  final String id;
  final SiriShortcutAction action;
  final String query;

  /// 从平台通道参数解析请求；字段无效时返回空值。
  static SiriShortcutRequest? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final Object? actionValue = raw['action'];
    final Object? queryValue = raw['query'];
    final Object? idValue = raw['id'];
    if (actionValue is! String || queryValue is! String) return null;
    final SiriShortcutAction? action = switch (actionValue) {
      'search' => SiriShortcutAction.search,
      'play' => SiriShortcutAction.play,
      _ => null,
    };
    final String query = queryValue.trim();
    if (action == null || query.isEmpty) return null;
    return SiriShortcutRequest(
      id: idValue is String && idValue.isNotEmpty
          ? idValue
          : '${action.name}:$query',
      action: action,
      query: query,
    );
  }
}

/// 通过 `focubili/siri` 平台通道接收 iOS App Intents 发出的搜索与播放请求。
class SiriShortcutService {
  SiriShortcutService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'focubili/siri';
  final MethodChannel _channel;
  final List<String> _recentRequestIds = <String>[];
  ValueChanged<SiriShortcutRequest>? _handler;
  bool _disposed = false;

  /// 注册回调并开始接收原生侧转发的新请求。
  void setHandler(ValueChanged<SiriShortcutRequest> handler) {
    _handler = handler;
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  /// 读取并消费启动或回到前台时原生侧暂存的请求；其他平台安全返回。
  Future<void> takePendingRequest() async {
    if (_disposed) return;
    try {
      final Object? raw = await _channel.invokeMethod<Object?>(
        'getPendingRequest',
      );
      if (_disposed) return;
      final SiriShortcutRequest? request = SiriShortcutRequest.tryParse(raw);
      if (request != null) {
        unawaited(_acknowledge(request.id));
        _dispatch(request);
      }
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  /// 处理运行期间原生主动推送的新请求。
  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method != 'onSiriRequest') return;
    final SiriShortcutRequest? request = SiriShortcutRequest.tryParse(
      call.arguments,
    );
    if (request == null) return;
    unawaited(_acknowledge(request.id));
    _dispatch(request);
  }

  Future<void> _acknowledge(String id) async {
    try {
      await _channel.invokeMethod<void>('clearPendingRequest', id);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  /// 忽略同一条请求的重复投递，并只保留最近请求标识用于去重。
  void _dispatch(SiriShortcutRequest request) {
    if (_disposed || _recentRequestIds.contains(request.id)) return;
    _recentRequestIds.add(request.id);
    if (_recentRequestIds.length > 20) {
      _recentRequestIds.removeAt(0);
    }
    _handler?.call(request);
  }

  /// 解除回调并释放平台方法处理器。
  void dispose() {
    _disposed = true;
    _handler = null;
    _channel.setMethodCallHandler(null);
  }
}
