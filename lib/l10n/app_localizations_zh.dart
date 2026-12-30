// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get displayOptions => '显示与动效';

  @override
  String get uiWeekOverview => '本周概览';

  @override
  String get uiTodayTasks => '今日任务';

  @override
  String get uiOverview => '学习概览';

  @override
  String get settingsData => '数据与隐私';

  @override
  String get settingsLearning => '学习与提醒';

  @override
  String get accentColor => '强调色';

  @override
  String get textSize => '文字大小';

  @override
  String get reduceMotion => '减少动态效果';

  @override
  String get motionHint => '简化页面切换，跟随系统的减弱动画设置。';

  @override
  String get colorBlue => '蓝色';

  @override
  String get colorIndigo => '靛蓝';

  @override
  String get colorTeal => '青绿';

  @override
  String get colorBerry => '莓红';

  @override
  String get colorOrange => '琥珀';

  @override
  String get typeDefault => '标准';

  @override
  String get typeLarger => '较大';

  @override
  String get typeLargest => '更大';

  @override
  String get onboardWrite => '轻点底部的「＋」，随时记录想法。';

  @override
  String get onboardReview => '为笔记设置间隔复习，在首页查看当天任务。';

  @override
  String get onboardLocal => '笔记保存在本机，离线也能读写。';

  @override
  String get editorHint => '开始书写';

  @override
  String get editorTools => '编辑工具';

  @override
  String get editorUntitled => '无标题';

  @override
  String editorCount(Object count) {
    return '$count 字';
  }

  @override
  String get kbUnfavorite => '取消收藏';

  @override
  String get widgetSettings => '桌面小组件';

  @override
  String get widgetReview => '待复习数量';

  @override
  String get widgetHelp =>
      '长按桌面，选择「小组件」即可添加。如果点上方选项没有反应，请在系统设置中检查本应用的「桌面快捷方式」权限。';

  @override
  String get stageAi => 'AI 辅助';

  @override
  String get upTitle => '版本与更新';

  @override
  String get privacyTitle => '隐私说明';

  @override
  String get privacyLocal => '笔记、附件和复习记录保存在本机。无需注册，离线也可以记笔记和复习。';

  @override
  String get privacySharing =>
      '普通备份未加密，可能包含私人笔记和附件，请妥善保管。系统通知和桌面小组件只展示通用提示或计数。';

  @override
  String get privacyNetwork =>
      '自动检查更新和 AI 默认关闭。手动检查或开启自动检查后，应用会向 GitHub 查询公开版本，不发送笔记。只有你逐次确认后，才会向你设置的 AI 服务发送所选文字和指令，可能产生第三方费用。';

  @override
  String get upInstalled => '已安装版本';

  @override
  String get upUnconfigured => '当前安装包尚未配置官方 GitHub 仓库。';

  @override
  String get upAuto => '自动检查更新';

  @override
  String get upAutoHint => '打开应用时访问 GitHub，每天最多自动检查一次。';

  @override
  String get upWorking => '正在检查…';

  @override
  String get upCheck => '检查更新';

  @override
  String get upError => '版本检查失败，请稍后重试。';

  @override
  String get upEmpty => '未找到公开发行版。';

  @override
  String get upNew => '发现新版本';

  @override
  String get upCurrent => '当前已是最新版本';

  @override
  String get upMissingApk => '此版本尚无可用的官方 APK。';

  @override
  String get upDownload => '下载官方 APK';

  @override
  String get upOpenFailed => '无法打开链接。';

  @override
  String get startupFailed => '无法读取本机设置。';

  @override
  String get retry => '重试';

  @override
  String get about => '关于';

  @override
  String get copyright => '© 2026 艾宾浩斯的笔记贡献者';

  @override
  String get licenses => '开源许可证';

  @override
  String get appTitle => '艾宾浩斯的笔记';

  @override
  String get home => '首页';

  @override
  String get calendar => '复习日历';

  @override
  String get add => '添加知识';

  @override
  String get library => '知识库';

  @override
  String get me => '个人中心';

  @override
  String get navCalendar => '日历';

  @override
  String get navAdd => '添加';

  @override
  String get navMe => '我的';

  @override
  String get welcome => '欢迎使用艾宾浩斯的笔记';

  @override
  String get welcomeBody => '间隔复习会让你隔一段时间再回顾学过的内容。应用设置保存在本机，无需注册。';

  @override
  String get skip => '跳过引导';

  @override
  String get start => '进入首页';

  @override
  String get homeEmpty => '今天没有安排复习';

  @override
  String get calendarEmpty => '暂无复习计划';

  @override
  String get addEmpty => '笔记编辑功能将在后续版本开放';

  @override
  String get libraryEmpty => '知识库中还没有笔记';

  @override
  String get theme => '主题';

  @override
  String get language => '语言';

  @override
  String get system => '跟随系统';

  @override
  String get light => '浅色';

  @override
  String get dark => '深色';

  @override
  String get chinese => '简体中文';

  @override
  String get english => 'English';

  @override
  String get saveError => '未能保存设置，请重试。';

  @override
  String get appearance => '外观设置';

  @override
  String get viewCalendar => '查看复习日历';

  @override
  String get vaultMenu => '知识库管理';

  @override
  String get newVault => '新建知识库';

  @override
  String get renameVault => '重命名知识库';

  @override
  String get deleteVault => '删除当前知识库';

  @override
  String get vaultName => '知识库名称';

  @override
  String get vaultDeleteWarning => '此操作会删除本库的所有笔记与附件。请先保留备份。';

  @override
  String get vaultCancel => '取消';

  @override
  String get vaultConfirm => '确认';

  @override
  String get vaultLoadError => '无法打开知识库';

  @override
  String get vaultOperationError => '操作失败，请重试';

  @override
  String get kbSearch => '搜索标题、正文、标签';

  @override
  String get kbFav => '收藏';

  @override
  String get kbTrash => '回收站';

  @override
  String get kbFolder => '文件夹';

  @override
  String get kbRoot => '根目录';

  @override
  String get kbAll => '全部笔记';

  @override
  String get kbSort => '排序';

  @override
  String get kbRecent => '最近修改';

  @override
  String get kbTitle => '标题';

  @override
  String get kbCreated => '创建时间';

  @override
  String get kbEdit => '编辑';

  @override
  String get kbCopy => '复制';

  @override
  String get kbMove => '移动';

  @override
  String get kbRestore => '恢复';

  @override
  String get kbPurge => '永久删除';

  @override
  String get kbBin => '移入回收站';

  @override
  String get kbConfirm => '确认';

  @override
  String get kbCancel => '取消';

  @override
  String get kbRename => '重命名';

  @override
  String get kbNewFolder => '新建文件夹';

  @override
  String get kbRemoveFolder => '删除空文件夹';

  @override
  String get kbManage => '管理文件夹';

  @override
  String get kbSelect => '批量选择';

  @override
  String get kbClear => '清除筛选';

  @override
  String get kbMore => '加载更多';

  @override
  String get kbFailed => '操作失败，请检查数据后重试';

  @override
  String get kbEmpty => '没有符合条件的笔记';

  @override
  String get kbLinks => '文中双链';

  @override
  String get kbBack => '反向链接';

  @override
  String get kbItems => '知识点';

  @override
  String get kbRebind => '重新绑定';

  @override
  String get kbTarget => '选择目标笔记';

  @override
  String get kbAmbiguous => '有多个候选';

  @override
  String get kbMissing => '目标失效';

  @override
  String get kbNote => '笔记';

  @override
  String get kbDetail => '笔记详情';

  @override
  String get kbAttributes => '属性';

  @override
  String get kbBatch => '所选笔记';

  @override
  String get kbPermanent => '永久删除所选笔记及其知识点？此操作无法撤销。';

  @override
  String get kbTrashPrompt => '将所选笔记移入回收站？稍后可恢复。';

  @override
  String get kbFolderName => '文件夹名称';

  @override
  String get kbEmptyFolder => '仅可删除空文件夹，请先移出内容。';

  @override
  String get kbFilters => '筛选';

  @override
  String get kbSubject => '学科';

  @override
  String get kbChapter => '章节';

  @override
  String get kbTag => '标签';

  @override
  String get kbDifficulty => '难度';

  @override
  String get kbImportance => '重要程度';

  @override
  String get kbStudy => '学习日期';

  @override
  String get kbModified => '修改时间';

  @override
  String get kbUnfiled => '未分类';

  @override
  String get kbSelected => '已选';

  @override
  String get kbActions => '操作';

  @override
  String get kbPickFolder => '选择文件夹';

  @override
  String get kbNoLinks => '暂无双链';

  @override
  String get kbSnapshot => '原文快照';

  @override
  String get kbRebindHint => '打开编辑器，选中新的原文位置后重新绑定。';

  @override
  String get kbId => '标识';

  @override
  String get editorTitle => '标题';

  @override
  String get editorBody => 'Markdown 正文';

  @override
  String get editorPreview => '阅读预览';

  @override
  String get editorSource => '源码编辑';

  @override
  String get editorFormat => '插入格式';

  @override
  String get editorFile => '添加图片或音频';

  @override
  String get editorSave => '保存笔记';

  @override
  String get editorSaved => '笔记已保存';

  @override
  String get editorDraft => '草稿已保存';

  @override
  String get editorPending => '正在保存草稿';

  @override
  String get editorFailure => '操作失败，请重试';

  @override
  String get editorMissing => '笔记不可用';

  @override
  String get editorProperties => '笔记属性';

  @override
  String get editorSubject => '学科';

  @override
  String get editorChapter => '章节';

  @override
  String get editorFolder => '文件夹';

  @override
  String get editorRoot => '根目录';

  @override
  String get editorTags => '标签（逗号分隔）';

  @override
  String get editorDate => '学习日期';

  @override
  String get editorImportance => '重要程度';

  @override
  String get editorDifficulty => '难度';

  @override
  String get editorFavorite => '收藏';

  @override
  String get editorUndo => '撤销';

  @override
  String get editorRedo => '重做';

  @override
  String get editorSelect => '将选区拆为知识点';

  @override
  String get editorHeadings => '按章节拆分';

  @override
  String get editorConfirm => '确认';

  @override
  String get editorCancel => '取消';

  @override
  String get editorSplit => '新增知识点（保留原文）';

  @override
  String get editorTitleRequired => '请填写笔记标题';

  @override
  String get editorMediaUnavailable => '媒体不可用';

  @override
  String get editorAudio => '播放或暂停音频';

  @override
  String get editorBlocked => '外部媒体已屏蔽';

  @override
  String get editorNoSelection => '请先选择一段正文';

  @override
  String get editorNoHeading => '正文中没有 Markdown 标题';

  @override
  String get editorSavedFirst => '请先保存笔记和当前修改';

  @override
  String get editorSavedItems => '知识点已保存';

  @override
  String get editorWhole => '创建整篇知识点';

  @override
  String get editorWriteError => '草稿保存失败，点此重试';

  @override
  String get editorAnother => '新建另一篇笔记';

  @override
  String get noteBodyHeading => '正文';

  @override
  String get readOriginal => '查看原文';

  @override
  String get readingDraft => '正在显示自动保存的草稿';

  @override
  String get emptyBody => '这篇笔记还没有保存正文。';

  @override
  String get rvPlan => '复习计划';

  @override
  String get rvStart => '开启计划';

  @override
  String get rvSavePlan => '保存并建计划';

  @override
  String get rvAutoPlan => '自动安排复习';

  @override
  String get rvEbbinghaus => '艾宾浩斯曲线';

  @override
  String get rvEbbinghausHint => '从学习日开始，依次间隔 1、3、7、14、30 天。完成 5 次复习后自动归档。';

  @override
  String get rvFixed => '固定周期';

  @override
  String get rvCustom => '自定义周期';

  @override
  String get rvSmart => '智能复习';

  @override
  String get rvKeep => '保留逾期';

  @override
  String get rvPostpone => '顺延至次日';

  @override
  String get rvRecalc => '按实际完成日重算';

  @override
  String get rvOffsets => '累计天数（用逗号分隔）';

  @override
  String get rvInvalid => '请输入严格递增的正整数天数';

  @override
  String get rvPreview => '预览复习日期';

  @override
  String get rvStartDay => '学习日期';

  @override
  String get rvMode => '排程模式';

  @override
  String get rvPolicy => '逾期策略';

  @override
  String get rvDefaults => '复习默认设置';

  @override
  String get rvGlobal => '全局默认';

  @override
  String get rvSubject => '该学科默认';

  @override
  String get rvTemplates => '周期模板';

  @override
  String get rvSaveTemplate => '保存为模板';

  @override
  String get rvTemplateName => '模板名称';

  @override
  String get rvUse => '使用';

  @override
  String get rvRename => '修改';

  @override
  String get rvDelete => '删除';

  @override
  String get rvCopy => '复制';

  @override
  String get rvSettingsHint => '默认设置用于以后开启的计划。';

  @override
  String get rvEstimate => '记忆曲线（估算）';

  @override
  String get rvFuture => '预测';

  @override
  String get rvEvents => '实际记录';

  @override
  String get rvNext => '下一次复习';

  @override
  String get rvRestart => '重启计划';

  @override
  String get rvRestartHint => '旧轮未完成节点将关闭，已完成记录保留。';

  @override
  String get rvPause => '暂停计划';

  @override
  String get rvResume => '恢复计划';

  @override
  String get rvDetails => '计划详情';

  @override
  String get rvEmptyEvents => '还没有复习记录';

  @override
  String get rvReviewCap => '每日复习软上限（0 表示不限）';

  @override
  String get rvNewCap => '每日新增软上限（0 表示不限）';

  @override
  String get rvSource => '恢复全局默认';

  @override
  String get rvThreshold => '智能归档：连续记得或熟练次数';

  @override
  String get rvDays => '智能归档：模型间隔天数';

  @override
  String get rvOptional => '记忆评价（固定与自定义）';

  @override
  String get rbAll => '全部知识库';

  @override
  String get rbActive => '当前知识库';

  @override
  String get rbToday => '今天';

  @override
  String get rbWeek => '周';

  @override
  String get rbMonth => '月';

  @override
  String get rbDue => '待复习';

  @override
  String get rbDone => '已完成';

  @override
  String get rbLate => '已逾期';

  @override
  String get rbAllStates => '全部状态';

  @override
  String get rbSubjects => '全部学科';

  @override
  String get rbPartial => '未能读取的知识库';

  @override
  String get rbLoad => '每日复习负荷';

  @override
  String get rbPlan => '计划';

  @override
  String get rbHistory => '历史';

  @override
  String get rbOriginal => '原定日期';

  @override
  String get rbComplete => '完成复习';

  @override
  String get rbSkip => '跳过并补做';

  @override
  String get rbMove => '调整日期';

  @override
  String get rbRating => '选择记忆评分';

  @override
  String get rbAgain => '忘记';

  @override
  String get rbHard => '模糊';

  @override
  String get rbGood => '记得';

  @override
  String get rbEasy => '熟练';

  @override
  String get rbConfirm => '确认影响';

  @override
  String get rbNext => '后继任务';

  @override
  String get rbFailed => '操作失败，请刷新并重试';

  @override
  String get rbProgress => '今日进度';

  @override
  String get rbFilter => '筛选';

  @override
  String get rbState => '知识状态';

  @override
  String get rbLearning => '学习中';

  @override
  String get rbArchived => '已归档';

  @override
  String get rbNew => '今日新增知识';

  @override
  String get rbMastered => '已掌握';

  @override
  String get rbPrev => '上一周期';

  @override
  String get rbForward => '下一周期';

  @override
  String get rbLimits => '每日软上限';

  @override
  String get rbUnlimited => '留空为无限制';

  @override
  String get rbReviewLimit => '复习上限';

  @override
  String get rbNewLimit => '新增上限';

  @override
  String get rbExceed => '超过软上限';

  @override
  String get rbStart => '开始复习';

  @override
  String get rbSnapshot => '知识点';

  @override
  String get rbActual => '实际完成';

  @override
  String get rbPendingAction => '待处理';

  @override
  String get rbMoved => '改期';

  @override
  String get rbSkipped => '已跳过';

  @override
  String get rvUnrated => '本次不评分';

  @override
  String get rvCancelled => '已取消';

  @override
  String get rvBatch => '批量应用到当前知识库';

  @override
  String get rvBatchPreview => '选择要按新设置重启的活动计划。旧轮的待办将取消，历史记录保留。';

  @override
  String get stArchive => '归档知识';

  @override
  String get stReinforce => '待巩固';

  @override
  String get stStay => '暂不开计划，留在归档';

  @override
  String get stPeriod => '长期巩固周期';

  @override
  String get stLongEnabled => '启用长期巩固提醒';

  @override
  String get stDays => '间隔天数';

  @override
  String get stReveal => '查看知识点正文';

  @override
  String get stArchiveEmpty => '暂无已归档知识点';

  @override
  String get stAll => '全部';

  @override
  String get stCount => '抽查数量';

  @override
  String get stOldest => '优先长期未巩固的知识点';

  @override
  String get stCheck => '随机抽查';

  @override
  String get stLast => '最后掌握';

  @override
  String get stNextCheck => '下次巩固';

  @override
  String get stQuestions => '手动出题';

  @override
  String get stResume => '继续复习';

  @override
  String get stSelectVault => '选择知识库';

  @override
  String get stPractice => '复习方式';

  @override
  String get stRead => '普通阅读';

  @override
  String get stExercises => '使用手动创建的练习题';

  @override
  String get questionAddChoice => '添加选项';

  @override
  String get questionAddQuestion => '添加题目';

  @override
  String get questionChoice => '选项';

  @override
  String get questionCompleteThePromptAnswer => '请填写题干、答案及选项，并标记正确选项';

  @override
  String get questionCorrect => '正确';

  @override
  String get questionCorrectChoice => '正确选项';

  @override
  String get questionCouldNotLoadQuestions => '无法读取题目';

  @override
  String get questionCouldNotSaveQuestion => '无法保存题目';

  @override
  String get questionDictation => '默写';

  @override
  String get questionEditQuestion => '编辑题目';

  @override
  String get questionFill => '填空';

  @override
  String get questionFlashcard => '正反面卡片';

  @override
  String get questionHideAnswer => '隐藏答案';

  @override
  String get questionIncorrect => '错误';

  @override
  String get questionMultiple => '多选';

  @override
  String get questionNeedsPractice => '需要练习';

  @override
  String get questionNoPracticeQuestionsYet => '尚无练习题';

  @override
  String get questionPracticeQuestions => '练习题';

  @override
  String get questionPromptOrReadingText => '题干或阅读内容';

  @override
  String get questionReading => '普通阅读';

  @override
  String get questionRecalledCorrectly => '回忆正确';

  @override
  String get questionReferenceAnswer => '参考答案';

  @override
  String get questionRemoveChoice => '移除选项';

  @override
  String get questionSave => '保存';

  @override
  String get questionShowAnswer => '查看答案';

  @override
  String get questionSingle => '单选';

  @override
  String get questionUsePractice => '使用练习题';

  @override
  String get questionYourAnswer => '你的答案';

  @override
  String get studyCompletedElsewhere => '其他入口已完成';

  @override
  String get studyNoLongerAvailable => '已移出当前队列';

  @override
  String get studyNoCardsLeftToReview => '没有待继续的卡片';

  @override
  String get studyTask => '任务';

  @override
  String get studyQuestion => '题目';

  @override
  String get studyThisItemHasNoPractice => '尚未添加练习题，本次阅读原文。';

  @override
  String get studyPreviousQuestion => '上一题';

  @override
  String get studyNextQuestion => '下一题';

  @override
  String get studyViewOriginalNote => '查看原始笔记';

  @override
  String get studyMoveCardToEnd => '暂离当前卡片';

  @override
  String get studyPauseReview => '暂停复习';

  @override
  String get studyStudySession => '复习会话';

  @override
  String get sixReports => '学习报告';

  @override
  String get sixFocus => '专注计时';

  @override
  String get sixReminders => '通知设置';

  @override
  String get sixEnable => '启用本地提醒';

  @override
  String get sixDue => '按复习日提醒';

  @override
  String get sixDueBody => '今天有笔记需要复习，点此开始。';

  @override
  String get sixDaily => '每日复习提醒';

  @override
  String get sixOverdue => '逾期任务提醒';

  @override
  String get sixLong => '长期巩固提醒';

  @override
  String get sixTimer => '计时结束提醒';

  @override
  String get sixItem => '单项任务提醒';

  @override
  String get sixSound => '声音';

  @override
  String get sixVibrate => '振动';

  @override
  String get sixTime => '提醒时间';

  @override
  String get sixQuietFrom => '勿扰开始';

  @override
  String get sixQuietUntil => '勿扰结束';

  @override
  String get sixDenied => '系统通知未获允许，仍可在首页复习';

  @override
  String get sixQuiet => '启用勿扰时段';

  @override
  String get sixStats => '学习统计';

  @override
  String get focusTitle => '专注计时';

  @override
  String get focusUp => '正向计时';

  @override
  String get focusDown => '倒计时';

  @override
  String get focusPomodoro => '番茄钟';

  @override
  String get focusStudy => '学习';

  @override
  String get focusReview => '复习';

  @override
  String get focusMinutes => '专注分钟数（1–1440）';

  @override
  String get focusSubject => '关联学科（可选）';

  @override
  String get focusItem => '关联知识点';

  @override
  String get focusNone => '不关联';

  @override
  String get focusStart => '开始专注';

  @override
  String get focusPause => '暂停';

  @override
  String get focusResume => '继续';

  @override
  String get focusFinish => '结束';

  @override
  String get focusCompleted => '上次专注时长';

  @override
  String get focusWarning => '设备时间发生变化，请核对本次时长。';

  @override
  String get focusRetry => '读取或保存失败，请重试';

  @override
  String get focusBreak => '自由休息';

  @override
  String get focusBreakHint => '休息期间不计入专注时长。准备好后可开始下一轮。';

  @override
  String get reportStats => '学习统计';

  @override
  String get reportDay => '日';

  @override
  String get reportYear => '年';

  @override
  String get reportNew => '新增笔记';

  @override
  String get reportDone => '实际完成的复习';

  @override
  String get reportDue => '按到期日的完成率';

  @override
  String get reportLate => '本期到期且仍逾期';

  @override
  String get reportArchive => '本期归档知识的当前状态';

  @override
  String get reportStudy => '学习用时';

  @override
  String get reportReview => '复习用时';

  @override
  String get reportChecks => '抽查结果';

  @override
  String get reportRatings => '记忆评分';

  @override
  String get reportUnrated => '暂无评分';

  @override
  String get reportTrend => '每日完成明细';

  @override
  String get reportSubjects => '新增笔记的学科分布';

  @override
  String get reportDifficulties => '新增笔记的难度分布';

  @override
  String get reportNone => '此期间暂无记录';

  @override
  String get reportUnset => '未设置';

  @override
  String get reportNoDue => '暂无到期任务';

  @override
  String get reportSeconds => '秒';

  @override
  String get reportMinutes => '分钟';

  @override
  String get exExchange => '导入与导出';

  @override
  String get exBackup => '备份与恢复';

  @override
  String get exAll => '全部知识库';

  @override
  String get exCurrent => '当前知识库';

  @override
  String get exExport => '创建备份';

  @override
  String get exRestore => '选择备份文件';

  @override
  String get exPrivacy => '备份可能包含私人笔记和附件，默认未加密。请选择信任的存储位置。';

  @override
  String get exMode => '恢复方式';

  @override
  String get exNew => '恢复为新知识库';

  @override
  String get exMerge => '合并到当前知识库';

  @override
  String get exOverwrite => '覆盖当前知识库';

  @override
  String get exReplace => '替换全部知识库';

  @override
  String get exPreview => '恢复预览';

  @override
  String get exCount => '笔记';

  @override
  String get exFiles => '附件';

  @override
  String get exConflicts => '冲突';

  @override
  String get exAdded => '新增';

  @override
  String get exSkipped => '跳过';

  @override
  String get exAuto => '自动本地备份';

  @override
  String get exAutoHint => '授权目录后，每天首次打开或返回应用时保存一份新备份。';

  @override
  String get exApplySettings => '同时应用备份中的全局设置';

  @override
  String get exDone => '操作已完成';

  @override
  String get exShare => '接收分享';

  @override
  String get exSelect => '选择目标知识库';

  @override
  String get exFailed => '操作失败，请检查文件、可用空间和目录权限。';

  @override
  String get exReplaceAsk => '确认替换全部知识库？';

  @override
  String get exPoint => '从恢复点恢复';

  @override
  String get exNoPoint => '暂无本地恢复点';

  @override
  String get fmtChoose => '选择文件导入';

  @override
  String get fmtPreview => '导入预览';

  @override
  String get fmtImport => '确认导入';

  @override
  String get fmtCopy => '保留副本';

  @override
  String get fmtUpdate => '更新原笔记';

  @override
  String get fmtSkip => '跳过重复项';

  @override
  String get fmtPlan => '设置复习计划';

  @override
  String get fmtOnly => '仅保存笔记';

  @override
  String get fmtStatus => '导入报告';

  @override
  String get fmtExport => '导出当前知识库';

  @override
  String get fmtUnresolved => '保留原文的引用';

  @override
  String get fmtConflict => '同目录同名笔记';

  @override
  String get fmtUpdateAsk => '确认更新预览中同目录同名的原笔记？';
}
