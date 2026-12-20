import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api_service.dart';
import 'firebase_service.dart';

class EpisodeDetailScreen extends StatefulWidget {
  final int tvId;
  final int seasonNumber;
  final int episodeNumber;
  final int? fallbackRuntime;

  const EpisodeDetailScreen({
    super.key,
    required this.tvId,
    required this.seasonNumber,
    required this.episodeNumber,
    this.fallbackRuntime,
  });

  @override
  State<EpisodeDetailScreen> createState() => _EpisodeDetailScreenState();
}

class _EpisodeDetailScreenState extends State<EpisodeDetailScreen> {
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();
  Map<String, dynamic>? _episodeDetails;
  Map<String, dynamic>? _watchProviders;
  List<dynamic> _images = [];
  bool _isLoading = true;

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchData());
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final details = await _apiService.fetchEpisodeDetails(
        widget.tvId,
        widget.seasonNumber,
        widget.episodeNumber,
      );
      final imagesData = await _apiService.fetchEpisodeImages(
        widget.tvId,
        widget.seasonNumber,
        widget.episodeNumber,
      );
      final providers = await _apiService.fetchWatchProviders(
        'tv',
        widget.tvId,
      );

      if (mounted) {
        setState(() {
          _episodeDetails = details;
          _images = imagesData['stills'] ?? [];
          _watchProviders = providers['results']?['IN'];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadTrailer() async {
    try {
      final data = await _apiService.fetchVideos('tv', widget.tvId);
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

  void _showWatchModal() {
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
            const SizedBox(height: 20),
            const Text(
              'WHERE DID YOU WATCH?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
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
                        if (_episodeDetails != null) {
                          final episodeId =
                              widget.tvId * 100000 +
                              widget.seasonNumber * 1000 +
                              widget.episodeNumber;
                          await _firebaseService.logWatchSession(
                            id: episodeId,
                            type: 'episode',
                            platform: p['name'],
                            details: _episodeDetails!,
                          );
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Logged session on ${p['name']}'),
                                backgroundColor: Colors.green,
                              ),
                            );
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
          : _episodeDetails == null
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
                    onPressed: _fetchData,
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
                        _buildActionButtons(),
                        const SizedBox(height: 25),
                        _buildWatchHistorySection(),
                        const SizedBox(height: 20),
                        _buildMetadataRow(),
                        const SizedBox(height: 15),
                        Text(
                          _episodeDetails!['overview'] ??
                              'No overview available.',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildWatchProviders(),
                        const SizedBox(height: 30),
                        if (_images.isNotEmpty) _buildImageGallery(),
                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildAppBar() {
    final stillPath = _episodeDetails!['still_path'];
    return SliverAppBar(
      expandedHeight: 250,
      backgroundColor: Colors.black,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircleAvatar(
          backgroundColor: Colors.black54,
          child: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (stillPath != null)
              Image.network(
                'https://image.tmdb.org/t/p/original$stillPath',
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
          ],
        ),
      ),
    );
  }

  Widget _buildTitleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SEASON ${widget.seasonNumber} · EPISODE ${widget.episodeNumber}',
          style: const TextStyle(
            color: Colors.amber,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _episodeDetails!['name']?.toString().toUpperCase() ?? 'UNKNOWN',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    final episodeId =
        widget.tvId * 100000 +
        widget.seasonNumber * 1000 +
        widget.episodeNumber;
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _firebaseService.getWatchHistory(episodeId),
      builder: (context, snapshot) {
        final hasWatched = snapshot.hasData && snapshot.data != null;

        return Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _showWatchModal,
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

  Widget _buildWatchHistorySection() {
    final episodeId =
        widget.tvId * 100000 +
        widget.seasonNumber * 1000 +
        widget.episodeNumber;
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _firebaseService.getWatchHistory(episodeId),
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

  Widget _buildMetadataRow() {
    final airDate = _episodeDetails!['air_date']?.split('-')[0] ?? 'N/A';
    final vote = _episodeDetails!['vote_average']?.toStringAsFixed(1) ?? '0.0';
    final runtime = _episodeDetails!['runtime'] ?? widget.fallbackRuntime ?? 0;

    return Row(
      children: [
        Text(
          airDate,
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
        Text(
          '${runtime}m',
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
            height: 40,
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
                    width: 120,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(10),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Tooltip(
                      message: p['provider_name'],
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.network(
                          'https://image.tmdb.org/t/p/w154${p['logo_path']}',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(Icons.tv, color: Colors.white24),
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

  Widget _buildImageGallery() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'GALLERY',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 15),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _images.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final img = _images[index];
              return ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  'https://image.tmdb.org/t/p/w500${img['file_path']}',
                  fit: BoxFit.cover,
                  width: 250,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
