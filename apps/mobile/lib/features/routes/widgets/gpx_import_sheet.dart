import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/geo/gpx_codec.dart';
import '../../../shared/ui/ui.dart';
import '../../navigation/state/route_upload_queue.dart';
import '../../routes/widgets/route_meta_fields.dart';

/// Modal bottom sheet confirming metadata and saving a parsed `.gpx` file to `/routes`.
class GpxImportSheet extends StatefulWidget {
  const GpxImportSheet({
    super.key,
    required this.track,
    required this.onSave,
    required this.onCancel,
  });

  final ParsedGpxTrack track;
  final Future<RouteUploadOutcome?> Function({
    required String name,
    required List<String> tags,
    required String? tripDate,
    required bool excludeFromStats,
  })
  onSave;
  final VoidCallback onCancel;

  @override
  State<GpxImportSheet> createState() => _GpxImportSheetState();
}

class _GpxImportSheetState extends State<GpxImportSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _tagController;
  late String? _tripDate;
  List<String> _tags = const <String>[];
  bool _excludeFromStats = false;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.track.name);
    _tagController = TextEditingController();
    _tripDate = widget.track.tripDate;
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

  Future<void> _save() async {
    if (_isSaving) return;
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
      if (mounted && outcome != null) {
        Navigator.of(context).pop(outcome);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Nie udało się zapisać trasy.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final stats = computeElevationStats(widget.track.elevationProfile);

    return RidgeBottomSheetShell(
      title: 'Importuj GPX',
      maxHeightFactor: 0.85,
      includeKeyboardInset: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.elevated,
                borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                border: Border.all(color: tokens.lineSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${widget.track.distanceKm.toStringAsFixed(2)} km',
                      style: tokens.telemetryStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (stats != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.north_east_rounded,
                            size: 13,
                            color: tokens.inkSecondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${stats.ascentM.round()} m',
                            style: tokens.telemetryStyle(
                              fontSize: 14,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    Text(
                      '${widget.track.coords.length} pkt',
                      style: tokens.telemetryStyle(
                        fontSize: 12,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
              onRemoveTag: (t) =>
                  setState(() => _tags = _tags.where((x) => x != t).toList()),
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
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
