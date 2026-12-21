import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:onset/apis/base_api_client.dart';
import 'package:onset/constants.dart';
import 'package:onset/models/community_highlights.dart';
import 'package:onset/models/stream.dart';

/// A GQL error answered for a directory request.
class DirectoryApiException extends ApiException {
  const DirectoryApiException(super.message);

  @override
  String toString() => 'DirectoryApiException: $message';
}

/// How a directory orders its live streams, as Twitch's "Sort by" (named
/// in lib/l10n/enum_labels.dart).
enum StreamSort {
  /// Helix's own order, the only one that pages past the first answer.
  viewersHigh('VIEWER_COUNT'),
  recommended('RELEVANCE'),
  viewersLow('VIEWER_COUNT_ASC'),
  recent('RECENT');

  const StreamSort(this.gql);

  final String gql;
}

/// Live streams of a category or a tag in any order, from anonymous GQL (the
/// public web Client-ID, full documents, no user token).
///
/// Only the first answer is available: cursor paging is integrity-gated for
/// anonymous clients (verified 2026-10-13), so the lists carry no cursor.
class TwitchDirectoryService extends BaseApiClient {
  TwitchDirectoryService(Dio dio, {String? deviceId})
    : _deviceId = deviceId ?? _generateDeviceId(),
      super(dio, '');

  final String _deviceId;

  static String _generateDeviceId() {
    final rng = Random.secure();
    return List.generate(
      32,
      (_) => rng.nextInt(16).toRadixString(16),
    ).join();
  }

  /// The most streams one answer holds (larger `first` values are refused).
  static const categoryPageSize = 100;
  static const tagPageSize = 30;
  static const topPageSize = 30;

  static final _numericId = RegExp(r'^[0-9]{1,20}$');
  static final _login = RegExp(r'^[a-zA-Z0-9_]{1,25}$');

  /// Twitch's tags: letters and digits, at most 25.
  static final tagPattern = RegExp(r'^[\p{L}\p{N}]{1,25}$', unicode: true);

  // Verified anonymously on 2026-10-13.
  static const _streamFields =
      'id title viewersCount createdAt type language freeformTags { name } '
      'broadcaster { id login displayName } game { id name displayName }';

  static const _categoryQuery =
      'query DirectoryStreams(\$id: ID!, \$first: Int, '
      '\$options: GameStreamOptions) { game(id: \$id) { id '
      'streams(first: \$first, options: \$options) { edges { node { '
      '$_streamFields } } } } }';

  static const _tagQuery =
      'query TagStreams(\$first: Int, \$options: StreamOptions) { '
      'streams(first: \$first, options: \$options) { edges { node { '
      '$_streamFields } } } }';

  static const _topQuery =
      'query TopStreams(\$first: Int, \$options: StreamOptions) { '
      'streams(first: \$first, options: \$options) { edges { node { '
      '$_streamFields } } } }';

  /// Live streams across Twitch in [sort] order, in [language].
  /// Root `streams` enforces `1 <= first <= 30`.
  /// Twitch's `RELEVANCE` ranker requires an `X-Device-ID` header (without it,
  /// Twitch silently falls back to `VIEWER_COUNT` order). Also passes
  /// [authToken] and `recommendationsContext` for `RELEVANCE` so Twitch can
  /// personalise results, falling back anonymously if the token is rejected.
  Future<StreamsTwitch> getTopStreams({
    required StreamSort sort,
    String language = '',
    String? authToken,
  }) async {
    final isRecommended = sort == StreamSort.recommended;
    final options = <String, Object>{
      ..._options(sort, language),
      if (isRecommended) 'recommendationsContext': {'platform': 'web'},
    };
    final variables = <String, Object>{
      'first': topPageSize,
      'options': options,
    };
    final deviceId = isRecommended ? _deviceId : null;
    if (authToken != null && authToken.isNotEmpty) {
      try {
        final (:data, :errors) = await _gql(
          'TopStreams',
          _topQuery,
          variables,
          authToken: authToken,
          deviceId: deviceId,
        );
        return _streams(data['streams'], errors, language);
      } catch (_) {
        // Fall back to anonymous GQL if the web token is stale or rejected.
      }
    }
    final (:data, :errors) = await _gql(
      'TopStreams',
      _topQuery,
      variables,
      deviceId: deviceId,
    );
    return _streams(data['streams'], errors, language);
  }

