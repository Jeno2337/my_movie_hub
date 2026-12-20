import 'dart:convert';

import 'package:isar_community/isar.dart';

part 'isar_models.g.dart';

@collection
class IsarUser {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String uid;

  late String name;
  late String email;
  late String mobile;
  late String language;
  DateTime? createdAt;
  DateTime? lastLogin;

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'mobile': mobile,
      'language': language,
      'created_at': createdAt?.toIso8601String(),
      'last_login': lastLogin?.toIso8601String(),
    };
  }
}

@collection
class IsarMedia {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late int mediaId;

  late String type; // 'movie' or 'tv'
  late String title;
  String? posterPath;
  String? backdropPath;
  String? releaseDate;
  double voteAverage = 0.0;
  String overview = '';
  bool hasFullDetails = false;
  String? detailsJson;
  DateTime? syncedAt;

  Map<String, dynamic> toMap() {
    Map<String, dynamic> map = {};
    if (detailsJson != null && detailsJson!.isNotEmpty) {
      try {
        map = json.decode(detailsJson!) as Map<String, dynamic>;
      } catch (_) {}
    }
    map['id'] = mediaId;
    map['type'] = type;
    map['title'] = map['title'] ?? title;
    map['name'] = map['name'] ?? title;
    map['poster_path'] = posterPath;
    map['backdrop_path'] = backdropPath;
    map['release_date'] = releaseDate;
    map['first_air_date'] = releaseDate;
    map['vote_average'] = voteAverage;
    map['overview'] = overview;
    map['has_full_details'] = hasFullDetails;
    return map;
  }
}

@collection
class IsarUserMedia {
  Id id = Isar.autoIncrement;

  @Index()
  late String userId;

  @Index()
  late int mediaId;

  late String type; // 'movie', 'tv', 'season', 'episode'
  late String listType; // 'watchlist', 'favorite', 'history'
  String? detailsJson;
  String? watchSessionsJson;
  DateTime? addedAt;

  Map<String, dynamic> toMap() {
    Map<String, dynamic> map = {};
    if (detailsJson != null && detailsJson!.isNotEmpty) {
      try {
        map = json.decode(detailsJson!) as Map<String, dynamic>;
      } catch (_) {}
    }
    map['id'] = mediaId;
    map['type'] = type;
    map['list_type'] = listType;
    if (watchSessionsJson != null && watchSessionsJson!.isNotEmpty) {
      try {
        map['sessions'] = json.decode(watchSessionsJson!);
      } catch (_) {}
    }
    if (addedAt != null) {
      map['added_at'] = addedAt!.toIso8601String();
    }
    return map;
  }
}
