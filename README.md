# 艾宾浩斯的笔记 · Ebbinghaus Notes

一款支持离线使用的 Android 笔记应用。写下今天学到的内容，应用会安排下一次复习。你可以在首页查看今天的任务，在日历里查看后续安排。

**[下载 Android 测试版 APK](https://github.com/caikuicankui/ebbinghaus-notes/releases/download/v0.1.1-test.1/Ebbinghaus-0.1.1-test.1.apk)** · [版本说明与源码](https://github.com/caikuicankui/ebbinghaus-notes/releases/tag/v0.1.1-test.1) · [反馈问题](https://github.com/caikuicankui/ebbinghaus-notes/issues)

## 开始试用

1. 在 Android 7.0 或更高版本的手机上下载安装包。已有重要笔记请先备份。测试版采用测试签名，后续版本请从发布页手动下载。
2. 点「添加」写标题和正文，停笔后自动保存。允许系统通知后，默认在有复习任务的当天上午 9 点提醒。同一知识库当天只发一条汇总提醒。
3. 新笔记默认在学习日后的第 **1、4、11、25、55 天**复习。完成五次后自动归档。只想记录内容时，开始输入前向右滑，关闭「自动安排复习」。

你还可以使用独立知识库、Markdown 预览、附件、双向链接、知识点拆分和自定义周期。已有笔记和计划保持原样，批量导入默认仅保存。详见[测试范围、安装与构建说明](docs/stage-8/test-apk.md)。

笔记保存在本机。分享问题截图前请遮住私人内容，切勿上传个人备份、密码或 API 密钥。

## 本地运行

使用 Flutter 3.50.1 stable（含 Dart 3.14.0）和 Android SDK。此阶段最低 Android 7.0（API 24），编译 API 37，目标 API 36。打开已启动的 Android 模拟器，在项目根目录运行以下 PowerShell 命令。

```powershell
flutter doctor -v
flutter pub get
flutter devices
flutter run -d emulator-5554
```

如果设备列表中的标识不同，请将最后一行的设备名替换成实际标识。进入个人中心可切换主题和语言。首次安装时可跳过引导，普通偏好保存在设备上。

## 检查与调试包

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

默认调试 APK 生成到 `build/app/outputs/flutter-apk/app-debug.apk`。开发机首次解析依赖和构建可能需要联网。

## 开源许可

© 2026 艾宾浩斯的笔记贡献者。本项目代码和项目贡献采用 [MIT 许可](LICENSE)，允许修改、闭源分发及商用。分发副本或实质性部分时，请保留版权和许可声明。Flutter、Material UI、GoRouter、Riverpod、SharedPreferences 等组件保留各自的版权与许可。项目锁定版本见 [pubspec.lock](pubspec.lock)，应用个人中心提供第三方许可入口。
