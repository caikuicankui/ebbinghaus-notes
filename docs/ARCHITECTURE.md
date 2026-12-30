# 艾宾浩斯的笔记 · 功能与技术设计

一篇笔记保存你写的 Markdown 原文。你可以直接复习整篇，也能从同一篇笔记拆出多个知识点。每个知识点独立安排复习。一次复习可以有多道题，提交时只完成一个任务。归档后仍能打开笔记、查看历史和参加随机抽查。

## 从页面找到实现

| 入口 | 用户操作 | 主要代码 |
| --- | --- | --- |
| 首页和复习日历 | 查看待办、逾期、未来安排，按知识库切换范围，进入复习 | [任务面板](../lib/features/review/presentation/review_board.dart)、[日历](../lib/features/review/presentation/review_calendar.dart) |
| 添加知识 | 分开填写标题和正文，自动保存，在侧栏设置属性、预览、插入附件或拆分 | [编辑器](../lib/features/editor/note_editor.dart)、[阅读预览](../lib/features/editor/note_preview.dart) |
| 知识库 | 搜索、收藏、分类、打开正文、查看双链、移入回收站 | [笔记列表](../lib/features/library/presentation/library_page.dart)、[详情](../lib/features/library/presentation/note_detail.dart) |
| 复习与归档 | 阅读、翻卡、填空、选择、默写，恢复进度或发起抽查 | [复习页](../lib/features/review/presentation/study_page.dart)、[归档页](../lib/features/review/presentation/archive_page.dart) |
| 我的 | 报告、计时、复习默认值、通知、组件、主题、数据交换、AI 和更新 | [设置入口](../lib/features/settings/settings_panel.dart) |

## 一次保存经过哪些层

1. [启动入口](../lib/main.dart) 加载普通偏好并建立 Riverpod 作用域。[应用入口](../lib/app.dart) 用 GoRouter 管理路由，[底部导航](../lib/features/navigation/notes_shell.dart) 保留各分支状态。中英文来自 `lib/l10n`，配色与排版来自 `lib/design`。
2. 编辑器通过 [知识库上下文](../lib/features/library/library_context.dart) 取得目标库。默认自动安排复习时，首次保存调用 `saveNoteAndStart`，将笔记、计划和初始任务写入同一库的事务。再次编辑沿用既有计划。自动整篇复习读取最新正文，正文为空时可用标题。手动切片保留选取时的文字快照。
3. [默认值解析](../lib/features/review/application/plan_defaults.dart) 逐项合并内置值、全局设置和当前库的学科设置。用户可对具体计划再调整。计划保存参数快照，后续变更默认值不会直接重排已有任务。
4. [排程算法](../lib/features/review/domain/scheduler.dart) 只根据输入日期、参数、评分和模型状态计算结果。[数据库实现](../lib/features/library/data/vault_schedule.dart) 在事务内校验计划版本，写入结果和日志。应用通知相关页面刷新，列表每次追加 50 篇。搜索仍可匹配摘要以外的正文。
5. 通知和小组件显示来自本地记录。应用启动、回到前台及知识库切换时重新同步。Android 端在 `android/app/src/main/kotlin/org/ebbinghausnotes/ebbinghaus_notes` 下通过 `MainActivity` 对接文件、提醒、组件、时钟和凭据。通知权限或省电策略会影响提醒，用户仍可直接打开首页复习。

## 复习日期如何计算

日期按设备当地自然日记录。算法把年月日转成 UTC 零点做日期加减，避免夏令时切换导致少算或多算一天。实际操作另存 UTC 时间和操作时的本地日期。例子以 2026 年 12 月 30 日为学习日。

| 选择 | 规则 | 示例 |
| --- | --- | --- |
| 艾宾浩斯预设，手动新建默认 | 从上次计划日算起间隔 1、3、7、14、30 天，存成自定义模式和累计偏移 1、4、11、25、55 | 12 月 31 日、次年 1 月 3 日、1 月 10 日、1 月 24 日、2 月 23 日 |
| 固定模式 | 从学习日累计偏移 1、2、4、7、15、30 天 | 前三次为 12 月 31 日、次年 1 月 1 日和 1 月 3 日 |
| 自定义模式 | 用户输入严格递增的正整数，均相对学习日计算 | 若填 2、5，安排在次年 1 月 1 日和 1 月 4 日 |
| 智能模式 | 学习日先安排一次评分。离线 FSRS-6 使用 `fsrs` 2.0.1，根据实际评分时间、四档评分和上次状态决定下次间隔 | 默认目标保留率 0.90，连续至少 3 次“记得”或“熟练”且新间隔至少 30 天才归档。未评分不能提交 |

