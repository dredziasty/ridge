import 'package:material_ui/material_ui.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';
import '../model/route_models.dart';
import 'route_meta_fields.dart';

/// Modal bottom sheet for editing route metadata (`PATCH /routes/{id}`) and
/// toggling personal stats exclusion (`PUT /routes/{id}/stats-exclusion`).
class RouteMetaSheet extends StatefulWidget {
  const RouteMetaSheet({
    super.key,
    required this.summary,
    required this.canEdit,
    required this.onSaveMeta,
    required this.onToggleExcludeStats,
  });

  final RouteSummary summary;
  final bool canEdit;
  final Future<RouteSummary> Function(UpdateRouteMetaPatch patch) onSaveMeta;
  final Future<RouteSummary> Function(bool exclude) onToggleExcludeStats;

  @override
  State<RouteMetaSheet> createState() => _RouteMetaSheetState();
}

class _RouteMetaSheetState extends State<RouteMetaSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _tagController;
  late String? _tripDate;
  late List<String> _tags;
  late bool _plannedForPrint;
  late bool _excludeFromStats;
  bool _isSavingMeta = false;
  bool _isSavingStats = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.summary.name);
    _tagController = TextEditingController();
    _tripDate = widget.summary.tripDate;
    _tags = List<String>.of(widget.summary.tags);
    _plannedForPrint = widget.summary.plannedForPrint;
    _excludeFromStats = widget.summary.excludeFromStats;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    if (!widget.canEdit || _isSavingMeta) return;
    final initial = _parseIsoDate(_tripDate) ?? DateTime.now();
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
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    setState(() => _tripDate = iso);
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

  Future<void> _saveMeta() async {
    if (!widget.canEdit || _isSavingMeta) return;
    if (_tagController.text.trim().isNotEmpty) {
      _addTag(_tagController.text);
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Nazwa trasy nie może być pusta.');
      return;
    }
    setState(() {
      _isSavingMeta = true;
      _error = null;
    });
    try {
      await widget.onSaveMeta(
        UpdateRouteMetaPatch(
          name: name,
          tags: _tags,
          plannedForPrint: _plannedForPrint,
          tripDate: _tripDate,
          includeTripDate: true,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.userMessage);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Nie udało się zapisać zmian trasy.');
      }
    } finally {
      if (mounted) setState(() => _isSavingMeta = false);
    }
  }

  Future<void> _handleStatsExclusion(bool next) async {
    if (_isSavingStats) return;
    setState(() {
      _isSavingStats = true;
      _excludeFromStats = next;
      _error = null;
    });
    try {
      final updated = await widget.onToggleExcludeStats(next);
      if (mounted) {
        setState(() => _excludeFromStats = updated.excludeFromStats);
      }
    } on ApiError catch (err) {
      if (mounted) {
        setState(() {
          _excludeFromStats = !next;
          _error = err.userMessage;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _excludeFromStats = !next;
          _error = 'Nie udało się zapisać ustawienia statystyk.';
        });
      }
    } finally {
      if (mounted) setState(() => _isSavingStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return RidgeBottomSheetShell(
      title: 'Szczegóły trasy',
      maxHeightFactor: 0.86,
      includeKeyboardInset: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.canEdit) ...[
              const RidgeInlineBanner(
                message:
                    'Trasa jest udostępniona tylko do podglądu. Możesz zmienić swoje ustawienie statystyk.',
                tone: RidgeTone.info,
              ),
              const SizedBox(height: 16),
            ],
            RidgeTextField(
              label: 'Nazwa trasy',
              controller: _nameController,
              enabled: widget.canEdit && !_isSavingMeta,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 14),
            RouteDatePickerField(
              tripDate: _tripDate,
              enabled: widget.canEdit && !_isSavingMeta,
              onPickDate: _pickDate,
              onClearDate: () => setState(() => _tripDate = null),
            ),
            const SizedBox(height: 16),
            RouteTagEditor(
              tags: _tags,
              tagController: _tagController,
              canEdit: widget.canEdit,
              isBusy: _isSavingMeta,
              onAddTag: _addTag,
              onRemoveTag: _removeTag,
            ),
            if (widget.canEdit) ...[
              const SizedBox(height: 16),
              _SwitchTileFrame(
                child: SwitchListTile(
                  value: _plannedForPrint,
                  onChanged: _isSavingMeta
                      ? null
                      : (v) => setState(() => _plannedForPrint = v),
                  title: Text('Do wydruku', style: textTheme.titleSmall),
                  activeTrackColor: tokens.accent,
                  activeThumbColor: tokens.onAccent,
                ),
              ),
            ],
            const SizedBox(height: 12),
            _SwitchTileFrame(
              child: SwitchListTile(
                value: _excludeFromStats,
                onChanged: _isSavingStats ? null : _handleStatsExclusion,
                title: Text(
                  'Wyklucz ze statystyk',
                  style: textTheme.titleSmall,
                ),
                subtitle: Text(
                  'Ustawienie dotyczy wyłącznie Twoich statystyk',
                  style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
                ),
                activeTrackColor: tokens.accent,
                activeThumbColor: tokens.onAccent,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              RidgeInlineBanner(message: _error!, tone: RidgeTone.danger),
            ],
            if (widget.canEdit) ...[
              const SizedBox(height: 18),
              RidgePrimaryButton(
                label: 'Zapisz zmiany',
                icon: Icons.check_rounded,
                isLoading: _isSavingMeta,
                onPressed: _saveMeta,
              ),
            ],
          ],
        ),
      ),
    );
  }

  DateTime? _parseIsoDate(String? raw) {
    if (raw == null || raw.trim().length < 10) return null;
    return DateTime.tryParse(raw.trim().substring(0, 10));
  }
}

class _SwitchTileFrame extends StatelessWidget {
  const _SwitchTileFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    return Material(
      color: tokens.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        side: BorderSide(color: tokens.lineSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
