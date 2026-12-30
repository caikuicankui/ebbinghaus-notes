# 参与艾宾浩斯的笔记

欢迎反馈使用中遇到的问题、提出改进建议，也欢迎修订文档、翻译或提交代码。参与反馈不需要搭建开发环境。

## 反馈与建议

先在 [GitHub 问题区](https://github.com/caikuicankui/ebbinghaus-notes/issues) 搜索相似问题。已有讨论时，可以补充你的复现条件。新问题请选择「问题反馈」或「功能建议」模板。

- 报错请写明应用版本、手机型号、Android 版本、复现步骤和预期结果。涉及复习日期时，请写明学习日、上次计划日、实际完成日和时区。
- 建议请描述具体场景、目前的操作和希望改善的地方。例如，读一篇很长的笔记时，返回列表后希望能回到之前的阅读位置。
- 公开反馈请使用虚构笔记。剪掉截图中的通知、账号和私人内容。不要提交真实备份、数据库、完整日志、密钥或签名材料。怀疑存在隐私或安全问题时，请勿公开可被滥用的细节。

## 开发前

阅读[产品需求](PRD.md)、[开发阶段与验收条件](CODEX_PROMPT.md)和[仓库规范](AGENTS.md)。涉及数据迁移、兼容性、隐私、架构或许可的改动，请先说明用户影响、回退方案和验证方法，等项目负责人确认后再实施。不要在存有真实笔记的知识库中试验迁移、覆盖或删除。

## 在本地验证

准备 Flutter、Android SDK 和 JDK。在包含 `pubspec.yaml` 的项目根目录运行以下命令。先用 `flutter doctor -v` 确认 Android 工具链可用。首次获取依赖或构建可能需要联网。

```sh
flutter doctor -v
flutter pub get
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test tool/stage9_sample.dart
flutter analyze --no-pub
flutter test --no-pub --reporter expanded --concurrency=3
flutter build apk --release --no-pub --target-platform=android-arm,android-arm64,android-x64
```

格式检查只报告差异。用 `dart format` 加上你修改过的文件路径即可调整格式。修改本地化文案时请同步更新 `lib/l10n/app_zh.arb` 和 `lib/l10n/app_en.arb`，再运行 `flutter gen-l10n`。构建成功只说明生成了 APK，安装还需签名。不同签名不能直接覆盖现有应用，请使用隔离的测试环境。

## 提交改动

1. 为一个明确问题准备一组相关改动。说明出现问题的原因、用户可见的变化和可能的影响。修复缺陷时尽量附上能重现问题的回归测试。
2. 用合成数据测试。日期与随机场景固定时间和随机种子。页面变化请检查中英文、深浅主题、放大字号和必要的读屏操作。涉及提醒、分享或桌面小组件时请记录实际测试设备。
3. 在合并请求中列出运行过的命令、通过与失败的项目、未测项及原因。涉及新依赖、图标、字体或其他素材时，请记录来源、许可和所需署名。
4. 检查待提交文件，不要上传机器路径、私人数据、签名文件、访问令牌或构建产物。发布、打标签和上传安装包由项目负责人单独确认。

本项目的代码贡献采用 [MIT 许可](LICENSE)。请只提交你有权提供的内容，保留第三方组件原有的版权和许可声明。
