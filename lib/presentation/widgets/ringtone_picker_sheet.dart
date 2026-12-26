import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';
import '../../core/localization/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../domain/entities/ringtone_item.dart';
import '../../services/alarm_audio_service.dart';
import '../../services/ringtone_service.dart';
import 'app_card.dart';

/// Ringtone list with live preview and import of audio files from the device.
class RingtonePickerSheet extends StatefulWidget {
  final String selectedSoundId;
  final String globalDefaultId;
  final bool allowSystemDefault;
  final AppStrings strings;

  const RingtonePickerSheet({
    super.key,
    required this.selectedSoundId,
    required this.globalDefaultId,
    required this.strings,
    this.allowSystemDefault = false,
  });

  static Future<String?> show(
    BuildContext context, {
    required String selectedSoundId,
    required String globalDefaultId,
    required AppStrings strings,
    bool allowSystemDefault = false,
  }) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => RingtonePickerSheet(
        selectedSoundId: selectedSoundId,
        globalDefaultId: globalDefaultId,
        strings: strings,
        allowSystemDefault: allowSystemDefault,
      ),
    );
    await AlarmAudioService.instance.stopPreview();
    return result;
  }

  @override
  State<RingtonePickerSheet> createState() => _RingtonePickerSheetState();
}

class _RingtonePickerSheetState extends State<RingtonePickerSheet> {
  late String _selectedId;
  List<RingtoneItem> _customRingtones = const [];
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedSoundId;
    _loadCustom();
  }

  @override
  void dispose() {
    AlarmAudioService.instance.stopPreview();
    super.dispose();
  }

  Future<void> _loadCustom() async {
    await RingtoneService.instance.init();
    if (mounted) {
      setState(() {
        _customRingtones = RingtoneService.instance.getCustomRingtones();
      });
    }
  }

  Future<void> _importRingtone() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final imported = await RingtoneService.instance.importCustomRingtone();
      if (imported != null && mounted) {
        setState(() {
          _customRingtones = RingtoneService.instance.getCustomRingtones();
          _selectedId = imported.id;
        });
        await AlarmAudioService.instance.togglePreview(imported);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(widget.strings.ringtoneImported)),
          );
        }
      }
    } catch (e) {
      debugPrint('Ringtone import failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.strings.ringtoneImportFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _deleteCustom(RingtoneItem item) async {
    if (AlarmAudioService.instance.playingPreviewId.value == item.id) {
      await AlarmAudioService.instance.stopPreview();
    }
    await RingtoneService.instance.deleteCustomRingtone(item.id);
    if (mounted) {
      setState(() {
        _customRingtones = RingtoneService.instance.getCustomRingtones();
        if (_selectedId == item.id) {
          _selectedId = widget.allowSystemDefault
              ? AppConstants.systemDefaultRingtoneToken
              : AppConstants.defaultRingtoneId;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.strings.ringtoneDeleted)),
      );
    }
  }

  void _selectAndPreview(String id, RingtoneItem previewTarget) {
    HapticFeedback.selectionClick();
    setState(() => _selectedId = id);
    AlarmAudioService.instance.togglePreview(previewTarget);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final text = Theme.of(context).textTheme;
    final service = RingtoneService.instance;
    const defaultToken = AppConstants.systemDefaultRingtoneToken;
    final appDefault = service.resolveRingtone(
      widget.globalDefaultId,
      globalDefaultId: widget.globalDefaultId,
    );

    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.ringtonePickerTitle, style: text.titleLarge),
                      Text(s.tapToPreview, style: text.bodySmall),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _selectedId),
                  child: Text(s.select),
                ),
              ],
            ),
          ),
          Expanded(
            child: ValueListenableBuilder<String?>(
              valueListenable: AlarmAudioService.instance.playingPreviewId,
              builder: (context, playingId, _) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                children: [
                  if (widget.allowSystemDefault)
                    _group([
                      _RingtoneRow(
                        title: s.systemDefaultRingtone,
                        subtitle: appDefault.label(s.locale),
                        selected: _selectedId == defaultToken,
                        playing: playingId == appDefault.id &&
                            _selectedId == defaultToken,
                        onTap: () => _selectAndPreview(defaultToken, appDefault),
                      ),
                    ]),
                  SectionHeader(
                    s.myRingtones,
                    trailing: TextButton.icon(
                      onPressed: _importing ? null : _importRingtone,
                      icon: _importing
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_rounded, size: 18),
                      label: Text(s.addRingtoneFromDevice),
                    ),
                  ),
                  if (_customRingtones.isNotEmpty)
                    _group([
                      for (final item in _customRingtones)
                        _row(item, playingId, onDelete: () => _deleteCustom(item)),
                    ]),
                  for (final group in RingtoneGroup.values) ...[
                    SectionHeader(s.ringtoneGroup(group)),
                    _group([
                      for (final item in service.builtInRingtones)
                        if (item.group == group) _row(item, playingId),
                    ]),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> rows) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) const Divider(indent: 56),
                row,
              ],
            ],
          ),
        ),
      );

  Widget _row(RingtoneItem item, String? playingId, {VoidCallback? onDelete}) =>
      _RingtoneRow(
        title: item.label(widget.strings.locale),
        subtitle: item.description(widget.strings.locale),
        selected: _selectedId == item.id,
        playing: playingId == item.id,
        onTap: () => _selectAndPreview(item.id, item),
        onDelete: onDelete,
        deleteLabel: widget.strings.delete,
      );
}

class _RingtoneRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final String? deleteLabel;

  const _RingtoneRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.playing,
    required this.onTap,
    this.onDelete,
    this.deleteLabel,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListTile(
      selected: selected,
      onTap: onTap,
      leading: Icon(
        playing ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
        color: playing || selected ? p.accent : p.textMuted,
      ),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: subtitle.isEmpty
          ? null
          : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onDelete != null)
            IconButton(
              tooltip: deleteLabel,
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline_rounded, color: p.danger),
            ),
          if (selected) Icon(Icons.check_rounded, color: p.accent),
        ],
      ),
    );
  }
}
