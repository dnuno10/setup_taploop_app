import 'dart:typed_data';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/setup_models.dart';
import 'supabase_config.dart';

class SetupRepository {
  SetupRepository(this.client);
  final SupabaseClient client;

  Future<SetupOrder> getOrder(String token) async {
    final data = await client.rpc('website_setup_get_order', params: {'p_setup_token': token});
    if (data == null) throw Exception('No se encontró esta orden.');
    return SetupOrder.fromRpc(Map<String, dynamic>.from(data as Map));
  }

  Future<String> uploadLogo({
    required String setupToken,
    required Uint8List bytes,
    required String fileName,
  }) {
    return _uploadImage(
      bucket: TapLoopSupabaseConfig.logoBucket,
      setupToken: setupToken,
      bytes: bytes,
      fileName: fileName,
      objectPrefix: 'logo',
    );
  }

  Future<String> uploadProfilePhoto({
    required String setupToken,
    required String profileId,
    required Uint8List bytes,
    required String fileName,
  }) {
    return _uploadImage(
      bucket: TapLoopSupabaseConfig.profileBucket,
      setupToken: setupToken,
      bytes: bytes,
      fileName: fileName,
      objectPrefix: '$profileId/profile-photo',
    );
  }

  Future<String> _uploadImage({
    required String bucket,
    required String setupToken,
    required Uint8List bytes,
    required String fileName,
    required String objectPrefix,
  }) async {
    if (bytes.isEmpty) throw Exception('El archivo está vacío.');
    if (bytes.length > TapLoopSupabaseConfig.maxImageBytes) {
      throw Exception('El archivo supera 5 MB.');
    }

    final ext = path.extension(fileName).toLowerCase().replaceAll('.', '');
    if (!TapLoopSupabaseConfig.allowedExtensions.contains(ext)) {
      throw Exception('Formato no permitido. Usa PNG, JPG, JPEG, WEBP o SVG.');
    }

    final contentType = lookupMimeType(fileName, headerBytes: bytes) ?? _fallbackMime(ext);
    if (!contentType.startsWith('image/')) {
      throw Exception('Solo se permiten archivos de imagen.');
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final safePrefix = objectPrefix.replaceAll(RegExp(r'[^a-zA-Z0-9_\-/]'), '-');
    final objectPath = '$setupToken/$safePrefix-$timestamp.$ext';

    await client.storage.from(bucket).uploadBinary(
      objectPath,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );

    return client.storage.from(bucket).getPublicUrl(objectPath);
  }

  String _fallbackMime(String ext) {
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'svg':
        return 'image/svg+xml';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> saveCompany({
    required String setupToken,
    String? companyName,
    String? logoUrl,
    String? brandPrimaryColor,
  }) {
    return client.rpc('website_setup_save_company', params: {
      'p_setup_token': setupToken,
      'p_company_name': companyName,
      'p_company_logo_url': logoUrl,
      'p_brand_primary_color': brandPrimaryColor,
    });
  }

  Future<void> saveProfile({
    required String setupToken,
    required String profileId,
    required Map<String, dynamic> payload,
  }) {
    return client.rpc('website_setup_save_profile', params: {
      'p_setup_token': setupToken,
      'p_profile_id': profileId,
      'p_profile_data': payload,
    });
  }

  Future<void> saveProposalContact({
    required String setupToken,
    required String contactMethod,
    String? contactEmail,
    String? contactWhatsapp,
    String? notes,
  }) {
    return client.rpc('website_setup_save_proposal_contact', params: {
      'p_setup_token': setupToken,
      'p_contact_method': contactMethod,
      'p_contact_email': contactEmail,
      'p_contact_whatsapp': contactWhatsapp,
      'p_proposal_notes': notes,
    });
  }

  Future<void> submitOrder(String setupToken) {
    return client.rpc('website_setup_submit_order', params: {'p_setup_token': setupToken});
  }
}
