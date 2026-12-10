import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';

/// User configuration returned by [GpxMatchSheet].
@immutable
class GpxMatchOptions {
  const GpxMatchOptions({
    required this.timeOffsetSecs,
    required this.overwriteGpxMatches,
  });

  final int timeOffsetSecs;
  final bool overwriteGpxMatches;
}

/// Concise bottom sheet to match unpinned route photos to GPX trackpoint timestamps.
class GpxMatchSheet extends StatefulWidget {
  const GpxMatchSheet({super.key});

  @override
  State<GpxMatchSheet> createState() => _GpxMatchSheetState();
}

class _GpxMatchSheetState extends State<GpxMatchSheet> {
  final TextEditingController _offsetController = TextEditingController(
    text: '0',
  );
  bool _overwrite = false;
  String? _error;

  @override
  void dispose() {
    _offsetController.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = _offsetController.text.trim();
    final mins = raw.isEmpty ? 0 : int.tryParse(raw);
    if (mins == null || mins < -720 || mins > 720) {
      setState(() => _error = 'Zakres od -720 do 720 min.');
      return;
    }
    Navigator.of(context).pop(
      GpxMatchOptions(
        timeOffsetSecs: mins * 60,
        overwriteGpxMatches: _overwrite,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return RidgeBottomSheetShell(
      title: 'Dopasuj po czasie GPX',
      includeKeyboardInset: true,
      maxHeightFactor: 0.72,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            RidgeTextField(
              label: 'Przesunięcie zegara (min)',
              controller: _offsetController,
              monospace: true,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              textInputAction: TextInputAction.done,
              errorText: _error,
              onSubmitted: (_) => _submit(),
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
                value: _overwrite,
                onChanged: (v) => setState(() => _overwrite = v),
                title: Text(
                  'Przelicz dopasowane z GPX',
                  style: textTheme.titleSmall,
                ),
                activeTrackColor: tokens.accent,
                activeThumbColor: tokens.onAccent,
              ),
            ),
            const SizedBox(height: 18),
            RidgePrimaryButton(
              label: 'Dopasuj',
              icon: Icons.schedule_outlined,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
