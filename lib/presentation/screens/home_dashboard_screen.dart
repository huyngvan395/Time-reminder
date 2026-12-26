import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../bloc/reminder/reminder_bloc.dart';
import '../bloc/reminder/reminder_event.dart';
import '../bloc/reminder/reminder_state.dart';
import '../bloc/settings/settings_cubit.dart';
import '../widgets/app_card.dart';
import '../widgets/next_up_card.dart';
import '../widgets/reliability_banner.dart';
import '../widgets/reminder_card.dart';

class HomeDashboardScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;

  const HomeDashboardScreen({super.key, required this.onOpenSettings});

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setSearching(bool on) => setState(() {
        _searching = on;
        if (!on) _search.clear();
      });

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    final s = AppStrings(settings.locale);

    return SafeArea(
      bottom: false,
      child: ClockBuilder(
        builder: (context, now) => BlocBuilder<ReminderBloc, ReminderState>(
          builder: (context, state) {
            final sections = state.sections(now, query: _search.text);
            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTheme.gutter, 12, AppTheme.gutter, 0,
                  ),
                  sliver: SliverList.list(
                    children: [
                      _header(s, now),
                      const SizedBox(height: 14),
                      if (!_searching) ...[
                        ReliabilityBanner(
                          strings: s,
                          onReview: widget.onOpenSettings,
                        ),
                        NextUpCard(
                          reminder: state.nextUpcoming(now),
                          strings: s,
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
                SliverToBoxAdapter(child: _filters(s, state, now)),
                if (state.isLoading)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else if (sections.isEmpty)
                  SliverToBoxAdapter(
                    child: state.reminders.isEmpty && !_searching
                        ? const SizedBox.shrink()
                        : EmptyState(
                            icon: _searching
                                ? Icons.search_off_rounded
                                : Icons.inbox_outlined,
                            message: _searching ? s.emptySearch : s.emptyFilter,
                          ),
                  )
                else
                  for (final MapEntry(key: section, value: items)
                      in sections.entries) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppTheme.gutter, 10, AppTheme.gutter, 0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: SectionHeader(
                          _sectionTitle(section, s),
                          color: section == ReminderSection.overdue
                              ? context.palette.danger
                              : null,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.gutter,
                      ),
                      sliver: SliverList.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) => ReminderCard(
                          key: ValueKey(items[i].id),
                          reminder: items[i],
                          category: settings.categoryById(items[i].categoryId),
                          strings: s,
                          now: now,
                          showDay: section != ReminderSection.today &&
                              section != ReminderSection.tomorrow,
                        ),
                      ),
                    ),
                  ],
                // Room for the floating button
                const SliverToBoxAdapter(child: SizedBox(height: 180)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(AppStrings s, DateTime now) {
    final text = Theme.of(context).textTheme;
    if (_searching) {
      return TextField(
        controller: _search,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: s.search,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(
            tooltip: s.close,
            onPressed: () => _setSearching(false),
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.greeting(now.hour), style: text.headlineMedium),
              const SizedBox(height: 2),
              Text(DateTimeUtils.formatLongDate(now, s), style: text.bodyMedium),
            ],
          ),
        ),
        IconButton(
          tooltip: s.search,
          onPressed: () => _setSearching(true),
          icon: const Icon(Icons.search_rounded, size: 26),
        ),
      ],
    );
  }

  Widget _filters(AppStrings s, ReminderState state, DateTime now) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.gutter),
      child: Row(
        children: [
          for (final f in ReminderFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  switch (f) {
                        ReminderFilter.all => s.filterAll,
                        ReminderFilter.today => s.filterToday,
                        ReminderFilter.important => s.filterImportant,
                        ReminderFilter.completed => s.filterCompleted,
                      } +
                      (state.countFor(f, now) == 0
                          ? ''
                          : '  ${state.countFor(f, now)}'),
                ),
                selected: state.filter == f,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  context.read<ReminderBloc>().add(ChangeReminderFilter(f));
                },
              ),
            ),
        ],
      ),
    );
  }

  String _sectionTitle(ReminderSection section, AppStrings s) =>
      switch (section) {
        ReminderSection.overdue => s.sectionOverdue,
        ReminderSection.today => s.today,
        ReminderSection.tomorrow => s.tomorrow,
        ReminderSection.thisWeek => s.sectionThisWeek,
        ReminderSection.later => s.sectionLater,
        ReminderSection.paused => s.sectionPaused,
        ReminderSection.completed => s.filterCompleted,
      };
}
