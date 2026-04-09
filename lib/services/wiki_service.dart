import 'dart:convert';

import 'package:http/http.dart' as http;

class WikiService {
  WikiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const Map<String, String> _emojiTopicMap = {
    '🧲': 'Magnetic field',
    '🫀': 'Human heart',
    '⚛️': 'Atom',
    '🧪': 'Chemical bond',
    '🧬': 'DNA',
    '🌍': 'Earth',
    '☀️': 'Sun',
  };

  Future<String> fetchSummary(String topicName) async {
    final resolvedTopic = _normalizeTopicQuery(topicName);
    if (resolvedTopic.isEmpty) {
      return 'No topic selected.';
    }

    final summaryByRest = await _fetchRestSummary(resolvedTopic);
    if (summaryByRest != null && summaryByRest.isNotEmpty) {
      return _formatSummary(resolvedTopic, summaryByRest);
    }

    final summaryByQuery = await _fetchQuerySummary(resolvedTopic);
    if (summaryByQuery != null && summaryByQuery.isNotEmpty) {
      return _formatSummary(resolvedTopic, summaryByQuery);
    }

    return 'No Wikipedia summary found for this topic.';
  }

  String _normalizeTopicQuery(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    final exactMatch = _emojiTopicMap[trimmed];
    if (exactMatch != null) {
      return exactMatch;
    }

    for (final entry in _emojiTopicMap.entries) {
      if (trimmed.contains(entry.key)) {
        return entry.value;
      }
    }

    return trimmed;
  }

  Future<String?> _fetchRestSummary(String topicName) async {
    try {
      final pageTitle = topicName.replaceAll(' ', '_');
      final response = await _client.get(
        Uri.https('en.wikipedia.org', '/api/rest_v1/page/summary/$pageTitle'),
      );

      if (response.statusCode != 200) {
        return null;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final extract = (data['extract'] as String?)?.trim();
      if (extract != null && extract.isNotEmpty) {
        return extract;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _fetchQuerySummary(String topicName) async {
    try {
      final response = await _client.get(
        Uri.https(
          'en.wikipedia.org',
          '/w/api.php',
          {
            'action': 'query',
            'format': 'json',
            'prop': 'extracts',
            'exintro': 'true',
            'explaintext': 'true',
            'titles': topicName,
            'origin': '*',
          },
        ),
      );

      if (response.statusCode != 200) {
        return null;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final pages = (data['query'] as Map<String, dynamic>?)?['pages'];

      if (pages is Map<String, dynamic> && pages.isNotEmpty) {
        final firstPage = pages.values.first;
        if (firstPage is Map<String, dynamic>) {
          final extract = firstPage['extract'] as String?;
          if (extract != null && extract.trim().isNotEmpty) {
            return extract.trim();
          }
        }
      }

      return null;
    } catch (_) {
      return null;
    }
  }

  String _formatSummary(String topicName, String raw) {
    final normalized = raw.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty) {
      return 'No Wikipedia summary found for this topic.';
    }

    final sentenceParts = normalized
        .split(RegExp(r'(?<=[.!?])\s+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();

    final overview = sentenceParts.take(2).join(' ').trim();
    final highlights = sentenceParts.skip(2).take(3).toList();

    final buffer = StringBuffer();
    buffer.writeln('Overview');
    buffer.writeln(overview.isEmpty ? normalized : overview);

    if (highlights.isNotEmpty) {
      buffer.writeln('\nHighlights');
      for (final item in highlights) {
        buffer.writeln('• ${item.trim()}');
      }
    }

    buffer.writeln('\nSource: Wikipedia (${topicName.replaceAll(' ', '_')})');
    return buffer.toString().trim();
  }
}
