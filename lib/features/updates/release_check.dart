import 'dart:convert';
import 'dart:io';

const officialRepository = String.fromEnvironment('OFFICIAL_GITHUB_REPOSITORY');
bool validRepository(String name) =>
    RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9-]*/[a-zA-Z0-9][a-zA-Z0-9._-]*$')
        .hasMatch(name);

List<int> _version(String text) {
  final match = RegExp(
    r'^v?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(?:\+[0-9]+)?$',
  ).firstMatch(text);
  if (match == null) throw const FormatException();
  return [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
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
      json['prerelease'] != false) {
    throw const FormatException();
  }
  final tag = json['tag_name'] as String;
  final remote = _version(tag);
  final local = _version(installed);
  var compare = 0;
  for (var i = 0; i < 3 && compare == 0; i++) {
    compare = remote[i].compareTo(local[i]);
  }
  final links = <Uri>[];
  for (final asset in json['assets'] as List) {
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
    json['body'] as String? ?? '',
    links,
    compare > 0,
  );
}

Future<PublishedRelease?> fetchRelease(String repo, String installed) async {
  if (!validRepository(repo)) throw const FormatException();
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  Future<PublishedRelease?> request() async {
    final req = await client.getUrl(
      Uri.https('api.github.com', '/repos/$repo/releases/latest'),
    );
    req.followRedirects = false;
    req.headers.set('Accept', 'application/vnd.github+json');
    final response = await req.close();
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw const HttpException('release request failed');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 1048576) throw const FormatException();
      bytes.addAll(chunk);
    }
    return parseRelease(
      repo,
      installed,
      jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
    );
  }

  try {
    return await request().timeout(const Duration(seconds: 15));
  } finally {
    client.close(force: true);
  }
}
