# 第三方组件和素材

艾宾浩斯的笔记的自有代码使用 [MIT 许可](LICENSE)。第三方代码、字体和图标按各自的许可提供，保留各自的版权声明。本文记录 Android 候选版 0.1.1-test.6 的核对范围。

## 在哪里查看许可原文

打开应用「我的 → 开源许可证」可离线查看。Flutter 将各包的声明合并在 APK 的 `assets/flutter_assets/NOTICES.Z` 中。另有两份独立资源，分别为项目的 `LICENSE` 和 [第三方补充声明](docs/licenses/SUPPLEMENT.txt)。后者在应用中显示为「Third-party notices」。源码包附带补充声明和 [依赖锁文件](pubspec.lock)，可以按锁定版本获取依赖及其完整许可。

## Flutter 与 Dart

锁文件包含 24 个直接主依赖、2 个开发依赖和 94 个传递依赖。开发工具和其他平台的实现也可能出现在 Flutter 的许可索引中。索引列出某个包，并不表示 Android 运行时会执行其中的代码。

| 直接主依赖 | 许可 |
| --- | --- |
| flutter、flutter_localizations、material_ui、cupertino_ui | Flutter SDK 或各包的 BSD-3-Clause |
| crypto、flutter_markdown_plus、go_router、intl、markdown、path、path_provider、pub_semver、shared_preferences、url_launcher | BSD-3-Clause |
| drift、file_picker、flutter_riverpod、fsrs、just_audio、re_highlight、sqlite3、uuid、xml | MIT |
| flutter_math_fork | Apache-2.0 |

开发依赖为 Flutter SDK 的 flutter_test 和 BSD-3-Clause 的 flutter_lints。传递依赖的逐项名称和版本见锁文件，各包署名见应用许可页。重点核对以下差异。

- flutter_localizations、flutter_web_plugins 和 flutter_test 共用 Flutter SDK 许可。sky_engine 的多份第三方原文按组件拆分，随 Flutter 引擎声明提供。
- clock、fake_async、material_color_utilities、rxdart 使用 Apache-2.0。tuple 使用 BSD-2-Clause。其余传递项还包含 BSD-3-Clause 和 MIT 组件。
- dbus 0.8.1 使用 MPL-2.0，包声明的平台为 Linux 和 Windows。其上游源码见 [dbus 0.8.1](https://pub.dev/packages/dbus/versions/0.8.1)，Flutter 许可索引保留了相关文本。

## 字体、图标与代码高亮

| 来源 | 使用与署名 |
| --- | --- |
| Google Material Icons | 使用 Flutter SDK 随附的 MaterialIcons-Regular.otf。Release 构建裁掉未使用的字形。补充声明保留来源、改动说明及随 SDK 分发的 CC BY 4.0 文本。 |
| Flutter Android 应用模板 | 五个密度版本的启动图标与 SDK 模板逐一比对一致。Flutter Authors，BSD-3-Clause。 |
| flutter_math_fork 的 KaTeX 字体 | 随包提供 20 个 TTF 文件，Khan Academy，MIT。字体的授权与公式渲染包自身分开列出。 |
| re_highlight 内的上游代码 | highlight.js，Ivan Sagalaev，BSD-3-Clause。另附 highlightjs-GN 和 highlightjs-vue 的原始许可。 |

## Android 原生依赖

本地通用 Release 的 Gradle 依赖报告 `dependencies.pb` 中共 111 个 Maven 坐标。核对本地 POM 或其父 POM 后，106 项列出 Apache-2.0，包括 AndroidX、Media3、Kotlin、Kotlin 协程、Guava、Okio 和 ReLinker 等。DataStore 的 datastore-preferences-external-protobuf 1.2.1 列出 BSD-3-Clause。其余 4 项为 Flutter Android 嵌入库及三种架构的引擎构件，另查 Flutter SDK 和 sky_engine 声明。

这些坐标对应的本地 JAR 和 AAR 顶层及目录内共找到 28 个 LICENSE 或 LICENSE.txt 文件，统一空白后为两份不同的文本，均收入补充声明。构建工具合并后的 APK 另保留 6 项原生 LICENSE.txt。SQLite 核心的来源说明见补充声明，Dart sqlite3 绑定按自身 MIT 许可提供。

## 如何核验

使用与源码锁文件相符的 SDK，在同一目录执行依赖获取和通用 APK 构建，再运行以下命令。

```powershell
python -X utf8 tool/check_licenses.py build/app/outputs/flutter-apk/app-release.apk
```

脚本只读本地文件，检查依赖清单、许可正文、补充声明、字体、模板图标、APK 内原生许可和三种 ABI 的共享库清单。上面的 Maven 坐标及原生归档核对属于本版的单独检查。更新 SDK、依赖或素材后请重新核对上游声明及原生归档，并同步更新本文件和补充文本。
