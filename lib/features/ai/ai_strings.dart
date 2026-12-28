import 'package:material_ui/material_ui.dart';

extension AiStrings on BuildContext {
  String ai(String zh, String en) =>
      Localizations.localeOf(this).languageCode == 'zh' ? zh : en;
  List<String> get aiTasks => [
    ai('总结知识', 'Summarize the material'),
    ai('提取知识点', 'Extract key concepts'),
    ai('生成正反面记忆卡片', 'Generate front-and-back flashcards'),
    ai('生成选择题、选项与答案', 'Generate multiple-choice questions with answers'),
    ai('生成填空题与答案', 'Generate fill-in-the-blank questions with answers'),
    ai('解释所选知识', 'Explain the selected material'),
    ai('整理为 Markdown 笔记', 'Organize as Markdown notes'),
  ];
  String get aiError => ai(
    '操作失败，请检查服务地址、模型、密钥和网络后重试。',
    'Check the endpoint, model, key and connection, then try again.',
  );
}