- 任务**逾期**后默认保留原计划。顺延策略把过期的待办移到次日。按实际日期重算时，固定和自定义模式在迟到完成后，按后续累计偏移与当前偏移的差重新排期。例如第 4 天的任务在第 6 天完成，第 7 天的任务就移到第 9 天。提前完成不会触发这次重算。
- **跳过**会终结原任务并为同一节点生成补做任务，默认次日。**暂停**后恢复会按暂停天数平移未完成任务。重新开始时保留旧轮日志。
- 提交**完成**操作时先查操作标识，已完成的任务不会重复计入。智能模式若仍需复习会先生成下一条任务。计划不再有待办时才**归档**，补做也在检查范围内。手动新建默认不开长期提醒。
- **随机抽查**的[抽取逻辑](../lib/features/review/data/archive_store.dart) 按知识点去重后打乱，优先复习长期未巩固内容时再按上次抽查日排序。同一次抽查保存独立进度。未掌握时可留在归档标记待巩固，或显式开始新计划。
- [记忆曲线](../lib/features/review/presentation/retention_curve.dart) 对固定和自定义模式使用估算式 `R = 2^(-t/h)`，其中 t 为经过天数，初始半衰期 h 为一天。完成复习后 h 取距下次待办的天数，最少一天。若无待办则取 30 天。智能模式使用模型估计。**学习报告**区分实际完成日与任务到期日，预测值不算实测评分。

## SQLite 文件与约束

应用支持目录下的 `library/catalog.sqlite` 为目录库，结构版本 1。`vaults` 存库名和 ID，`active` 通过单一槽位指向当前库。每个库使用独立的 `library/<库 ID>/vault-v4.sqlite`，结构版本 4。Drift 在后台打开 SQLite，启用外键并核对库内 `vault.id`。表名可以在 [数据库定义](../lib/features/library/data/library_impl.dart) 及同目录的 `vault_*.dart` 中查到。

| 业务 | 表及关联 |
| --- | --- |
| 正文与组织 | `folders.parentId` 指向上级目录。`notes` 保存原文、学科、章节、标签 JSON、学习日期、收藏和回收时间。`note_creation_days` 保留新增统计的本地日期。`drafts` 单独保存草稿 |
| 知识点和链接 | `items` 记录所属笔记、选区和快照。`whole_items` 将笔记映射到整篇知识点。`links` 保存原始链接和可为空的目标 ID。`questions` 通过知识点关联题目 |
| 附件 | `attachments` 保存名称、类型、大小与摘要，文件保存在该库的 `media/<附件 ID>`。`refs` 和 `draft_refs` 分别保存正式笔记和草稿的引用 |
| 排程 | `review_plans` 对每个知识点至多保留一个活动或暂停计划。`review_tasks` 的计划、节点、尝试序号组合唯一，区分原始日期与当前到期日。`review_events` 用操作 ID 作主键，同一任务的完成事件至多一条 |
| 会话与抽查 | `review_sessions` 和 `session_cards` 保存顺序、题目、答案与进度。`archive_state` 记录掌握情况和巩固周期。`archive_sessions` 与 `archive_draws` 保留抽查顺序和结果 |
| 专注学习 | `study_sessions` 保存计时模式、目标和已用时间，`focus_segments` 按日记录学习时长 |

## 迁移、恢复与隐私

- 升级旧库时先通过 SQLite 快照得到临时副本，在副本上迁移。核对库 ID、完整性和外键后才改名为新版本文件，旧文件保留。附件先写暂存文件，检查类型和摘要后登记引用并移动，打开知识库时再检查未引用文件。
- [备份实现](../lib/features/library/data/library_backup.dart) 将目录、各库表数据和附件打包。清单记录格式版本 1、数据库版本 4、创建时间以及文件大小与 SHA-256。普通备份未加密，摘要用于发现文件损坏。
- 恢复先预览和校验，再构建独立候选库。默认恢复为新知识库。合并、覆盖或整机替换时重新核对预览时的原数据并保留恢复点。整机替换要求额外确认。目录事务提交后才使用新映射。
- 普通偏好存于 SharedPreferences。[恢复页面](../lib/features/exchange/backup_page.dart) 按新库 ID 重映射学科与模板设置。恢复全局设置需用户勾选，包含强调色、字号和减少动画。旧备份缺失的显示字段不覆盖本机选择。偏好写入晚于目录事务，两者不能一并回滚，遇到恢复报错先检查知识库和设置再决定是否重试。
- 服务商密钥由 Android 端管理，不进入普通备份。AI 请求须逐次确认，自动检查更新默认关闭。详见[隐私说明](../PRIVACY.md)。

## 怎样复核

排程样例见 `test/scheduler_test.dart` 和 `test/review_store_test.dart`，多库与备份见 `test/library_store_test.dart` 和 `test/backup_service_test.dart`。构建与真机验证步骤见[发布准备说明](stage-10/README.md)。[Android 工作流](../.github/workflows/android.yml) 在推送和拉取请求时检查格式、静态分析、自动化测试、未签名 APK 和许可，签名与公开发布另行进行。
