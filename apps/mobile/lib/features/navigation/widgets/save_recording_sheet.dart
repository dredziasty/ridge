import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/ui/ui.dart';
import '../../routes/widgets/route_meta_fields.dart';
import '../model/recording_models.dart';
import '../state/route_upload_queue.dart';
import 'track_summary_strip.dart';

/// Result returned when `SaveRecordingSheet` closes cleanly.
enum SaveRecordingResult { saved, queuedOffline, discarded }

/// Post-hike modal bottom sheet to name, tag, save/enqueue to `POST /routes`,
/// export to local `.gpx`, or discard a recorded GPS track.
class SaveRecordingSheet extends StatefulWidget {
  const SaveRecordingSheet({
    super.key,
    required this.draft,
    required this.onSave,
    required this.onExportGpx,
    required this.onDiscard,
  });

  final FinishedRecordingDraft draft;
  final Future<RouteUploadOutcome> Function({
    required String name,
    required List<String> tags,
    required String? tripDate,
    required bool excludeFromStats,
  })
  onSave;
  final Future<void> Function(String name) onExportGpx;
  final Future<void> Function() onDiscard;

  @override
  State<SaveRecordingSheet> createState() => _SaveRecordingSheetState();
}

class _SaveRecordingSheetState extends State<SaveRecordingSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _tagController;
  late String? _tripDate;
  List<String> _tags = const <String>[];
  bool _excludeFromStats = false;
  bool _isSaving = false;
  bool _isExporting = false;
  String? _error;

  bool get _hasEnoughPoints => widget.draft.points.length >= 2;

  @override
  void initState() {
    super.initState();
    final local = widget.draft.startedAt.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString().padLeft(4, '0');
    _tripDate = '$yyyy-$mm-$dd';
    _nameController = TextEditingController(text: 'Wycieczka $dd.$mm.$yyyy');
    _tagController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    if (_isSaving) return;
    final initial = _tripDate != null
        ? DateTime.tryParse(_tripDate!) ?? DateTime.now()
        : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Data wycieczki',
      cancelText: 'Anuluj',
      confirmText: 'Wybierz',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _tripDate =
          '${picked.year.toString().padLeft(4, '0')}-'
          '${picked.month.toString().padLeft(2, '0')}-'
          '${picked.day.toString().padLeft(2, '0')}';
    });
  }

  void _addTag(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return;
    final capped = clean.length > 32 ? clean.substring(0, 32) : clean;
    if (_tags.any((t) => t.toLowerCase() == capped.toLowerCase())) {
      _tagController.clear();
      return;
    }
    if (_tags.length >= 16) return;
    setState(() {
      _tags = [..._tags, capped];
      _tagController.clear();
    });
  }

  void _removeTag(String tag) {
    setState(() => _tags = _tags.where((t) => t != tag).toList());
  }

  Future<void> _save() async {
    if (_isSaving || !_hasEnoughPoints) return;
    if (_tagController.text.trim().isNotEmpty) {
      _addTag(_tagController.text);
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Nazwa trasy nie może być pusta.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final outcome = await widget.onSave(
        name: name,
        tags: _tags,
        tripDate: _tripDate,
        excludeFromStats: _excludeFromStats,
      );
      if (mounted) {
        Navigator.of(context).pop(
          outcome.uploadedImmediately
              ? SaveRecordingResult.saved
              : SaveRecordingResult.queuedOffline,
        );
      }
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Nie udało się zapisać trasy.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _exportGpx() async {
    if (_isExporting || !_hasEnoughPoints) return;
    setState(() {
      _isExporting = true;
      _error = null;
    });
    try {
      final name = _nameController.text.trim().isEmpty
          ? 'Trasa Ridge'
          : _nameController.text.trim();
      await widget.onExportGpx(name);
    } catch (_) {
      if (mounted) setState(() => _error = 'Nie udało się wyeksportować GPX.');
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Odrzucić nagranie?'),
        content: const Text(
          'Zarejestrowany ślad GPS zostanie trwale usunięty.',
        ),
        actions: [
          RidgeGhostButton(
            label: 'Anuluj',
            onPressed: () => Navigator.of(dialogCtx).pop(false),
          ),
          RidgeDangerButton(
            label: 'Odrzuć',
            fullWidth: false,
            solid: true,
            onPressed: () => Navigator.of(dialogCtx).pop(true),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.onDiscard();
    if (mounted) Navigator.of(context).pop(SaveRecordingResult.discarded);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSaving) {
          unawaited(_confirmDiscard());
        }
      },
      child: RidgeBottomSheetShell(
        title: 'Zapisz trasę',
        maxHeightFactor: 0.88,
        includeKeyboardInset: true,
        showCloseButton: false,
        showDragHandle: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TrackSummaryStrip(
                distanceKm: widget.draft.distanceKm,
                elapsedSec: widget.draft.elapsedSec,
                ascentM: widget.draft.ascentM,
              ),
              if (!_hasEnoughPoints) ...[
                const SizedBox(height: 12),
                const RidgeInlineBanner(
                  message: 'Za mało punktów GPS, aby zapisać trasę.',
                  tone: RidgeTone.warning,
                ),
              ],
              const SizedBox(height: 14),
              RidgeTextField(
                label: 'Nazwa trasy',
                controller: _nameController,
                enabled: !_isSaving,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 14),
              RouteDatePickerField(
                tripDate: _tripDate,
                enabled: !_isSaving,
                onPickDate: _pickDate,
                onClearDate: () => setState(() => _tripDate = null),
              ),
              const SizedBox(height: 14),
              RouteTagEditor(
                tags: _tags,
                tagController: _tagController,
                canEdit: true,
                isBusy: _isSaving,
                onAddTag: _addTag,
                onRemoveTag: _removeTag,
              ),
              const SizedBox(height: 14),
              Material(
                color: tokens.elevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                  side: BorderSide(color: tokens.lineSubtle),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  value: _excludeFromStats,
                  onChanged: _isSaving
                      ? null
                      : (v) => setState(() => _excludeFromStats = v),
                  title: Text(
                    'Wyklucz ze statystyk',
                    style: textTheme.titleSmall,
                  ),
                  activeTrackColor: tokens.accent,
                  activeThumbColor: tokens.onAccent,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                RidgeInlineBanner(message: _error!, tone: RidgeTone.danger),
              ],
              const SizedBox(height: 18),
              RidgePrimaryButton(
                label: 'Zapisz trasę',
                icon: Icons.check_rounded,
                isLoading: _isSaving,
                onPressed: _hasEnoughPoints ? _save : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: RidgeSecondaryButton(
                      label: 'Eksportuj GPX',
                      icon: Icons.share_outlined,
                      isLoading: _isExporting,
                      onPressed: _hasEnoughPoints && !_isSaving
                          ? _exportGpx
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  RidgeDangerButton(
                    label: 'Odrzuć',
                    fullWidth: false,
                    onPressed: _isSaving ? null : _confirmDiscard,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
