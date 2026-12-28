import 'package:flutter/services.dart';

class ReminderAlarm {
  const ReminderAlarm({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    this.vaultId,
    this.taskId,
    this.daily = false,
  });
  final String id, kind, title, body;
  final String? vaultId, taskId;
  final bool daily;
  final DateTime at;

  Map<String, Object?> toMap() {
    final local = at.toLocal();
    return {
      'id': id,
      'kind': kind,
      'title': title,
      'body': body,
      'vaultId': ?vaultId,
      'taskId': ?taskId,
      'daily': daily,
      'instant': at.millisecondsSinceEpoch,
      'wall': [
        local.year,
        local.month,
        local.day,
        local.hour,
        local.minute,
        local.second,
      ],
    };
  }
}

abstract final class ReminderPlatform {
  static const _channel = MethodChannel('ebbinghaus/reminders');

  static Future<bool> permission() => _allowed('permission');
  static Future<bool> requestPermission() => _allowed('requestPermission');
  static Future<bool> _allowed(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> replace(
    List<ReminderAlarm> alarms, {
    bool sound = true,
    bool vibrate = true,
    int? quietStart,
    int? quietEnd,
  }) async {
    try {
      await _channel.invokeMethod<void>('replace', {
        'alarms': [for (final a in alarms) a.toMap()],
        'sound': sound,
        'vibrate': vibrate,
        'quietStart': quietStart,
        'quietEnd': quietEnd,
      });
    } on MissingPluginException {
      return;
    }
  }

  static Future<void> listen(void Function(Map<String, String>) onTap) async {
    void deliver(dynamic value) {
      if (value is Map) onTap(Map<String, String>.from(value));
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'tap') deliver(call.arguments);
    });
    try {
      deliver(await _channel.invokeMethod<Object?>('listen'));
    } on MissingPluginException {
      return;
    }
  }
}
