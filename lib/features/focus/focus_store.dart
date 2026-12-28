import 'package:flutter/services.dart';

import '../library/data/library_store.dart';

class FocusInstant {
  const FocusInstant(this.wall, {this.boot, this.tick});
  final DateTime wall;
  final int? boot;
  final int? tick;
  static Future<FocusInstant> now() async {
    try {
      final pair = await const MethodChannel('ebbinghaus/focus-clock')
          .invokeListMethod<int>('read');
      return FocusInstant(DateTime.now(), boot: pair?[0], tick: pair?[1]);
    } on MissingPluginException {
      return FocusInstant(DateTime.now());
    } on PlatformException {
      return FocusInstant(DateTime.now());
    }
  }
}

abstract class FocusStore {
  Future<Row?> current({FocusInstant? at});
  Future<DateTime?> deadline();
  Future<List<Row>> items();
  Future<List<Row>> days({FocusInstant? at});
  Future<void> start({
    required String id,
    required String mode,
    required String kind,
    int? minutes,
    String? subject,
    String? itemId,
    FocusInstant? at,
  });
  Future<void> change(String id, String action, {FocusInstant? at});
}
