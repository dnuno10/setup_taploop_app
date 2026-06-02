import 'dart:typed_data';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/setup_models.dart';

class SetupRepository {
  SetupRepository(this.client);
  final SupabaseClient client;

  Future<SetupOrder> getOrder(String token) async {
    final data = await client.rpc('website_setup_get_order', params: {'p_setup_token': token});
    if (data == null) throw Exception('No se encontró esta orden.');
    return SetupOrder.fromRpc(Map<String, dynamic>.from(data as Map));
  }

  Future<String> uploadAsset({
    required String setupToken,
    required Uint8List bytes,
    required String fileName,
    required String type,
  }) async {
    if (bytes.isEmpty) throw Exception('El archivo está vacío.');

    final ext = path.extension(fileName).toLowerCase().replaceAll('.', '');
    final safeExt = ext.isEmpty ? 'png' : ext;
    final safeType = type.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '-');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final objectPath = '$setupToken/$safeType-$timestamp.$safeExt';
    final contentType = lookupMimeType(fileName, headerBytes: bytes) ?? 'application/octet-stream';

    await client.storage.from('setup-assets').uploadBinary(
      objectPath,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );

    return client.storage.from('setup-assets').getPublicUrl(objectPath);
  }

  Future<void> saveCompany({
    required String setupToken,
    String? companyName,
    String? logoUrl,
    String? brandPrimaryColor,
  }) async {
    await client.rpc('website_setup_save_company', params: {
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
  }) async {
    await client.rpc('website_setup_save_profile', params: {
      'p_setup_token': setupToken,
      'p_profile_id': profileId,
      'p_profile_data': payload,
    });
  }

  Future<void> submitOrder(String setupToken) async {
    await client.rpc('website_setup_submit_order', params: {'p_setup_token': setupToken});
  }
}
