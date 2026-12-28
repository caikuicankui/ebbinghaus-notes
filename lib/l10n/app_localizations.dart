// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @displayOptions.
  ///
  /// In zh, this message translates to:
  /// **'显示与动效'**
  String get displayOptions;

  /// No description provided for @uiWeekOverview.
  ///
  /// In zh, this message translates to:
  /// **'本周概览'**
  String get uiWeekOverview;

  /// No description provided for @uiTodayTasks.
  ///
  /// In zh, this message translates to:
  /// **'今日任务'**
  String get uiTodayTasks;

  /// No description provided for @uiOverview.
  ///
  /// In zh, this message translates to:
  /// **'学习概览'**
  String get uiOverview;

  /// No description provided for @settingsData.
  ///
  /// In zh, this message translates to:
  /// **'数据与隐私'**
  String get settingsData;

  /// No description provided for @settingsLearning.
  ///
  /// In zh, this message translates to:
  /// **'学习与提醒'**
  String get settingsLearning;

  /// No description provided for @accentColor.
  ///
  /// In zh, this message translates to:
  /// **'强调色'**
  String get accentColor;

  /// No description provided for @textSize.
  ///
  /// In zh, this message translates to:
  /// **'文字大小'**
  String get textSize;

  /// No description provided for @reduceMotion.
  ///
  /// In zh, this message translates to:
  /// **'减少动态效果'**
  String get reduceMotion;

  /// No description provided for @motionHint.
  ///
  /// In zh, this message translates to:
  /// **'简化页面切换，跟随系统的减弱动画设置。'**
  String get motionHint;

  /// No description provided for @colorBlue.
  ///
  /// In zh, this message translates to:
  /// **'蓝色'**
  String get colorBlue;

  /// No description provided for @colorIndigo.
  ///
  /// In zh, this message translates to:
  /// **'靛蓝'**
  String get colorIndigo;

  /// No description provided for @colorTeal.
  ///
  /// In zh, this message translates to:
  /// **'青绿'**
  String get colorTeal;

  /// No description provided for @colorBerry.
  ///
  /// In zh, this message translates to:
  /// **'莓红'**
  String get colorBerry;

  /// No description provided for @colorOrange.
  ///
  /// In zh, this message translates to:
  /// **'琥珀'**
  String get colorOrange;

  /// No description provided for @typeDefault.
  ///
  /// In zh, this message translates to:
  /// **'标准'**
  String get typeDefault;

  /// No description provided for @typeLarger.
  ///
  /// In zh, this message translates to:
  /// **'较大'**
  String get typeLarger;

  /// No description provided for @typeLargest.
  ///
  /// In zh, this message translates to:
  /// **'更大'**
  String get typeLargest;

  /// No description provided for @onboardWrite.
  ///
  /// In zh, this message translates to:
  /// **'轻点底部的「＋」，随时记录想法。'**
  String get onboardWrite;

  /// No description provided for @onboardReview.
  ///
  /// In zh, this message translates to:
  /// **'为笔记设置间隔复习，在首页查看当天任务。'**
  String get onboardReview;

  /// No description provided for @onboardLocal.
  ///
  /// In zh, this message translates to:
  /// **'笔记保存在本机，离线也能读写。'**
  String get onboardLocal;

  /// No description provided for @editorHint.
  ///
  /// In zh, this message translates to:
  /// **'开始书写'**
  String get editorHint;

  /// No description provided for @editorTools.
  ///
  /// In zh, this message translates to:
  /// **'编辑工具'**
  String get editorTools;

  /// No description provided for @editorUntitled.
  ///
  /// In zh, this message translates to:
  /// **'无标题'**
  String get editorUntitled;

  /// No description provided for @editorCount.
  ///
  /// In zh, this message translates to:
  /// **'{count} 字'**
  String editorCount(Object count);

  /// No description provided for @kbUnfavorite.
  ///
  /// In zh, this message translates to:
  /// **'取消收藏'**
  String get kbUnfavorite;

  /// No description provided for @lockTitle.
  ///
  /// In zh, this message translates to:
  /// **'应用锁'**
  String get lockTitle;

  /// No description provided for @lockUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'应用锁暂不可用'**
  String get lockUnavailable;

  /// No description provided for @lockDescription.
  ///
  /// In zh, this message translates to:
  /// **'打开应用时验证身份。'**
  String get lockDescription;

  /// No description provided for @lockChange.
  ///
  /// In zh, this message translates to:
  /// **'修改密码'**
  String get lockChange;

  /// No description provided for @lockBio.
  ///
  /// In zh, this message translates to:
  /// **'生物识别解锁'**
  String get lockBio;

  /// No description provided for @widgetSettings.
  ///
  /// In zh, this message translates to:
  /// **'桌面小组件'**
  String get widgetSettings;

  /// No description provided for @widgetReview.
  ///
  /// In zh, this message translates to:
  /// **'待复习数量'**
  String get widgetReview;

  /// No description provided for @widgetHelp.
  ///
  /// In zh, this message translates to:
  /// **'长按桌面并选择“小组件”，即可添加任一组件。'**
  String get widgetHelp;

  /// No description provided for @stageLock.
  ///
  /// In zh, this message translates to:
  /// **'应用锁'**
  String get stageLock;

  /// No description provided for @stageAi.
  ///
  /// In zh, this message translates to:
  /// **'AI 辅助'**
  String get stageAi;

  /// No description provided for @upTitle.
  ///
  /// In zh, this message translates to:
  /// **'版本与更新'**
  String get upTitle;

  /// No description provided for @upInstalled.
  ///
  /// In zh, this message translates to:
  /// **'已安装版本'**
  String get upInstalled;

  /// No description provided for @upUnconfigured.
  ///
  /// In zh, this message translates to:
  /// **'当前安装包尚未配置官方 GitHub 仓库。'**
  String get upUnconfigured;

  /// No description provided for @upAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动检查更新'**
  String get upAuto;

  /// No description provided for @upAutoHint.
  ///
  /// In zh, this message translates to:
  /// **'打开应用时访问 GitHub，每天最多自动检查一次。'**
  String get upAutoHint;

  /// No description provided for @upWorking.
  ///
  /// In zh, this message translates to:
  /// **'正在检查…'**
  String get upWorking;

  /// No description provided for @upCheck.
  ///
  /// In zh, this message translates to:
  /// **'检查更新'**
  String get upCheck;

  /// No description provided for @upError.
  ///
  /// In zh, this message translates to:
  /// **'版本检查失败，请稍后重试。'**
  String get upError;

  /// No description provided for @upEmpty.
  ///
  /// In zh, this message translates to:
  /// **'未找到公开发行版。'**
  String get upEmpty;

  /// No description provided for @upNew.
  ///
  /// In zh, this message translates to:
  /// **'发现新版本'**
  String get upNew;

  /// No description provided for @upCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前已是最新版本'**
  String get upCurrent;

  /// No description provided for @upMissingApk.
  ///
  /// In zh, this message translates to:
  /// **'此版本尚无可用的官方 APK。'**
  String get upMissingApk;

  /// No description provided for @upDownload.
  ///
  /// In zh, this message translates to:
  /// **'下载官方 APK'**
  String get upDownload;

  /// No description provided for @upOpenFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法打开链接。'**
  String get upOpenFailed;

  /// No description provided for @startupFailed.
  ///
  /// In zh, this message translates to:
  /// **'无法读取本机设置。'**
  String get startupFailed;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;

  /// No description provided for @about.
  ///
  /// In zh, this message translates to:
  /// **'关于'**
  String get about;

  /// No description provided for @copyright.
  ///
  /// In zh, this message translates to:
  /// **'© 2026 艾宾浩斯的笔记贡献者'**
  String get copyright;

  /// No description provided for @licenses.
  ///
  /// In zh, this message translates to:
  /// **'开源许可证'**
  String get licenses;

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'艾宾浩斯的笔记'**
  String get appTitle;

  /// No description provided for @home.
  ///
  /// In zh, this message translates to:
  /// **'首页'**
  String get home;

  /// No description provided for @calendar.
  ///
  /// In zh, this message translates to:
  /// **'复习日历'**
  String get calendar;

  /// No description provided for @add.
  ///
  /// In zh, this message translates to:
  /// **'添加知识'**
  String get add;

  /// No description provided for @library.
  ///
  /// In zh, this message translates to:
  /// **'知识库'**
  String get library;

  /// No description provided for @me.
  ///
  /// In zh, this message translates to:
  /// **'个人中心'**
  String get me;

  /// No description provided for @navCalendar.
  ///
  /// In zh, this message translates to:
  /// **'日历'**
  String get navCalendar;

  /// No description provided for @navAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get navAdd;

  /// No description provided for @navMe.
  ///
  /// In zh, this message translates to:
  /// **'我的'**
  String get navMe;

  /// No description provided for @welcome.
  ///
  /// In zh, this message translates to:
  /// **'欢迎使用艾宾浩斯的笔记'**
  String get welcome;

  /// No description provided for @welcomeBody.
  ///
  /// In zh, this message translates to:
  /// **'间隔复习会让你隔一段时间再回顾学过的内容。应用设置保存在本机，无需注册。'**
  String get welcomeBody;

  /// No description provided for @skip.
  ///
  /// In zh, this message translates to:
  /// **'跳过引导'**
  String get skip;

  /// No description provided for @start.
  ///
  /// In zh, this message translates to:
  /// **'进入首页'**
  String get start;

  /// No description provided for @homeEmpty.
  ///
  /// In zh, this message translates to:
  /// **'今天没有安排复习'**
  String get homeEmpty;

  /// No description provided for @calendarEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无复习计划'**
  String get calendarEmpty;

  /// No description provided for @addEmpty.
  ///
  /// In zh, this message translates to:
  /// **'笔记编辑功能将在后续版本开放'**
  String get addEmpty;

  /// No description provided for @libraryEmpty.
  ///
  /// In zh, this message translates to:
  /// **'知识库中还没有笔记'**
  String get libraryEmpty;

  /// No description provided for @theme.
  ///
  /// In zh, this message translates to:
  /// **'主题'**
  String get theme;

  /// No description provided for @language.
  ///
  /// In zh, this message translates to:
  /// **'语言'**
  String get language;

  /// No description provided for @system.
  ///
  /// In zh, this message translates to:
  /// **'跟随系统'**
  String get system;

  /// No description provided for @light.
  ///
  /// In zh, this message translates to:
  /// **'浅色'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In zh, this message translates to:
  /// **'深色'**
  String get dark;

  /// No description provided for @chinese.
  ///
  /// In zh, this message translates to:
  /// **'简体中文'**
  String get chinese;

  /// No description provided for @english.
  ///
  /// In zh, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @saveError.
  ///
  /// In zh, this message translates to:
  /// **'未能保存设置，请重试。'**
  String get saveError;

  /// No description provided for @appearance.
  ///
  /// In zh, this message translates to:
  /// **'外观设置'**
  String get appearance;

  /// No description provided for @viewCalendar.
  ///
  /// In zh, this message translates to:
  /// **'查看复习日历'**
  String get viewCalendar;

  /// No description provided for @vaultMenu.
  ///
  /// In zh, this message translates to:
  /// **'知识库管理'**
  String get vaultMenu;

  /// No description provided for @newVault.
  ///
  /// In zh, this message translates to:
  /// **'新建知识库'**
  String get newVault;

  /// No description provided for @renameVault.
  ///
  /// In zh, this message translates to:
  /// **'重命名知识库'**
  String get renameVault;

  /// No description provided for @deleteVault.
  ///
  /// In zh, this message translates to:
  /// **'删除当前知识库'**
  String get deleteVault;

  /// No description provided for @vaultName.
  ///
  /// In zh, this message translates to:
  /// **'知识库名称'**
  String get vaultName;

  /// No description provided for @vaultDeleteWarning.
  ///
  /// In zh, this message translates to:
  /// **'此操作会删除本库的所有笔记与附件。请先保留备份。'**
  String get vaultDeleteWarning;

  /// No description provided for @vaultCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get vaultCancel;

  /// No description provided for @vaultConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get vaultConfirm;

  /// No description provided for @vaultLoadError.
  ///
  /// In zh, this message translates to:
  /// **'无法打开知识库'**
  String get vaultLoadError;

  /// No description provided for @vaultOperationError.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请重试'**
  String get vaultOperationError;

  /// No description provided for @kbSearch.
  ///
  /// In zh, this message translates to:
  /// **'搜索标题、正文、标签'**
  String get kbSearch;

  /// No description provided for @kbFav.
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get kbFav;

  /// No description provided for @kbTrash.
  ///
  /// In zh, this message translates to:
  /// **'回收站'**
  String get kbTrash;

  /// No description provided for @kbFolder.
  ///
  /// In zh, this message translates to:
  /// **'文件夹'**
  String get kbFolder;

  /// No description provided for @kbRoot.
  ///
  /// In zh, this message translates to:
  /// **'根目录'**
  String get kbRoot;

  /// No description provided for @kbAll.
  ///
  /// In zh, this message translates to:
  /// **'全部笔记'**
  String get kbAll;

  /// No description provided for @kbSort.
  ///
  /// In zh, this message translates to:
  /// **'排序'**
  String get kbSort;

  /// No description provided for @kbRecent.
  ///
  /// In zh, this message translates to:
  /// **'最近修改'**
  String get kbRecent;

  /// No description provided for @kbTitle.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get kbTitle;

  /// No description provided for @kbCreated.
  ///
  /// In zh, this message translates to:
  /// **'创建时间'**
  String get kbCreated;

  /// No description provided for @kbEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get kbEdit;

  /// No description provided for @kbCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get kbCopy;

  /// No description provided for @kbMove.
  ///
  /// In zh, this message translates to:
  /// **'移动'**
  String get kbMove;

  /// No description provided for @kbRestore.
  ///
  /// In zh, this message translates to:
  /// **'恢复'**
  String get kbRestore;

  /// No description provided for @kbPurge.
  ///
  /// In zh, this message translates to:
  /// **'永久删除'**
  String get kbPurge;

  /// No description provided for @kbBin.
  ///
  /// In zh, this message translates to:
  /// **'移入回收站'**
  String get kbBin;

  /// No description provided for @kbConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get kbConfirm;

  /// No description provided for @kbCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get kbCancel;

  /// No description provided for @kbRename.
  ///
  /// In zh, this message translates to:
  /// **'重命名'**
  String get kbRename;

  /// No description provided for @kbNewFolder.
  ///
  /// In zh, this message translates to:
  /// **'新建文件夹'**
  String get kbNewFolder;

  /// No description provided for @kbRemoveFolder.
  ///
  /// In zh, this message translates to:
  /// **'删除空文件夹'**
  String get kbRemoveFolder;

  /// No description provided for @kbManage.
  ///
  /// In zh, this message translates to:
  /// **'管理文件夹'**
  String get kbManage;

  /// No description provided for @kbSelect.
  ///
  /// In zh, this message translates to:
  /// **'批量选择'**
  String get kbSelect;

  /// No description provided for @kbClear.
  ///
  /// In zh, this message translates to:
  /// **'清除筛选'**
  String get kbClear;

  /// No description provided for @kbMore.
  ///
  /// In zh, this message translates to:
  /// **'加载更多'**
  String get kbMore;

  /// No description provided for @kbFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请检查数据后重试'**
  String get kbFailed;

  /// No description provided for @kbEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有符合条件的笔记'**
  String get kbEmpty;

  /// No description provided for @kbLinks.
  ///
  /// In zh, this message translates to:
  /// **'文中双链'**
  String get kbLinks;

  /// No description provided for @kbBack.
  ///
  /// In zh, this message translates to:
  /// **'反向链接'**
  String get kbBack;

  /// No description provided for @kbItems.
  ///
  /// In zh, this message translates to:
  /// **'知识点'**
  String get kbItems;

  /// No description provided for @kbRebind.
  ///
  /// In zh, this message translates to:
  /// **'重新绑定'**
  String get kbRebind;

  /// No description provided for @kbTarget.
  ///
  /// In zh, this message translates to:
  /// **'选择目标笔记'**
  String get kbTarget;

  /// No description provided for @kbAmbiguous.
  ///
  /// In zh, this message translates to:
  /// **'有多个候选'**
  String get kbAmbiguous;

  /// No description provided for @kbMissing.
  ///
  /// In zh, this message translates to:
  /// **'目标失效'**
  String get kbMissing;

  /// No description provided for @kbNote.
  ///
  /// In zh, this message translates to:
  /// **'笔记'**
  String get kbNote;

  /// No description provided for @kbDetail.
  ///
  /// In zh, this message translates to:
  /// **'笔记详情'**
  String get kbDetail;

  /// No description provided for @kbAttributes.
  ///
  /// In zh, this message translates to:
  /// **'属性'**
  String get kbAttributes;

  /// No description provided for @kbBatch.
  ///
  /// In zh, this message translates to:
  /// **'所选笔记'**
  String get kbBatch;

  /// No description provided for @kbPermanent.
  ///
  /// In zh, this message translates to:
  /// **'永久删除所选笔记及其知识点？此操作无法撤销。'**
  String get kbPermanent;

  /// No description provided for @kbTrashPrompt.
  ///
  /// In zh, this message translates to:
  /// **'将所选笔记移入回收站？稍后可恢复。'**
  String get kbTrashPrompt;

  /// No description provided for @kbFolderName.
  ///
  /// In zh, this message translates to:
  /// **'文件夹名称'**
  String get kbFolderName;

  /// No description provided for @kbEmptyFolder.
  ///
  /// In zh, this message translates to:
  /// **'仅可删除空文件夹，请先移出内容。'**
  String get kbEmptyFolder;

  /// No description provided for @kbFilters.
  ///
  /// In zh, this message translates to:
  /// **'筛选'**
  String get kbFilters;

  /// No description provided for @kbSubject.
  ///
  /// In zh, this message translates to:
  /// **'学科'**
  String get kbSubject;

  /// No description provided for @kbChapter.
  ///
  /// In zh, this message translates to:
  /// **'章节'**
  String get kbChapter;

  /// No description provided for @kbTag.
  ///
  /// In zh, this message translates to:
  /// **'标签'**
  String get kbTag;

  /// No description provided for @kbDifficulty.
  ///
  /// In zh, this message translates to:
  /// **'难度'**
  String get kbDifficulty;

  /// No description provided for @kbImportance.
  ///
  /// In zh, this message translates to:
  /// **'重要程度'**
  String get kbImportance;

  /// No description provided for @kbStudy.
  ///
  /// In zh, this message translates to:
  /// **'学习日期'**
  String get kbStudy;

  /// No description provided for @kbModified.
  ///
  /// In zh, this message translates to:
  /// **'修改时间'**
  String get kbModified;

  /// No description provided for @kbUnfiled.
  ///
  /// In zh, this message translates to:
  /// **'未分类'**
  String get kbUnfiled;

  /// No description provided for @kbSelected.
  ///
  /// In zh, this message translates to:
  /// **'已选'**
  String get kbSelected;

  /// No description provided for @kbActions.
  ///
  /// In zh, this message translates to:
  /// **'操作'**
  String get kbActions;

  /// No description provided for @kbPickFolder.
  ///
  /// In zh, this message translates to:
  /// **'选择文件夹'**
  String get kbPickFolder;

  /// No description provided for @kbNoLinks.
  ///
  /// In zh, this message translates to:
  /// **'暂无双链'**
  String get kbNoLinks;

  /// No description provided for @kbSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'原文快照'**
  String get kbSnapshot;

  /// No description provided for @kbRebindHint.
  ///
  /// In zh, this message translates to:
  /// **'打开编辑器，选中新的原文位置后重新绑定。'**
  String get kbRebindHint;

  /// No description provided for @kbId.
  ///
  /// In zh, this message translates to:
  /// **'标识'**
  String get kbId;

  /// No description provided for @editorTitle.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get editorTitle;

  /// No description provided for @editorBody.
  ///
  /// In zh, this message translates to:
  /// **'Markdown 正文'**
  String get editorBody;

  /// No description provided for @editorPreview.
  ///
  /// In zh, this message translates to:
  /// **'阅读预览'**
  String get editorPreview;

  /// No description provided for @editorSource.
  ///
  /// In zh, this message translates to:
  /// **'源码编辑'**
  String get editorSource;

  /// No description provided for @editorFormat.
  ///
  /// In zh, this message translates to:
  /// **'插入格式'**
  String get editorFormat;

  /// No description provided for @editorFile.
  ///
  /// In zh, this message translates to:
  /// **'添加图片或音频'**
  String get editorFile;

  /// No description provided for @editorSave.
  ///
  /// In zh, this message translates to:
  /// **'保存笔记'**
  String get editorSave;

  /// No description provided for @editorSaved.
  ///
  /// In zh, this message translates to:
  /// **'笔记已保存'**
  String get editorSaved;

  /// No description provided for @editorDraft.
  ///
  /// In zh, this message translates to:
  /// **'草稿已保存'**
  String get editorDraft;

  /// No description provided for @editorPending.
  ///
  /// In zh, this message translates to:
  /// **'正在保存草稿'**
  String get editorPending;

  /// No description provided for @editorFailure.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请重试'**
  String get editorFailure;

  /// No description provided for @editorMissing.
  ///
  /// In zh, this message translates to:
  /// **'笔记不可用'**
  String get editorMissing;

  /// No description provided for @editorProperties.
  ///
  /// In zh, this message translates to:
  /// **'笔记属性'**
  String get editorProperties;

  /// No description provided for @editorSubject.
  ///
  /// In zh, this message translates to:
  /// **'学科'**
  String get editorSubject;

  /// No description provided for @editorChapter.
  ///
  /// In zh, this message translates to:
  /// **'章节'**
  String get editorChapter;

  /// No description provided for @editorFolder.
  ///
  /// In zh, this message translates to:
  /// **'文件夹'**
  String get editorFolder;

  /// No description provided for @editorRoot.
  ///
  /// In zh, this message translates to:
  /// **'根目录'**
  String get editorRoot;

  /// No description provided for @editorTags.
  ///
  /// In zh, this message translates to:
  /// **'标签（逗号分隔）'**
  String get editorTags;

  /// No description provided for @editorDate.
  ///
  /// In zh, this message translates to:
  /// **'学习日期'**
  String get editorDate;

  /// No description provided for @editorImportance.
  ///
  /// In zh, this message translates to:
  /// **'重要程度'**
  String get editorImportance;

  /// No description provided for @editorDifficulty.
  ///
  /// In zh, this message translates to:
  /// **'难度'**
  String get editorDifficulty;

  /// No description provided for @editorFavorite.
  ///
  /// In zh, this message translates to:
  /// **'收藏'**
  String get editorFavorite;

  /// No description provided for @editorUndo.
  ///
  /// In zh, this message translates to:
  /// **'撤销'**
  String get editorUndo;

  /// No description provided for @editorRedo.
  ///
  /// In zh, this message translates to:
  /// **'重做'**
  String get editorRedo;

  /// No description provided for @editorSelect.
  ///
  /// In zh, this message translates to:
  /// **'将选区拆为知识点'**
  String get editorSelect;

  /// No description provided for @editorHeadings.
  ///
  /// In zh, this message translates to:
  /// **'按章节拆分'**
  String get editorHeadings;

  /// No description provided for @editorConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get editorConfirm;

  /// No description provided for @editorCancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get editorCancel;

  /// No description provided for @editorSplit.
  ///
  /// In zh, this message translates to:
  /// **'新增知识点（保留原文）'**
  String get editorSplit;

  /// No description provided for @editorTitleRequired.
  ///
  /// In zh, this message translates to:
  /// **'请填写笔记标题'**
  String get editorTitleRequired;

  /// No description provided for @editorMediaUnavailable.
  ///
  /// In zh, this message translates to:
  /// **'媒体不可用'**
  String get editorMediaUnavailable;

  /// No description provided for @editorAudio.
  ///
  /// In zh, this message translates to:
  /// **'播放或暂停音频'**
  String get editorAudio;

  /// No description provided for @editorBlocked.
  ///
  /// In zh, this message translates to:
  /// **'外部媒体已屏蔽'**
  String get editorBlocked;

  /// No description provided for @editorNoSelection.
  ///
  /// In zh, this message translates to:
  /// **'请先选择一段正文'**
  String get editorNoSelection;

  /// No description provided for @editorNoHeading.
  ///
  /// In zh, this message translates to:
  /// **'正文中没有 Markdown 标题'**
  String get editorNoHeading;

  /// No description provided for @editorSavedFirst.
  ///
  /// In zh, this message translates to:
  /// **'请先保存笔记和当前修改'**
  String get editorSavedFirst;

  /// No description provided for @editorSavedItems.
  ///
  /// In zh, this message translates to:
  /// **'知识点已保存'**
  String get editorSavedItems;

  /// No description provided for @editorWhole.
  ///
  /// In zh, this message translates to:
  /// **'创建整篇知识点'**
  String get editorWhole;

  /// No description provided for @editorWriteError.
  ///
  /// In zh, this message translates to:
  /// **'草稿保存失败，点此重试'**
  String get editorWriteError;

  /// No description provided for @editorAnother.
  ///
  /// In zh, this message translates to:
  /// **'新建另一篇笔记'**
  String get editorAnother;

  /// No description provided for @noteBodyHeading.
  ///
  /// In zh, this message translates to:
  /// **'正文'**
  String get noteBodyHeading;

  /// No description provided for @readOriginal.
  ///
  /// In zh, this message translates to:
  /// **'查看原文'**
  String get readOriginal;

  /// No description provided for @readingDraft.
  ///
  /// In zh, this message translates to:
  /// **'正在显示自动保存的草稿'**
  String get readingDraft;

  /// No description provided for @emptyBody.
  ///
  /// In zh, this message translates to:
  /// **'这篇笔记还没有保存正文。'**
  String get emptyBody;

  /// No description provided for @rvPlan.
  ///
  /// In zh, this message translates to:
  /// **'复习计划'**
  String get rvPlan;

  /// No description provided for @rvStart.
  ///
  /// In zh, this message translates to:
  /// **'开启计划'**
  String get rvStart;

  /// No description provided for @rvSavePlan.
  ///
  /// In zh, this message translates to:
  /// **'保存并建计划'**
  String get rvSavePlan;

  /// No description provided for @rvAutoPlan.
  ///
  /// In zh, this message translates to:
  /// **'自动安排复习'**
  String get rvAutoPlan;

  /// No description provided for @rvEbbinghaus.
  ///
  /// In zh, this message translates to:
  /// **'艾宾浩斯曲线'**
  String get rvEbbinghaus;

  /// No description provided for @rvEbbinghausHint.
  ///
  /// In zh, this message translates to:
  /// **'从学习日开始，依次间隔 1、3、7、14、30 天。完成 5 次复习后自动归档。'**
  String get rvEbbinghausHint;

  /// No description provided for @rvFixed.
  ///
  /// In zh, this message translates to:
  /// **'固定周期'**
  String get rvFixed;

  /// No description provided for @rvCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义周期'**
  String get rvCustom;

  /// No description provided for @rvSmart.
  ///
  /// In zh, this message translates to:
  /// **'智能复习'**
  String get rvSmart;

  /// No description provided for @rvKeep.
  ///
  /// In zh, this message translates to:
  /// **'保留逾期'**
  String get rvKeep;

  /// No description provided for @rvPostpone.
  ///
  /// In zh, this message translates to:
  /// **'顺延至次日'**
  String get rvPostpone;

  /// No description provided for @rvRecalc.
  ///
  /// In zh, this message translates to:
  /// **'按实际完成日重算'**
  String get rvRecalc;

  /// No description provided for @rvOffsets.
  ///
  /// In zh, this message translates to:
  /// **'累计天数（用逗号分隔）'**
  String get rvOffsets;

  /// No description provided for @rvInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入严格递增的正整数天数'**
  String get rvInvalid;

  /// No description provided for @rvPreview.
  ///
  /// In zh, this message translates to:
  /// **'预览复习日期'**
  String get rvPreview;

  /// No description provided for @rvStartDay.
  ///
  /// In zh, this message translates to:
  /// **'学习日期'**
  String get rvStartDay;

  /// No description provided for @rvMode.
  ///
  /// In zh, this message translates to:
  /// **'排程模式'**
  String get rvMode;

  /// No description provided for @rvPolicy.
  ///
  /// In zh, this message translates to:
  /// **'逾期策略'**
  String get rvPolicy;

  /// No description provided for @rvDefaults.
  ///
  /// In zh, this message translates to:
  /// **'复习默认设置'**
  String get rvDefaults;

  /// No description provided for @rvGlobal.
  ///
  /// In zh, this message translates to:
  /// **'全局默认'**
  String get rvGlobal;

  /// No description provided for @rvSubject.
  ///
  /// In zh, this message translates to:
  /// **'该学科默认'**
  String get rvSubject;

  /// No description provided for @rvTemplates.
  ///
  /// In zh, this message translates to:
  /// **'周期模板'**
  String get rvTemplates;

  /// No description provided for @rvSaveTemplate.
  ///
  /// In zh, this message translates to:
  /// **'保存为模板'**
  String get rvSaveTemplate;

  /// No description provided for @rvTemplateName.
  ///
  /// In zh, this message translates to:
  /// **'模板名称'**
  String get rvTemplateName;

  /// No description provided for @rvUse.
  ///
  /// In zh, this message translates to:
  /// **'使用'**
  String get rvUse;

  /// No description provided for @rvRename.
  ///
  /// In zh, this message translates to:
  /// **'修改'**
  String get rvRename;

  /// No description provided for @rvDelete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get rvDelete;

  /// No description provided for @rvCopy.
  ///
  /// In zh, this message translates to:
  /// **'复制'**
  String get rvCopy;

  /// No description provided for @rvSettingsHint.
  ///
  /// In zh, this message translates to:
  /// **'默认设置用于以后开启的计划。'**
  String get rvSettingsHint;

  /// No description provided for @rvEstimate.
  ///
  /// In zh, this message translates to:
  /// **'记忆曲线（估算）'**
  String get rvEstimate;

  /// No description provided for @rvFuture.
  ///
  /// In zh, this message translates to:
  /// **'预测'**
  String get rvFuture;

  /// No description provided for @rvEvents.
  ///
  /// In zh, this message translates to:
  /// **'实际记录'**
  String get rvEvents;

  /// No description provided for @rvNext.
  ///
  /// In zh, this message translates to:
  /// **'下一次复习'**
  String get rvNext;

  /// No description provided for @rvRestart.
  ///
  /// In zh, this message translates to:
  /// **'重启计划'**
  String get rvRestart;

  /// No description provided for @rvRestartHint.
  ///
  /// In zh, this message translates to:
  /// **'旧轮未完成节点将关闭，已完成记录保留。'**
  String get rvRestartHint;

  /// No description provided for @rvPause.
  ///
  /// In zh, this message translates to:
  /// **'暂停计划'**
  String get rvPause;

  /// No description provided for @rvResume.
  ///
  /// In zh, this message translates to:
  /// **'恢复计划'**
  String get rvResume;

  /// No description provided for @rvDetails.
  ///
  /// In zh, this message translates to:
  /// **'计划详情'**
  String get rvDetails;

  /// No description provided for @rvEmptyEvents.
  ///
  /// In zh, this message translates to:
  /// **'还没有复习记录'**
  String get rvEmptyEvents;

  /// No description provided for @rvReviewCap.
  ///
  /// In zh, this message translates to:
  /// **'每日复习软上限（0 表示不限）'**
  String get rvReviewCap;

  /// No description provided for @rvNewCap.
  ///
  /// In zh, this message translates to:
  /// **'每日新增软上限（0 表示不限）'**
  String get rvNewCap;

  /// No description provided for @rvSource.
  ///
  /// In zh, this message translates to:
  /// **'恢复全局默认'**
  String get rvSource;

  /// No description provided for @rvThreshold.
  ///
  /// In zh, this message translates to:
  /// **'智能归档：连续记得或熟练次数'**
  String get rvThreshold;

  /// No description provided for @rvDays.
  ///
  /// In zh, this message translates to:
  /// **'智能归档：模型间隔天数'**
  String get rvDays;

  /// No description provided for @rvOptional.
  ///
  /// In zh, this message translates to:
  /// **'记忆评价（固定与自定义）'**
  String get rvOptional;

  /// No description provided for @rbAll.
  ///
  /// In zh, this message translates to:
  /// **'全部知识库'**
  String get rbAll;

  /// No description provided for @rbActive.
  ///
  /// In zh, this message translates to:
  /// **'当前知识库'**
  String get rbActive;

  /// No description provided for @rbToday.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get rbToday;

  /// No description provided for @rbWeek.
  ///
  /// In zh, this message translates to:
  /// **'周'**
  String get rbWeek;

  /// No description provided for @rbMonth.
  ///
  /// In zh, this message translates to:
  /// **'月'**
  String get rbMonth;

  /// No description provided for @rbDue.
  ///
  /// In zh, this message translates to:
  /// **'待复习'**
  String get rbDue;

  /// No description provided for @rbDone.
  ///
  /// In zh, this message translates to:
  /// **'已完成'**
  String get rbDone;

  /// No description provided for @rbLate.
  ///
  /// In zh, this message translates to:
  /// **'已逾期'**
  String get rbLate;

  /// No description provided for @rbAllStates.
  ///
  /// In zh, this message translates to:
  /// **'全部状态'**
  String get rbAllStates;

  /// No description provided for @rbSubjects.
  ///
  /// In zh, this message translates to:
  /// **'全部学科'**
  String get rbSubjects;

  /// No description provided for @rbPartial.
  ///
  /// In zh, this message translates to:
  /// **'未能读取的知识库'**
  String get rbPartial;

  /// No description provided for @rbLoad.
  ///
  /// In zh, this message translates to:
  /// **'每日复习负荷'**
  String get rbLoad;

  /// No description provided for @rbPlan.
  ///
  /// In zh, this message translates to:
  /// **'计划'**
  String get rbPlan;

  /// No description provided for @rbHistory.
  ///
  /// In zh, this message translates to:
  /// **'历史'**
  String get rbHistory;

  /// No description provided for @rbOriginal.
  ///
  /// In zh, this message translates to:
  /// **'原定日期'**
  String get rbOriginal;

  /// No description provided for @rbComplete.
  ///
  /// In zh, this message translates to:
  /// **'完成复习'**
  String get rbComplete;

  /// No description provided for @rbSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过并补做'**
  String get rbSkip;

  /// No description provided for @rbMove.
  ///
  /// In zh, this message translates to:
  /// **'调整日期'**
  String get rbMove;

  /// No description provided for @rbRating.
  ///
  /// In zh, this message translates to:
  /// **'选择记忆评分'**
  String get rbRating;

  /// No description provided for @rbAgain.
  ///
  /// In zh, this message translates to:
  /// **'忘记'**
  String get rbAgain;

  /// No description provided for @rbHard.
  ///
  /// In zh, this message translates to:
  /// **'模糊'**
  String get rbHard;

  /// No description provided for @rbGood.
  ///
  /// In zh, this message translates to:
  /// **'记得'**
  String get rbGood;

  /// No description provided for @rbEasy.
  ///
  /// In zh, this message translates to:
  /// **'熟练'**
  String get rbEasy;

  /// No description provided for @rbConfirm.
  ///
  /// In zh, this message translates to:
  /// **'确认影响'**
  String get rbConfirm;

  /// No description provided for @rbNext.
  ///
  /// In zh, this message translates to:
  /// **'后继任务'**
  String get rbNext;

  /// No description provided for @rbFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请刷新并重试'**
  String get rbFailed;

  /// No description provided for @rbProgress.
  ///
  /// In zh, this message translates to:
  /// **'今日进度'**
  String get rbProgress;

  /// No description provided for @rbFilter.
  ///
  /// In zh, this message translates to:
  /// **'筛选'**
  String get rbFilter;

  /// No description provided for @rbState.
  ///
  /// In zh, this message translates to:
  /// **'知识状态'**
  String get rbState;

  /// No description provided for @rbLearning.
  ///
  /// In zh, this message translates to:
  /// **'学习中'**
  String get rbLearning;

  /// No description provided for @rbArchived.
  ///
  /// In zh, this message translates to:
  /// **'已归档'**
  String get rbArchived;

  /// No description provided for @rbNew.
  ///
  /// In zh, this message translates to:
  /// **'今日新增知识'**
  String get rbNew;

  /// No description provided for @rbMastered.
  ///
  /// In zh, this message translates to:
  /// **'已掌握'**
  String get rbMastered;

  /// No description provided for @rbPrev.
  ///
  /// In zh, this message translates to:
  /// **'上一周期'**
  String get rbPrev;

  /// No description provided for @rbForward.
  ///
  /// In zh, this message translates to:
  /// **'下一周期'**
  String get rbForward;

  /// No description provided for @rbLimits.
  ///
  /// In zh, this message translates to:
  /// **'每日软上限'**
  String get rbLimits;

  /// No description provided for @rbUnlimited.
  ///
  /// In zh, this message translates to:
  /// **'留空为无限制'**
  String get rbUnlimited;

  /// No description provided for @rbReviewLimit.
  ///
  /// In zh, this message translates to:
  /// **'复习上限'**
  String get rbReviewLimit;

  /// No description provided for @rbNewLimit.
  ///
  /// In zh, this message translates to:
  /// **'新增上限'**
  String get rbNewLimit;

  /// No description provided for @rbExceed.
  ///
  /// In zh, this message translates to:
  /// **'超过软上限'**
  String get rbExceed;

  /// No description provided for @rbStart.
  ///
  /// In zh, this message translates to:
  /// **'开始复习'**
  String get rbStart;

  /// No description provided for @rbSnapshot.
  ///
  /// In zh, this message translates to:
  /// **'知识点'**
  String get rbSnapshot;

  /// No description provided for @rbActual.
  ///
  /// In zh, this message translates to:
  /// **'实际完成'**
  String get rbActual;

  /// No description provided for @rbPendingAction.
  ///
  /// In zh, this message translates to:
  /// **'待处理'**
  String get rbPendingAction;

  /// No description provided for @rbMoved.
  ///
  /// In zh, this message translates to:
  /// **'改期'**
  String get rbMoved;

  /// No description provided for @rbSkipped.
  ///
  /// In zh, this message translates to:
  /// **'已跳过'**
  String get rbSkipped;

  /// No description provided for @rvUnrated.
  ///
  /// In zh, this message translates to:
  /// **'本次不评分'**
  String get rvUnrated;

  /// No description provided for @rvCancelled.
  ///
  /// In zh, this message translates to:
  /// **'已取消'**
  String get rvCancelled;

  /// No description provided for @rvBatch.
  ///
  /// In zh, this message translates to:
  /// **'批量应用到当前知识库'**
  String get rvBatch;

  /// No description provided for @rvBatchPreview.
  ///
  /// In zh, this message translates to:
  /// **'选择要按新设置重启的活动计划。旧轮的待办将取消，历史记录保留。'**
  String get rvBatchPreview;

  /// No description provided for @stArchive.
  ///
  /// In zh, this message translates to:
  /// **'归档知识'**
  String get stArchive;

  /// No description provided for @stReinforce.
  ///
  /// In zh, this message translates to:
  /// **'待巩固'**
  String get stReinforce;

  /// No description provided for @stStay.
  ///
  /// In zh, this message translates to:
  /// **'暂不开计划，留在归档'**
  String get stStay;

  /// No description provided for @stPeriod.
  ///
  /// In zh, this message translates to:
  /// **'长期巩固周期'**
  String get stPeriod;

  /// No description provided for @stLongEnabled.
  ///
  /// In zh, this message translates to:
  /// **'启用长期巩固提醒'**
  String get stLongEnabled;

  /// No description provided for @stDays.
  ///
  /// In zh, this message translates to:
  /// **'间隔天数'**
  String get stDays;

  /// No description provided for @stReveal.
  ///
  /// In zh, this message translates to:
  /// **'查看知识点正文'**
  String get stReveal;

  /// No description provided for @stArchiveEmpty.
  ///
  /// In zh, this message translates to:
  /// **'暂无已归档知识点'**
  String get stArchiveEmpty;

  /// No description provided for @stAll.
  ///
  /// In zh, this message translates to:
  /// **'全部'**
  String get stAll;

  /// No description provided for @stCount.
  ///
  /// In zh, this message translates to:
  /// **'抽查数量'**
  String get stCount;

  /// No description provided for @stOldest.
  ///
  /// In zh, this message translates to:
  /// **'优先长期未巩固的知识点'**
  String get stOldest;

  /// No description provided for @stCheck.
  ///
  /// In zh, this message translates to:
  /// **'随机抽查'**
  String get stCheck;

  /// No description provided for @stLast.
  ///
  /// In zh, this message translates to:
  /// **'最后掌握'**
  String get stLast;

  /// No description provided for @stNextCheck.
  ///
  /// In zh, this message translates to:
  /// **'下次巩固'**
  String get stNextCheck;

  /// No description provided for @stQuestions.
  ///
  /// In zh, this message translates to:
  /// **'手动出题'**
  String get stQuestions;

  /// No description provided for @stResume.
  ///
  /// In zh, this message translates to:
  /// **'继续复习'**
  String get stResume;

  /// No description provided for @stSelectVault.
  ///
  /// In zh, this message translates to:
  /// **'选择知识库'**
  String get stSelectVault;

  /// No description provided for @stPractice.
  ///
  /// In zh, this message translates to:
  /// **'复习方式'**
  String get stPractice;

  /// No description provided for @stRead.
  ///
  /// In zh, this message translates to:
  /// **'普通阅读'**
  String get stRead;

  /// No description provided for @stExercises.
  ///
  /// In zh, this message translates to:
  /// **'使用手动创建的练习题'**
  String get stExercises;

  /// No description provided for @questionAddChoice.
  ///
  /// In zh, this message translates to:
  /// **'添加选项'**
  String get questionAddChoice;

  /// No description provided for @questionAddQuestion.
  ///
  /// In zh, this message translates to:
  /// **'添加题目'**
  String get questionAddQuestion;

  /// No description provided for @questionChoice.
  ///
  /// In zh, this message translates to:
  /// **'选项'**
  String get questionChoice;

  /// No description provided for @questionCompleteThePromptAnswer.
  ///
  /// In zh, this message translates to:
  /// **'请填写题干、答案及选项，并标记正确选项'**
  String get questionCompleteThePromptAnswer;

  /// No description provided for @questionCorrect.
  ///
  /// In zh, this message translates to:
  /// **'正确'**
  String get questionCorrect;

  /// No description provided for @questionCorrectChoice.
  ///
  /// In zh, this message translates to:
  /// **'正确选项'**
  String get questionCorrectChoice;

  /// No description provided for @questionCouldNotLoadQuestions.
  ///
  /// In zh, this message translates to:
  /// **'无法读取题目'**
  String get questionCouldNotLoadQuestions;

  /// No description provided for @questionCouldNotSaveQuestion.
  ///
  /// In zh, this message translates to:
  /// **'无法保存题目'**
  String get questionCouldNotSaveQuestion;

  /// No description provided for @questionDictation.
  ///
  /// In zh, this message translates to:
  /// **'默写'**
  String get questionDictation;

  /// No description provided for @questionEditQuestion.
  ///
  /// In zh, this message translates to:
  /// **'编辑题目'**
  String get questionEditQuestion;

  /// No description provided for @questionFill.
  ///
  /// In zh, this message translates to:
  /// **'填空'**
  String get questionFill;

  /// No description provided for @questionFlashcard.
  ///
  /// In zh, this message translates to:
  /// **'正反面卡片'**
  String get questionFlashcard;

  /// No description provided for @questionHideAnswer.
  ///
  /// In zh, this message translates to:
  /// **'隐藏答案'**
  String get questionHideAnswer;

  /// No description provided for @questionIncorrect.
  ///
  /// In zh, this message translates to:
  /// **'错误'**
  String get questionIncorrect;

  /// No description provided for @questionMultiple.
  ///
  /// In zh, this message translates to:
  /// **'多选'**
  String get questionMultiple;

  /// No description provided for @questionNeedsPractice.
  ///
  /// In zh, this message translates to:
  /// **'需要练习'**
  String get questionNeedsPractice;

  /// No description provided for @questionNoPracticeQuestionsYet.
  ///
  /// In zh, this message translates to:
  /// **'尚无练习题'**
  String get questionNoPracticeQuestionsYet;

  /// No description provided for @questionPracticeQuestions.
  ///
  /// In zh, this message translates to:
  /// **'练习题'**
  String get questionPracticeQuestions;

  /// No description provided for @questionPromptOrReadingText.
  ///
  /// In zh, this message translates to:
  /// **'题干或阅读内容'**
  String get questionPromptOrReadingText;

  /// No description provided for @questionReading.
  ///
  /// In zh, this message translates to:
  /// **'普通阅读'**
  String get questionReading;

  /// No description provided for @questionRecalledCorrectly.
  ///
  /// In zh, this message translates to:
  /// **'回忆正确'**
  String get questionRecalledCorrectly;

  /// No description provided for @questionReferenceAnswer.
  ///
  /// In zh, this message translates to:
  /// **'参考答案'**
  String get questionReferenceAnswer;

  /// No description provided for @questionRemoveChoice.
  ///
  /// In zh, this message translates to:
  /// **'移除选项'**
  String get questionRemoveChoice;

  /// No description provided for @questionSave.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get questionSave;

  /// No description provided for @questionShowAnswer.
  ///
  /// In zh, this message translates to:
  /// **'查看答案'**
  String get questionShowAnswer;

  /// No description provided for @questionSingle.
  ///
  /// In zh, this message translates to:
  /// **'单选'**
  String get questionSingle;

  /// No description provided for @questionUsePractice.
  ///
  /// In zh, this message translates to:
  /// **'使用练习题'**
  String get questionUsePractice;

  /// No description provided for @questionYourAnswer.
  ///
  /// In zh, this message translates to:
  /// **'你的答案'**
  String get questionYourAnswer;

  /// No description provided for @studyCompletedElsewhere.
  ///
  /// In zh, this message translates to:
  /// **'其他入口已完成'**
  String get studyCompletedElsewhere;

  /// No description provided for @studyNoLongerAvailable.
  ///
  /// In zh, this message translates to:
  /// **'已移出当前队列'**
  String get studyNoLongerAvailable;

  /// No description provided for @studyNoCardsLeftToReview.
  ///
  /// In zh, this message translates to:
  /// **'没有待继续的卡片'**
  String get studyNoCardsLeftToReview;

  /// No description provided for @studyTask.
  ///
  /// In zh, this message translates to:
  /// **'任务'**
  String get studyTask;

  /// No description provided for @studyQuestion.
  ///
  /// In zh, this message translates to:
  /// **'题目'**
  String get studyQuestion;

  /// No description provided for @studyThisItemHasNoPractice.
  ///
  /// In zh, this message translates to:
  /// **'尚未添加练习题，本次阅读原文。'**
  String get studyThisItemHasNoPractice;

  /// No description provided for @studyPreviousQuestion.
  ///
  /// In zh, this message translates to:
  /// **'上一题'**
  String get studyPreviousQuestion;

  /// No description provided for @studyNextQuestion.
  ///
  /// In zh, this message translates to:
  /// **'下一题'**
  String get studyNextQuestion;

  /// No description provided for @studyViewOriginalNote.
  ///
  /// In zh, this message translates to:
  /// **'查看原始笔记'**
  String get studyViewOriginalNote;

  /// No description provided for @studyMoveCardToEnd.
  ///
  /// In zh, this message translates to:
  /// **'暂离当前卡片'**
  String get studyMoveCardToEnd;

  /// No description provided for @studyPauseReview.
  ///
  /// In zh, this message translates to:
  /// **'暂停复习'**
  String get studyPauseReview;

  /// No description provided for @studyStudySession.
  ///
  /// In zh, this message translates to:
  /// **'复习会话'**
  String get studyStudySession;

  /// No description provided for @sixReports.
  ///
  /// In zh, this message translates to:
  /// **'学习报告'**
  String get sixReports;

  /// No description provided for @sixFocus.
  ///
  /// In zh, this message translates to:
  /// **'专注计时'**
  String get sixFocus;

  /// No description provided for @sixReminders.
  ///
  /// In zh, this message translates to:
  /// **'通知设置'**
  String get sixReminders;

  /// No description provided for @sixEnable.
  ///
  /// In zh, this message translates to:
  /// **'启用本地提醒'**
  String get sixEnable;

  /// No description provided for @sixDue.
  ///
  /// In zh, this message translates to:
  /// **'按复习日提醒'**
  String get sixDue;

  /// No description provided for @sixDueBody.
  ///
  /// In zh, this message translates to:
  /// **'今天有笔记需要复习，点此开始。'**
  String get sixDueBody;

  /// No description provided for @sixDaily.
  ///
  /// In zh, this message translates to:
  /// **'每日复习提醒'**
  String get sixDaily;

  /// No description provided for @sixOverdue.
  ///
  /// In zh, this message translates to:
  /// **'逾期任务提醒'**
  String get sixOverdue;

  /// No description provided for @sixLong.
  ///
  /// In zh, this message translates to:
  /// **'长期巩固提醒'**
  String get sixLong;

  /// No description provided for @sixTimer.
  ///
  /// In zh, this message translates to:
  /// **'计时结束提醒'**
  String get sixTimer;

  /// No description provided for @sixItem.
  ///
  /// In zh, this message translates to:
  /// **'单项任务提醒'**
  String get sixItem;

  /// No description provided for @sixSound.
  ///
  /// In zh, this message translates to:
  /// **'声音'**
  String get sixSound;

  /// No description provided for @sixVibrate.
  ///
  /// In zh, this message translates to:
  /// **'振动'**
  String get sixVibrate;

  /// No description provided for @sixTime.
  ///
  /// In zh, this message translates to:
  /// **'提醒时间'**
  String get sixTime;

  /// No description provided for @sixQuietFrom.
  ///
  /// In zh, this message translates to:
  /// **'勿扰开始'**
  String get sixQuietFrom;

  /// No description provided for @sixQuietUntil.
  ///
  /// In zh, this message translates to:
  /// **'勿扰结束'**
  String get sixQuietUntil;

  /// No description provided for @sixDenied.
  ///
  /// In zh, this message translates to:
  /// **'系统通知未获允许，仍可在首页复习'**
  String get sixDenied;

  /// No description provided for @sixQuiet.
  ///
  /// In zh, this message translates to:
  /// **'启用勿扰时段'**
  String get sixQuiet;

  /// No description provided for @sixStats.
  ///
  /// In zh, this message translates to:
  /// **'学习统计'**
  String get sixStats;

  /// No description provided for @focusTitle.
  ///
  /// In zh, this message translates to:
  /// **'专注计时'**
  String get focusTitle;

  /// No description provided for @focusUp.
  ///
  /// In zh, this message translates to:
  /// **'正向计时'**
  String get focusUp;

  /// No description provided for @focusDown.
  ///
  /// In zh, this message translates to:
  /// **'倒计时'**
  String get focusDown;

  /// No description provided for @focusPomodoro.
  ///
  /// In zh, this message translates to:
  /// **'番茄钟'**
  String get focusPomodoro;

  /// No description provided for @focusStudy.
  ///
  /// In zh, this message translates to:
  /// **'学习'**
  String get focusStudy;

  /// No description provided for @focusReview.
  ///
  /// In zh, this message translates to:
  /// **'复习'**
  String get focusReview;

  /// No description provided for @focusMinutes.
  ///
  /// In zh, this message translates to:
  /// **'专注分钟数（1–1440）'**
  String get focusMinutes;

  /// No description provided for @focusSubject.
  ///
  /// In zh, this message translates to:
  /// **'关联学科（可选）'**
  String get focusSubject;

  /// No description provided for @focusItem.
  ///
  /// In zh, this message translates to:
  /// **'关联知识点'**
  String get focusItem;

  /// No description provided for @focusNone.
  ///
  /// In zh, this message translates to:
  /// **'不关联'**
  String get focusNone;

  /// No description provided for @focusStart.
  ///
  /// In zh, this message translates to:
  /// **'开始专注'**
  String get focusStart;

  /// No description provided for @focusPause.
  ///
  /// In zh, this message translates to:
  /// **'暂停'**
  String get focusPause;

  /// No description provided for @focusResume.
  ///
  /// In zh, this message translates to:
  /// **'继续'**
  String get focusResume;

  /// No description provided for @focusFinish.
  ///
  /// In zh, this message translates to:
  /// **'结束'**
  String get focusFinish;

  /// No description provided for @focusCompleted.
  ///
  /// In zh, this message translates to:
  /// **'上次专注时长'**
  String get focusCompleted;

  /// No description provided for @focusWarning.
  ///
  /// In zh, this message translates to:
  /// **'设备时间发生变化，请核对本次时长。'**
  String get focusWarning;

  /// No description provided for @focusRetry.
  ///
  /// In zh, this message translates to:
  /// **'读取或保存失败，请重试'**
  String get focusRetry;

  /// No description provided for @focusBreak.
  ///
  /// In zh, this message translates to:
  /// **'自由休息'**
  String get focusBreak;

  /// No description provided for @focusBreakHint.
  ///
  /// In zh, this message translates to:
  /// **'休息期间不计入专注时长。准备好后可开始下一轮。'**
  String get focusBreakHint;

  /// No description provided for @reportStats.
  ///
  /// In zh, this message translates to:
  /// **'学习统计'**
  String get reportStats;

  /// No description provided for @reportDay.
  ///
  /// In zh, this message translates to:
  /// **'日'**
  String get reportDay;

  /// No description provided for @reportYear.
  ///
  /// In zh, this message translates to:
  /// **'年'**
  String get reportYear;

  /// No description provided for @reportNew.
  ///
  /// In zh, this message translates to:
  /// **'新增笔记'**
  String get reportNew;

  /// No description provided for @reportDone.
  ///
  /// In zh, this message translates to:
  /// **'实际完成的复习'**
  String get reportDone;

  /// No description provided for @reportDue.
  ///
  /// In zh, this message translates to:
  /// **'按到期日的完成率'**
  String get reportDue;

  /// No description provided for @reportLate.
  ///
  /// In zh, this message translates to:
  /// **'本期到期且仍逾期'**
  String get reportLate;

  /// No description provided for @reportArchive.
  ///
  /// In zh, this message translates to:
  /// **'本期归档知识的当前状态'**
  String get reportArchive;

  /// No description provided for @reportStudy.
  ///
  /// In zh, this message translates to:
  /// **'学习用时'**
  String get reportStudy;

  /// No description provided for @reportReview.
  ///
  /// In zh, this message translates to:
  /// **'复习用时'**
  String get reportReview;

  /// No description provided for @reportChecks.
  ///
  /// In zh, this message translates to:
  /// **'抽查结果'**
  String get reportChecks;

  /// No description provided for @reportRatings.
  ///
  /// In zh, this message translates to:
  /// **'记忆评分'**
  String get reportRatings;

  /// No description provided for @reportUnrated.
  ///
  /// In zh, this message translates to:
  /// **'暂无评分'**
  String get reportUnrated;

  /// No description provided for @reportTrend.
  ///
  /// In zh, this message translates to:
  /// **'每日完成明细'**
  String get reportTrend;

  /// No description provided for @reportSubjects.
  ///
  /// In zh, this message translates to:
  /// **'新增笔记的学科分布'**
  String get reportSubjects;

  /// No description provided for @reportDifficulties.
  ///
  /// In zh, this message translates to:
  /// **'新增笔记的难度分布'**
  String get reportDifficulties;

  /// No description provided for @reportNone.
  ///
  /// In zh, this message translates to:
  /// **'此期间暂无记录'**
  String get reportNone;

  /// No description provided for @reportUnset.
  ///
  /// In zh, this message translates to:
  /// **'未设置'**
  String get reportUnset;

  /// No description provided for @reportNoDue.
  ///
  /// In zh, this message translates to:
  /// **'暂无到期任务'**
  String get reportNoDue;

  /// No description provided for @reportSeconds.
  ///
  /// In zh, this message translates to:
  /// **'秒'**
  String get reportSeconds;

  /// No description provided for @reportMinutes.
  ///
  /// In zh, this message translates to:
  /// **'分钟'**
  String get reportMinutes;

  /// No description provided for @exExchange.
  ///
  /// In zh, this message translates to:
  /// **'导入与导出'**
  String get exExchange;

  /// No description provided for @exBackup.
  ///
  /// In zh, this message translates to:
  /// **'备份与恢复'**
  String get exBackup;

  /// No description provided for @exAll.
  ///
  /// In zh, this message translates to:
  /// **'全部知识库'**
  String get exAll;

  /// No description provided for @exCurrent.
  ///
  /// In zh, this message translates to:
  /// **'当前知识库'**
  String get exCurrent;

  /// No description provided for @exExport.
  ///
  /// In zh, this message translates to:
  /// **'创建备份'**
  String get exExport;

  /// No description provided for @exRestore.
  ///
  /// In zh, this message translates to:
  /// **'选择备份文件'**
  String get exRestore;

  /// No description provided for @exPrivacy.
  ///
  /// In zh, this message translates to:
  /// **'备份可能包含私人笔记和附件，默认未加密。请选择信任的存储位置。'**
  String get exPrivacy;

  /// No description provided for @exMode.
  ///
  /// In zh, this message translates to:
  /// **'恢复方式'**
  String get exMode;

  /// No description provided for @exNew.
  ///
  /// In zh, this message translates to:
  /// **'恢复为新知识库'**
  String get exNew;

  /// No description provided for @exMerge.
  ///
  /// In zh, this message translates to:
  /// **'合并到当前知识库'**
  String get exMerge;

  /// No description provided for @exOverwrite.
  ///
  /// In zh, this message translates to:
  /// **'覆盖当前知识库'**
  String get exOverwrite;

  /// No description provided for @exReplace.
  ///
  /// In zh, this message translates to:
  /// **'替换全部知识库'**
  String get exReplace;

  /// No description provided for @exPreview.
  ///
  /// In zh, this message translates to:
  /// **'恢复预览'**
  String get exPreview;

  /// No description provided for @exCount.
  ///
  /// In zh, this message translates to:
  /// **'笔记'**
  String get exCount;

  /// No description provided for @exFiles.
  ///
  /// In zh, this message translates to:
  /// **'附件'**
  String get exFiles;

  /// No description provided for @exConflicts.
  ///
  /// In zh, this message translates to:
  /// **'冲突'**
  String get exConflicts;

  /// No description provided for @exAdded.
  ///
  /// In zh, this message translates to:
  /// **'新增'**
  String get exAdded;

  /// No description provided for @exSkipped.
  ///
  /// In zh, this message translates to:
  /// **'跳过'**
  String get exSkipped;

  /// No description provided for @exAuto.
  ///
  /// In zh, this message translates to:
  /// **'自动本地备份'**
  String get exAuto;

  /// No description provided for @exAutoHint.
  ///
  /// In zh, this message translates to:
  /// **'授权目录后，每天首次打开或返回应用时保存一份新备份。'**
  String get exAutoHint;

  /// No description provided for @exApplySettings.
  ///
  /// In zh, this message translates to:
  /// **'同时应用备份中的全局设置'**
  String get exApplySettings;

  /// No description provided for @exDone.
  ///
  /// In zh, this message translates to:
  /// **'操作已完成'**
  String get exDone;

  /// No description provided for @exShare.
  ///
  /// In zh, this message translates to:
  /// **'接收分享'**
  String get exShare;

  /// No description provided for @exSelect.
  ///
  /// In zh, this message translates to:
  /// **'选择目标知识库'**
  String get exSelect;

  /// No description provided for @exFailed.
  ///
  /// In zh, this message translates to:
  /// **'操作失败，请检查文件、可用空间和目录权限。'**
  String get exFailed;

  /// No description provided for @exReplaceAsk.
  ///
  /// In zh, this message translates to:
  /// **'确认替换全部知识库？'**
  String get exReplaceAsk;

  /// No description provided for @exPoint.
  ///
  /// In zh, this message translates to:
  /// **'从恢复点恢复'**
  String get exPoint;

  /// No description provided for @exNoPoint.
  ///
  /// In zh, this message translates to:
  /// **'暂无本地恢复点'**
  String get exNoPoint;

  /// No description provided for @fmtChoose.
  ///
  /// In zh, this message translates to:
  /// **'选择文件导入'**
  String get fmtChoose;

  /// No description provided for @fmtPreview.
  ///
  /// In zh, this message translates to:
  /// **'导入预览'**
  String get fmtPreview;

  /// No description provided for @fmtImport.
  ///
  /// In zh, this message translates to:
  /// **'确认导入'**
  String get fmtImport;

  /// No description provided for @fmtCopy.
  ///
  /// In zh, this message translates to:
  /// **'保留副本'**
  String get fmtCopy;

  /// No description provided for @fmtUpdate.
  ///
  /// In zh, this message translates to:
  /// **'更新原笔记'**
  String get fmtUpdate;

  /// No description provided for @fmtSkip.
  ///
  /// In zh, this message translates to:
  /// **'跳过重复项'**
  String get fmtSkip;

  /// No description provided for @fmtPlan.
  ///
  /// In zh, this message translates to:
  /// **'设置复习计划'**
  String get fmtPlan;

  /// No description provided for @fmtOnly.
  ///
  /// In zh, this message translates to:
  /// **'仅保存笔记'**
  String get fmtOnly;

  /// No description provided for @fmtStatus.
  ///
  /// In zh, this message translates to:
  /// **'导入报告'**
  String get fmtStatus;

  /// No description provided for @fmtExport.
  ///
  /// In zh, this message translates to:
  /// **'导出当前知识库'**
  String get fmtExport;

  /// No description provided for @fmtUnresolved.
  ///
  /// In zh, this message translates to:
  /// **'保留原文的引用'**
  String get fmtUnresolved;

  /// No description provided for @fmtConflict.
  ///
  /// In zh, this message translates to:
  /// **'同目录同名笔记'**
  String get fmtConflict;

  /// No description provided for @fmtUpdateAsk.
  ///
  /// In zh, this message translates to:
  /// **'确认更新预览中同目录同名的原笔记？'**
  String get fmtUpdateAsk;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
