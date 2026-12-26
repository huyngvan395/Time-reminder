import 'dart:io';
import 'package:chronoglass/app.dart';
import 'package:chronoglass/core/constants/app_constants.dart';
import 'package:chronoglass/core/localization/app_strings.dart';
import 'package:chronoglass/core/theme/app_theme.dart';
import 'package:chronoglass/domain/entities/app_settings.dart';
import 'package:chronoglass/domain/entities/checklist_item.dart';
import 'package:chronoglass/domain/entities/history_log.dart';
import 'package:chronoglass/domain/entities/reminder.dart';
import 'package:chronoglass/presentation/screens/full_screen_alarm_screen.dart';
import 'package:chronoglass/presentation/widgets/ringtone_picker_sheet.dart';
import 'package:chronoglass/services/ringtone_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'support/fakes.dart';

/// Overflowing layouts throw in tests, so walking through the app at different
/// sizes is enough to catch them.
void main() {
  late Directory hiveDir;
  tearDownAll(() async {
    await Hive.close();
    await hiveDir.delete(recursive: true);
  });

  setUpAll(() async {
    hiveDir = await Directory.systemTemp.createTemp('chronoglass_test');
    Hive.init(hiveDir.path);
    await RingtoneService.instance.init();
    await initializeDateFormatting();
    final loader = FontLoader('PlusJakartaSans');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$w.ttf'));
    }
    await loader.load();
  });

  const long = 'Họp giao ban với toàn bộ phòng kinh doanh và chăm sóc khách hàng';

  FakeRepository sampleData() {
    final now = DateTime.now();
    return FakeRepository(
      [
        makeReminder('1', now.add(const Duration(hours: 2)), title: long)
            .copyWith(
          notes: long,
          isImportant: true,
          checklist: const [ChecklistItem(id: 'c', title: long)],
        ),
        makeReminder('2', now.subtract(const Duration(days: 1)), title: 'Trễ'),
        makeReminder(
          '3',
          now.add(const Duration(days: 1)),
          title: 'Uống thuốc',
          type: RecurrenceType.weekly,
        ).copyWith(weeklyDays: [1, 2, 3, 4, 5, 6, 7]),
      ],
      [
        HistoryLog(
          id: 'l',
          reminderId: '1',
          reminderTitle: long,
          categoryId: 'work',
          status: HistoryActionStatus.missed,
          scheduledAt: now,
          actionAt: now,
        ),
      ],
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void setSurface(WidgetTester tester, Size size, double textScale) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  for (final (size, scale, theme, locale) in const [
    (Size(320, 568), 1.0, ThemeMode.light, 'vi'),
    (Size(360, 740), 1.6, ThemeMode.dark, 'vi'),
    (Size(412, 915), 1.0, ThemeMode.dark, 'en'),
    (Size(840, 412), 1.0, ThemeMode.light, 'en'),
  ]) {
    testWidgets('every tab and the editor fit $size x$scale $locale',
        (tester) async {
      setSurface(tester, size, scale);
      final s = AppStrings(locale);
      await tester.pumpWidget(
        ChronoGlassApp(
          settingsSource: FakeSettingsSource(
            AppSettings(themeMode: theme, locale: locale),
          ),
          repository: sampleData(),
        ),
      );
      await settle(tester);

      Finder tab(String label) => find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          );
      Future<void> scrollThrough() async {
        final list = find.byType(Scrollable).hitTestable().first;
        for (var i = 0; i < 6; i++) {
          await tester.drag(list, const Offset(0, -300), warnIfMissed: false);
          await settle(tester);
        }
      }

      await scrollThrough();
      for (final label in [s.navCalendar, s.navActivity, s.navSettings]) {
        await tester.tap(tab(label));
        await settle(tester);
        await scrollThrough();
      }

      await tester.tap(tab(s.navHome));
      await settle(tester);
      await tester.tap(find.byTooltip(s.addReminder).hitTestable());
      await settle(tester);
      await scrollThrough();
      await closeApp(tester);
    });
  }

  testWidgets('an empty app invites the user to add a reminder', (tester) async {
    setSurface(tester, const Size(360, 740), 1);
    await tester.pumpWidget(
      ChronoGlassApp(
        settingsSource: FakeSettingsSource(const AppSettings()),
        repository: FakeRepository(),
      ),
    );
    await settle(tester);
    expect(find.byTooltip(const AppStrings('vi').addReminder), findsWidgets);
    await closeApp(tester);
  });

  for (final (locale, title) in const [('vi', 'Nhắc nhở'), ('en', 'Reminder')]) {
    testWidgets('a reminder saved without a title is called "$title"',
        (tester) async {
      setSurface(tester, const Size(360, 740), 1);
      final repository = FakeRepository();
      await tester.pumpWidget(
        ChronoGlassApp(
          settingsSource: FakeSettingsSource(AppSettings(locale: locale)),
          repository: repository,
        ),
      );
      await settle(tester);
      final s = AppStrings(locale);
      await tester.tap(find.byTooltip(s.addReminder).hitTestable());
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '   ');
      await tester.tap(find.text(s.save));
      await settle(tester);
      expect(repository.reminders.values.single.title, title);
      await closeApp(tester);
    });
  }

  testWidgets('the ringtone list fits and offers every sound', (tester) async {
    setSurface(tester, const Size(320, 568), 1.5);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: RingtonePickerSheet(
            selectedSoundId: 'oxygen',
            globalDefaultId: 'morning_marimba',
            strings: AppStrings('vi'),
          ),
        ),
      ),
    );
    for (final tone in AppConstants.builtInRingtones) {
      await tester.scrollUntilVisible(find.text(tone.nameVi), 150);
    }
    await closeApp(tester);
  });

  group('alarm screen', () {
    Future<List<String>> open(WidgetTester tester, Reminder reminder) async {
      setSurface(tester, const Size(360, 740), 1);
      final answers = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: FullScreenAlarmScreen(
            reminder: reminder,
            strings: const AppStrings('en'),
            onDismissed: () => answers.add('dismissed'),
            onSnoozed: (m) => answers.add('snoozed $m'),
            onMissed: () => answers.add('missed'),
          ),
        ),
      );
      await settle(tester);
      return answers;
    }

    const s = AppStrings('en');
    final alarm = makeReminder('a', DateTime(2026));

    testWidgets('sliding stops it, a short drag does not', (tester) async {
      final answers = await open(tester, alarm);
      final start = tester.getCenter(find.byIcon(Icons.alarm_off_rounded));
      await tester.dragFrom(start, const Offset(120, 0));
      await settle(tester);
      expect(answers, isEmpty);
      await tester.dragFrom(start, const Offset(290, 0));
      await settle(tester);
      expect(answers, ['dismissed']);
      await closeApp(tester);
    });

    testWidgets('holding for three seconds stops it', (tester) async {
      final answers = await open(
        tester,
        alarm.copyWith(dismissChallenge: DismissChallenge.hold3Sec),
      );
      final press =
          await tester.startGesture(tester.getCenter(find.text(s.holdToDismiss)));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(answers, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await press.up();
      await settle(tester);
      expect(answers, ['dismissed']);
      await closeApp(tester);
    });

    testWidgets('only the right sum stops it', (tester) async {
      final answers = await open(
        tester,
        alarm.copyWith(dismissChallenge: DismissChallenge.quickMath),
      );
      final sum = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => RegExp(r'^(\d+) ([+−]) (\d+)$').firstMatch(t.data ?? ''))
          .nonNulls
          .single;
      final a = int.parse(sum[1]!), b = int.parse(sum[3]!);
      final right = sum[2] == '+' ? a + b : a - b;

      await tester.enterText(find.byType(TextField), '${right + 1}');
      await tester.tap(find.text(s.confirmAnswer));
      await settle(tester);
      expect(answers, isEmpty);
      expect(find.text(s.wrongAnswer), findsOneWidget);

      await tester.enterText(find.byType(TextField), '$right');
      await tester.tap(find.text(s.confirmAnswer));
      await settle(tester);
      expect(answers, ['dismissed']);
      await closeApp(tester);
    });

    testWidgets('snoozes, until the limit is reached', (tester) async {
      final answers = await open(tester, alarm);
      await tester.tap(find.text(s.snoozeFor(10)));
      await settle(tester);
      expect(answers, ['snoozed 10']);
      await closeApp(tester);

      await open(tester, alarm.copyWith(currentSnoozeCount: 3));
      expect(find.text(s.snoozeFor(10)), findsNothing);
      await closeApp(tester);
    });

    testWidgets('gives up when nobody answers', (tester) async {
      final answers = await open(tester, alarm);
      await tester.pump(const Duration(minutes: 11));
      await settle(tester);
      expect(answers, ['missed']);
      await closeApp(tester);
    });

    for (final challenge in DismissChallenge.values) {
      testWidgets('fits a small screen with ${challenge.name}', (tester) async {
        setSurface(tester, const Size(320, 568), 1.5);
        await tester.pumpWidget(
          MaterialApp(
            home: FullScreenAlarmScreen(
              reminder: makeReminder('a', DateTime(2026), title: long)
                  .copyWith(notes: long, dismissChallenge: challenge),
              strings: const AppStrings('vi'),
              onDismissed: () {},
              onSnoozed: (_) {},
              onMissed: () {},
            ),
          ),
        );
        await settle(tester);
        await closeApp(tester);
      });
    }
  });
}
