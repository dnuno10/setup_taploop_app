import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../theme.dart';

class PickedAsset {
  PickedAsset({required this.bytes, required this.name});
  final Uint8List bytes;
  final String name;
}

class FileUploadBox extends StatelessWidget {
  const FileUploadBox({
    super.key,
    required this.title,
    required this.description,
    required this.onPicked,
    this.currentUrl,
    this.compact = false,
    this.avatar = false,
  });

  final String title;
  final String description;
  final String? currentUrl;
  final bool compact;
  final bool avatar;
  final ValueChanged<PickedAsset> onPicked;

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'svg'],
      withData: true,
    );
    final file = result?.files.single;
    if (file?.bytes == null) return;
    onPicked(PickedAsset(bytes: file!.bytes!, name: file.name));
  }

  @override
  Widget build(BuildContext context) {
    final hasFile = currentUrl != null && currentUrl!.trim().isNotEmpty;
    final previewSize = compact ? 56.0 : 78.0;

    return InkWell(
      onTap: _pick,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: EdgeInsets.all(compact ? 16 : 22),
        decoration: BoxDecoration(
          color: hasFile ? TapLoopColors.softOrange : TapLoopColors.soft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: hasFile ? TapLoopColors.brand.withOpacity(.35) : TapLoopColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: previewSize,
              height: previewSize,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: avatar ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: avatar ? null : BorderRadius.circular(16),
                border: Border.all(color: TapLoopColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasFile
                  ? Image.network(
                      currentUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.insert_drive_file_outlined, color: TapLoopColors.muted),
                    )
                  : const Icon(Icons.cloud_upload_outlined, color: TapLoopColors.muted),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 5),
                  Text(hasFile ? 'Archivo cargado. Haz clic para reemplazarlo.' : description, style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text('Máximo 5 MB · PNG, JPG, JPEG, WEBP o SVG', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12, color: TapLoopColors.muted2)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(hasFile ? Icons.check_circle : Icons.add_circle_outline, color: hasFile ? TapLoopColors.success : TapLoopColors.ink),
          ],
        ),
      ),
    );
  }
}
