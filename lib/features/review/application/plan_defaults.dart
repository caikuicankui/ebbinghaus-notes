import 'dart:convert';

import '../domain/scheduler.dart';

typedef PlanOptions = Map<String, dynamic>;

// 以自定义周期存储预设，旧版的固定周期、备份和逾期重算可继续使用。
PlanOptions planCycle(String selection, List<int> offsets) => {
  'mode': selection == 'ebbinghaus' ? 'custom' : selection,
  if (selection == 'ebbinghaus') 'preset': 'ebbinghaus',
  'offsets': switch (selection) {
    'ebbinghaus' => ebbinghausOffsets,
    'custom' => offsets,
    _ => fixedOffsets,
  },
};

String planSelection(PlanOptions settings) =>
    settings['mode'] == 'custom' && settings['preset'] == 'ebbinghaus'
    ? 'ebbinghaus'
    : settings['mode'] as String;

String subjectPlanKey(String vaultId, String subject) =>
    'review.subject.$vaultId.$subject';

PlanOptions planDefaults(
  String? Function(String) read, {
  required String vaultId,
  required String subject,
}) {
  final options = <String, dynamic>{
    ...planCycle('ebbinghaus', ebbinghausOffsets),
    'policy': 'keep',
    'practice': 'reading',
    'longDays': 30,
    'longEnabled': false,
    'optionalRating': false,
    'minStreak': 3,
    'minInterval': 30,
  };
  // 备份中的偏好可能不完整。失效字段沿用上一级，避免影响笔记自动保存。
  for (final key in [
    'review.defaults',
    if (subject.isNotEmpty) subjectPlanKey(vaultId, subject),
  ]) {
    final raw = read(key);
    if (raw == null) continue;
    try {
      final v = jsonDecode(raw);
      if (v is! PlanOptions) continue;
      if (const ['custom', 'fixed', 'smart'].contains(v['mode'])) {
        final selection = planSelection(v);
        final offsets = selection == 'custom'
            ? (v['offsets'] as List).cast<int>().toList()
            : fixedOffsets;
        if (selection == 'custom') {
          validateReviewOffsets(offsets);
        }
        options.remove('preset');
        options.addAll(planCycle(selection, offsets));
      }
      if (const ['keep', 'defer', 'recalculate'].contains(v['policy'])) {
        options['policy'] = v['policy'];
      }
      if (const ['reading', 'questions'].contains(v['practice'])) {
        options['practice'] = v['practice'];
      }
      for (final field in ['longEnabled', 'optionalRating']) {
        if (v[field] is bool) options[field] = v[field];
      }
      for (final field in ['longDays', 'minStreak', 'minInterval']) {
        final value = v[field];
        if (value is int &&
            value > 0 &&
            (field != 'longDays' || value <= 36500)) {
          options[field] = value;
        }
      }
    } on FormatException {
      continue;
    } on ArgumentError {
      continue;
    } on TypeError {
      continue;
    }
  }
  return options;
}
