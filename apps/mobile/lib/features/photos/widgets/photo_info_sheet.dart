import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/photo_models.dart';

/// Concise bottom sheet displaying EXIF/uploader/location details for a Lightbox photo.
class PhotoInfoSheet extends StatelessWidget {
  const PhotoInfoSheet({super.key, this.photo, this.pendingUpload});

  final RoutePhoto? photo;
  final PendingPhotoUploadItem? pendingUpload;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    final p = photo;
    final q = pendingUpload;
    final takenLabel = formatPhotoDateTime(p?.takenAt ?? q?.takenAt);
    final lat = p?.lat ?? q?.lat;
    final lon = p?.lon ?? q?.lon;

    return RidgeBottomSheetShell(
      title: 'Szczegóły zdjęcia',
      maxHeightFactor: 0.65,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if ((p?.originalFilename ?? q?.originalFilename ?? '').isNotEmpty)
              _InfoRow(
                label: 'Plik',
                value: p?.originalFilename ?? q!.originalFilename,
                tokens: tokens,
                textTheme: textTheme,
              ),
            if (takenLabel != null)
              _InfoRow(
                label: 'Wykonano',
                value: takenLabel,
                monospace: true,
                tokens: tokens,
                textTheme: textTheme,
              ),
            if (p != null && p.uploaderDisplayName.isNotEmpty)
              _InfoRow(
                label: 'Autor',
                value: p.uploaderDisplayName,
                tokens: tokens,
                textTheme: textTheme,
              ),
            _InfoRow(
              label: 'Lokalizacja',
              value: p != null
                  ? p.locationSource.polishLabel
                  : (lat != null && lon != null
                        ? 'GPS urządzenia (kolejka)'
                        : 'Brak lokalizacji'),
              tokens: tokens,
              textTheme: textTheme,
            ),
            if (lat != null && lon != null)
              _InfoRow(
                label: 'Współrzędne',
                value: '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}',
                monospace: true,
                tokens: tokens,
                textTheme: textTheme,
              ),
            if (p != null && p.width > 0 && p.height > 0)
              _InfoRow(
                label: 'Wymiary',
                value:
                    '${p.width}×${p.height} · ${formatPhotoBytes(p.sizeBytes)}',
                monospace: true,
                tokens: tokens,
                textTheme: textTheme,
              ),
            if (p != null &&
                p.isFailed &&
                p.processingError != null &&
                p.processingError!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: RidgeInlineBanner(
                  message: p.processingError!,
                  tone: RidgeTone.danger,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.tokens,
    required this.textTheme,
    this.monospace = false,
  });

  final String label;
  final String value;
  final RidgeTokens tokens;
  final TextTheme textTheme;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: monospace
                  ? tokens.telemetryStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.ink,
                    )
                  : textTheme.bodyMedium?.copyWith(color: tokens.ink),
            ),
          ),
        ],
      ),
    );
  }
}
