# 艾宾浩斯的笔记 · Android 内测版 0.1.1-test.1

这是阶段 8 的[公开预发布测试包](https://github.com/caikuicankui/ebbinghaus-notes/releases/tag/v0.1.1-test.1)，版本号 2，支持 Android 7.0 及以上，包含 ARM64、ARM 32 位和 x86_64。使用测试签名，尚未正式发布。本版未启用应用内更新，请从 GitHub 发布页手动下载。

## 试用方法

1. 在安卓手机打开 APK，按系统提示安装。已有笔记的用户建议先在应用中备份。若提示签名冲突，请保留原应用和数据。
2. 点「添加」，输入标题和正文。首次创建复习计划时请允许通知。可在「我的 → 通知设置」检查「启用本地提醒」「按复习日提醒」和提醒时间。系统拒绝授权时仍能离线复习。
3. 返回知识库，点开刚写的笔记，确认标题和正文。进入「复习计划」展开详情，也可在日历查看日期。首次保存后继续写，整篇阅读卡会跟随最新正文。只想记笔记时，在输入前向右滑，关闭「自动安排复习」。
4. 默认按前一次计划日往后数 1、3、7、14、30 天。例如 2026 年 12 月 28 日新建，复习日依次为 12 月 29 日、次年 1 月 1 日、1 月 8 日、1 月 22 日、2 月 21 日。默认当地时间 09:00 同一知识库当天合并提醒，系统省电策略可能让推送稍晚到达。
5. 完成全部五次后自动归档，跳过留下的补做任务也需要完成。归档后默认停止该计划的提醒，仍可手动抽查。首次排程优先使用已保存的学科设置和全局设置。已有笔记、历史任务和通知开关不被重置，批量导入继续默认仅保存。

## 实现与范围

新笔记首次非空保存时，编辑器在同一个数据库事务内写入笔记和整篇复习计划。按篇分配操作编号防止重试重复创建。新预设以累计天数 1、4、11、25、55 保存，复用现有自定义周期逻辑。原固定周期、自定义和智能复习均可选择，无数据库升级。通知只含通用提示。应用及本项目源码采用 [MIT](../../LICENSE)，版权沿用项目贡献者署名。第三方组件、图标和字体保留各自许可，可在应用个人中心查看。

## 从对应源码构建

使用 Flutter 3.50.1 stable、Dart 3.14.0、Android SDK 37、Build Tools 36.0.0 和 Android Studio 自带 JDK。Gradle 版本由项目中的包装器配置指定。解压后在包含 pubspec.yaml 的目录打开 PowerShell。首次构建需联网下载依赖或使用已有缓存。Flutter 自动补齐包装器和插件登记文件。

```powershell
flutter pub get
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --release --no-pub --build-name=0.1.1-test.1 --build-number=2 '--target-platform=android-arm,android-arm64,android-x64'
```

Release 输出在 `build/app/outputs/flutter-apk/app-release.apk`。本项目不预置正式签名，安装前需要使用自己的密钥签名。下面的示例使用 Android SDK 自带工具和本机调试签名。若尚无调试密钥，可先运行 `flutter build apk --debug` 让 Android 工具生成。请根据本机 SDK 路径和密钥别名调整，在提示时输入自己的密钥库密码。不要分发私钥或在代码中保存密码。

```powershell
$tools = Join-Path $env:LOCALAPPDATA 'Android/Sdk/build-tools/36.0.0'
$apk = 'build/app/outputs/flutter-apk/app-release.apk'
$signed = 'Ebbinghaus-0.1.1-test.1.apk'
& "$tools/zipalign.exe" -c -P 16 4 $apk
& "$tools/apksigner.bat" sign --ks "$HOME/.android/debug.keystore" --ks-key-alias androiddebugkey --v4-signing-enabled false --out $signed $apk
& "$tools/apksigner.bat" verify --verbose --print-certs $signed
& "$tools/aapt.exe" dump badging $signed
Get-FileHash -Algorithm SHA256 $signed
```

自行签名产生的文件与本次交付的签名和校验值可能不同。Android 覆盖安装要求签名一致。源码压缩脚本为 `python tool/package_test_source.py`，仅收录指定项目文件，排除签名、私人数据和本地配置。

## 本次实测记录

- 运行上述格式检查，87 个文件无待格式化改动。静态分析通过。全量自动化测试 73 项通过，包含并发建计划、失败重试、跨年闰日、保留既有设置、只保存、通知拒绝、备份恢复及最后一轮归档。
- Android 通用 Release 构建成功。通过 APK v2/v3 签名、16 KiB 对齐、包名、版本、三架构原生库、MIT 许可与第三方声明检查。证书摘要与本机已有 0.1.0 调试包一致。交付 APK 共 75,841,550 字节，SHA-256 为 `45e33beb3a7332a8c00a3f2dec637d66a4a6f48f3ac3360200654591111d3be6`。
- 在 Android 17（API 37，x86_64）只读模拟器的临时用户中，以 adb 安装签名后的 APK。用合成笔记先写标题再写正文，允许系统通知，核对计划详情与系统登记的提醒时间。通过 adb 将模拟器时钟逐次移到上列五个复习日的 09:00 前。每次均由 Android 投递通知，点通知进入对应复习卡，可见最新正文并能完成复习。最后一次完成后强制停止并重新打开应用，待办、逾期均为 0，归档显示已掌握且无下次巩固日期，系统无残留复习闹钟。已恢复模拟器时钟并关闭临时环境。
- 在模拟器中确认个人页及许可页显示 MIT、贡献者版权和第三方许可。没有在实体手机上安装本包，也没有连续等待 55 个自然日。厂商省电策略下的实际通知延迟仍需试用反馈。构建工具提示缺少可选的 CupertinoIcons 字体，本项目直接引用的图标为 Material 图标，已测页面未发现缺失。数据库测试可见 Drift 的多实例调试警告，涉及多知识库独立数据库。
- 本轮改动涉及编辑器、复习预设与表单、整篇复习读取、通知与备份白名单、双语资源、Android 通知入口、许可页和配套测试。项目授权及文档同步更新。
