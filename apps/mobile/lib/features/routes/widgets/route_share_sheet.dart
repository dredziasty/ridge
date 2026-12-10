import 'package:material_ui/material_ui.dart';

import '../../../shared/api/api_error.dart';
import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';
import '../state/route_detail_state.dart';
import 'route_share_rows.dart';

/// Modal bottom sheet for managing route shares (`GET/POST/DELETE /routes/{id}/shares`).
class RouteShareSheet extends StatefulWidget {
  const RouteShareSheet({
    super.key,
    required this.routeName,
    required this.onLoadData,
    required this.onUpsertShare,
    required this.onRemoveShare,
  });

  final String routeName;
  final Future<RouteShareDialogData> Function() onLoadData;
  final Future<RouteShare> Function(
    String userId,
    RouteSharePermission permission,
  )
  onUpsertShare;
  final Future<void> Function(String targetUserId) onRemoveShare;

  @override
  State<RouteShareSheet> createState() => _RouteShareSheetState();
}

class _RouteShareSheetState extends State<RouteShareSheet> {
  List<PeerUser> _peers = const <PeerUser>[];
  List<RouteShare> _shares = const <RouteShare>[];
  String? _selectedPeerId;
  RouteSharePermission _selectedPermission = RouteSharePermission.editor;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<PeerUser> get _availablePeers {
    final sharedIds = _shares.map((s) => s.userId).toSet();
    return _peers
        .where((p) => !sharedIds.contains(p.id))
        .toList(growable: false);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await widget.onLoadData();
      if (!mounted) return;
      setState(() {
        _peers = data.peers;
        _shares = data.shares;
        _syncSelectedPeer();
        _isLoading = false;
      });
    } on ApiError catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.userMessage;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Nie udało się wczytać listy udostępnień.';
        _isLoading = false;
      });
    }
  }

  void _syncSelectedPeer() {
    final available = _availablePeers;
    if (available.isEmpty) {
      _selectedPeerId = null;
    } else if (_selectedPeerId == null ||
        !available.any((p) => p.id == _selectedPeerId)) {
      _selectedPeerId = available.first.id;
    }
  }

  Future<void> _addShare() async {
    final peerId = _selectedPeerId;
    if (peerId == null || _isSaving) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final created = await widget.onUpsertShare(peerId, _selectedPermission);
      if (!mounted) return;
      setState(() {
        _shares = [
          ..._shares.where((s) => s.userId != created.userId),
          created,
        ];
        _syncSelectedPeer();
      });
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Nie udało się udostępnić trasy.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePermission(
    RouteShare entry,
    RouteSharePermission next,
  ) async {
    if (_isSaving || entry.permission == next) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final updated = await widget.onUpsertShare(entry.userId, next);
      if (!mounted) return;
      setState(() {
        _shares = _shares
            .map((s) => s.userId == updated.userId ? updated : s)
            .toList(growable: false);
      });
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Nie udało się zmienić uprawnień.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _removeShare(String userId) async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.onRemoveShare(userId);
      if (!mounted) return;
      setState(() {
        _shares = _shares
            .where((s) => s.userId != userId)
            .toList(growable: false);
        _syncSelectedPeer();
      });
    } on ApiError catch (err) {
      if (mounted) setState(() => _error = err.userMessage);
    } catch (_) {
      if (mounted) setState(() => _error = 'Nie udało się cofnąć dostępu.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final available = _availablePeers;

    return RidgeBottomSheetShell(
      title: 'Udostępnianie trasy',
      subtitle: widget.routeName,
      maxHeightFactor: 0.84,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isLoading) ...[
              const RidgeSkeletonBox(height: 52),
              const SizedBox(height: 12),
              const RidgeSkeletonBox(height: 52),
            ] else ...[
              if (available.isNotEmpty) ...[
                Text(
                  'Dodaj osobę',
                  style: textTheme.labelMedium?.copyWith(
                    color: tokens.inkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPeerId,
                  isExpanded: true,
                  dropdownColor: tokens.surface,
                  items: [
                    for (final peer in available)
                      DropdownMenuItem(
                        value: peer.id,
                        child: Text(
                          '${peer.effectiveName} (@${peer.username})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _isSaving
                      ? null
                      : (val) => setState(() => _selectedPeerId = val),
                ),
                const SizedBox(height: 12),
                RouteSharePermissionToggle(
                  value: _selectedPermission,
                  enabled: !_isSaving,
                  onChanged: (next) =>
                      setState(() => _selectedPermission = next),
                ),
                const SizedBox(height: 12),
                RidgePrimaryButton(
                  label: 'Udostępnij',
                  icon: Icons.person_add_outlined,
                  isLoading: _isSaving,
                  onPressed: _selectedPeerId == null ? null : _addShare,
                ),
              ] else
                RidgeInlineBanner(
                  message: _peers.isEmpty
                      ? 'Brak innych aktywnych użytkowników na serwerze.'
                      : 'Wszyscy aktywni użytkownicy mają już dostęp.',
                  tone: RidgeTone.neutral,
                  icon: Icons.info_outline_rounded,
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Osoby z dostępem',
                      style: textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${_shares.length}',
                    style: tokens.telemetryStyle(
                      fontSize: 12,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_shares.isEmpty)
                Text(
                  'Trasa jest prywatna.',
                  style: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
                )
              else
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.elevated,
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                    border: Border.all(color: tokens.line),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < _shares.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            indent: 14,
                            color: tokens.lineSubtle,
                          ),
                        RouteShareMemberRow(
                          entry: _shares[i],
                          enabled: !_isSaving,
                          onPermissionChanged: (next) =>
                              _changePermission(_shares[i], next),
                          onRemove: () => _removeShare(_shares[i].userId),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              RidgeInlineBanner(
                message: _error!,
                tone: RidgeTone.danger,
                actionLabel: _isLoading ? null : 'Ponów',
                onAction: _isLoading ? null : _load,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
