import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';
import 'isar_models.dart';

class IsarService {
  static final IsarService _instance = IsarService._internal();
  factory IsarService() => _instance;
  IsarService._internal();

  Isar? _isar;
  final ApiService _apiService = ApiService();
  final BehaviorSubject<IsarUser?> _authStateController =
      BehaviorSubject<IsarUser?>();

  Stream<IsarUser?> get authStateChanges => _authStateController.stream;
  IsarUser? get currentUser => _authStateController.valueOrNull;

  Future<Isar> get isar async {
    if (_isar != null && _isar!.isOpen) return _isar!;
    _isar = await _initIsar();
    return _isar!;
  }

  Future<Isar> _initIsar() async {
    final dir = await getApplicationDocumentsDirectory();
    final db = await Isar.open(
      [IsarUserSchema, IsarMediaSchema, IsarUserMediaSchema],
      directory: dir.path,
      name: 'movie_hub_db',
    );
    await _initAuthSession(db);
    return db;
  }

  Future<void> _initAuthSession(Isar db) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeUid = prefs.getString('active_user_uid');
      if (activeUid != null) {
        final user = await db.isarUsers
            .filter()
            .uidEqualTo(activeUid)
            .findFirst();
        if (user != null) {
          _authStateController.add(user);
          return;
        }
      }
    } catch (e) {
      debugPrint('Auth Session Init Error: $e');
    }
    _authStateController.add(null);
  }

  Future<IsarUser> signUp({
    required String email,
    required String password,
    required String name,
    required String mobile,
  }) async {
    final db = await isar;
    final uid = DateTime.now().millisecondsSinceEpoch.toString();
    final user = IsarUser()
      ..uid = uid
      ..email = email
      ..name = name
      ..mobile = mobile
      ..language = 'en'
      ..createdAt = DateTime.now()
      ..lastLogin = DateTime.now();

    await db.writeTxn(() async {
      await db.isarUsers.put(user);
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_user_uid', uid);
    await saveUserData(user.toMap(), uid);
    _authStateController.add(user);
    return user;
  }

  Future<IsarUser> signIn({
    required String email,
    required String password,
  }) async {
    final db = await isar;
    var user = await db.isarUsers.filter().emailEqualTo(email).findFirst();

    if (user == null) {
      final uid = DateTime.now().millisecondsSinceEpoch.toString();
      user = IsarUser()
        ..uid = uid
        ..email = email
        ..name = email.split('@').first
        ..mobile = 'N/A'
        ..language = 'en'
        ..createdAt = DateTime.now()
        ..lastLogin = DateTime.now();

      await db.writeTxn(() async {
        await db.isarUsers.put(user!);
      });
    } else {
      user.lastLogin = DateTime.now();
      await db.writeTxn(() async {
        await db.isarUsers.put(user!);
      });
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_user_uid', user.uid);
    await saveUserData(user.toMap(), user.uid);
    _authStateController.add(user);
    return user;
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('active_user_uid');
    await prefs.remove('user_data');
    _authStateController.add(null);
  }

  // User Profile Methods
  Future<void> saveUserData(Map<String, dynamic> data, String uid) async {
    final db = await isar;
    final existing = await db.isarUsers.filter().uidEqualTo(uid).findFirst();
    final user = existing ?? IsarUser();
    user.uid = uid;
    user.name = data['name'] ?? user.name;
    user.email = data['email'] ?? user.email;
    user.mobile = data['mobile'] ?? user.mobile;
    user.language = data['language'] ?? user.language;
    user.lastLogin = DateTime.now();

    await db.writeTxn(() async {
      await db.isarUsers.put(user);
    });

    if (currentUser?.uid == uid) {
      _authStateController.add(user);
    }
  }

  Future<Map<String, dynamic>?> getUserData(String uid) async {
    final db = await isar;
    final user = await db.isarUsers.filter().uidEqualTo(uid).findFirst();
    return user?.toMap();
  }

  // Watchlist & Favorites Methods
  Future<void> toggleWatchlist({
    required String userId,
    required int id,
    required String type,
    required Map<String, dynamic> details,
  }) async {
    final db = await isar;
    final existing = await db.isarUserMedias
        .filter()
        .userIdEqualTo(userId)
        .mediaIdEqualTo(id)
        .listTypeEqualTo('watchlist')
        .findFirst();

    await db.writeTxn(() async {
      if (existing != null) {
        await db.isarUserMedias.delete(existing.id);
      } else {
        final item = IsarUserMedia()
          ..userId = userId
          ..mediaId = id
          ..type = type
          ..listType = 'watchlist'
          ..detailsJson = json.encode(details)
          ..addedAt = DateTime.now();
        await db.isarUserMedias.put(item);
      }
    });
  }

  Future<void> toggleFavorite({
    required String userId,
    required int id,
    required String type,
    required Map<String, dynamic> details,
  }) async {
    final db = await isar;
    final existing = await db.isarUserMedias
        .filter()
        .userIdEqualTo(userId)
        .mediaIdEqualTo(id)
        .listTypeEqualTo('favorite')
        .findFirst();

    await db.writeTxn(() async {
      if (existing != null) {
        await db.isarUserMedias.delete(existing.id);
      } else {
        final item = IsarUserMedia()
          ..userId = userId
          ..mediaId = id
          ..type = type
          ..listType = 'favorite'
          ..detailsJson = json.encode(details)
          ..addedAt = DateTime.now();
        await db.isarUserMedias.put(item);
      }
    });
  }

  Stream<bool> isFavorited(String userId, int id) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('favorite')
          .watch(fireImmediately: true)
          .map((list) => list.isNotEmpty)
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('favorite')
          .watch(fireImmediately: true)
          .map((list) => list.isNotEmpty);
    }).asBroadcastStream();
  }

  Stream<bool> isWatchlisted(String userId, int id) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('watchlist')
          .watch(fireImmediately: true)
          .map((list) => list.isNotEmpty)
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('watchlist')
          .watch(fireImmediately: true)
          .map((list) => list.isNotEmpty);
    }).asBroadcastStream();
  }

  Stream<bool> isWatched(String userId, int id) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('history')
          .watch(fireImmediately: true)
          .map((list) => list.isNotEmpty)
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('history')
          .watch(fireImmediately: true)
          .map((list) => list.isNotEmpty);
    }).asBroadcastStream();
  }

  Future<void> logWatchSession({
    required String userId,
    required int id,
    required String type,
    required String platform,
    required Map<String, dynamic> details,
  }) async {
    final db = await isar;
    final existing = await db.isarUserMedias
        .filter()
        .userIdEqualTo(userId)
        .mediaIdEqualTo(id)
        .listTypeEqualTo('history')
        .findFirst();

    List sessions = [];
    if (existing != null && existing.watchSessionsJson != null) {
      try {
        sessions = json.decode(existing.watchSessionsJson!);
      } catch (_) {}
    }

    sessions.add({
      'platform': platform,
      'watched_at': DateTime.now().toIso8601String(),
    });

    await db.writeTxn(() async {
      final item = existing ?? IsarUserMedia();
      item.userId = userId;
      item.mediaId = id;
      item.type = type;
      item.listType = 'history';
      item.detailsJson = json.encode(details);
      item.watchSessionsJson = json.encode(sessions);
      item.addedAt ??= DateTime.now();

      await db.isarUserMedias.put(item);

      // Remove from watchlist if present
      final watchlistEntry = await db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .mediaIdEqualTo(id)
          .listTypeEqualTo('watchlist')
          .findFirst();
      if (watchlistEntry != null) {
        await db.isarUserMedias.delete(watchlistEntry.id);
      }
    });
  }

  Stream<List<Map<String, dynamic>>> getWatchlistStream(String userId) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .listTypeEqualTo('watchlist')
          .sortByAddedAtDesc()
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList())
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .listTypeEqualTo('watchlist')
          .sortByAddedAtDesc()
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList());
    }).asBroadcastStream();
  }

  Stream<List<Map<String, dynamic>>> getFavoritesStream(String userId) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .listTypeEqualTo('favorite')
          .sortByAddedAtDesc()
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList())
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .listTypeEqualTo('favorite')
          .sortByAddedAtDesc()
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList());
    }).asBroadcastStream();
  }

  Stream<List<Map<String, dynamic>>> getWatchHistoryStream(String userId) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .listTypeEqualTo('history')
          .sortByAddedAtDesc()
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList())
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarUserMedias
          .filter()
          .userIdEqualTo(userId)
          .listTypeEqualTo('history')
          .sortByAddedAtDesc()
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList());
    }).asBroadcastStream();
  }

  Stream<Map<String, dynamic>> getLibraryStats(String userId) {
    return CombineLatestStream.list([
      getFavoritesStream(userId),
      getWatchHistoryStream(userId),
      getWatchlistStream(userId),
    ]).map((lists) {
      final favDocs = lists[0];
      final historyDocs = lists[1];
      final watchlistDocs = lists[2];

      int movieMins = 0;
      int tvMins = 0;

      int uniqueMoviesCount = 0;
      int movieRewatchCount = 0;

      Set<int> uniqueSeriesIds = {};
      Set<int> completedSeriesIds = {};
      Map<int, int> episodesWatchedPerSeries = {};

      int seriesRewatchCount = 0;

      Map<String, int> movieGenres = {};
      Map<String, int> tvGenres = {};
      Map<String, int> favGenres = {};
      Map<String, int> languages = {};
      List<Map<String, dynamic>> recentFavs = [];

      Map<int, int> weeklyData = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0};
      Map<int, int> monthlyData = {};
      Map<String, int> platformStats = {};

      final now = DateTime.now();
      final last7Days = now.subtract(const Duration(days: 7));

      for (var data in favDocs) {
        final genres = data['genres'] as List?;
        if (genres != null) {
          for (var g in genres) {
            final n = g['name'] as String?;
            if (n != null) favGenres[n] = (favGenres[n] ?? 0) + 1;
          }
        }
      }

      recentFavs = favDocs.take(5).toList();

      for (var data in historyDocs) {
        final int rawId = data['id'] ?? 0;
        final type = data['type'] ?? 'movie';
        final runtime = data['runtime'] ?? 0;
        final genres = data['genres'] as List?;
        final sessions = data['sessions'] as List? ?? [];
        final watchCount = sessions.length;
        final lang = data['original_language'] as String? ?? 'en';

        languages[lang] = (languages[lang] ?? 0) + watchCount;

        int itemBaseRuntime = 0;

        if (type == 'movie') {
          itemBaseRuntime = (runtime as num).toInt();
          uniqueMoviesCount++;
          if (watchCount > 1) movieRewatchCount++;

          if (genres != null) {
            for (var g in genres) {
              final n = g['name'] as String?;
              if (n != null) movieGenres[n] = (movieGenres[n] ?? 0) + 1;
            }
          }
          movieMins += (itemBaseRuntime * watchCount);
        } else {
          int baseSeriesId = 0;
          if (type == 'tv') {
            baseSeriesId = rawId;
            completedSeriesIds.add(baseSeriesId);
          } else if (type == 'season') {
            baseSeriesId = rawId ~/ 1000;
            completedSeriesIds.add(baseSeriesId);
          } else if (type == 'episode') {
            baseSeriesId = rawId ~/ 100000;
            episodesWatchedPerSeries[baseSeriesId] =
                (episodesWatchedPerSeries[baseSeriesId] ?? 0) + watchCount;
          }

          uniqueSeriesIds.add(baseSeriesId);

          if (type == 'tv' || type == 'season') {
            int avgRuntime = 0;
            final avgRuntimeList = data['episode_run_time'] as List?;
            if (avgRuntimeList != null && avgRuntimeList.isNotEmpty) {
              avgRuntime = (avgRuntimeList[0] as num).toInt();
            } else {
              final lastEp = data['last_episode_to_air'];
              if (lastEp is Map<String, dynamic>) {
                avgRuntime = (lastEp['runtime'] as num?)?.toInt() ?? 0;
              }
            }
            if (avgRuntime == 0) avgRuntime = 45;

            final totalEpsInDoc =
                (data['number_of_episodes'] as num?)?.toInt() ??
                (type == 'season' ? 10 : 1);
            itemBaseRuntime = avgRuntime * totalEpsInDoc;
            if (watchCount > 1) seriesRewatchCount++;
          } else if (type == 'episode') {
            itemBaseRuntime = (runtime as num).toInt();
          }

          tvMins += (itemBaseRuntime * watchCount);
          if (genres != null) {
            for (var g in genres) {
              final n = g['name'] as String?;
              if (n != null) tvGenres[n] = (tvGenres[n] ?? 0) + 1;
            }
          }
        }

        for (var s in sessions) {
          final p = s['platform'] as String? ?? 'Other';
          platformStats[p] = (platformStats[p] ?? 0) + 1;

          DateTime? watchedAt;
          if (s['watched_at'] is String) {
            watchedAt = DateTime.tryParse(s['watched_at']);
          }

          if (watchedAt != null) {
            if (watchedAt.isAfter(last7Days)) {
              weeklyData[watchedAt.weekday] =
                  (weeklyData[watchedAt.weekday] ?? 0) + itemBaseRuntime;
            }
            if (watchedAt.month == now.month && watchedAt.year == now.year) {
              int weekOfMonth = ((watchedAt.day - 1) / 7).floor() + 1;
              monthlyData[weekOfMonth] =
                  (monthlyData[weekOfMonth] ?? 0) + itemBaseRuntime;
            }
          }
        }
      }

      int standaloneEpisodesTotal = 0;
      episodesWatchedPerSeries.forEach((id, count) {
        if (!completedSeriesIds.contains(id)) {
          standaloneEpisodesTotal += count;
        }
      });

      final allHistory = List<Map<String, dynamic>>.from(historyDocs)
        ..sort((a, b) {
          final aSessions = (a['sessions'] as List? ?? []).length;
          final bSessions = (b['sessions'] as List? ?? []).length;
          return bSessions.compareTo(aSessions);
        });
      final topRewatched = allHistory
          .where((m) => (m['sessions'] as List? ?? []).length > 1)
          .take(5)
          .toList();

      final totalMinutes = movieMins + tvMins;

      final allMovieGenres =
          movieGenres.entries
              .map(
                (e) => {
                  'name': e.key,
                  'count': e.value,
                  'percentage': uniqueMoviesCount == 0
                      ? 0.0
                      : e.value / uniqueMoviesCount,
                },
              )
              .toList()
            ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

      final allTvGenres =
          tvGenres.entries
              .map(
                (e) => {
                  'name': e.key,
                  'count': e.value,
                  'percentage': uniqueSeriesIds.isEmpty
                      ? 0.0
                      : e.value / uniqueSeriesIds.length,
                },
              )
              .toList()
            ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

      final allFavGenres =
          favGenres.entries
              .map(
                (e) => {
                  'name': e.key,
                  'count': e.value,
                  'percentage': favDocs.isEmpty
                      ? 0.0
                      : e.value / favDocs.length,
                },
              )
              .toList()
            ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

      final languageStats =
          languages.entries
              .map((e) => {'lang': e.key, 'count': e.value})
              .toList()
            ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

      final platformDistribution =
          platformStats.entries
              .map((e) => {'name': e.key, 'count': e.value})
              .toList()
            ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

      return {
        'favorites': favDocs.length,
        'movies': uniqueMoviesCount,
        'series': uniqueSeriesIds.length,
        'episodes': standaloneEpisodesTotal,
        'movieRewatch': movieRewatchCount,
        'seriesRewatch': seriesRewatchCount,
        'watchTimeHrs': (totalMinutes / 60).toStringAsFixed(1),
        'movieMinutes': movieMins,
        'tvMinutes': tvMins,
        'allMovieGenres': allMovieGenres,
        'allTvGenres': allTvGenres,
        'allFavGenres': allFavGenres,
        'languageStats': languageStats,
        'recentFavs': recentFavs,
        'topRewatched': topRewatched,
        'weeklyData': weeklyData,
        'monthlyData': monthlyData,
        'platformStats': platformDistribution,
        'completionRate': (watchlistDocs.length + historyDocs.length) == 0
            ? 0.0
            : historyDocs.length / (watchlistDocs.length + historyDocs.length),
      };
    });
  }

  // Media List & Cache Methods
  Future<void> syncAllMediaFromApi({int pagesToSync = 2}) async {
    final db = await isar;
    try {
      debugPrint('🔄 Starting Isar Database Media Sync from API...');

      for (int p = 1; p <= pagesToSync; p++) {
        final data = await _apiService.fetchDiscover('movie', p, region: 'IN');
        final List results = data['results'] ?? [];
        if (results.isNotEmpty) {
          await db.writeTxn(() async {
            for (var jsonMap in results) {
              final id = jsonMap['id'] as int;
              final existing = await db.isarMedias
                  .filter()
                  .mediaIdEqualTo(id)
                  .findFirst();
              final media = existing ?? IsarMedia();
              media.mediaId = id;
              media.type = 'movie';
              media.title = jsonMap['title'] ?? jsonMap['name'] ?? 'Unknown';
              media.posterPath = jsonMap['poster_path'];
              media.backdropPath = jsonMap['backdrop_path'];
              media.releaseDate =
                  jsonMap['release_date'] ?? jsonMap['first_air_date'];
              media.voteAverage = (jsonMap['vote_average'] ?? 0.0).toDouble();
              media.overview = jsonMap['overview'] ?? '';
              media.syncedAt = DateTime.now();
              await db.isarMedias.put(media);
            }
          });
        }
      }

      for (int p = 1; p <= pagesToSync; p++) {
        final data = await _apiService.fetchDiscover('tv', p);
        final List results = data['results'] ?? [];
        if (results.isNotEmpty) {
          await db.writeTxn(() async {
            for (var jsonMap in results) {
              final id = jsonMap['id'] as int;
              final existing = await db.isarMedias
                  .filter()
                  .mediaIdEqualTo(id)
                  .findFirst();
              final media = existing ?? IsarMedia();
              media.mediaId = id;
              media.type = 'tv';
              media.title = jsonMap['name'] ?? jsonMap['title'] ?? 'Unknown';
              media.posterPath = jsonMap['poster_path'];
              media.backdropPath = jsonMap['backdrop_path'];
              media.releaseDate =
                  jsonMap['first_air_date'] ?? jsonMap['release_date'];
              media.voteAverage = (jsonMap['vote_average'] ?? 0.0).toDouble();
              media.overview = jsonMap['overview'] ?? '';
              media.syncedAt = DateTime.now();
              await db.isarMedias.put(media);
            }
          });
        }
      }

      debugPrint('✅ Isar Database Media Sync Complete!');
    } catch (e) {
      debugPrint('Isar Sync error: $e');
    }
  }

  Stream<List<Map<String, dynamic>>> getMoviesStream({int limit = 50}) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarMedias
          .filter()
          .typeEqualTo('movie')
          .limit(limit)
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList())
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarMedias
          .filter()
          .typeEqualTo('movie')
          .limit(limit)
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList());
    }).asBroadcastStream();
  }

  Stream<List<Map<String, dynamic>>> getTvShowsStream({int limit = 50}) {
    if (_isar != null && _isar!.isOpen) {
      return _isar!.isarMedias
          .filter()
          .typeEqualTo('tv')
          .limit(limit)
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList())
          .asBroadcastStream();
    }
    return Stream.fromFuture(isar).asyncExpand((db) {
      return db.isarMedias
          .filter()
          .typeEqualTo('tv')
          .limit(limit)
          .watch(fireImmediately: true)
          .map((list) => list.map((item) => item.toMap()).toList());
    }).asBroadcastStream();
  }

  Future<Map<String, dynamic>> getMediaDetailsCached(
    String type,
    int id,
  ) async {
    final db = await isar;
    final existing = await db.isarMedias
        .filter()
        .mediaIdEqualTo(id)
        .findFirst();

    if (existing != null &&
        existing.hasFullDetails &&
        existing.detailsJson != null) {
      try {
        return json.decode(existing.detailsJson!) as Map<String, dynamic>;
      } catch (_) {}
    }

    final details = await _apiService.fetchDetails(type, id);
    Map<String, dynamic>? watchProviders;
    try {
      final providers = await _apiService.fetchWatchProviders(type, id);
      watchProviders = providers['results']?['IN'];
    } catch (_) {}

    final saveData = Map<String, dynamic>.from(details);
    if (watchProviders != null) {
      saveData['watch_providers_in'] = watchProviders;
    }

    await db.writeTxn(() async {
      final media = existing ?? IsarMedia();
      media.mediaId = id;
      media.type = type;
      media.title = details['title'] ?? details['name'] ?? 'Unknown';
      media.posterPath = details['poster_path'];
      media.backdropPath = details['backdrop_path'];
      media.releaseDate = details['release_date'] ?? details['first_air_date'];
      media.voteAverage = (details['vote_average'] ?? 0.0).toDouble();
      media.overview = details['overview'] ?? '';
      media.hasFullDetails = true;
      media.detailsJson = json.encode(saveData);
      media.syncedAt = DateTime.now();
      await db.isarMedias.put(media);
    });

    return saveData;
  }
}
