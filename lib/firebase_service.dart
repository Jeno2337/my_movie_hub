import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'isar_models.dart';
import 'isar_service.dart';

class FirebaseService {
  final IsarService _isarService = IsarService();

  // Singleton instance
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  IsarUser? get currentUser => _isarService.currentUser;

  // Auth stream to track login status
  Stream<IsarUser?> get authStateChanges => _isarService.authStateChanges;

  // Local Storage Keys
  static const String _userPrefsKey = 'user_data';
  static const String _languagePrefsKey = 'user_language';

  Future<void> saveUserData(Map<String, dynamic> data) async {
    final uid = currentUser?.uid ?? data['uid'] ?? 'guest';
    await _isarService.saveUserData(data, uid);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userPrefsKey, json.encode(data));
    } catch (e) {
      debugPrint('LOCAL STORAGE ERROR: Failed to save user data. $e');
    }
  }

  Future<Map<String, dynamic>?> getUserData() async {
    final uid = currentUser?.uid ?? 'guest';
    final isarData = await _isarService.getUserData(uid);
    if (isarData != null) return isarData;

    try {
      final prefs = await SharedPreferences.getInstance();
      final dataString = prefs.getString(_userPrefsKey);
      if (dataString != null) {
        return json.decode(dataString) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('LOCAL STORAGE ERROR: Failed to fetch user data. $e');
    }
    return null;
  }

  Future<void> clearUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_userPrefsKey);
    } catch (e) {
      debugPrint('LOCAL STORAGE ERROR: Failed to clear user data. $e');
    }
  }

  Future<void> setLanguage(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languagePrefsKey, code);
    } catch (e) {
      debugPrint('SET LANGUAGE ERROR: $e');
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
    final uid = currentUser?.uid ?? 'guest';
    await _isarService.toggleWatchlist(
      userId: uid,
      id: id,
      type: type,
      details: details,
    );
  }

  Future<void> toggleFavorite({
    required int id,
    required String type,
    required Map<String, dynamic> details,
  }) async {
    final uid = currentUser?.uid ?? 'guest';
    await _isarService.toggleFavorite(
      userId: uid,
      id: id,
      type: type,
      details: details,
    );
  }

  Stream<bool> isFavorited(int id) {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.isFavorited(uid, id);
  }

  Stream<bool> isWatchlisted(int id) {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.isWatchlisted(uid, id);
  }

  Stream<bool> isWatched(int id) {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.isWatched(uid, id);
  }

  Future<void> logWatchSession({
    required int id,
    required String type,
    required String platform,
    required Map<String, dynamic> details,
  }) async {
    final uid = currentUser?.uid ?? 'guest';
    await _isarService.logWatchSession(
      userId: uid,
      id: id,
      type: type,
      platform: platform,
      details: details,
    );
  }

  Stream<Map<String, dynamic>?> getWatchHistory(int id) async* {
    final uid = currentUser?.uid ?? 'guest';
    final isar = await _isarService.isar;
    yield* isar.isarUserMedias
        .filter()
        .userIdEqualTo(uid)
        .mediaIdEqualTo(id)
        .listTypeEqualTo('history')
        .watch(fireImmediately: true)
        .map((list) => list.isNotEmpty ? list.first.toMap() : null);
  }

  Stream<Map<String, dynamic>> getLibraryStats() {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.getLibraryStats(uid);
  }

  Stream<List<Map<String, dynamic>>> getWatchlistStream() {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.getWatchlistStream(uid);
  }

  Stream<List<Map<String, dynamic>>> getFavoritesStream() {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.getFavoritesStream(uid);
  }

  Stream<List<Map<String, dynamic>>> getWatchHistoryStream() {
    final uid = currentUser?.uid ?? 'guest';
    return _isarService.getWatchHistoryStream(uid);
  }

  Future<void> syncAllMediaFromApi({int pagesToSync = 2}) async {
    await _isarService.syncAllMediaFromApi(pagesToSync: pagesToSync);
  }

  Stream<List<Map<String, dynamic>>> getMoviesStreamLocal({int limit = 50}) {
    return _isarService.getMoviesStream(limit: limit);
  }

  Stream<List<Map<String, dynamic>>> getTvShowsStreamLocal({int limit = 50}) {
    return _isarService.getTvShowsStream(limit: limit);
  }

  Future<Map<String, dynamic>> getMediaDetailsCached(
    String type,
    int id,
  ) async {
    return await _isarService.getMediaDetailsCached(type, id);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String mobile,
  }) async {
    final user = await _isarService.signUp(
      email: email,
      password: password,
      name: name,
      mobile: mobile,
    );
    await saveUserData(user.toMap());
  }

  Future<Map<String, dynamic>> signIn({
    required String email,
    required String password,
  }) async {
    final user = await _isarService.signIn(email: email, password: password);
    final userData = user.toMap();
    await saveUserData(userData);
    return userData;
  }

  Future<void> signOut() async {
    await _isarService.signOut();
  }
}
