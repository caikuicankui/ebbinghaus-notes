import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../library/library_context.dart';
import '../review/domain/scheduler.dart';
import 'reminder_platform.dart';

// 仅在首次启用时写入，避免升级时更改旧版用户的每日、逾期和归档设置。
const _firstPlanOptions = {
  'due': true,
  'daily': false,
  'overdue': false,
  'archive': false,
};

bool reminderOption(SharedPreferences prefs, String key) {
  final value = prefs.getBool('reminder.$key');
  if (value != null) return value;
  if (!prefs.containsKey('reminder.enabled') &&
      _firstPlanOptions.containsKey(key)) {
    return _firstPlanOptions[key]!;
  }
  return !const {'enabled', 'due', 'quiet', 'task'}.contains(key);
}

/// 仅在首次配置时返回 true。系统授权独立于应用内偏好，拒绝后只能手动重试。
Future<bool> enablePlanRemindersOnce(SharedPreferences prefs) async {
  const master = 'reminder.enabled';
  if (prefs.containsKey(master)) return false;
  try {
    for (final entry in _firstPlanOptions.entries) {
      final key = 'reminder.${entry.key}';
      if (prefs.containsKey(master)) return false;
      if (!prefs.containsKey(key) && !await prefs.setBool(key, entry.value)) {
        return false;
      }
    }
    // 异步写入期间可能又保存了笔记，或用户已经手动关闭通知。
    if (prefs.containsKey(master) || !await prefs.setBool(master, true)) {
      return false;
    }
    await ReminderPlatform.requestPermission();
  } on PlatformException {
    // 系统无法弹出权限申请时不影响笔记保存，后续可从通知设置重试。
    return prefs.getBool(master) == true;
  }
  return true;
}

Future<void> syncReminders(
  SharedPreferences prefs,
  Future<Catalog> Function() catalog,
  AppLocalizations l, {
  DateTime? clock,
}) async {
  bool on(String key) => reminderOption(prefs, key);
  final alarms = <ReminderAlarm>[];
  if (on('enabled')) {
    final c = await catalog();
    final now = clock ?? DateTime.now(), today = dateOnly(now);
    final minute = prefs.getInt('reminder.minute') ?? 540;
    DateTime time(String day) {
      final d = DateTime.parse(day);
      return DateTime(d.year, d.month, d.day, minute ~/ 60, minute % 60);
    }

    final first = time(today).isAfter(now) ? today : addDays(today, 1);
    for (final v in c.choices) {
      final vault = await c.store.vault(v.id);
      void add(
        String kind,
        String id,
        DateTime at,
        String body, {
        String? task,
        bool daily = false,
      }) => alarms.add(
        ReminderAlarm(
          id: '${v.id}/$kind/$id',
          kind: kind,
          at: at,
          title: l.appTitle,
          body: body,
          vaultId: v.id,
          taskId: task,
          daily: daily,
        ),
      );
      if (on('daily')) {
        add('daily', 'daily', time(first), l.sixDaily, daily: true);
      }
      // 每日或逐项已覆盖复习日。默认按库、按日期汇总，无需读取笔记正文。
      final byDate = on('due') && !on('daily') && !on('task');
      if (byDate || on('overdue')) {
        final dates = [
          for (final row in await vault.schedules.widgetCounts())
            if ((row['pending'] as int) > 0) row['day'] as String,
        ]..sort();
        if (byDate) {
          for (final date in dates) {
            final at = time(date);
            if (at.isAfter(now)) add('due', date, at, l.sixDueBody);
          }
        }
        if (dates.isNotEmpty && on('overdue')) {
          final late = addDays(dates.first, 1);
          add(
            'overdue',
            'late',
            time(first.compareTo(late) > 0 ? first : late),
            l.sixOverdue,
            daily: true,
          );
        }
      }
      if (on('task')) {
        for (final t in await vault.schedules.tasks(includeSnapshot: false)) {
          if (t['status'] != 'pending' || t['planStatus'] != 'active') continue;
          if (time(t['due']).isAfter(now)) {
            add('task', t['id'], time(t['due']), l.sixItem, task: t['id']);
          }
        }
      }
      if (on('archive')) {
        final dates =
            (await vault.archive.candidates())
                .map((r) => r['next'])
                .whereType<String>()
                .toList()
              ..sort();
        if (dates.isNotEmpty) {
          add(
            'archive',
            'archive',
            time(first.compareTo(dates.first) > 0 ? first : dates.first),
            l.sixLong,
            daily: true,
          );
        }
      }
      if (on('focus')) {
        final end = await vault.focus.deadline();
        if (end != null && end.isAfter(now)) {
          add('focus', 'focus', end, l.sixTimer);
        }
      }
    }
  }
  await ReminderPlatform.replace(
    alarms,
    sound: on('sound'),
    vibrate: on('vibrate'),
    quietStart: on('quiet') ? prefs.getInt('reminder.from') ?? 1320 : null,
    quietEnd: on('quiet') ? prefs.getInt('reminder.until') ?? 420 : null,
  );
}
