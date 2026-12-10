import 'package:material_ui/material_ui.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/geo/elevation_stats.dart';
import '../../../shared/ui/ui.dart';
import '../model/route_models.dart';
import 'route_meta_fields.dart';

/// Flat metadata bottom sheet for saving an online-planned trail-snapped route (`source: "routed"`).
class SavePlannedRouteSheet extends StatefulWidget {
  const SavePlannedRouteSheet({
    super.key,
    required this.distanceKm,
    required this.elevationStats,
    required this.onSave,
  });

  final double distanceKm;
  final ElevationStats? elevationStats;
  final Future<RouteSummary> Function({
    required String name,
    required List<String> tags,
    required String? tripDate,
    required bool excludeFromStats,
  })
  onSave;

  @override
  State<SavePlannedRouteSheet> createState() => _SavePlannedRouteSheetState();
}

class _SavePlannedRouteSheetState extends State<SavePlannedRouteSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _tagController = TextEditingController();
  String? _tripDate;
  List<String> _tags = const <String>[];
  bool _excludeFromStats = false;
  bool _isSaving = false;
  String? _error;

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
      final created = await widget.onSave(
        name: name,
        tags: _tags,
        tripDate: _tripDate,
        excludeFromStats: _excludeFromStats,
      );
      if (mounted) Navigator.of(context).pop(created);
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.userMessage);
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
    final stats = widget.elevationStats;

    return RidgeBottomSheetShell(
      title: 'Zapisz trasę',
      maxHeightFactor: 0.86,
      includeKeyboardInset: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PlannedSummaryStrip(
              distanceKm: widget.distanceKm,
              ascentM: stats?.ascentM,
              gotPoints: stats?.gotPoints,
            ),
            const SizedBox(height: 14),
            RidgeTextField(
              label: 'Nazwa trasy',
              hintText: 'np. Rysy od Morskiego Oka',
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
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlannedSummaryStrip extends StatelessWidget {
  const _PlannedSummaryStrip({
    required this.distanceKm,
    required this.ascentM,
    required this.gotPoints,
  });

  final double distanceKm;
  final double? ascentM;
  final int? gotPoints;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    Widget cell(String label, String value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.telemetryStyle(fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cell('Dystans', '${distanceKm.toStringAsFixed(2)} km'),
            VerticalDivider(width: 1, color: tokens.lineSubtle),
            cell('Podejście', ascentM != null ? '${ascentM!.round()} m' : '—'),
            VerticalDivider(width: 1, color: tokens.lineSubtle),
            cell('Punkty GOT', gotPoints != null ? '$gotPoints pkt' : '—'),
          ],
        ),
      ),
    );
  }
}
