# Android 预发布版的构建与核验

本次版本为 **0.1.1-test.6**，Android 构建号 **7**。从 [GitHub 预发布页](https://github.com/caikuicankui/ebbinghaus-notes/releases/tag/v0.1.1-test.6) 下载 APK、配套源码和校验清单。使用说明见[本次更新](RELEASE_NOTES.md)，功能与数据库结构见[架构说明](../ARCHITECTURE.md)，收集和处理的数据见[隐私说明](../../PRIVACY.md)。

## 拿到安装包后

1. 比对同批交付的校验清单。清单列出 APK、配套源码的 SHA-256 和对应 Git 提交。散列值能帮助发现文件传输损坏，安装来源和签名也需要核对。
2. 使用已有测试版的手机，先把备份存到应用之外并检查恢复预览。test.1 与 test.2 用户若开启过独立应用锁，请先阅读[访问控制变更](../../CHANGELOG.md)。应用从 test.3 起不再要求旧密码，升级会清理旧验证信息。
3. 在 Android 7.0 或更高版本上用系统安装器打开 APK。遇到签名冲突请保留原应用，核对来源和签名。不要为了绕过冲突而卸载含重要笔记的应用。

## 从零构建

以下命令在解压后的源码根目录运行。以能找到 `pubspec.yaml` 为准。使用 Flutter 3.50.1 stable（Dart 3.14.0）、Android SDK 37、Build Tools 36.0.0、NDK 28.2.13676358、Gradle 9.5.0。项目使用 Java 17 字节码目标，建议使用 Android Studio 自带 JDK。安装 Python 3.10 或以上版本用于检查和打包。Android 最低 API 24，目标 API 36。

先在 Android Studio 的 SDK Manager 安装上述 SDK、NDK、构建工具及 Android SDK Command-line Tools。安装 Flutter 后把它的 bin 目录加入 PATH，重新打开 PowerShell。运行 `flutter doctor -v` 查看设备与工具路径。首次构建需要联网下载依赖并按提示完成 SDK 配置。源码不附带本机 SDK 路径、签名密钥和用户数据。

```powershell
flutter doctor -v
flutter pub get --enforce-lockfile
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test tool/stage9_sample.dart
flutter analyze --no-pub
flutter test --no-pub --reporter expanded --concurrency=3
flutter build apk --release --no-pub '--target-platform=android-arm,android-arm64,android-x64'
python -X utf8 tool/check_licenses.py build/app/outputs/flutter-apk/app-release.apk
python -X utf8 tool/package_test_source.py
```

每条命令都应正常结束再继续。第一步依赖解析按锁文件获取确定版本，已缓存时可加 `--offline`。Flutter 会补齐本机 Gradle 启动文件。测试使用合成内容和临时数据库。通用 APK 同时包含 armeabi-v7a、arm64-v8a、x86_64。许可脚本检查包内资源和锁定依赖，源码脚本从白名单打包，相对路径写入压缩文件并核验内容。输出目录为 `build/deliverables`。

## 为自己的测试设备签名

Release 构建产物还需签名。下列 PowerShell 命令适用于已配置 Android SDK 和 JDK，并且已经有本机调试密钥的环境。首次本地调试可以通过 `flutter build apk --debug` 生成调试密钥。按工具提示输入本机密钥库密码，密钥只保存在自己控制的设备中。其他人以自己的密钥签名时，请用空白模拟器验证。

```powershell
$tools = Join-Path $env:LOCALAPPDATA 'Android/Sdk/build-tools/36.0.0'
$apk = 'build/app/outputs/flutter-apk/app-release.apk'
$signed = 'Ebbinghaus-0.1.1-test.6-local.apk'
& "$tools/zipalign.exe" -c -P 16 4 $apk
& "$tools/apksigner.bat" sign --ks "$HOME/.android/debug.keystore" --ks-key-alias androiddebugkey --v4-signing-enabled false --out $signed $apk
& "$tools/apksigner.bat" verify --verbose --print-certs $signed
& "$tools/zipalign.exe" -c -P 16 4 $signed
& "$tools/aapt.exe" dump badging $signed
Get-FileHash -Algorithm SHA256 $signed
```

核查应用标识 `org.ebbinghausnotes.ebbinghaus_notes`、版本和三种架构。自行构建、重新签名或更改文件换行方式都可能改变校验值。官方长期签名需要另行保管和确认，换用不兼容的证书会影响现有测试版的覆盖安装。

## 复测升级流程

在隔离环境安装同签名旧版，创建带正文并收藏的笔记。把学习日选为昨天，确认首页有一条待办。开始复习并暂停。用同包名、同签名且构建号更高的 APK 覆盖安装，重新打开检查正文、收藏和暂停会话。完成复习，关闭应用进程后再次打开，确认进度只增加一次，剩余计划日期仍正确。另测从旧备份恢复到新库、拒绝通知和 AI 未开启时的本地操作。避免以日常使用的笔记做测试。

## 本次主要改动

- `lib/features/library/data/library_backup.dart` 与 `lib/features/exchange/backup_page.dart` 统一筛选并恢复显示偏好，应用后刷新当前页面。旧备份没有的新字段沿用本机值。`test/backup_service_test.dart` 覆盖兼容性和无效输入。
- `lib/main.dart` 和 `pubspec.yaml` 将补充许可随包提供。`tool/check_licenses.py` 校验依赖和资源，`tool/package_test_source.py` 按白名单归档，避免混入本机配置、私人数据或签名材料。
- 仓库补齐变更记录、隐私说明、第三方声明、架构和构建说明、贡献指南、反馈模板与 Android 自动检查。候选包沿用旧测试签名，以验证用户可以在保留数据的情况下升级。

## 本轮本地验证

- 2026 年 12 月 30 日，Redmi K50（Android 14，1440 × 3200）。用独立 QA10 运行与应用相同的入口，仅区分包名和显示名称，使用合成笔记。test.5 中将学习日期选为 12 月 29 日，收藏并自动保存笔记，开始复习后暂停。升级 test.6 后能继续同一条复习，原文完整。完成后强制停止 QA10 再冷启动，首页仍为 1/1，收藏和正文保留。计划页显示 12 月 30 日已完成，剩余日期为 2027 年 1 月 2 日、1 月 9 日、1 月 23 日和 2 月 22 日。已卸载 QA10，原应用仍为 test.2，构建号和更新时间未变。
- Android 17 临时模拟器（API 37，x86_64，1080 × 2400）使用原应用包名。在 test.1（构建号 2）创建合成笔记并拒绝通知，用本次签名 APK 覆盖安装到 test.6（构建号 7）。标题、正文、通知权限和 0/5 进度均保持不变。升级前后逐项比对计划日，分别为 2026 年 12 月 31 日、2027 年 1 月 3 日、1 月 10 日、1 月 24 日和 2 月 23 日。
- 同一临时用户卸载后重新安装。飞行模式下关闭 Wi-Fi，系统显示无默认网络。通过首次引导，拒绝通知，保持 AI 关闭。输入标题和正文，等待自动保存，仍在编辑页时强制停止应用。冷启动后，知识库详情能读到原文，默认复习计划共有五次。完成后关闭只读模拟器，未保存快照。
- 从源码包解压出的新目录核验锁文件、生成翻译、检查 97 个 Dart 文件，通过静态分析及 127 项自动化测试。覆盖显示设置的往返备份、无效值和旧备份缺字段等场景。Drift 在调试测试中提示同一数据库类存在多实例。目录库、不同知识库和迁移副本各自使用单独的文件和执行器，没有全局关闭警告。
- 从该目录构建的 Release 通用 APK 签名后为 76,062,830 字节。签名前后均通过对齐和许可检查，核对了 120 个锁定包、21 个字体、5 个启动图标、6 项原生许可及 15 个原生库文件。APK 的 v2、v3 签名验证通过，签名证书与 test.1 一致。真机使用独立 QA10 包，原包名的交付 APK 在模拟器验证。
- 数据库和普通偏好设置分步恢复。如果设置写入失败，知识库可能已经成功恢复，请先核对再重试。详见[数据边界](../ARCHITECTURE.md)。未对所有机型、电池管理策略或真实付费 AI 服务作保证。
- 本版仍使用 Flutter 模板启动图标，未新增独立品牌图标。构建工具提示可选 CupertinoIcons 字体未打包，应用代码直接使用 Material 图标。此前真机验证的已打开页面未发现图标缺失。

## 发布前检查

- 本地检查与 [.github/workflows/android.yml](../../.github/workflows/android.yml) 中的步骤对应。远程工作流会在推送或拉取请求后运行，不会自动签名或发布。
- 签名前核对[第三方许可](../../THIRD_PARTY_NOTICES.md)，签名后再核对安装包、源码、提交与校验清单。更新日志与下载入口应和实际发布版本一致。
- 公开上传、打标签和发布 Release 都需要项目负责人另行确认。未完成签名策略和升级路径确认前，保持测试版标记。
