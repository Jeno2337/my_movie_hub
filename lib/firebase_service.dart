import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:rxdart/rxdart.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FirebaseService {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  // Singleton instance
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  User? get currentUser => _auth.currentUser;

  // Auth stream to track login status
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Watchlist & Favorites Collections
  CollectionReference get _usersCollection => _firestore.collection('users');

  // Local Storage Keys
  static const String _userPrefsKey = 'user_data';
  static const String _languagePrefsKey = 'user_language';

  // Helper to run Firestore operations with retry logic
  Future<T> _runWithRetry<T>(
    Future<T> Function() action, {
    int retries = 3,
  }) async {
    int attempt = 0;
    while (attempt < retries) {
      try {
        return await action();
      } on FirebaseException catch (e) {
        attempt++;
        if (e.code == 'unavailable' && attempt < retries) {
          await Future.delayed(Duration(seconds: attempt * 2));
          continue;
        }
        rethrow;
      } catch (e) {
        rethrow;
      }
    }
    throw Exception('Firestore operation failed after $retries attempts');
  }

  // Helper to convert Firestore specific types (like Timestamp) to JSON-friendly types
  Map<String, dynamic> _sanitizeData(Map<String, dynamic> data) {
    final sanitized = Map<String, dynamic>.from(data);
    sanitized.forEach((key, value) {
      if (value is Timestamp) {
        sanitized[key] = value.toDate().toIso8601String();
      }
    });
    return sanitized;
  }

  Future<void> saveUserData(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sanitized = _sanitizeData(data);
      await prefs.setString(_userPrefsKey, json.encode(sanitized));
    } catch (e) {
      print('LOCAL STORAGE ERROR: Failed to save user data. $e');
    }
  }

  Future<Map<String, dynamic>?> getUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dataString = prefs.getString(_userPrefsKey);
      if (dataString != null) {
        return json.decode(dataString) as Map<String, dynamic>;
      }
    } catch (e) {
      print('LOCAL STORAGE ERROR: Failed to fetch user data. $e');
    }
    return null;
  }

  Future<void> clearUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userPrefsKey);
    } catch (e) {
      print('LOCAL STORAGE ERROR: Failed to clear user data. $e');
    }
  }

  Future<void> setLanguage(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languagePrefsKey, code);
      if (currentUser != null) {
        await _usersCollection.doc(currentUser!.uid).update({'language': code});
      }
    } catch (e) {
      print('SET LANGUAGE ERROR: $e');
    }
  }

  Future<String> getLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_languagePrefsKey) ?? 'en';
    } catch (e) {
      return 'en';
    }
  }

  Future<void> toggleWatchlist({
    required int id,
    required String type,
    required Map<String, dynamic> details,
  }) async {
    final user = currentUser;
    if (user == null) return;

    await _runWithRetry(() async {
      final docRef = _usersCollection
          .doc(user.uid)
          .collection('watchlist')
          .doc(id.toString());
      final doc = await docRef.get(
        const GetOptions(source: Source.serverAndCache),
      );

      if (doc.exists) {
        await docRef.delete();
      } else {
        final Map<String, dynamic> uploadData = Map<String, dynamic>.from(
          details,
        );
        uploadData['id'] = id;
        uploadData['type'] = type;
        uploadData['added_at'] = FieldValue.serverTimestamp();

        await docRef.set(uploadData);
      }
    });
  }

  Future<void> toggleFavorite({
    required int id,
    required String type,
    required Map<String, dynamic> details,
  }) async {
    final user = currentUser;
    if (user == null) return;

    await _runWithRetry(() async {
      final docRef = _usersCollection
          .doc(user.uid)
          .collection('favorites')
          .doc(id.toString());

      final doc = await docRef.get(
        const GetOptions(source: Source.serverAndCache),
      );

      if (doc.exists) {
        await docRef.delete();
      } else {
        final Map<String, dynamic> uploadData = Map<String, dynamic>.from(
          details,
        );
        uploadData['id'] = id;
        uploadData['type'] = type;
        uploadData['added_at'] = FieldValue.serverTimestamp();

        await docRef.set(uploadData);
      }
    });
  }

  Stream<bool> isFavorited(int id) {
    final user = currentUser;
    if (user == null) return Stream.value(false);
    return _usersCollection
        .doc(user.uid)
        .collection('favorites')
        .doc(id.toString())
        .snapshots(includeMetadataChanges: true)
        .map((doc) => doc.exists);
  }

  Stream<Map<String, dynamic>> getLibraryStats() {
    final user = currentUser;
    if (user == null) {
      debugPrint(
        '🚨 getLibraryStats: No user session found. Returning empty stats.',
      );
      return Stream.value({});
    }

    debugPrint('📊 getLibraryStats: Fetching data for User: ${user.uid}');

    final favorites = _usersCollection
        .doc(user.uid)
        .collection('favorites')
        .snapshots();
    final watchHistory = _usersCollection
        .doc(user.uid)
        .collection('watch_history')
        .snapshots();
    final watchlist = _usersCollection
        .doc(user.uid)
        .collection('watchlist')
        .snapshots();

    return CombineLatestStream.list([favorites, watchHistory, watchlist]).map((
      snapshots,
    ) {
      final favDocs = snapshots[0].docs;
      final historyDocs = snapshots[1].docs;
      final watchlistDocs = snapshots[2].docs;

      int movieMins = 0;
      int tvMins = 0;

      int uniqueMoviesCount = 0;
      int movieRewatchCount = 0;

      // Tracking unique Series IDs
      Set<int> uniqueSeriesIds = {};
      Set<int> completedSeriesIds = {}; // Series with 'tv' or 'season' doc
      Map<int, int> episodesWatchedPerSeries = {}; // SeriesId -> ep count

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

      // 1. Process Favorites
      for (var doc in favDocs) {
        final data = doc.data() as Map<String, dynamic>;
        final genres = data['genres'] as List?;
        if (genres != null) {
          for (var g in genres) {
            final n = g['name'] as String?;
            if (n != null) favGenres[n] = (favGenres[n] ?? 0) + 1;
          }
        }
      }

      // 2. Sort Recent Favorites
      final sortedFavDocs = List.from(favDocs)
        ..sort((a, b) {
          final aTime = (a.data() as Map)['added_at'] as Timestamp?;
          final bTime = (b.data() as Map)['added_at'] as Timestamp?;
          return (bTime?.seconds ?? 0).compareTo(aTime?.seconds ?? 0);
        });
      recentFavs = sortedFavDocs
          .take(5)
          .map((d) => d.data() as Map<String, dynamic>)
          .toList();

      // 3. Process Watch History
      for (var doc in historyDocs) {
        final data = doc.data() as Map<String, dynamic>;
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
          // TV logic with Series-level consolidation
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

        // Time-Series & Platforms
        for (var s in sessions) {
          final p = s['platform'] as String? ?? 'Other';
          platformStats[p] = (platformStats[p] ?? 0) + 1;

          final watchedAt = (s['watched_at'] as Timestamp?)?.toDate();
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

      // GET TOP 5 MOST REWATCHED
      final allHistory =
          historyDocs.map((d) => d.data() as Map<String, dynamic>).toList()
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
        'series': uniqueSeriesIds.length, // Priority: Total Unique Shows
        'episodes':
            standaloneEpisodesTotal, // Priority: Episodes only for incomplete shows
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

  Stream<bool> isWatchlisted(int id) {
    final user = currentUser;
    if (user == null) return Stream.value(false);
    return _usersCollection
        .doc(user.uid)
        .collection('watchlist')
        .doc(id.toString())
        .snapshots(includeMetadataChanges: true)
        .map((doc) => doc.exists);
  }

  Future<void> logWatchSession({
    required int id,
    required String type,
    required String platform,
    required Map<String, dynamic> details,
  }) async {
    final user = currentUser;
    if (user == null) return;
    await _runWithRetry(() async {
      final docRef = _usersCollection
          .doc(user.uid)
          .collection('watch_history')
          .doc(id.toString());
      final session = {'platform': platform, 'watched_at': Timestamp.now()};
      final doc = await docRef.get();
      if (doc.exists) {
        await docRef.update({
          'sessions': FieldValue.arrayUnion([session]),
        });
      } else {
        final Map<String, dynamic> uploadData = Map<String, dynamic>.from(
          details,
        );
        uploadData['id'] = id;
        uploadData['type'] = type;
        uploadData['sessions'] = [session];
        await docRef.set(uploadData);
      }
      await _usersCollection
          .doc(user.uid)
          .collection('watchlist')
          .doc(id.toString())
          .delete();
    });
  }

  Stream<DocumentSnapshot> getWatchHistory(int id) {
    final user = currentUser;
    if (user == null) throw Exception('No user');
    return _usersCollection
        .doc(user.uid)
        .collection('watch_history')
        .doc(id.toString())
        .snapshots();
  }

  Stream<QuerySnapshot> getWatchHistoryStream() {
    final user = currentUser;
    if (user == null) return const Stream.empty();
    return _usersCollection
        .doc(user.uid)
        .collection('watch_history')
        .snapshots(includeMetadataChanges: true);
  }

  Stream<bool> isWatched(int id) {
    final user = currentUser;
    if (user == null) return Stream.value(false);
    return _usersCollection
        .doc(user.uid)
        .collection('watch_history')
        .doc(id.toString())
        .snapshots()
        .map((doc) => doc.exists);
  }

  Stream<QuerySnapshot> getWatchlistStream() {
    final user = currentUser;
    if (user == null) return const Stream.empty();
    return _usersCollection
        .doc(user.uid)
        .collection('watchlist')
        .orderBy('added_at', descending: true)
        .snapshots(includeMetadataChanges: true);
  }

  Stream<QuerySnapshot> getFavoritesStream() {
    final user = currentUser;
    if (user == null) return const Stream.empty();
    return _usersCollection
        .doc(user.uid)
        .collection('favorites')
        .orderBy('added_at', descending: true)
        .snapshots(includeMetadataChanges: true);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String mobile,
  }) async {
    try {
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (credential.user != null) {
        final userData = {
          'uid': credential.user!.uid,
          'name': name,
          'email': email,
          'mobile': mobile,
          'created_at': FieldValue.serverTimestamp(),
          'language': 'en',
        };
        await _runWithRetry(() async {
          await _usersCollection.doc(credential.user!.uid).set(userData);
        });
      }
    } on FirebaseAuthException catch (e) {
      throw e.code;
    } catch (e) {
      throw 'Signup failed';
    }
  }

  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (credential.user != null) {
        final doc = await _runWithRetry(() async {
          return await _usersCollection
              .doc(credential.user!.uid)
              .get(const GetOptions(source: Source.serverAndCache));
        });
        if (doc.exists) {
          final data = doc.data() as Map<String, dynamic>;
          if (data['language'] != null) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_languagePrefsKey, data['language']);
          }
          return data;
        }
      }
      throw 'User not found';
    } on FirebaseAuthException catch (e) {
      throw e.code;
    } catch (e) {
      throw 'Signin failed';
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userPrefsKey);
  }
}
