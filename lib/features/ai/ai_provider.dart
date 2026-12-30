import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/services.dart';

const aiChannel = MethodChannel('ebbinghaus/ai');
const aiMaxChars = 64000;

class AiConfig {
  const AiConfig(this.enabled, this.endpoint, this.model);
  final bool enabled;
  final String endpoint, model;
  static Future<AiConfig> read() async {
    final m = await aiChannel.invokeMapMethod<String, dynamic>('read');
    return AiConfig(
      m?['enabled'] == true,
      m?['endpoint'] ?? '',
      m?['model'] ?? '',
    );
  }

  Uri get uri {
    final u = Uri.parse(endpoint);
    if (u.scheme != 'https' ||
        u.host.isEmpty ||
        u.authority.contains('@') ||
        u.hasFragment ||
        u.hasQuery ||
        model.trim().isEmpty) {
      throw const FormatException();
    }
    return u;
  }
}

abstract interface class AiProvider {
  Future<String> generate(
    AiConfig config,
    String instruction,
    String selection,
  );
}

class CompatibleAi implements AiProvider {
  const CompatibleAi();
  @override
  Future<String> generate(
    AiConfig config,
    String instruction,
    String selection,
  ) async {
    if (!config.enabled ||
        selection.trim().isEmpty ||
        selection.length > aiMaxChars) {
      throw const FormatException();
    }
    final uri = config.uri;
    final token = await aiChannel.invokeMethod<String>('token', {
      'endpoint': config.endpoint,
      'model': config.model,
    });
    if (token == null || token.isEmpty) throw const FormatException();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    Future<String> request() async {
      final req = await client.postUrl(uri);
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      req.add(
        utf8.encode(
          jsonEncode({
            'model': config.model,
            'messages': [
              {'role': 'system', 'content': instruction},
              {'role': 'user', 'content': selection},
            ],
          }),
        ),
      );
      final res = await req.close();
      if (res.statusCode != 200) throw const FormatException();
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in res) {
        if (bytes.length + chunk.length > 1024 * 1024) {
          throw const FormatException();
        }
        bytes.add(chunk);
      }
      final value = jsonDecode(
        utf8.decode(bytes.takeBytes()),
      )['choices'][0]['message']['content'];
      if (value is! String ||
          value.trim().isEmpty ||
          value.length > aiMaxChars) {
        throw const FormatException();
      }
      return value;
    }

    try {
      return await request().timeout(const Duration(seconds: 60));
    } finally {
      client.close(force: true);
    }
  }
}
