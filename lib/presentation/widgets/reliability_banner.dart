import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../services/permission_guard_service.dart';
import 'app_card.dart';

/// Warns on the home screen while a permission alarms depend on is missing.
class ReliabilityBanner extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onReview;

  const ReliabilityBanner({
    super.key,
    required this.strings,
    required this.onReview,
  });

  @override
  State<ReliabilityBanner> createState() => _ReliabilityBannerState();
}

class _ReliabilityBannerState extends State<ReliabilityBanner>
    with WidgetsBindingObserver {
  int _missing = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    try {
      final status = await PermissionGuardService.instance.checkAll();
      if (mounted) setState(() => _missing = status.missingCount);
    } catch (e) {
      debugPrint('Permission check warning: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_missing == 0) return const SizedBox.shrink();
    final s = widget.strings;
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        color: p.warningSoft,
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        onTap: widget.onReview,
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: p.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.reliabilityMissing(_missing), style: text.titleSmall),
                  Text(s.reliabilityMissingHint, style: text.bodySmall),
                ],
              ),
            ),
            TextButton(onPressed: widget.onReview, child: Text(s.review)),
          ],
        ),
      ),
    );
  }
}
