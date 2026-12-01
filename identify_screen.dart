
import 'dart:convert';
import 'dart:typed_data';
import '../services/auth_service.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:file_picker/file_picker.dart';

class IdentifyScreen extends StatefulWidget {
  final Uint8List? initialImageBytes;
  final String? initialFileName;

  const IdentifyScreen({
    super.key,
    this.initialImageBytes,
    this.initialFileName,
  });

  @override
  State<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends State<IdentifyScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';
  @override
void initState() {
  super.initState();

  selectedImage = widget.initialImageBytes;
  fileName = widget.initialFileName ?? '';
}

  Uint8List? selectedImage;
  Uint8List? annotatedImage;

  String fileName = '';
  String densityMethod = 'volume';

  final TextEditingController measurementController =
      TextEditingController(text: '20');

  bool isLoading = false;

  int? milkfishCount;
  double? estimatedDensity;
  String? errorMessage;

  

Future<void> selectImage() async {
  try {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
    );

    if (result.isEmpty) return;

    final file = result.first;
    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'Unable to read selected image.';
      });
      return;
    }

    final extension = file.name.toLowerCase().split('.').last;

    if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
      if (!mounted) return;
      setState(() {
        errorMessage =
            'Only JPG, JPEG, PNG, and WEBP images are allowed.';
      });
      return;
    }

    if (!mounted) return;

    setState(() {
      selectedImage = bytes;
      fileName = file.name;
      annotatedImage = null;
      milkfishCount = null;
      estimatedDensity = null;
      errorMessage = null;
    });
  } catch (e) {
    if (!mounted) return;
    setState(() {
      errorMessage = 'Unable to select image: $e';
    });
  }
}



  MediaType _getImageMediaType(String name) {
    final extension = name.toLowerCase().split('.').last;

    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return MediaType('image', 'jpeg');
      case 'png':
        return MediaType('image', 'png');
      case 'webp':
        return MediaType('image', 'webp');
      default:
        throw Exception(
          'Only JPG, JPEG, PNG, and WEBP images are allowed.',
        );
    }
  }

  Future<void> identifyMilkfish() async {
    if (selectedImage == null) {
      setState(() {
        errorMessage = 'Please select an image first.';
      });
      return;
    }

    final measurement = double.tryParse(
      measurementController.text.trim(),
    );

    if (measurement == null || measurement <= 0) {
      setState(() {
        errorMessage = 'Please enter a valid positive measurement.';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
      milkfishCount = null;
      estimatedDensity = null;
      annotatedImage = null;
    });

    try {
      final request = http.MultipartRequest(
  'POST',
  Uri.parse('$baseUrl/api/identify/predict'),
);

// Attach the authenticated user's JWT token.
request.headers.addAll(
  FryCountAuthService.authHeaders,
);

// Send density information to FastAPI
request.fields['density_method'] = densityMethod;
request.fields['measurement_value'] = measurement.toString();

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          selectedImage!,
          filename: fileName,
          contentType: _getImageMediaType(fileName),
        ),
      );

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 120),
      );

      final response = await http.Response.fromStream(
        streamedResponse,
      );

      final dynamic body = jsonDecode(response.body);

      if (response.statusCode != 200) {
        final message = body is Map
            ? body['detail'] ?? 'Identification failed.'
            : 'Identification failed.';

        throw Exception(message);
      }

      if (body is! Map || body['milkfish_count'] is! num) {
        throw Exception('Invalid response received from the server.');
      }

      final count = (body['milkfish_count'] as num).toInt();

final densityData = body['density'];

if (densityData is! Map ||
    densityData['estimated_density'] is! num) {
  throw Exception(
    'Density result missing from server response.',
  );
}

final density =
    (densityData['estimated_density'] as num).toDouble();

      final encodedImage = body['annotated_image'] as String?;

      Uint8List? decodedImage;

      if (encodedImage != null && encodedImage.isNotEmpty) {
        decodedImage = base64Decode(encodedImage);
      }

      if (!mounted) return;

      setState(() {
        milkfishCount = count;
        estimatedDensity = density;
        annotatedImage = decodedImage;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = 'Identification error: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    measurementController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unit = densityMethod == 'volume' ? 'fry/L' : 'fry/m²';

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8F4),
      appBar: AppBar(
        title: const Text('Milkfish Fry Identification'),
        backgroundColor: const Color(0xFF244A40),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'AI-Based Milkfish Fry Counting',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF244A40),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upload an image to detect and count milkfish fry using YOLO11n.',
              ),
              const SizedBox(height: 24),

              OutlinedButton.icon(
                onPressed: isLoading ? null : selectImage,
                icon: const Icon(Icons.upload_file),
                label: const Text('Select Milkfish Image'),
              ),

              const SizedBox(height: 12),

              if (selectedImage != null) ...[
                Text('Selected file: $fileName'),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    selectedImage!,
                    height: 250,
                    fit: BoxFit.contain,
                  ),
                ),
              ],

              const SizedBox(height: 24),

              const Text(
                'Density Estimation Method',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              RadioGroup<String>(
                groupValue: densityMethod,
                onChanged: (String? value) {
                  if (isLoading || value == null) return;

                  setState(() {
                    densityMethod = value;
                    estimatedDensity = null;
                  });
                },
                child: const Column(
                  children: [
                    RadioListTile<String>(
                      value: 'volume',
                      title: Text('Water volume (Liters)'),
                    ),
                    RadioListTile<String>(
                      value: 'area',
                      title: Text('Sampling area (Square meters)'),
                    ),
                  ],
                ),
              ),

              TextField(
                controller: measurementController,
                enabled: !isLoading,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: densityMethod == 'volume'
                      ? 'Sample water volume (L)'
                      : 'Sampling area (m²)',
                  border: const OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 20),

              FilledButton.icon(
                onPressed: isLoading ? null : identifyMilkfish,
                icon: const Icon(Icons.search),
                label: Text(
                  isLoading
                      ? 'Identifying...'
                      : 'Identify and Estimate Density',
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF287C3B),
                  padding: const EdgeInsets.all(16),
                ),
              ),

              if (isLoading) ...[
                const SizedBox(height: 20),
                const Center(
                  child: CircularProgressIndicator(),
                ),
                const Center(
                  child: Text('Analyzing milkfish image...'),
                ),
              ],

              if (errorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ],

              if (milkfishCount != null) ...[
                const SizedBox(height: 28),
                const Divider(),
                const Text(
                  'Identification Results',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                Card(
                  child: ListTile(
                    leading: const Icon(Icons.set_meal),
                    title: const Text('Detected Milkfish Fry'),
                    subtitle: Text('$milkfishCount fry'),
                  ),
                ),

                Card(
                  child: ListTile(
                    leading: const Icon(Icons.analytics),
                    title: const Text('Estimated Density'),
                    subtitle: Text(
                      '${estimatedDensity!.toStringAsFixed(2)} $unit',
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                const Text(
                  'YOLO11n Annotated Image',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                if (annotatedImage != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      annotatedImage!,
                      fit: BoxFit.contain,
                    ),
                  ),

                const SizedBox(height: 12),

                const Text(
                  'Note: Density is an estimate based on the supplied '
                  'sampling measurement. It does not automatically '
                  'represent the density of the entire pond.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
