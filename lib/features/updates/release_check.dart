import 'dart:convert';
import 'dart:io';

import 'package:pub_semver/pub_semver.dart';

const officialRepository = String.fromEnvironment(
  'OFFICIAL_GITHUB_REPOSITORY',
  defaultValue: 'caikuicankui/ebbinghaus-notes',
);
bool validRepository(String name) =>
    name == officialRepository &&
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9-]*/[a-zA-Z0-9][a-zA-Z0-9._-]*$')
        .hasMatch(name);

Version _version(String text) {
  if (text.length > 96 ||
      !RegExp(r'^v?[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9a-zA-Z.-]+)?(?:\+[0-9]+)?$')
          .hasMatch(text)) {
    throw const FormatException();
  }
  return Version.parse(text.replaceFirst(RegExp('^v'), '').split('+').first);
}

class PublishedRelease {
  const PublishedRelease(this.tag, this.notes, this.apks, this.newer);
  final String tag, notes;
  final List<Uri> apks;
  final bool newer;
}

PublishedRelease parseRelease(
  String repo,
  String installed,
  Map<String, dynamic> json,
) {
  if (!validRepository(repo) ||
      json['draft'] != false ||
      json['tag_name'] is! String ||
      json['assets'] is! List) {
    throw const FormatException();
  }
  final tag = json['tag_name'] as String;
  final remote = _version(tag);
  final local = _version(installed);
  if (json['prerelease'] != remote.isPreRelease ||
      (remote.isPreRelease && !local.isPreRelease)) {
    throw const FormatException();
  }
  final links = <Uri>[];
  for (final asset in json['assets'] as List) {
    if (asset is! Map) continue;
    final name = asset['name'];
    if (name is! String ||
        !RegExp(r'^[a-zA-Z0-9_-][a-zA-Z0-9._+-]*\.apk$').hasMatch(name)) {
      continue;
    }
    final url = Uri.https('github.com', '/$repo/releases/download/$tag/$name');
    if (asset['browser_download_url'] == url.toString() &&
        asset['state'] == 'uploaded') {
      links.add(url);
    }
  }
  return PublishedRelease(
    tag,
    json['body'] is String ? json['body'] : '',
    links,
    remote > local,
  );
}

// 正式版只收正式更新。测试版也能升级到同版本的正式版，按版本号而非发布时间排序。
PublishedRelease? selectRelease(
  String repo,
  String installed,
  List<dynamic> releases,
) {
  if (!validRepository(repo)) throw const FormatException();
  _version(installed);
  PublishedRelease? best;
  for (final item in releases.whereType<Map<String, dynamic>>()) {
    try {
      final candidate = parseRelease(repo, installed, item);
      if (best == null || _version(candidate.tag) > _version(best.tag)) {
        best = candidate;
      }
    } on FormatException {
      continue;
    }
  }
  return best;
}

Future<PublishedRelease?> fetchRelease(String repo, String installed) async {
  if (!validRepository(repo)) throw const FormatException();
  final preview = _version(installed).isPreRelease;
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  Future<PublishedRelease?> request() async {
    final req = await client.getUrl(
      Uri.https(
        'api.github.com',
        '/repos/$repo/releases${preview ? '' : '/latest'}',
      ),
    );
    req.followRedirects = false;
    req.headers.set(HttpHeaders.userAgentHeader, 'Ebbinghaus-Notes');
    req.headers.set('Accept', 'application/vnd.github+json');
    final response = await req.close();
    if (!preview && response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw const HttpException('release request failed');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 1048576) throw const FormatException();
      bytes.addAll(chunk);
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (preview) return selectRelease(repo, installed, data as List);
    return parseRelease(repo, installed, data as Map<String, dynamic>);
  }

  try {
    return await request().timeout(const Duration(seconds: 15));
  } finally {
    client.close(force: true);
  }
}
