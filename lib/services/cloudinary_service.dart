// lib/services/cloudinary_service.dart

import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class CloudinaryService {
  /// Upload a single image or video to Cloudinary using an unsigned preset.
  /// Returns a Map:
  /// {
  ///   "provider": "cloudinary",
  ///   "url": "<secure_url>",
  ///   "meta": {
  ///       "public_id": "...",
  ///       "resource_type": "image" or "video",
  ///       "bytes": 12345,
  ///       "duration_sec": 4,
  ///       "format": "jpg/mp4"
  ///   }
  /// }
  /// On failure throws an Exception with message.

  static Future<Map<String, dynamic>?> uploadProof({required String userId}) async {
    debugPrint("DEBUG: Starting FilePicker");

    // Pick file (image OR video)
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'jpg', 'jpeg', 'png', 'webp', 'gif',  // images
        'mp4', 'mov', 'mkv', 'webm',          // videos
      ],
      withData: true, // may still return null bytes on some Android devices
    );

    if (result == null) {
      debugPrint("DEBUG: User cancelled picking file");
      return null;
    }

    final picked = result.files.single;

    debugPrint("DEBUG: Picked file: name=${picked.name}, size=${picked.size}, path=${picked.path}");

    // Try direct bytes
    Uint8List? bytes = picked.bytes;

    // Fallback: read manually if bytes are null
    if ((bytes == null || bytes.isEmpty) && picked.path != null) {
      debugPrint("DEBUG: bytes null → using file path fallback");
      final file = File(picked.path!);
      bytes = await file.readAsBytes();
      debugPrint("DEBUG: Fallback read bytes length: ${bytes.length}");
    }

    if (bytes == null || bytes.isEmpty) {
      throw Exception("File bytes empty. Cannot upload.");
    }

    final filename = picked.name;

    // ENV variables (must pass via --dart-define)
    final cloudName = const String.fromEnvironment('CLOUDINARY_CLOUD_NAME', defaultValue: '');
    final preset = const String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET', defaultValue: '');

    if (cloudName.isEmpty || preset.isEmpty) {
      throw Exception("Cloudinary config missing. Set CLOUDINARY_CLOUD_NAME & CLOUDINARY_UPLOAD_PRESET.");
    }

    // Determine resource type for Cloudinary endpoint
    final lower = filename.toLowerCase();
    final isVideo = lower.endsWith(".mp4") ||
        lower.endsWith(".mov") ||
        lower.endsWith(".webm") ||
        lower.endsWith(".mkv");

    final endpointResource = isVideo ? "video" : "image";

    final uri = Uri.parse("https://api.cloudinary.com/v1_1/$cloudName/$endpointResource/upload");

    debugPrint("DEBUG: Uploading to endpoint: $uri");
    debugPrint("DEBUG: isVideo=$isVideo, endpointResource=$endpointResource");

    final req = http.MultipartRequest("POST", uri);

    req.fields["upload_preset"] = preset;
    req.fields["folder"] = "task-proofs/$userId";

    final filePart = http.MultipartFile.fromBytes(
      "file",
      bytes,
      filename: filename,
    );

    req.files.add(filePart);

    http.StreamedResponse streamed;

    try {
      streamed = await req.send().timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          throw Exception("Upload timed out. Please try again.");
        },
      );
    } catch (e) {
      debugPrint("DEBUG: Upload request failed: $e");
      throw Exception("Failed to send upload request: $e");
    }

    final resp = await http.Response.fromStream(streamed);
    debugPrint("DEBUG: Cloudinary raw response body: ${resp.body}");

    if (resp.statusCode != 200 && resp.statusCode != 201) {
      String message = "Cloudinary error (${resp.statusCode}) → ${resp.body}";
      throw Exception(message);
    }

    final data = jsonDecode(resp.body);

    // Unified metadata block
    final meta = <String, dynamic>{
      "public_id": data["public_id"],
      "resource_type": data["resource_type"] ?? endpointResource,
      "bytes": data["bytes"],
      "duration_sec": data["duration"],
      "format": data["format"],
    };

    debugPrint("DEBUG: Upload succeeded. public_id=${meta["public_id"]}");

    return {
      "provider": "cloudinary",
      "url": data["secure_url"],
      "meta": meta,
      "raw": data, // include full raw in case we need later
    };
  }
}
