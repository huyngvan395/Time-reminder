import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/settings_local_source.dart';
import 'domain/entities/app_settings.dart';
import 'domain/repositories/reminder_repository.dart';
import 'presentation/bloc/history/history_cubit.dart';
import 'presentation/bloc/reminder/reminder_bloc.dart';
import 'presentation/bloc/reminder/reminder_event.dart';
import 'presentation/bloc/reminder/reminder_state.dart';
import 'presentation/bloc/settings/settings_cubit.dart';
import 'presentation/screens/main_shell_screen.dart';

class ChronoGlassApp extends StatelessWidget {
  final SettingsLocalSource settingsSource;
  final ReminderRepository repository;

  const ChronoGlassApp({
    super.key,
    required this.settingsSource,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => SettingsCubit(settingsSource)),
        BlocProvider(
          create: (_) =>
              ReminderBloc(repository: repository)..add(const LoadReminders()),
        ),
        BlocProvider(
          create: (_) => HistoryCubit(repository),
        ),
      ],
      child: BlocListener<ReminderBloc, ReminderState>(
        listenWhen: (previous, current) =>
            previous.revision != current.revision,
        listener: (context, _) => context.read<HistoryCubit>().loadHistory(),
        child: BlocBuilder<SettingsCubit, AppSettings>(
          builder: (context, settings) => MaterialApp(
            title: 'ChronoGlass',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: settings.themeMode,
            locale: Locale(settings.locale),
            supportedLocales: const [Locale('vi'), Locale('en')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: (Theme.of(context).brightness == Brightness.dark
                      ? SystemUiOverlayStyle.light
                      : SystemUiOverlayStyle.dark)
                  .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              ),
              child: child!,
            ),
            home: const MainShellScreen(),
          ),
        ),
      ),
    );
  }
}
