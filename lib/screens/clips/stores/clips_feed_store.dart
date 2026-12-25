import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mobx/mobx.dart';
import 'package:onset/apis/twitch_clip_service.dart';
import 'package:onset/apis/twitch_directory_service.dart';
import 'package:onset/apis/twitch_followed_categories_service.dart';
import 'package:onset/models/clip.dart';

part 'clips_feed_store.g.dart';

class ClipsFeedStore = ClipsFeedStoreBase with _$ClipsFeedStore;

enum _ClipSourceKind { recommendedChannel, followedCategory, topClips }

class _ScoredClip {
  const _ScoredClip({
    required this.clip,
    required this.score,
    required this.broadcasterKey,
  });

  final Clip clip;
  final double score;
  final String broadcasterKey;
}

/// The clips of the vertical clips feed: personalized/recommended clips
/// blended from recommended live channels, followed categories, and Twitch's
/// top clips, paging seamlessly up to [maxClips].
abstract class ClipsFeedStoreBase with Store {
  ClipsFeedStoreBase({
    required this.clipService,
    this.directoryService,
    this.followedCategoriesService,
    this.authTokenProvider,
    this.language = '',
    this.maxClips = 200,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  /// How long the feed may stay left before it starts over with fresh
  /// clips when it is opened again (Twitch's top clips move, and an ended
  /// feed would otherwise stay ended). Watching it never ages it.
  static const staleAfter = Duration(minutes: 10);

  /// Limits for parallel recommendation fan-out on initial load.
  static const _maxRecommendedChannels = 6;
  static const _maxFollowedCategories = 3;
  static const _clipsPerSource = 6;
  static const _maxInitialPerBroadcaster = 3;

  /// When the feed was last left (null: loaded since, or on screen).
  DateTime? _leftAt;

  /// The feed was left (its page let go): staleness counts from now.
  void left() => _leftAt = _now();

  /// Whether the feed was left more than [staleAfter] ago.
  bool get stale {
    final leftAt = _leftAt;
    return leftAt != null && _now().difference(leftAt) >= staleAfter;
  }

  final TwitchClipService clipService;
  final TwitchDirectoryService? directoryService;
  final TwitchFollowedCategoriesService? followedCategoriesService;
  final String? Function()? authTokenProvider;

  /// The browse language ('' for all), like the top streams.
  final String language;

  /// Where the feed ends, so memory stays bounded.
  final int maxClips;

  String? _cursor;

  /// The clip the viewer is on (the end page is one past the last clip):
  /// the feed opens there again when it is made again on this list.
  int position = 0;

  @readonly
  var _clips = ObservableList<Clip>();

  @readonly
  var _loading = false;

  @readonly
  var _loadingMore = false;

  @readonly
  var _hasMore = false;

  var _emptyPages = 0;

  static const maxEmptyPages = 3;

  /// What failed when the first page could not be had (null when it
  /// could); the screen says it could not load.
  @readonly
  Object? _error;

  /// The feed ended because a page could not be had (it can be tried
  /// again), not because there are no more clips.
  @readonly
  var _endedOnError = false;

  /// Lets the list go (a stale one): the feed starts over, empty, at the
  /// first clip.
  @action
  void clear() {
    _clips = ObservableList<Clip>();
    position = 0;
    _cursor = null;
    _hasMore = false;
    _emptyPages = 0;
    _endedOnError = false;
    _leftAt = null;
  }

  /// Loads the first page (again, after a failure).
  @action
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    try {
      final topClipsFuture = clipService.getTopClips(language: language);
      final useRecommended =
          directoryService != null || followedCategoriesService != null;

      if (!useRecommended) {
        final page = await topClipsFuture;
        runInAction(() {
          _clips = ObservableList<Clip>();
          position = 0;
          _endedOnError = false;
          _leftAt = null;
          _cursor = null;
          _emptyPages = 0;
          _add(page);
        });
        return;
      }

      final recommendedFuture = _fetchRecommendedCandidates();
      final topPage = await topClipsFuture;
      final candidates = await recommendedFuture;

      final ordered = _rankRecommendedClips(
        candidates: candidates,
        topClips: topPage.items,
        now: _now(),
      );
      final mergedPage = ClipFeedPage(items: ordered, cursor: topPage.cursor);

      runInAction(() {
        _clips = ObservableList<Clip>();
        position = 0;
        _endedOnError = false;
        _leftAt = null;
        _cursor = null;
        _emptyPages = 0;
        _add(mergedPage);
      });
    } catch (e) {
      debugPrint('Clips feed failed: ${e.runtimeType}');
      runInAction(() => _error = e);
    } finally {
      runInAction(() => _loading = false);
    }
  }

  Future<List<({Clip clip, _ClipSourceKind kind, int sourceRank, int itemRank})>>
  _fetchRecommendedCandidates() async {
    final token = authTokenProvider?.call() ?? '';
    final results =
        <({Clip clip, _ClipSourceKind kind, int sourceRank, int itemRank})>[];

    final futures = <Future<void>>[];

    final directory = directoryService;
    if (directory != null) {
      futures.add(() async {
        try {
          final streams = await directory.getTopStreams(
            sort: StreamSort.recommended,
            language: language,
            authToken: token.isNotEmpty ? token : null,
          );
          final logins = <String>[];
          final seen = <String>{};
          for (final stream in streams.data) {
            final login = stream.userLogin.trim().toLowerCase();
            if (login.isNotEmpty && seen.add(login)) {
              logins.add(login);
              if (logins.length >= _maxRecommendedChannels) break;
            }
          }
          await Future.wait([
            for (var i = 0; i < logins.length; i++)
              () async {
                try {
                  final page = await clipService.getChannelClips(
                    login: logins[i],
                    period: ClipPeriod.lastWeek,
                    sort: ClipSort.trending,
                  );
                  final limit = math.min(page.items.length, _clipsPerSource);
                  for (var j = 0; j < limit; j++) {
                    results.add((
                      clip: page.items[j],
                      kind: _ClipSourceKind.recommendedChannel,
                      sourceRank: i,
                      itemRank: j,
                    ));
                  }
                } catch (_) {
                  // Ignore single-channel failures so the feed still loads.
                }
              }(),
          ]);
        } catch (_) {
          // Fall back cleanly to remaining sources.
        }
      }());
    }

    final categoriesService = followedCategoriesService;
    if (categoriesService != null && token.isNotEmpty) {
      futures.add(() async {
        try {
          final categories = await categoriesService.getFollowedCategories(
            authToken: token,
          );
          if (categories == null || categories.isEmpty) return;
          final picked = categories.take(_maxFollowedCategories).toList();
          await Future.wait([
            for (var i = 0; i < picked.length; i++)
              () async {
                try {
                  final page = await clipService.getCategoryClips(
                    gameId: picked[i].id,
                    period: ClipPeriod.lastWeek,
                    sort: ClipSort.trending,
                  );
                  final limit = math.min(page.items.length, _clipsPerSource);
                  for (var j = 0; j < limit; j++) {
                    results.add((
                      clip: page.items[j],
                      kind: _ClipSourceKind.followedCategory,
                      sourceRank: i,
                      itemRank: j,
                    ));
                  }
                } catch (_) {
                  // Ignore single-category failures.
                }
              }(),
          ]);
        } catch (_) {
          // Fall back cleanly to remaining sources.
        }
      }());
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
    return results;
  }

  List<Clip> _rankRecommendedClips({
    required List<
      ({Clip clip, _ClipSourceKind kind, int sourceRank, int itemRank})
    >
    candidates,
    required List<Clip> topClips,
    required DateTime now,
  }) {
    if (candidates.isEmpty) return topClips;

    final bestBySlug = <String, _ScoredClip>{};

    void consider(
      Clip clip,
      _ClipSourceKind kind,
      int sourceRank,
      int itemRank,
    ) {
      final score = _scoreClip(
        clip: clip,
        kind: kind,
        sourceRank: sourceRank,
        itemRank: itemRank,
        now: now,
      );
      final existing = bestBySlug[clip.slug];
      if (existing == null || score > existing.score) {
        final key = clip.broadcasterId.isNotEmpty
            ? clip.broadcasterId
            : clip.broadcasterLogin.toLowerCase();
        bestBySlug[clip.slug] = _ScoredClip(
          clip: clip,
          score: score,
          broadcasterKey: key,
        );
      }
    }

    for (final entry in candidates) {
      consider(entry.clip, entry.kind, entry.sourceRank, entry.itemRank);
    }
    for (var i = 0; i < topClips.length; i++) {
      consider(topClips[i], _ClipSourceKind.topClips, 0, i);
    }

    final sorted = bestBySlug.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    // Diversify so the same broadcaster does not dominate back-to-back slots.
    final primary = <_ScoredClip>[];
    final overflow = <_ScoredClip>[];
    final counts = <String, int>{};
    final pool = List<_ScoredClip>.from(sorted);

    String? lastBroadcaster;
    while (pool.isNotEmpty) {
      var pickIndex = -1;
      for (var i = 0; i < pool.length; i++) {
        final item = pool[i];
        final count = counts[item.broadcasterKey] ?? 0;
        if (count >= _maxInitialPerBroadcaster) continue;
        if (item.broadcasterKey != lastBroadcaster) {
          pickIndex = i;
          break;
        }
      }
      if (pickIndex == -1) {
        // Pick the highest-scoring item still under the per-broadcaster cap.
        for (var i = 0; i < pool.length; i++) {
          final item = pool[i];
          if ((counts[item.broadcasterKey] ?? 0) < _maxInitialPerBroadcaster) {
            pickIndex = i;
            break;
          }
        }
      }
      if (pickIndex == -1) {
        overflow.addAll(pool);
        break;
      }
      final chosen = pool.removeAt(pickIndex);
      primary.add(chosen);
      counts[chosen.broadcasterKey] = (counts[chosen.broadcasterKey] ?? 0) + 1;
      lastBroadcaster = chosen.broadcasterKey;
    }

    return [
      for (final item in primary) item.clip,
      for (final item in overflow) item.clip,
    ];
  }

  double _scoreClip({
    required Clip clip,
    required _ClipSourceKind kind,
    required int sourceRank,
    required int itemRank,
    required DateTime now,
  }) {
    final sourceWeight = switch (kind) {
      _ClipSourceKind.recommendedChannel =>
        math.max(1.8, 4.0 - 0.35 * sourceRank) +
            math.max(0.0, 1.2 - 0.18 * itemRank),
      _ClipSourceKind.followedCategory =>
        math.max(1.8, 3.2 - 0.30 * sourceRank) +
            math.max(0.0, 1.0 - 0.15 * itemRank),
      _ClipSourceKind.topClips =>
        1.6 + math.max(0.0, 1.0 - 0.05 * itemRank),
    };
    final ageHours = math.max(
      0,
      now.toUtc().difference(clip.createdAt.toUtc()).inHours,
    );
    final recency = 2.0 / (1.0 + ageHours / 48.0);
    final engagement = 0.35 * math.log(clip.viewCount + 1);
    final featured = clip.isFeatured ? 0.5 : 0.0;
    return sourceWeight + recency + engagement + featured;
  }

  /// The next page, once; a failure ends the feed ([endedOnError]: its
  /// end offers to try again; Twitch may refuse a page to an anonymous
  /// client).
  @action
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (!_hasMore || cursor == null || _loading || _loadingMore) return;
    _loadingMore = true;
    var again = false;
    try {
      final page = await clipService.getTopClips(
        cursor: cursor,
        language: language,
      );
      runInAction(() => again = !_add(page) && _hasMore);
    } catch (e) {
      debugPrint('Clips feed paging failed: ${e.runtimeType}');
      runInAction(() {
        _hasMore = false;
        _endedOnError = true;
      });
    } finally {
      runInAction(() => _loadingMore = false);
    }
    if (again) await loadMore();
  }

  /// "Try again" at the end of a feed a failed page ended: that page again.
  @action
  Future<void> retryMore() async {
    if (!_endedOnError || _cursor == null) return;
    _endedOnError = false;
    _hasMore = true;
    await loadMore();
  }

  bool _add(ClipFeedPage page) {
    final known = {for (final clip in _clips) clip.slug};
    final before = _clips.length;
    for (final clip in page.items) {
      if (_clips.length >= maxClips) break;
      if (known.add(clip.slug)) _clips.add(clip);
    }
    final added = _clips.length > before;
    _emptyPages = added ? 0 : _emptyPages + 1;
    final previous = _cursor;
    _cursor = page.cursor;
    _hasMore =
        page.hasMore &&
        _emptyPages < maxEmptyPages &&
        page.cursor != previous &&
        _clips.length < maxClips;
    return added;
  }
}
