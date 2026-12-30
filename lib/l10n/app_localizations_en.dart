// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get displayOptions => 'Display and motion';

  @override
  String get uiWeekOverview => 'This week';

  @override
  String get uiTodayTasks => 'Today’s reviews';

  @override
  String get uiOverview => 'Learning overview';

  @override
  String get settingsData => 'Data and privacy';

  @override
  String get settingsLearning => 'Study and reminders';

  @override
  String get accentColor => 'Accent color';

  @override
  String get textSize => 'Text size';

  @override
  String get reduceMotion => 'Reduce motion';

  @override
  String get motionHint =>
      'Simplify transitions. System motion preferences also apply.';

  @override
  String get colorBlue => 'Blue';

  @override
  String get colorIndigo => 'Indigo';

  @override
  String get colorTeal => 'Teal';

  @override
  String get colorBerry => 'Berry';

  @override
  String get colorOrange => 'Amber';

  @override
  String get typeDefault => 'Default';

  @override
  String get typeLarger => 'Large';

  @override
  String get typeLargest => 'Larger';

  @override
  String get onboardWrite => 'Tap + to capture a thought.';

  @override
  String get onboardReview =>
      'Schedule spaced reviews for a note and find daily tasks on Home.';

  @override
  String get onboardLocal => 'Your notes stay on this device and work offline.';

  @override
  String get editorHint => 'Start writing';

  @override
  String get editorTools => 'Editing tools';

  @override
  String get editorUntitled => 'Untitled';

  @override
  String editorCount(Object count) {
    return '$count characters';
  }

  @override
  String get kbUnfavorite => 'Remove from favorites';

  @override
  String get widgetSettings => 'Home screen widgets';

  @override
  String get widgetReview => 'Review queue';

  @override
  String get widgetHelp =>
      'Long-press the home screen and select Widgets to add either widget. If tapping an option above does nothing, check this app’s home screen shortcut permission in system settings.';

  @override
  String get stageAi => 'AI assistant';

  @override
  String get upTitle => 'Version and updates';

  @override
  String get privacyTitle => 'Privacy';

  @override
  String get privacyLocal =>
      'Notes, attachments and reviews stay on this device. No account is required to write or study offline.';

  @override
  String get privacySharing =>
      'Standard backups are unencrypted and can contain private notes and attachments. Keep them safe. Notifications and home screen widgets show only general messages or counts.';

  @override
  String get privacyNetwork =>
      'Automatic update checks and AI are off by default. Manual or enabled automatic checks request public releases from GitHub without sending notes. The app sends the selected text and instructions to your chosen AI service only after you confirm each request. The provider may charge you.';

  @override
  String get upInstalled => 'Installed version';

  @override
  String get upUnconfigured =>
      'An official GitHub repository has not been configured for this build.';

  @override
  String get upAuto => 'Automatically check for updates';

  @override
  String get upAutoHint =>
      'Contact GitHub at most once a day when opening the app.';

  @override
  String get upWorking => 'Checking…';

  @override
  String get upCheck => 'Check for updates';

  @override
  String get upError => 'Could not check the release. Please try again.';

  @override
  String get upEmpty => 'No public release was found.';

  @override
  String get upNew => 'New version available';

  @override
  String get upCurrent => 'Your version is up to date';

  @override
  String get upMissingApk => 'This release has no official APK available.';

  @override
  String get upDownload => 'Download official APK';

  @override
  String get upOpenFailed => 'Could not open the link.';

  @override
  String get startupFailed => 'Unable to read device settings.';

  @override
  String get retry => 'Retry';

  @override
  String get about => 'About';

  @override
  String get copyright => '© 2026 Ebbinghaus Notes contributors';

  @override
  String get licenses => 'Open source licenses';

  @override
  String get appTitle => 'Ebbinghaus Notes';

  @override
  String get home => 'Home';

  @override
  String get calendar => 'Review calendar';

  @override
  String get add => 'Add knowledge';

  @override
  String get library => 'Library';

  @override
  String get me => 'Profile';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navAdd => 'Add';

  @override
  String get navMe => 'Profile';

  @override
  String get welcome => 'Welcome to Ebbinghaus Notes';

  @override
  String get welcomeBody =>
      'Spaced review brings you back to what you learned after a break. Your preferences stay on this device. No account is needed.';

  @override
  String get skip => 'Skip introduction';

  @override
  String get start => 'Go to Home';

  @override
  String get homeEmpty => 'No reviews scheduled for today';

  @override
  String get calendarEmpty => 'No reviews scheduled';

  @override
  String get addEmpty => 'Note editing will be available in a future version';

  @override
  String get libraryEmpty => 'Your library has no notes yet';

  @override
  String get theme => 'Theme';

  @override
  String get language => 'Language';

  @override
  String get system => 'System default';

  @override
  String get light => 'Light';

  @override
  String get dark => 'Dark';

  @override
  String get chinese => '简体中文';

  @override
  String get english => 'English';

  @override
  String get saveError => 'Could not save your settings. Please try again.';

  @override
  String get appearance => 'Appearance';

  @override
  String get viewCalendar => 'View review calendar';

  @override
  String get vaultMenu => 'Manage libraries';

  @override
  String get newVault => 'New library';

  @override
  String get renameVault => 'Rename library';

  @override
  String get deleteVault => 'Delete current library';

  @override
  String get vaultName => 'Library name';

  @override
  String get vaultDeleteWarning =>
      'This deletes all notes and attachments in this library. Keep a backup first.';

  @override
  String get vaultCancel => 'Cancel';

  @override
  String get vaultConfirm => 'Confirm';

  @override
  String get vaultLoadError => 'Could not open library';

  @override
  String get vaultOperationError => 'Operation failed. Please try again.';

  @override
  String get kbSearch => 'Search titles, text and tags';

  @override
  String get kbFav => 'Favorites';

  @override
  String get kbTrash => 'Trash';

  @override
  String get kbFolder => 'Folders';

  @override
  String get kbRoot => 'Root';

  @override
  String get kbAll => 'All notes';

  @override
  String get kbSort => 'Sort';

  @override
  String get kbRecent => 'Recently edited';

  @override
  String get kbTitle => 'Title';

  @override
  String get kbCreated => 'Created';

  @override
  String get kbEdit => 'Edit';

  @override
  String get kbCopy => 'Copy';

  @override
  String get kbMove => 'Move';

  @override
  String get kbRestore => 'Restore';

  @override
  String get kbPurge => 'Delete permanently';

  @override
  String get kbBin => 'Move to trash';

  @override
  String get kbConfirm => 'Confirm';

  @override
  String get kbCancel => 'Cancel';

  @override
  String get kbRename => 'Rename';

  @override
  String get kbNewFolder => 'New folder';

  @override
  String get kbRemoveFolder => 'Delete empty folder';

  @override
  String get kbManage => 'Manage folders';

  @override
  String get kbSelect => 'Select notes';

  @override
  String get kbClear => 'Clear filters';

  @override
  String get kbMore => 'Load more';

  @override
  String get kbFailed =>
      'Could not complete the operation. Check the data and retry.';

  @override
  String get kbEmpty => 'No matching notes';

  @override
  String get kbLinks => 'Outgoing links';

  @override
  String get kbBack => 'Backlinks';

  @override
  String get kbItems => 'Knowledge items';

  @override
  String get kbRebind => 'Rebind';

  @override
  String get kbTarget => 'Choose a target note';

  @override
  String get kbAmbiguous => 'Multiple candidates';

  @override
  String get kbMissing => 'Missing target';

  @override
  String get kbNote => 'Note';

  @override
  String get kbDetail => 'Note details';

  @override
  String get kbAttributes => 'Properties';

  @override
  String get kbBatch => 'Selected notes';

  @override
  String get kbPermanent =>
      'Permanently delete the selected notes and knowledge items? This cannot be undone.';

  @override
  String get kbTrashPrompt =>
      'Move the selected notes to trash? You can restore them later.';

  @override
  String get kbFolderName => 'Folder name';

  @override
  String get kbEmptyFolder =>
      'Only empty folders can be deleted. Move their contents first.';

  @override
  String get kbFilters => 'Filters';

  @override
  String get kbSubject => 'Subject';

  @override
  String get kbChapter => 'Chapter';

  @override
  String get kbTag => 'Tag';

  @override
  String get kbDifficulty => 'Difficulty';

  @override
  String get kbImportance => 'Importance';

  @override
  String get kbStudy => 'Learning date';

  @override
  String get kbModified => 'Last edited';

  @override
  String get kbUnfiled => 'Unfiled';

  @override
  String get kbSelected => 'Selected';

  @override
  String get kbActions => 'Actions';

  @override
  String get kbPickFolder => 'Choose folder';

  @override
  String get kbNoLinks => 'No links';

  @override
  String get kbSnapshot => 'Source snapshot';

  @override
  String get kbRebindHint =>
      'Open the editor and select the new source text to rebind.';

  @override
  String get kbId => 'ID';

  @override
  String get editorTitle => 'Title';

  @override
  String get editorBody => 'Markdown body';

  @override
  String get editorPreview => 'Preview';

  @override
  String get editorSource => 'Source';

  @override
  String get editorFormat => 'Insert formatting';

  @override
  String get editorFile => 'Attach image or audio';

  @override
  String get editorSave => 'Save note';

  @override
  String get editorSaved => 'Note saved';

  @override
  String get editorDraft => 'Draft saved';

  @override
  String get editorPending => 'Saving draft';

  @override
  String get editorFailure => 'Operation failed. Please retry.';

  @override
  String get editorMissing => 'Note unavailable';

  @override
  String get editorProperties => 'Properties';

  @override
  String get editorSubject => 'Subject';

  @override
  String get editorChapter => 'Chapter';

  @override
  String get editorFolder => 'Folder';

  @override
  String get editorRoot => 'Root';

  @override
  String get editorTags => 'Tags (comma separated)';

  @override
  String get editorDate => 'Learning date';

  @override
  String get editorImportance => 'Importance';

  @override
  String get editorDifficulty => 'Difficulty';

  @override
  String get editorFavorite => 'Favorite';

  @override
  String get editorUndo => 'Undo';

  @override
  String get editorRedo => 'Redo';

  @override
  String get editorSelect => 'Create item from selection';

  @override
  String get editorHeadings => 'Split by headings';

  @override
  String get editorConfirm => 'Confirm';

  @override
  String get editorCancel => 'Cancel';

  @override
  String get editorSplit => 'Create items and keep original text';

  @override
  String get editorTitleRequired => 'Enter a title';

  @override
  String get editorMediaUnavailable => 'Media unavailable';

  @override
  String get editorAudio => 'Play or pause audio';

  @override
  String get editorBlocked => 'External media blocked';

  @override
  String get editorNoSelection => 'Select part of the note first';

  @override
  String get editorNoHeading => 'No Markdown headings found';

  @override
  String get editorSavedFirst => 'Save your changes first';

  @override
  String get editorSavedItems => 'Knowledge items saved';

  @override
  String get editorWhole => 'Create item from whole note';

  @override
  String get editorWriteError => 'Draft could not be saved. Tap to retry';

  @override
  String get editorAnother => 'Create another note';

  @override
  String get noteBodyHeading => 'Note body';

  @override
  String get readOriginal => 'View source';

  @override
  String get readingDraft => 'Showing the autosaved draft';

  @override
  String get emptyBody => 'This note has no saved body yet.';

  @override
  String get rvPlan => 'Review plan';

  @override
  String get rvStart => 'Start plan';

  @override
  String get rvSavePlan => 'Save and schedule';

  @override
  String get rvAutoPlan => 'Schedule reviews automatically';

  @override
  String get rvEbbinghaus => 'Ebbinghaus curve';

  @override
  String get rvEbbinghausHint =>
      'Review after successive gaps of 1, 3, 7, 14 and 30 days. The plan is archived after all five reviews are complete.';

  @override
  String get rvFixed => 'Fixed intervals';

  @override
  String get rvCustom => 'Custom intervals';

  @override
  String get rvSmart => 'Adaptive review';

  @override
  String get rvKeep => 'Keep due date';

  @override
  String get rvPostpone => 'Defer until tomorrow';

  @override
  String get rvRecalc => 'Reschedule from completion';

  @override
  String get rvOffsets => 'Day offsets (comma-separated)';

  @override
  String get rvInvalid => 'Enter increasing positive whole days';

  @override
  String get rvPreview => 'Preview review dates';

  @override
  String get rvStartDay => 'Study date';

  @override
  String get rvMode => 'Scheduling mode';

  @override
  String get rvPolicy => 'Overdue policy';

  @override
  String get rvDefaults => 'Review defaults';

  @override
  String get rvGlobal => 'Global defaults';

  @override
  String get rvSubject => 'Subject defaults';

  @override
  String get rvTemplates => 'Interval templates';

  @override
  String get rvSaveTemplate => 'Save as template';

  @override
  String get rvTemplateName => 'Template name';

  @override
  String get rvUse => 'Use';

  @override
  String get rvRename => 'Edit';

  @override
  String get rvDelete => 'Delete';

  @override
  String get rvCopy => 'Duplicate';

  @override
  String get rvSettingsHint => 'Defaults apply to new plans.';

  @override
  String get rvEstimate => 'Estimated retention curve';

  @override
  String get rvFuture => 'Prediction';

  @override
  String get rvEvents => 'Recorded events';

  @override
  String get rvNext => 'Next review';

  @override
  String get rvRestart => 'Restart plan';

  @override
  String get rvRestartHint =>
      'Pending tasks in the previous round will close. Its history is kept.';

  @override
  String get rvPause => 'Pause plan';

  @override
  String get rvResume => 'Resume plan';

  @override
  String get rvDetails => 'Plan details';

  @override
  String get rvEmptyEvents => 'No review history yet';

  @override
  String get rvReviewCap => 'Daily review target (0 for unlimited)';

  @override
  String get rvNewCap => 'Daily learning target (0 for unlimited)';

  @override
  String get rvSource => 'Use global defaults';

  @override
  String get rvThreshold =>
      'Adaptive archive: consecutive good or easy ratings';

  @override
  String get rvDays => 'Adaptive archive: interval in days';

  @override
  String get rvOptional => 'Memory rating (fixed and custom)';

  @override
  String get rbAll => 'All libraries';

  @override
  String get rbActive => 'Current library';

  @override
  String get rbToday => 'Today';

  @override
  String get rbWeek => 'Week';

  @override
  String get rbMonth => 'Month';

  @override
  String get rbDue => 'Pending';

  @override
  String get rbDone => 'Completed';

  @override
  String get rbLate => 'Overdue';

  @override
  String get rbAllStates => 'All states';

  @override
  String get rbSubjects => 'All subjects';

  @override
  String get rbPartial => 'Unavailable libraries';

  @override
  String get rbLoad => 'Daily review load';

  @override
  String get rbPlan => 'Planned';

  @override
  String get rbHistory => 'History';

  @override
  String get rbOriginal => 'Original date';

  @override
  String get rbComplete => 'Complete review';

  @override
  String get rbSkip => 'Skip and make up';

  @override
  String get rbMove => 'Reschedule';

  @override
  String get rbRating => 'Choose a recall rating';

  @override
  String get rbAgain => 'Forgot';

  @override
  String get rbHard => 'Hard';

  @override
  String get rbGood => 'Good';

  @override
  String get rbEasy => 'Easy';

  @override
  String get rbConfirm => 'Confirm changes';

  @override
  String get rbNext => 'Following tasks';

  @override
  String get rbFailed => 'Action failed. Refresh and try again.';

  @override
  String get rbProgress => 'Today’s progress';

  @override
  String get rbFilter => 'Filters';

  @override
  String get rbState => 'Knowledge status';

  @override
  String get rbLearning => 'Learning';

  @override
  String get rbArchived => 'Archived';

  @override
  String get rbNew => 'New today';

  @override
  String get rbMastered => 'Mastered';

  @override
  String get rbPrev => 'Previous period';

  @override
  String get rbForward => 'Next period';

  @override
  String get rbLimits => 'Daily soft limits';

  @override
  String get rbUnlimited => 'Leave empty for unlimited';

  @override
  String get rbReviewLimit => 'Review limit';

  @override
  String get rbNewLimit => 'New knowledge limit';

  @override
  String get rbExceed => 'Over soft limit';

  @override
  String get rbStart => 'Start review';

  @override
  String get rbSnapshot => 'Knowledge item';

  @override
  String get rbActual => 'Completed on';

  @override
  String get rbPendingAction => 'Pending';

  @override
  String get rbMoved => 'Rescheduled';

  @override
  String get rbSkipped => 'Skipped';

  @override
  String get rvUnrated => 'Continue without rating';

  @override
  String get rvCancelled => 'Cancelled';

  @override
  String get rvBatch => 'Apply to plans in the current library';

  @override
  String get rvBatchPreview =>
      'Select active plans to restart with these settings. Pending tasks in the old round will be cancelled. History is retained.';

  @override
  String get stArchive => 'Archived knowledge';

  @override
  String get stReinforce => 'Needs reinforcement';

  @override
  String get stStay => 'Keep archived for reinforcement';

  @override
  String get stPeriod => 'Long-term review interval';

  @override
  String get stLongEnabled => 'Enable long-term reminders';

  @override
  String get stDays => 'Interval in days';

  @override
  String get stReveal => 'Show knowledge item';

  @override
  String get stArchiveEmpty => 'No archived knowledge items yet';

  @override
  String get stAll => 'All';

  @override
  String get stCount => 'Number of items';

  @override
  String get stOldest => 'Prioritize least recently checked';

  @override
  String get stCheck => 'Random check';

  @override
  String get stLast => 'Last mastered';

  @override
  String get stNextCheck => 'Next reinforcement';

  @override
  String get stQuestions => 'Edit questions';

  @override
  String get stResume => 'Resume review';

  @override
  String get stSelectVault => 'Select library';

  @override
  String get stPractice => 'Review method';

  @override
  String get stRead => 'Read note';

  @override
  String get stExercises => 'Use authored exercises';

  @override
  String get questionAddChoice => 'Add choice';

  @override
  String get questionAddQuestion => 'Add question';

  @override
  String get questionChoice => 'Choice';

  @override
  String get questionCompleteThePromptAnswer => 'Complete the prompt answer';

  @override
  String get questionCorrect => 'Correct';

  @override
  String get questionCorrectChoice => 'Correct choice';

  @override
  String get questionCouldNotLoadQuestions => 'Could not load questions';

  @override
  String get questionCouldNotSaveQuestion => 'Could not save question';

  @override
  String get questionDictation => 'Dictation';

  @override
  String get questionEditQuestion => 'Edit question';

  @override
  String get questionFill => 'Fill';

  @override
  String get questionFlashcard => 'Flashcard';

  @override
  String get questionHideAnswer => 'Hide answer';

  @override
  String get questionIncorrect => 'Incorrect';

  @override
  String get questionMultiple => 'Multiple';

  @override
  String get questionNeedsPractice => 'Needs practice';

  @override
  String get questionNoPracticeQuestionsYet => 'No practice questions yet';

  @override
  String get questionPracticeQuestions => 'Practice questions';

  @override
  String get questionPromptOrReadingText => 'Prompt or reading text';

  @override
  String get questionReading => 'Reading';

  @override
  String get questionRecalledCorrectly => 'Recalled correctly';

  @override
  String get questionReferenceAnswer => 'Reference answer';

  @override
  String get questionRemoveChoice => 'Remove choice';

  @override
  String get questionSave => 'Save';

  @override
  String get questionShowAnswer => 'Show answer';

  @override
  String get questionSingle => 'Single';

  @override
  String get questionUsePractice => 'Use practice';

  @override
  String get questionYourAnswer => 'Your answer';

  @override
  String get studyCompletedElsewhere => 'Completed elsewhere';

  @override
  String get studyNoLongerAvailable => 'No longer available';

  @override
  String get studyNoCardsLeftToReview => 'No cards left to review';

  @override
  String get studyTask => 'Task';

  @override
  String get studyQuestion => 'Question';

  @override
  String get studyThisItemHasNoPractice =>
      'This item has no practice questions yet. Read the passage to continue.';

  @override
  String get studyPreviousQuestion => 'Previous question';

  @override
  String get studyNextQuestion => 'Next question';

  @override
  String get studyViewOriginalNote => 'View original note';

  @override
  String get studyMoveCardToEnd => 'Move card to end';

  @override
  String get studyPauseReview => 'Pause review';

  @override
  String get studyStudySession => 'Study session';

  @override
  String get sixReports => 'Learning reports';

  @override
  String get sixFocus => 'Focus timer';

  @override
  String get sixReminders => 'Notification settings';

  @override
  String get sixEnable => 'Enable local reminders';

  @override
  String get sixDue => 'Reminders on review days';

  @override
  String get sixDueBody => 'You have notes to review today. Tap to start.';

  @override
  String get sixDaily => 'Daily review';

  @override
  String get sixOverdue => 'Overdue tasks';

  @override
  String get sixLong => 'Long-term reinforcement';

  @override
  String get sixTimer => 'Timer finished';

  @override
  String get sixItem => 'Individual task';

  @override
  String get sixSound => 'Sound';

  @override
  String get sixVibrate => 'Vibration';

  @override
  String get sixTime => 'Reminder time';

  @override
  String get sixQuietFrom => 'Quiet hours start';

  @override
  String get sixQuietUntil => 'Quiet hours end';

  @override
  String get sixDenied =>
      'Notifications are disabled by Android. You can still review on Home.';

  @override
  String get sixQuiet => 'Enable quiet hours';

  @override
  String get sixStats => 'Learning statistics';

  @override
  String get focusTitle => 'Focus timer';

  @override
  String get focusUp => 'Stopwatch';

  @override
  String get focusDown => 'Countdown';

  @override
  String get focusPomodoro => 'Pomodoro';

  @override
  String get focusStudy => 'Study';

  @override
  String get focusReview => 'Review';

  @override
  String get focusMinutes => 'Focus minutes (1–1440)';

  @override
  String get focusSubject => 'Subject (optional)';

  @override
  String get focusItem => 'Linked knowledge item';

  @override
  String get focusNone => 'None';

  @override
  String get focusStart => 'Start focus';

  @override
  String get focusPause => 'Pause';

  @override
  String get focusResume => 'Resume';

  @override
  String get focusFinish => 'Finish';

  @override
  String get focusCompleted => 'Last focus duration';

  @override
  String get focusWarning =>
      'Device time changed. Check the recorded duration.';

  @override
  String get focusRetry => 'Unable to load or save. Try again.';

  @override
  String get focusBreak => 'Free break';

  @override
  String get focusBreakHint =>
      'Breaks are excluded from focus time. Start the next round when ready.';

  @override
  String get reportStats => 'Learning statistics';

  @override
  String get reportDay => 'Day';

  @override
  String get reportYear => 'Year';

  @override
  String get reportNew => 'New notes';

  @override
  String get reportDone => 'Reviews completed';

  @override
  String get reportDue => 'Completion by due date';

  @override
  String get reportLate => 'Still overdue from this period';

  @override
  String get reportArchive => 'Current status of items archived this period';

  @override
  String get reportStudy => 'Study time';

  @override
  String get reportReview => 'Review time';

  @override
  String get reportChecks => 'Archive check results';

  @override
  String get reportRatings => 'Recall ratings';

  @override
  String get reportUnrated => 'No ratings recorded';

  @override
  String get reportTrend => 'Daily review completions';

  @override
  String get reportSubjects => 'New notes by subject';

  @override
  String get reportDifficulties => 'New notes by difficulty';

  @override
  String get reportNone => 'No records for this period';

  @override
  String get reportUnset => 'Unspecified';

  @override
  String get reportNoDue => 'No tasks due';

  @override
  String get reportSeconds => 's';

  @override
  String get reportMinutes => 'min';

  @override
  String get exExchange => 'Import and export';

  @override
  String get exBackup => 'Backup and restore';

  @override
  String get exAll => 'All libraries';

  @override
  String get exCurrent => 'Current library';

  @override
  String get exExport => 'Create backup';

  @override
  String get exRestore => 'Choose backup file';

  @override
  String get exPrivacy =>
      'Backups may contain private notes and attachments and are unencrypted. Choose a trusted location.';

  @override
  String get exMode => 'Restore mode';

  @override
  String get exNew => 'Restore as new libraries';

  @override
  String get exMerge => 'Merge into current library';

  @override
  String get exOverwrite => 'Overwrite current library';

  @override
  String get exReplace => 'Replace all libraries';

  @override
  String get exPreview => 'Restore preview';

  @override
  String get exCount => 'Notes';

  @override
  String get exFiles => 'Attachments';

  @override
  String get exConflicts => 'Conflicts';

  @override
  String get exAdded => 'Added';

  @override
  String get exSkipped => 'Skipped';

  @override
  String get exAuto => 'Automatic local backup';

  @override
  String get exAutoHint =>
      'After you authorize a folder, a new backup is saved the first time you open or return to the app each day.';

  @override
  String get exApplySettings => 'Apply global settings from the backup';

  @override
  String get exDone => 'Operation completed';

  @override
  String get exShare => 'Receive share';

  @override
  String get exSelect => 'Select destination library';

  @override
  String get exFailed =>
      'Operation failed. Check the file, storage space, and folder permission.';

  @override
  String get exReplaceAsk => 'Replace all libraries?';

  @override
  String get exPoint => 'Restore from a recovery point';

  @override
  String get exNoPoint => 'No local recovery points';

  @override
  String get fmtChoose => 'Choose files to import';

  @override
  String get fmtPreview => 'Import preview';

  @override
  String get fmtImport => 'Confirm import';

  @override
  String get fmtCopy => 'Keep copies';

  @override
  String get fmtUpdate => 'Update existing notes';

  @override
  String get fmtSkip => 'Skip duplicates';

  @override
  String get fmtPlan => 'Set review plan';

  @override
  String get fmtOnly => 'Save notes only';

  @override
  String get fmtStatus => 'Import report';

  @override
  String get fmtExport => 'Export current library';

  @override
  String get fmtUnresolved => 'References retained as text';

  @override
  String get fmtConflict => 'Matching title in this folder';

  @override
  String get fmtUpdateAsk =>
      'Update the existing notes with matching folders and titles in this preview?';
}