  /// Live streams of the category [gameId] in [sort] order, in [language]
  /// (a Helix code; '' or 'other' is every language).
  Future<StreamsTwitch> getCategoryStreams({
    required String gameId,
    required StreamSort sort,
    String language = '',
  }) async {
    if (!_numericId.hasMatch(gameId)) {
      throw ArgumentError.value(gameId, 'gameId', 'Not a category id');
    }
    final (:data, :errors) = await _gql(
      'DirectoryStreams',
      _categoryQuery,
      {
        'id': gameId,
        'first': categoryPageSize,
        'options': {
          ..._options(sort, language),
          if (sort == StreamSort.recommended)
            'recommendationsContext': {'platform': 'web'},
        },
      },
      deviceId: sort == StreamSort.recommended ? _deviceId : null,
    );
    final game = data['game'];
    if (game is! Map) {
      if (errors.isNotEmpty) throw DirectoryApiException(errors);
      throw const NotFoundException(
        'Category not found',
        null,
        ApiErrorKind.categoryNotFound,
      );
    }
    return _streams(game['streams'], errors, language);
  }

  /// Live streams tagged [tag] in [sort] order, in [language].
  Future<StreamsTwitch> getTagStreams({
    required String tag,
    required StreamSort sort,
    String language = '',
  }) async {
    if (!tagPattern.hasMatch(tag)) {
      throw ArgumentError.value(tag, 'tag', 'Not a Twitch tag');
    }
    final (:data, :errors) = await _gql('TagStreams', _tagQuery, {
      'first': tagPageSize,
      'options': {
        ..._options(sort, language),
        'freeformTags': [tag],
      },
    });
    return _streams(data['streams'], errors, language);
  }

  static Map<String, Object> _options(StreamSort sort, String language) => {
    'sort': sort.gql,
    // GQL knows each ISO 639-1 code; 'other' is ignored there (it is
    // filtered from the answer instead).
    if (RegExp(r'^[a-z]{2}$').hasMatch(language))
      'broadcasterLanguages': [language.toUpperCase()],
  };

  /// A `streams` connection as one page without a cursor. One nulled by an
  /// error, or whose streams all fail to read (Twitch changed something),
  /// throws instead of reading as empty.
  static StreamsTwitch _streams(
    Object? connection,
    String errors,
    String language,
  ) {
    if (connection is! Map) {
      throw DirectoryApiException(
        errors.isNotEmpty ? errors : 'Unreadable streams',
      );
    }
    final edges = chList(connection['edges'], max: categoryPageSize);
    final streams = [
      for (final edge in edges) ?streamFromGql(chMap(edge)?['node']),
    ];
    if (streams.isEmpty && (edges.isNotEmpty || errors.isNotEmpty)) {
      throw DirectoryApiException(
        errors.isNotEmpty ? errors : 'Unreadable streams',
      );
    }
    if (streams.length < edges.length) {
      debugPrint(
        'Directory: ${edges.length - streams.length} unreadable streams '
        'skipped $errors',
      );
    }
    if (language == 'other') {
      streams.retainWhere((stream) => stream.language == 'other');
    }
    return StreamsTwitch(streams, const {});
  }

  /// A GQL `Stream` node as a Helix stream, or null when it is not a live
  /// stream that can be read.
  static StreamTwitch? streamFromGql(Object? node) {
    final map = chMap(node);
    if (map == null || map['type'] != 'live') return null;
    final broadcaster = chMap(map['broadcaster']);
    final userId = broadcaster?['id'];
    final login = broadcaster?['login'];
    final startedAt = chDate(map['createdAt']);
    if (userId is! String ||
        !_numericId.hasMatch(userId) ||
        login is! String ||
        !_login.hasMatch(login) ||
        startedAt == null) {
      return null;
    }
    final game = chMap(map['game']);
    final gameId = game?['id'];
    final language = chString(map['language'], max: 5)?.toLowerCase() ?? '';
    return StreamTwitch(
      userId,
      login,
      chString(broadcaster!['displayName'], max: 64) ?? login,
      gameId is String && _numericId.hasMatch(gameId) ? gameId : '',
      chString(game?['displayName'], max: 100) ??
          chString(game?['name'], max: 100) ??
          '',
      chString(map['title'], max: 300) ?? '',
      (chInt(map['viewersCount']) ?? 0).clamp(0, 1 << 31),
      startedAt.toIso8601String(),
      // Helix's template, built from the login rather than trusted.
      'https://static-cdn.jtvnw.net/previews-ttv/live_user_'
      '${login.toLowerCase()}-{width}x{height}.jpg',
      tags: [
        for (final tag in chList(map['freeformTags'], max: 10))
          ?chString(chMap(tag)?['name'], max: 25),
      ],
      language: RegExp(r'^([a-z]{2}|other)$').hasMatch(language)
          ? language
          : '',
    );
  }

