import 'package:flutter/services.dart';

import 'exchange_file.dart';

abstract final class ExchangePlatform {
  static const _channel = MethodChannel('ebbinghaus/exchange');

  static List<ExchangeFile> _files(Object? input) => [
    for (final file in input as List? ?? const [])
      ExchangeFile(file['name'] as String, file['bytes'] as Uint8List),
  ];

  static Future<List<ExchangeFile>> pick() async =>
      _files(await _channel.invokeMethod<Object?>('pick'));

  static Future<bool> save(String name, Uint8List bytes) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': name,
        'bytes': bytes,
      }) ??
      false;

  static Future<void> listen(
    void Function(List<ExchangeFile>) receive, {
    void Function()? onError,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'share') receive(_files(call.arguments));
      if (call.method == 'shareError') onError?.call();
    });
    try {
      await _channel.invokeMethod<void>('listen');
    } on MissingPluginException {
      // 非 Android 平台没有系统分享入口。
    }
  }

  static Future<bool> chooseBackupDirectory() async =>
      await _channel.invokeMethod<bool>('chooseDirectory') ?? false;

  static Future<bool> writeAutomatic(String name, Uint8List bytes) async =>
      await _channel.invokeMethod<bool>('automatic', {
        'name': name,
        'bytes': bytes,
      }) ??
      false;
}
