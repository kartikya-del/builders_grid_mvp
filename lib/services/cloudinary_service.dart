// lib/services/cloudinary_service.dart
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class CloudinaryService {
  // Opens file picker, uploads image to Cloudinary unsigned preset, returns secure_url or null.
  static Future<String?> uploadImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null) return null;
    final bytes = result.files.single.bytes;
    final filename = result.files.single.name;

    final cloudName = const String.fromEnvironment('CLOUDINARY_CLOUD_NAME', defaultValue: '');
    final preset = const String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET', defaultValue: '');
    if (cloudName.isEmpty || preset.isEmpty) return null;

    final uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload');
    final req = http.MultipartRequest('POST', uri);
    req.fields['upload_preset'] = preset;
    req.files.add(http.MultipartFile.fromBytes('file', bytes!, filename: filename));
    final streamed = await req.send();
    final resp = await http.Response.fromStream(streamed);
    if (resp.statusCode != 200 && resp.statusCode != 201) return null;
    final data = json.decode(resp.body);
    return data['secure_url'] as String?;
  }
}
