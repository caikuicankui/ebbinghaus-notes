import 'package:flutter/services.dart';

import '../library/library_context.dart';

class WidgetPlatform {
  static const _channel = MethodChannel('ebbinghaus/widgets');

  static Future<void> listen(Future<void> Function(String target) onTap) async {
    Future<void> dispatch(Object? target) async {
      if (target == 'review' || target == 'home') await onTap(target as String);
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'tap') await dispatch(call.arguments);
    });
    try {
      await dispatch(await _channel.invokeMethod<String>('listen'));
    } on MissingPluginException {
      return;
    }
  }

  static void detach() => _channel.setMethodCallHandler(null);

  static Future<bool> pin(String kind) async {
    if (kind != 'home' && kind != 'review') return false;
    try {
      return await _channel.invokeMethod<bool>('pin', kind) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

// 较慢的旧库查询不能覆盖换库或复习提交后的计数。
int _generation = 0;
Future<void> syncWidgets(Future<Catalog> Function() catalog) async {
  final generation = ++_generation;
  List<Map<String, dynamic>>? counts;
  try {
    final c = await catalog();
    final vault = await c.store.vault(c.active);
    counts = await vault.schedules.widgetCounts();
  } finally {
    // 读取失败时清空旧库缓存并显示刷新提示。空列表明确表示当前库没有任务。
    if (generation == _generation) {
      try {
        await WidgetPlatform._channel.invokeMethod<void>('sync', counts);
      } on MissingPluginException {
        // 非 Android 环境无需刷新桌面。
      }
    }
  }
}
