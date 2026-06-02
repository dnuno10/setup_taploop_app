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
    final previewSize = compact ? 54.0 : 78.0;

    return InkWell(
      onTap: _pick,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: EdgeInsets.all(compact ? 14 : 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: hasFile ? TapLoopColors.brand.withOpacity(.38) : TapLoopColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: previewSize,
              height: previewSize,
              decoration: BoxDecoration(
                color: TapLoopColors.soft,
                shape: avatar ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: avatar ? null : BorderRadius.circular(14),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasFile
                  ? Image.network(currentUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined, color: TapLoopColors.muted))
                  : const Icon(Icons.add_photo_alternate_outlined, color: TapLoopColors.muted),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(hasFile ? 'Archivo cargado. Toca para reemplazar.' : description, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
            Icon(hasFile ? Icons.check_circle : Icons.arrow_upward_rounded, color: hasFile ? TapLoopColors.success : TapLoopColors.ink),
          ],
        ),
      ),
    );
  }
}
