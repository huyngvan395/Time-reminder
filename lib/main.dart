import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'data/datasources/settings_local_source.dart';
import 'data/repositories/reminder_repository_impl.dart';
import 'services/alarm_scheduler_service.dart';
import 'services/ringtone_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Plus Jakarta Sans'],
      await rootBundle.loadString('assets/fonts/OFL.txt'),
    );
  });

  final settingsSource = SettingsLocalSource();
  await settingsSource.init();
  await RingtoneService.instance.init();

  await AlarmSchedulerService.instance.init();

  final repository = ReminderRepositoryImpl();

  runApp(
    ChronoGlassApp(
      settingsSource: settingsSource,
      repository: repository,
    ),
  );
}
