import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

/// Uploads job photos to Cloudinary (free plan, Step 22).
///
/// Set these two values from your Cloudinary dashboard:
///  - cloudName: shown on the Dashboard ("Cloud name")
///  - uploadPreset: Settings -> Upload -> Upload presets -> Add preset,
///    Signing mode = "Unsigned". Copy its name here.
class CloudinaryService {
  CloudinaryService._();

  static const String cloudName = ''; // e.g. 'dxyz12345'
  static const String uploadPreset = ''; // e.g. 'firesafe_unsigned'

  /// False until both values above are filled in.
  static bool get isReady => cloudName.isNotEmpty && uploadPreset.isNotEmpty;

  /// Uploads the picked photo and returns its https link.
  static Future<String> upload(XFile file, {String folder = 'firesafe/jobs'}) async {
    if (!isReady) {
      throw StateError('Cloudinary is not set up yet (cloudinary_service.dart).');
    }
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/image/upload'),
    )
      ..fields['upload_preset'] = uploadPreset
      ..fields['folder'] = folder
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        await file.readAsBytes(),
        filename: file.name,
      ));

    final response = await http.Response.fromStream(await request.send());
    if (response.statusCode != 200) {
      throw Exception('Upload failed (${response.statusCode}): ${response.body}');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return data['secure_url'] as String;
  }
}
