import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api_service.dart';
import 'episode_detail_screen.dart';
import 'firebase_service.dart';

class MovieDetailScreen extends StatefulWidget {
  final int movieId;
  final String contentType;

  const MovieDetailScreen({
    super.key,
    required this.movieId,
    this.contentType = 'movie',
  });

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();
  Map<String, dynamic>? _movieDetails;
  Map<String, dynamic>? _watchProviders;
  List<dynamic> _episodes = [];
  int _selectedSeason = 1;
  bool _isLoading = true;
  bool _isEpisodesLoading = false;

  final List<Map<String, dynamic>> _platforms = [
    {'name': 'Theatre', 'icon': Icons.theaters_rounded},
    {'name': 'Netflix', 'icon': Icons.movie_rounded},
    {'name': 'Amazon Prime', 'icon': Icons.video_collection_rounded},
    {'name': 'Disney+ Hotstar', 'icon': Icons.star_rounded},
    {'name': 'Zee5', 'icon': Icons.play_circle_fill_rounded},
    {'name': 'SonyLIV', 'icon': Icons.live_tv_rounded},
    {'name': 'Sun NXT', 'icon': Icons.sunny},
    {'name': 'JioCinema', 'icon': Icons.movie_filter_rounded},
    {'name': 'YouTube', 'icon': Icons.play_arrow_rounded},
    {'name': 'Downloaded', 'icon': Icons.download_done_rounded},
    {'name': 'Other OTT', 'icon': Icons.more_horiz_rounded},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchDetails());
  }

  Future<void> _fetchDetails() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final details = await _apiService.fetchDetails(
        widget.contentType,
        widget.movieId,
      );
      final providers = await _apiService.fetchWatchProviders(
        widget.contentType,
        widget.movieId,
      );

      if (mounted) {
        setState(() {
          _movieDetails = details;
          _watchProviders = providers['results']?['IN'];
          _isLoading = false;
        });
        if (widget.contentType == 'tv') {
          final seasons = details['seasons'] as List?;
          if (seasons != null && seasons.isNotEmpty) {
            final firstSeason = seasons.firstWhere(
              (s) => s['season_number'] != 0,
              orElse: () => seasons.first,
            );
            _fetchSeasonDetails(firstSeason['season_number']);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchSeasonDetails(int seasonNumber) async {
    if (!mounted) return;
    setState(() {
      _isEpisodesLoading = true;
      _selectedSeason = seasonNumber;
    });

    try {
      final data = await _apiService.fetchSeasonDetails(
        widget.movieId,
        seasonNumber,
      );
      if (mounted) {
        setState(() {
          _episodes = data['episodes'] ?? [];
          _isEpisodesLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isEpisodesLoading = false;
        });
      }
    }
  }

  Future<void> _loadTrailer() async {
    try {
      final data = await _apiService.fetchVideos(
        widget.contentType,
        widget.movieId,
      );
      final List results = data['results'];
      if (results.isNotEmpty) {
        final video = results.firstWhere(
          (v) => v['type'] == 'Trailer' && v['site'] == 'YouTube',
          orElse: () => results.first,
        );

        String youtubeUrl = "https://www.youtube.com/watch?v=${video['key']}";
        final Uri url = Uri.parse(youtubeUrl);

        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Something went wrong. Please try again.'),
              ),
            );
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No trailer available.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Something went wrong. Please try again.'),
          ),
        );
      }
    }
  }

  void _showWatchModal({
    int? targetId,
    String? targetType,
    String? targetName,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 20),
        decoration: const BoxDecoration(
          color: Color(0xFF161616),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 25),
            Text(
              'LOG ${targetName?.toUpperCase() ?? "SESSION"}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'WHERE DID YOU WATCH?',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 20),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _platforms.length,
                separatorBuilder: (context, index) =>
                    const Divider(color: Colors.white10, height: 1),
                itemBuilder: (context, index) {
                  final p = _platforms[index];
                  return Material(
                    color: Colors.transparent,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(p['icon'], color: Colors.amber, size: 20),
                      ),
                      title: Text(
                        p['name'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: Colors.white24,
                        size: 20,
                      ),
                      onTap: () async {
                        Navigator.pop(context);
                        if (_movieDetails != null) {
                          final id = targetId ?? widget.movieId;
                          final type = targetType ?? widget.contentType;

                          try {
                            await _firebaseService.logWatchSession(
                              id: id,
                              type: type,
                              platform: p['name'],
                              details: _movieDetails!,
                            );
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Logged session on ${p['name']}',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Session log error: $e'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          }
                        }
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'CANCEL',
                  style: TextStyle(
                    color: Colors.white54,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _movieDetails == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Colors.white24,
                    size: 60,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Something went wrong. Please try again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: _fetchDetails,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : CustomScrollView(
              slivers: [
                _buildAppBar(),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTitleSection(),
                        const SizedBox(height: 15),

                        if (widget.contentType == 'movie') ...[
                          _buildActionButtons(
                            id: widget.movieId,
                            type: 'movie',
                          ),
                          const SizedBox(height: 25),
                          _buildWatchHistorySection(id: widget.movieId),
                          const SizedBox(height: 20),
                        ],

                        _buildGenres(),
                        _buildMetadataRow(),
                        const SizedBox(height: 15),
                        Text(
                          _movieDetails!['overview'] ??
                              'No overview available.',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildWatchProviders(),
                        const SizedBox(height: 20),
                        _buildCastAndCredits(),
                        const SizedBox(height: 30),

                        if (widget.contentType == 'tv') ...[
                          _buildSeasonSection(),
                          const SizedBox(height: 30),
                          _buildEpisodeList(),
                        ] else ...[
                          _buildDetailedStats(),
                        ],
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildAppBar() {
    final backdropPath = _movieDetails!['backdrop_path'];
    return SliverAppBar(
      expandedHeight: 450,
      backgroundColor: Colors.black,
      automaticallyImplyLeading: false,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: StreamBuilder<bool>(
            stream: _firebaseService.isFavorited(widget.movieId),
            builder: (context, snapshot) {
              final isFav = snapshot.data ?? false;
              return CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: Icon(
                    isFav ? Icons.favorite : Icons.favorite_border,
                    color: isFav ? Colors.red : Colors.white,
                    size: 22,
                  ),
                  onPressed: () {
                    _firebaseService.toggleFavorite(
                      id: widget.movieId,
                      type: widget.contentType,
                      details: _movieDetails ?? {},
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (backdropPath != null)
              Image.network(
                'https://image.tmdb.org/t/p/original$backdropPath',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    Container(color: Colors.grey[900]),
              )
            else
              Container(color: Colors.grey[900]),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.4, 0.8, 1.0],
                  colors: [
                    Colors.black.withAlpha(150),
                    Colors.transparent,
                    Colors.black.withAlpha(200),
                    Colors.black,
                  ],
                ),
              ),
            ),
            Positioned(
              top: 40,
              left: 10,
              child: IconButton(
                icon: const Icon(
                  Icons.arrow_back,
                  color: Colors.white,
                  size: 30,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleSection() {
    String title =
        _movieDetails!['title'] ?? _movieDetails!['name'] ?? 'Unknown';
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 32,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
      ),
    );
  }

  Widget _buildActionButtons({
    required int id,
    required String type,
    String? name,
  }) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _firebaseService.getWatchHistory(id),
      builder: (context, snapshot) {
        final hasWatched = snapshot.hasData && snapshot.data != null;

        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () => _showWatchModal(
                        targetId: id,
                        targetType: type,
                        targetName: name,
                      ),
                      icon: Icon(
                        hasWatched
                            ? Icons.replay_rounded
                            : Icons.remove_red_eye_rounded,
                        color: Colors.black,
                        size: 22,
                      ),
                      label: Text(
                        hasWatched ? 'REWATCH' : 'WATCH',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _loadTrailer,
                      icon: const Icon(
                        Icons.video_library,
                        color: Colors.black,
                        size: 20,
                      ),
                      label: const Text(
                        'TRAILER',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: StreamBuilder<bool>(
                stream: _firebaseService.isWatchlisted(widget.movieId),
                builder: (context, wlSnapshot) {
                  final inWatchlist = wlSnapshot.data ?? false;
                  return ElevatedButton.icon(
                    onPressed: () async {
                      try {
                        await _firebaseService.toggleWatchlist(
                          id: widget.movieId,
                          type: widget.contentType,
                          details: _movieDetails ?? {},
                        );
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('$e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
                    icon: Icon(
                      inWatchlist ? Icons.check : Icons.add,
                      color: Colors.white,
                      size: 24,
                    ),
                    label: Text(
                      inWatchlist ? 'IN BUCKET LIST' : 'MY BUCKET LIST',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: inWatchlist
                          ? Colors.white.withAlpha(60)
                          : Colors.white.withAlpha(30),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  String _formatSessionDateTime(dynamic rawDateTime) {
    if (rawDateTime == null) return 'Date unknown';
    DateTime? dt;
    if (rawDateTime is String) {
      dt = DateTime.tryParse(rawDateTime);
    } else if (rawDateTime is DateTime) {
      dt = rawDateTime;
    }
    if (dt != null) {
      return DateFormat('MMM d, yyyy • h:mm a').format(dt.toLocal());
    }
    return 'Date unknown';
  }

  Widget _buildWatchHistorySection({required int id}) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _firebaseService.getWatchHistory(id),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data == null) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!;
        final List sessions = data['sessions'] ?? [];

        if (sessions.isEmpty) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.amber.withAlpha(10),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.amber.withAlpha(20)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.history_toggle_off_rounded,
                    color: Colors.amber,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'WATCH HISTORY (${sessions.length} ${sessions.length == 1 ? 'SESSION' : 'SESSIONS'})',
                    style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                children: List.generate(sessions.length, (index) {
                  final session = sessions[index];
                  final platform = session['platform'] ?? 'Other';
                  final dateTimeStr = _formatSessionDateTime(
                    session['watched_at'],
                  );
                  final isRewatch = index > 0;
                  final label = isRewatch ? 'Rewatch #$index' : 'First Watch';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isRewatch
                            ? Colors.amber.withAlpha(60)
                            : Colors.white.withAlpha(20),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isRewatch
                                  ? Icons.replay_rounded
                                  : Icons.play_circle_fill_rounded,
                              color: isRewatch
                                  ? Colors.amber
                                  : Colors.greenAccent,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      platform,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isRewatch
                                            ? Colors.amber.withAlpha(30)
                                            : Colors.greenAccent.withAlpha(30),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          color: isRewatch
                                              ? Colors.amber
                                              : Colors.greenAccent,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  dateTimeStr,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.greenAccent,
                          size: 16,
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSeasonSection() {
    final seasonsList = _movieDetails!['seasons'] as List?;
    if (seasonsList == null || seasonsList.isEmpty)
      return const SizedBox.shrink();
    final seasons = seasonsList.where((s) => s['season_number'] != 0).toList();
    if (seasons.isEmpty) return const SizedBox.shrink();

    final seasonId = widget.movieId * 1000 + _selectedSeason;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(color: Colors.white12, thickness: 1),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text(
              'SEASONS',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withAlpha(20)),
              ),
              child: DropdownButton<int>(
                value: _selectedSeason,
                dropdownColor: const Color(0xFF1E1E1E),
                underline: const SizedBox(),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.amber,
                ),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
                onChanged: (val) {
                  if (val != null) _fetchSeasonDetails(val);
                },
                items: seasons.map<DropdownMenuItem<int>>((s) {
                  final sNum = s['season_number'];
                  return DropdownMenuItem<int>(
                    value: sNum,
                    child: Text('SEASON $sNum'),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 25),

        _buildActionButtons(
          id: seasonId,
          type: 'season',
          name: 'SEASON $_selectedSeason',
        ),
        const SizedBox(height: 20),
        _buildWatchHistorySection(id: seasonId),

        const SizedBox(height: 30),
        const Text(
          'EPISODES',
          style: TextStyle(
            color: Colors.white38,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildGenres() {
    final genres = _movieDetails!['genres'] as List?;
    if (genres == null || genres.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: genres.map<Widget>((genre) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(20),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white12),
            ),
            child: Text(
              genre['name'],
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMetadataRow() {
    final year =
        (_movieDetails!['release_date'] ?? _movieDetails!['first_air_date'])
            ?.split('-')[0] ??
        'N/A';
    final vote = _movieDetails!['vote_average']?.toStringAsFixed(1) ?? '0.0';
    return Row(
      children: [
        Text(
          year,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 15),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(2),
          ),
          child: const Text(
            '18+',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 15),
        if (widget.contentType == 'tv')
          Text(
            '${_movieDetails!['number_of_seasons'] ?? 1} ${_movieDetails!['number_of_seasons'] == 1 ? 'Season' : 'Seasons'}',
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          )
        else
          Text(
            '${_movieDetails!['runtime'] ?? 0}m',
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        const SizedBox(width: 15),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white54, width: 0.5),
            borderRadius: BorderRadius.circular(2),
          ),
          child: const Text(
            'HD',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const Spacer(),
        const Icon(Icons.star, color: Colors.amber, size: 16),
        const SizedBox(width: 4),
        Text(
          vote,
          style: const TextStyle(
            color: Colors.white70,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildCastAndCredits() {
    final creators = _movieDetails!['created_by'] as List?;
    final networks = _movieDetails!['networks'] as List?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (creators != null && creators.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RichText(
              text: TextSpan(
                text: 'Creators: ',
                style: const TextStyle(color: Colors.white38, fontSize: 13),
                children: creators
                    .map(
                      (c) => TextSpan(
                        text:
                            '${c['name']}${creators.indexOf(c) == creators.length - 1 ? '' : ', '}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        if (networks != null && networks.isNotEmpty)
          RichText(
            text: TextSpan(
              text: 'Network: ',
              style: const TextStyle(color: Colors.white38, fontSize: 13),
              children: networks
                  .map(
                    (n) => TextSpan(
                      text:
                          '${n['name']}${networks.indexOf(n) == networks.length - 1 ? '' : ', '}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  )
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildWatchProviders() {
    if (_watchProviders == null) return const SizedBox.shrink();

    final List<dynamic> flatrate = _watchProviders!['flatrate'] ?? [];
    final List<dynamic> rent = _watchProviders!['rent'] ?? [];
    final List<dynamic> buy = _watchProviders!['buy'] ?? [];

    if (flatrate.isEmpty && rent.isEmpty && buy.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 20,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'WHERE TO WATCH',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (flatrate.isNotEmpty)
          _buildProviderRow('Available on Streaming', flatrate),
        if (rent.isNotEmpty) _buildProviderRow('Rent', rent),
        if (buy.isNotEmpty) _buildProviderRow('Buy', buy),
        const SizedBox(height: 10),
        const Divider(color: Colors.white10, height: 1),
      ],
    );
  }

  Widget _buildProviderRow(String label, List<dynamic> providers) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: providers.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final p = providers[index];
                return GestureDetector(
                  onTap: () async {
                    if (_watchProviders?['link'] != null) {
                      final Uri url = Uri.parse(_watchProviders!['link']);
                      if (await canLaunchUrl(url)) {
                        await launchUrl(
                          url,
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    }
                  },
                  child: Container(
                    width: 150,
                    height: 35,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(10),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Tooltip(
                      message: p['provider_name'],
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              'https://image.tmdb.org/t/p/w154${p['logo_path']}',
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(Icons.tv, color: Colors.white24),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.transparent,
                                    Colors.black.withAlpha(80),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodeList() {
    if (_isEpisodesLoading)
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
        ),
      );
    if (_episodes.isEmpty)
      return const Padding(
        padding: EdgeInsets.all(20.0),
        child: Text(
          'No episodes found for this season.',
          style: TextStyle(color: Colors.white54),
        ),
      );
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _episodes.length,
      separatorBuilder: (context, index) => const SizedBox(height: 20),
      itemBuilder: (context, index) {
        final ep = _episodes[index];
        final stillPath = ep['still_path'];
        return GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => EpisodeDetailScreen(
                  tvId: widget.movieId,
                  seasonNumber: _selectedSeason,
                  episodeNumber: ep['episode_number'],
                ),
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 130,
                    height: 75,
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      borderRadius: BorderRadius.circular(4),
                      image: stillPath != null
                          ? DecorationImage(
                              image: NetworkImage(
                                'https://image.tmdb.org/t/p/w300$stillPath',
                              ),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: stillPath == null
                        ? const Icon(
                            Icons.play_circle_outline,
                            color: Colors.white24,
                          )
                        : null,
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${ep['episode_number']}. ${ep['name']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${ep['runtime'] ?? 0}m',
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                ep['overview'] ?? 'No description available.',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailedStats() {
    final budget = _movieDetails!['budget'] ?? 0;
    final tagline = _movieDetails!['tagline'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tagline != null && tagline.toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              tagline,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 14,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildStatItem('Status', _movieDetails!['status'] ?? 'N/A'),
            _buildStatItem(
              'Language',
              _movieDetails!['original_language']?.toUpperCase() ?? 'N/A',
            ),
            if (widget.contentType == 'movie')
              _buildStatItem(
                'Budget',
                budget > 0
                    ? '\$${(budget / 1000000).toStringAsFixed(1)}M'
                    : 'N/A',
              )
            else
              _buildStatItem(
                'Episodes',
                '${_movieDetails!['number_of_episodes'] ?? 'N/A'}',
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white24,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this.widget);
  final Widget widget;
  @override
  double get minExtent => 75;
  @override
  double get maxExtent => 75;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Container(
    color: Colors.black,
    height: 75,
    alignment: Alignment.center,
    child: widget,
  );
  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => true;
}