  static const _suggestionsQuery =
      'query SearchSuggestions(\$queryFragment: String!, \$requestID: ID!) { '
      'searchSuggestions(queryFragment: \$queryFragment, requestID: '
      '\$requestID, withOfflineChannelContent: true) { edges { node { id '
      'text content { __typename ... on SearchSuggestionChannel { id user { '
      'id login displayName } } ... on SearchSuggestionCategory { id game { '
      'id name displayName } } } } } } }';

  static const maxSuggestions = 6;

  Future<List<SearchSuggestion>> searchSuggestions(String fragment) async {
    final query = fragment.trim();
    if (query.isEmpty) return const [];
    final (
      :data,
      :errors,
    ) = await _gql('SearchSuggestions', _suggestionsQuery, {
      'queryFragment': query.length > 100 ? query.substring(0, 100) : query,
      'requestID': 'onset-${query.hashCode.toUnsigned(32)}',
    });
    final root = chMap(data['searchSuggestions']);
    if (root == null) {
      throw DirectoryApiException(
        errors.isNotEmpty ? errors : 'No search suggestions',
      );
    }
    return [
      for (final edge in chList(root['edges'], max: maxSuggestions))
        ?SearchSuggestion.fromGql(chMap(edge)?['node']),
    ];
  }

  /// The answer's data, and its error messages ('' when none).
  Future<({Map<dynamic, dynamic> data, String errors})> _gql(
    String operationName,
    String query,
    Map<String, Object> variables, {
    String? authToken,
    String? deviceId,
  }) async {
    final Object? body = await post<dynamic>(
      kTwitchGqlUrl,
      headers: {
        'Client-ID': kTwitchWebClientId,
        if (deviceId != null && deviceId.isNotEmpty) 'X-Device-ID': deviceId,
        if (authToken != null && authToken.isNotEmpty)
          'Authorization': 'OAuth $authToken',
      },
      data: {
        'operationName': operationName,
        'query': query,
        'variables': variables,
      },
    );
    final data = body is Map ? body['data'] : null;
    final rawErrors = body is Map ? body['errors'] : null;
    // Shown to the viewer: a few, short.
    final errors = [
      for (final error in chList(rawErrors, max: 3))
        ?chString(chMap(error)?['message'], max: 200),
    ].join('; ');
    if (data is! Map) {
      throw DirectoryApiException(
        errors.isNotEmpty ? errors : 'Malformed GQL response',
      );
    }
    return (data: data, errors: errors);
  }
}

enum SearchSuggestionKind { channel, category, text }

@immutable
class SearchSuggestion {
  const SearchSuggestion({
    required this.text,
    this.kind = SearchSuggestionKind.text,
    this.login,
  });

  final String text;
  final SearchSuggestionKind kind;
  final String? login;

  static final _login = RegExp(r'^[a-zA-Z0-9_]{1,25}$');

  static SearchSuggestion? fromGql(Object? node) {
    final map = chMap(node);
    final text = chString(map?['text'], max: 100)?.trim();
    if (map == null || text == null || text.isEmpty) return null;
    final content = chMap(map['content']);
    final user = chMap(content?['user']);
    final login = user?['login'];
    if (content?['__typename'] == 'SearchSuggestionChannel' &&
        login is String &&
        _login.hasMatch(login)) {
      return SearchSuggestion(
        text: chString(user!['displayName'], max: 64) ?? login,
        kind: SearchSuggestionKind.channel,
        login: login.toLowerCase(),
      );
    }
    if (content?['__typename'] == 'SearchSuggestionCategory') {
      final game = chMap(content!['game']);
      return SearchSuggestion(
        text:
            chString(game?['displayName'], max: 100) ??
            chString(game?['name'], max: 100) ??
            text,
        kind: SearchSuggestionKind.category,
      );
    }
    return SearchSuggestion(text: text);
  }

  @override
  bool operator ==(Object other) =>
      other is SearchSuggestion &&
      other.text.toLowerCase() == text.toLowerCase() &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(text.toLowerCase(), kind);
}
