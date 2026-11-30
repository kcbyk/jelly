import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Input for the screenshot → jelly transformation.
@immutable
class AiJellyRequest {
  const AiJellyRequest({
    required this.screenshot,
    required this.color1,
    required this.color2,
  });

  final Uint8List screenshot;

  /// Human/hex colour labels inserted into the prompt, e.g. `#8B5CF6`.
  final String color1;
  final String color2;

  String get prompt => AiJellyService.buildPrompt(color1, color2);
}

@immutable
class AiJellyResult {
  const AiJellyResult({
    required this.prompt,
    required this.isDemo,
    this.imageBytes,
    this.message,
  });

  final String prompt;
  final bool isDemo;

  /// Generated transparent PNG (null in demo mode).
  final Uint8List? imageBytes;
  final String? message;
}

class AiJellyException implements Exception {
  const AiJellyException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Pluggable image-to-image backend.
abstract interface class AiJellyService {
  /// True when a real endpoint + key are configured.
  bool get isConfigured;

  Future<AiJellyResult> transform(AiJellyRequest request);

  /// The exact prompt template required by the product spec.
  static String buildPrompt(String color1, String color2) =>
      'Transform the screenshot into a premium Korean-inspired 3D jelly music player. '
      'Preserve all original text, album artwork, timestamps, progress, and icons exactly. '
      'Create an organic, asymmetrical, glossy translucent jelly blob with a seamless '
      'two-color gradient from $color1 to $color2. Add 3-4 matching floating jelly droplets, '
      'realistic refraction, soft reflections, and liquid depth. Sharp readable UI. '
      'High-resolution 4:3 PNG, genuine transparent RGBA background PNG, centered, uncropped, '
      'no shadows or decorations.';

  /// Picks the HTTP backend when configured via `--dart-define`, else demo.
  ///
  /// ```
  /// flutter run --dart-define=JELLY_AI_ENDPOINT=https://api.example.com/v1/edit \
  ///             --dart-define=JELLY_AI_KEY=sk-...
  /// ```
  factory AiJellyService.fromEnvironment() {
    const endpoint = String.fromEnvironment('JELLY_AI_ENDPOINT');
    const key = String.fromEnvironment('JELLY_AI_KEY');
    if (endpoint.isNotEmpty && key.isNotEmpty) {
      return HttpAiJellyService(endpoint: Uri.parse(endpoint), apiKey: key);
    }
    return const MockAiJellyService();
  }
}

/// Generic multipart image-edit endpoint.
///
/// Request: `POST endpoint` multipart with fields `prompt`, `size=1600x1200`,
/// `background=transparent`, `output_format=png` and file `image`.
/// Response: either raw `image/png` bytes or JSON containing
/// `data[0].b64_json`, `b64_json`, `image_base64` or `image` (base64).
class HttpAiJellyService implements AiJellyService {
  HttpAiJellyService({required this.endpoint, required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  final Uri endpoint;
  final String apiKey;
  final http.Client _client;

  @override
  bool get isConfigured => true;

  @override
  Future<AiJellyResult> transform(AiJellyRequest request) async {
    final req = http.MultipartRequest('POST', endpoint)
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..fields['prompt'] = request.prompt
      ..fields['size'] = '1600x1200'
      ..fields['background'] = 'transparent'
      ..fields['output_format'] = 'png'
      ..files.add(http.MultipartFile.fromBytes(
        'image',
        request.screenshot,
        filename: 'screenshot.png',
      ));

    final streamed = await _client.send(req).timeout(const Duration(seconds: 120));
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AiJellyException('AI servisi hata döndürdü (${res.statusCode}).');
    }

    final type = res.headers['content-type'] ?? '';
    if (type.startsWith('image/')) {
      return AiJellyResult(prompt: request.prompt, isDemo: false, imageBytes: res.bodyBytes);
    }

    final json = jsonDecode(utf8.decode(res.bodyBytes));
    final b64 = _extractBase64(json);
    if (b64 == null) throw const AiJellyException('Yanıtta görsel bulunamadı.');
    return AiJellyResult(
      prompt: request.prompt,
      isDemo: false,
      imageBytes: base64Decode(b64),
    );
  }

  String? _extractBase64(Object? json) {
    if (json is Map<String, dynamic>) {
      final data = json['data'];
      if (data is List && data.isNotEmpty && data.first is Map) {
        final v = (data.first as Map)['b64_json'];
        if (v is String) return v;
      }
      for (final k in const ['b64_json', 'image_base64', 'image']) {
        final v = json[k];
        if (v is String) return v;
      }
    }
    return null;
  }
}

/// Offline demo backend: returns the prompt and lets the UI render a local
/// shader-based jelly preview around the screenshot.
class MockAiJellyService implements AiJellyService {
  const MockAiJellyService();

  @override
  bool get isConfigured => false;

  @override
  Future<AiJellyResult> transform(AiJellyRequest request) async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    return AiJellyResult(
      prompt: request.prompt,
      isDemo: true,
      message: 'Demo modu: API anahtarı tanımlı değil. Yerel jöle önizlemesi gösteriliyor.',
    );
  }
}
