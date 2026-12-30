import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'design/notes_theme.dart';
import 'design/theme_transition.dart';
import 'features/settings/display_page.dart';
import 'features/settings/settings_panel.dart';
import 'features/reminders/reminder_sync.dart';
import 'features/widgets/widget_platform.dart';
import 'features/updates/update_page.dart';
import 'features/reminders/reminder_platform.dart';
import 'features/library/library_context.dart';
import 'features/review/presentation/archive_page.dart';
import 'features/review/presentation/study_page.dart';
import 'features/focus/focus_page.dart';
import 'features/exchange/exchange_page.dart';
import 'features/exchange/exchange_file.dart';
import 'features/exchange/exchange_platform.dart';
import 'features/exchange/backup_page.dart';
import 'features/navigation/notes_shell.dart';
import 'features/onboarding/onboarding_page.dart';
import 'features/settings/settings.dart';
import 'l10n/app_localizations.dart';

// 字号、语言或明暗模式变化时复用已经生成的两套主题。
final _themes = Provider((ref) {
  final accent = ref.watch(displayProvider.select((display) => display.accent));
  return (
    light: notesTheme(Brightness.light, accent),
    dark: notesTheme(Brightness.dark, accent),
  );
});

class NotesApp extends ConsumerStatefulWidget {
  const NotesApp({super.key});

  @override
  ConsumerState<NotesApp> createState() => _NotesAppState();
}

class _TopRoute extends NavigatorObserver {
  Route<dynamic>? current;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    current = topRoute;
  }
}

