# 阶段 8 扩展验收记录

2026-12-28 · Android 本地测试版 `0.1.1-test.3+4` · **阶段 8 真机测试与清理已完成，待项目负责人确认**

GitHub 上已发布的 [v0.1.1-test.1](https://github.com/caikuicankui/ebbinghaus-notes/releases/tag/v0.1.1-test.1) 保持原样。本轮只在本地准备 APK 和对应源码。没有改动数据库结构、已有复习周期或项目 MIT 授权。

## 在手机上怎么试

重要笔记请先备份。普通备份未加密，应存放在自己掌控的位置。此包与上一测试版使用同一测试证书，支持覆盖升级。若手机报告签名冲突，保留原应用和数据，先核对来源和签名。

1. 在「我的 → 桌面小组件」添加「待复习数量」和「今日进度」。如果点击没有反应，可检查手机系统中本应用的「桌面快捷方式」权限，也可以长按桌面空白处选择小组件。两个组件都以当前知识库为准。前者点击进入待复习队列，后者回到首页。没有任务时也能进入首页。
2. **从 test.3 起移除应用锁。** 原来设置过密码的用户升级后无需输入旧密码，首次启动会清除旧密码验证信息和生物识别开关记录。若需要限制访问，请在升级前为应用开启手机系统提供的应用锁（如支持）。应用不会自行开启或调整系统锁。
3. 在「我的 → 版本与更新」点「检查更新」。只有主动检查或打开自动检查才会联系 GitHub。自动检查默认关闭，开启后在打开应用时最多每 24 小时一次。当前公开版本比本地测试包旧，预期无升级按钮。将来有新版时由用户选择下载，并由 Android 系统确认安装。
4. 「我的 → AI 辅助」默认关闭。仅在需要时填写自己信任的 HTTPS 对话接口、模型和密钥。打开一条笔记，点星形图标，选择文字或明确选择全部。发送前核对服务地址、模型、指令、实际选区和第三方费用提示。取消不会发送。生成内容可以修改、放弃或另存成新笔记，原文不变。卡片和题目以可编辑的文字草稿呈现，保存不会自动导入题库或启动复习计划。

## 实现范围和原因

- `lib/app.dart`、`lib/features/widgets/`、`lib/features/review/presentation/` 和 Android 的 `WidgetBridge.kt`、布局及双语资源负责刷新。切库和完成复习时立即同步，避免保留上一库的数字。读取失败时提示刷新。桌面只显示计数或通用提示，逾期与今日待办分开。页面跳转会收起即时生效的设置页，保留编辑和导入确认界面。
- 按项目负责人确认的变更，删除应用锁页面、原生验证逻辑、旧语言资源和 Android 生物识别权限。Android 入口仅清除旧的专用偏好文件 `application_lock`。通知、小组件和分享待应用回到前台后处理。无需迁移数据库，不读取系统密码或生物识别信息。
- `lib/features/updates/`、`lib/features/settings/` 和 `lib/l10n/` 增加更新与隐私说明。使用原依赖树中的 `pub_semver 2.2.1` 比较版本，避免把 test.10 误判为早于 test.2。稳定版只查正式发布，测试版也查预发布。只提供目标仓库、对应标签下已上传的 APK 链接。
- `lib/features/ai/` 与笔记详情接入总结、提取知识点、记忆卡片、选择题、填空题、解释与 Markdown 整理。按确认时的选区发送，配置变化时停止。密钥沿用 Android 安全存储。更新了自动化测试、依赖声明及源码打包脚本。

## 实跑结果

| 检查 | 结果 |
| --- | --- |
| 格式、静态分析和回归 | 90 个 Dart 文件无需修改，静态分析通过，94 项测试通过。移除 4 项旧应用锁测试，增加 2 项中英文设置页回归测试。 |
| Android 14 真机 | 小米 22041211AC，API 34。用包名带 `.stage8qa` 的独立 Profile 构建和合成笔记验证。与用户应用使用独立存储，未更改手机时钟。将学习日期选为昨天，默认计划今天有 1 条任务。 |
| 旧版升级 | 在 test.2 独立包设置临时密码，确认旧偏好文件存在，覆盖安装 test.3 后直接进入首页。确认旧验证文件及备份文件均不存在，设置页不再有应用锁。今天待复习数量、原笔记正文与未完成进度保留。 |
| 手机桌面 | 在小米系统中，仅对 QA8 开启「桌面快捷方式」后两种组件添加成功。test.2 点击进度组件可从设置回到首页。升级到 test.3 后两个组件显示 1 条待复习、进度 0 / 1。点待复习组件直接打开原合成笔记的复习卡，没有密码框。已增加小米权限提示。 |
| 手动检查更新 | test.3 自动检查默认关闭。手动检查从 GitHub 取得 v0.1.1-test.1 和最新说明，未提示降级。 |
| 真机通知 | 在 QA8 内设置 20:50 提醒。USB 中断后，20:58 重连时系统通知栏仍有 1 条属于独立包的到期通知。点开后直接进入合成笔记的复习卡，标题和正文正确，未出现密码框。确认通知已送达，无法确定实际送达的分钟。 |
| 真机复习与桌面刷新 | 点击「完成复习」后直接返回桌面，待复习数由 1 变为 0，进度由 0 / 1 变为 1 / 1。点击进度组件返回首页，待复习和逾期均为 0。强制停止 QA8 后点击空队列组件，应用冷启动回到首页，进度仍为 1 / 1，无残留到期通知。 |
| 真机分享 | 使用 Android 分享入口定向发送合成文本至 QA8，正常显示「选择目标知识库」。取消后回到首页，进度保持 1 / 1。 |
| 真机清理 | 仅卸载用户 0 的独立测试包 `org.ebbinghausnotes.ebbinghaus_notes.stage8qa`。包列表与桌面均已核对，QA8 图标及两个组件已移除，组件注册、待触发的唤醒提醒和活动通知均为 0。原应用仍为 test.2，版本号 3，更新时间和测试前一致，没有覆盖安装或操作原应用的笔记。 |
| 签名后的交付包 | Android 17（API 37，x86_64）只读模拟器临时用户下，test.2 新建合成笔记，使用 test.3 覆盖安装，标题、正文和计划均保留。仅在模拟器授权通知并将时间移到次日 09:00 前。系统投递提醒，点击后直接显示复习卡和正确正文，完成后首页进度为 1 / 1。冷启动接收合成分享可直接选择目标库，取消后退出。已恢复模拟器时间并关闭只读实例。 |
| 既往模拟器验证 | Android 17（API 37，x86_64）只读模拟器的临时用户。test.1 升至 test.2 后保留笔记和计划，已验证拒绝通知、跨日复习、桌面组件刷新、分享及联网检查。已恢复模拟器时间并关闭临时环境。 |

AI 使用模拟服务验证，无真实第三方请求或费用。没有公开更高版本供实际下载升级。构建工具仍提示可选 CupertinoIcons 字体未打包，应用直接引用 Material 图标，本轮已检查页面未发现缺图标。阶段 8 验收确认后再开始阶段 9 可用性测试。

## 构建和核对

使用 Flutter 3.50.1、Dart 3.14.0、Android SDK 37、Build Tools 36.0.0 和 Android Studio 自带 JDK。最低 Android 7.0，目标 API 36。解压对应源码，在含 pubspec.yaml 的目录打开 PowerShell。首次构建需要联网下载依赖或已有缓存。

```powershell
flutter pub get
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --release --no-pub '--target-platform=android-arm,android-arm64,android-x64'
python tool/package_test_source.py
```

构建使用 pubspec.yaml 中的版本。自行构建的 Release 需要签名后才能安装，交付的 APK 已完成测试签名。若需要自行签名，先确保已配置 JDK、Android SDK 和自己的测试密钥。以下示例使用本机调试密钥，未生成时可先运行 `flutter build apk --debug`。按提示输入本机密钥库密码，勿分发密钥或凭据。不同签名不能直接覆盖安装。

```powershell
$tools = Join-Path $env:LOCALAPPDATA 'Android/Sdk/build-tools/36.0.0'
$apk = 'build/app/outputs/flutter-apk/app-release.apk'
$signed = 'Ebbinghaus-0.1.1-test.3.apk'
& "$tools/zipalign.exe" -c -P 16 4 $apk
& "$tools/apksigner.bat" sign --ks "$HOME/.android/debug.keystore" --ks-key-alias androiddebugkey --v4-signing-enabled false --out $signed $apk
& "$tools/apksigner.bat" verify --verbose --print-certs $signed
& "$tools/aapt.exe" dump badging $signed
Get-FileHash -Algorithm SHA256 $signed
```

本地交付文件 `Ebbinghaus-0.1.1-test.3.apk` 共 75,870,222 字节。已通过 16 KiB 对齐、APK v2 / v3 签名、包名、版本及 arm64-v8a、armeabi-v7a、x86_64 三种架构核验。清单无生物识别或指纹权限。使用与 test.1 和 test.2 相同的测试证书。

APK SHA-256 为 `6420693eb04bfc055d2d1cb0da4db4f7b07e703ba65928f35f289e25ab29bbc7`。自行构建或重新签名会产生不同的校验值。