class _NotesAppState extends ConsumerState<NotesApp>
    with WidgetsBindingObserver {
  final nav = GlobalKey<NavigatorState>();
  final top = _TopRoute();
  Future<void> pending = Future.value();
  Map<String, String>? deferred;
  final shares = <List<ExchangeFile>>[];
  bool sharing = false;
  Future<void> receive() async {
    if (sharing || shares.isEmpty || !ref.read(settingsProvider).onboarded) {
      return;
    }
    sharing = true;
    try {
      while (mounted && shares.isNotEmpty) {
        final files = shares.removeAt(0);
        final c = await ref.read(catalogProvider.future);
        final ctx = nav.currentState?.overlay?.context;
        if (ctx == null || !ctx.mounted) return;
        final id = await showDialog<String>(
          context: ctx,
          builder: (d) => SimpleDialog(
            title: Text(AppLocalizations.of(d)!.exSelect),
            children: [
              for (final e in c.choices)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(d, e.id),
                  child: Text(e.name),
                ),
            ],
          ),
        );
        if (id == null || !mounted) continue;
        final v = await c.store.vault(id);
        if (!mounted) return;
        await nav.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => ExchangePage(
              vault: v,
              vaultName: c.choices.firstWhere((e) => e.id == id).name,
              incoming: files,
            ),
          ),
        );
        if (mounted) notifyLibraryChanged(ref);
      }
    } finally {
      sharing = false;
    }
  }

  void autoBackup() {
    if (!mounted || !android) return;
    automaticBackup(
      ref.read(sharedPreferencesProvider),
      () => ref.read(catalogProvider.future),
    ).catchError((Object _) => false);
  }

  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 换库不修改笔记。跨过中间的加载状态，和上一次成功读取的目录比较。
    Catalog? lastCatalog;
    ref.listenManual(catalogProvider, (_, next) {
      final after = next.asData?.value;
      if (after == null || next.isLoading) return;
      final before = lastCatalog;
      lastCatalog = after;
      if (before != null &&
          (before.active != after.active ||
              before.store != after.store ||
              !listEquals(before.choices, after.choices))) {
        reconcile();
      }
    }, fireImmediately: true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !android) return;
      autoBackup();
      autoCheckUpdates(ref.read(sharedPreferencesProvider), DateTime.now());
      WidgetPlatform.listen((target) async {
        if (!mounted) return;
        if (target == 'home') {
          openHome();
        } else if (target == 'review') {
          final cat = await ref.read(catalogProvider.future);
          if (!mounted) return;
          deferred = {'vaultId': cat.active, 'kind': 'queue'};
          await openReminder();
        }
      }).catchError((Object _) {});
      ExchangePlatform.listen((files) {
        if (mounted && files.isNotEmpty) {
          shares.add(files);
          receive();
        }
      }).catchError((Object _) {});
      ReminderPlatform.listen((payload) {
        if (mounted) {
          deferred = payload;
          openReminder();
        }
      }).catchError((Object _) {});
      reconcile();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (android) {
        autoCheckUpdates(ref.read(sharedPreferencesProvider), DateTime.now());
      }
      autoBackup();
      reconcile();
    }
  }

  void reconcile() {
    if (!android) return;
    pending = pending
        .then((_) async {
          if (!mounted) return;
          final ctx = nav.currentState?.overlay?.context;
          if (ctx == null || !ctx.mounted) return;
          final l = AppLocalizations.of(ctx);
          if (l == null) return;
          await syncWidgets(() => ref.read(catalogProvider.future))
              .catchError((Object _) {});
          await syncReminders(
            ref.read(sharedPreferencesProvider),
            () => ref.read(catalogProvider.future),
            l,
          );
        })
        .catchError((Object _) {});
  }

  void openHome() {
    // 根导航上的设置页会挡住首页。仅收起即时生效的设置和可恢复的复习会话，
    // 保留正在编辑的内容、导入预览及确认弹窗。
    nav.currentState?.popUntil(
      (route) =>
          route.isFirst ||
          route.popDisposition == RoutePopDisposition.doNotPop ||
          (route.settings != SettingsPanel.instantSettings &&
              route.settings.name?.startsWith('/study/') != true),
    );
    _router.go('/home');
  }

  Future<void> openReminder() async {
    final event = deferred;
    if (event == null || !ref.read(settingsProvider).onboarded) return;
    deferred = null;
    try {
      final cat = await ref.read(catalogProvider.future);
      final id = event['vaultId'];
      if (!cat.choices.any((v) => v.id == id)) return;
      final vault = await cat.store.vault(id!);
      if (!mounted) return;
      final kind = event['kind'];
      final tasks = kind == 'focus' || kind == 'archive'
          ? <String>[]
          : (await vault.schedules.tasksForDay(
                  DateTime.now().toIso8601String().split('T').first,
                  includeSnapshot: false,
                ))
                .where(
                  (r) =>
                      r['status'] == 'pending' &&
                      r['planStatus'] == 'active' &&
                      (kind == 'task'
                          ? r['id'] == event['taskId']
                          : (r['due'] as String).compareTo(
                                  DateTime.now()
                                      .toIso8601String()
                                      .split('T')
                                      .first,
                                ) <=
                                0),
                )
                .map((r) => r['id'] as String)
                .toList();
      if (!mounted) return;
      if (tasks.isEmpty && kind != 'archive' && kind != 'focus') {
        openHome();
        return;
      }
      final study = kind != 'archive' && kind != 'focus';
      final routeName = StudyPage.routeName(id);
      if (study && top.current?.settings.name == routeName) return;
      await nav.currentState?.push(
        MaterialPageRoute<void>(
          settings: study ? RouteSettings(name: routeName) : null,
          builder: (_) => kind == 'archive'
              ? ArchivePage(vault: vault)
              : kind == 'focus'
              ? FocusPage(
                  vault: vault,
                  onChanged: () => notifyLibraryChanged(ref),
                )
              : StudyPage(
                  vault: vault,
                  taskIds: tasks,
                  onCompleted: () {
                    if (mounted) notifyLibraryChanged(ref);
                  },
                ),
        ),
      );
      if (mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (mounted) openHome();
    }
  }

  late final GoRouter _router = GoRouter(
    navigatorKey: nav,
    observers: [top],
    initialLocation: '/home',
    redirect: (_, state) {
      final onboarded = ref.read(settingsProvider).onboarded;
      final onboarding = state.matchedLocation == '/onboarding';
      if (!onboarded && !onboarding) return '/onboarding';
      if (onboarded && onboarding) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingPage()),
      StatefulShellRoute(
        navigatorContainerBuilder: (context, shell, children) =>
            SectionStack(index: shell.currentIndex, children: children),
        builder: (_, _, shell) => NotesShell(shell: shell),
        branches: [
          for (final section in NotesSection.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: section.path,
                  builder: (_, _) => SectionPage(section: section),
                ),
              ],
            ),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (android) WidgetPlatform.detach();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryRevisionProvider, (_, _) => reconcile());
    ref.listen(settingsProvider, (previous, value) {
      if (value.onboarded && shares.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) receive();
        });
      }
      if (value.onboarded && deferred != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openReminder();
        });
      }
      if (previous?.languageCode != value.languageCode ||
          previous?.onboarded != value.onboarded) {
        reconcile();
      }
    });
    final settings = ref.watch(settingsProvider);
    final display = ref.watch(displayProvider);
    final themes = ref.watch(_themes);
    final reduced = display.reduced || MediaQuery.disableAnimationsOf(context);
    return MaterialApp.router(
      themeAnimationStyle: AnimationStyle.noAnimation,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final factor = const [1.0, 1.1, 1.2][display.size];
        return MediaQuery(
          data: media.copyWith(
            disableAnimations: reduced,
            textScaler: factor == 1
                ? media.textScaler
                : _ScaledText(media.textScaler, factor),
          ),
          child: ThemeTransition(
            brightness: Theme.of(context).brightness,
            reduced: reduced,
            child: child!,
          ),
        );
      },
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      // Flutter 在系统语言都无法匹配时回落到列表首项。
      supportedLocales: const [Locale('zh'), Locale('en')],
      locale: settings.languageCode == null
          ? null
          : Locale(settings.languageCode!),
      theme: themes.light,
      darkTheme: themes.dark,
      themeMode: settings.themeMode,
      routerConfig: _router,
    );
  }
}

// 在系统字号的基础上放大，保留 Android 自身的非线性缩放。
class _ScaledText extends TextScaler {
  const _ScaledText(this.system, this.factor);
  final TextScaler system;
  final double factor;

  @override
  double scale(double fontSize) => system.scale(fontSize) * factor;

  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _ScaledText && other.system == system && other.factor == factor;
  @override
  int get hashCode => Object.hash(system, factor);
}
