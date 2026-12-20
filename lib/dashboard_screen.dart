import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'api_service.dart';
import 'firebase_service.dart';
import 'movie_detail_screen.dart';
import 'movie_model.dart';
import 'profile_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  int _selectedIndex = 0;
  late TabController _tabController;
  final ApiService _apiService = ApiService();
  final FirebaseService _firebaseService = FirebaseService();

  final List<Movie> _movies = [];
  List<Movie> _trendingMovies = [];
  final List<Movie> _discoverMovies = [];
  final List<Movie> _searchResults = [];
  final List<Movie> _upcomingMovies = [];
  List<dynamic> _genres = [];

  int _currentPage = 1;
  int _discoverPage = 1;
  int _searchPage = 1;
  int _upcomingPage = 1;
  int? _selectedGenreId;
  int _totalPages = 1;
  int _discoverTotalPages = 1;
  int _searchTotalPages = 1;
  int _upcomingTotalPages = 1;

  bool _isLoading = false;
  bool _isTrendingLoading = false;
  bool _isDiscoverLoading = false;
  bool _isGenresLoading = false;
  bool _isSearchLoading = false;
  bool _isUpcomingLoading = false;
  bool _isSearching = false;

  String _homeType = 'movie';
  String _libraryType = 'movie';
  String _discoverType = 'movie';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    _initializeData();
  }

  Future<void> _performSearch(String query, {int page = 1}) async {
    if (query.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults.clear();
      });
      return;
    }
    setState(() {
      _isSearching = true;
      _isSearchLoading = true;
      _searchPage = page;
    });
    try {
      final data = await _apiService.searchMulti(query, page);
      final List results = data['results'] ?? [];
      if (mounted) {
        setState(() {
          _searchResults.clear();
          _searchResults.addAll(
            results
                .where(
                  (m) => m['media_type'] == 'movie' || m['media_type'] == 'tv',
                )
                .map((m) => Movie.fromJson(m))
                .toList(),
          );
          _searchTotalPages = data['total_pages'] ?? 1;
          _isSearchLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isSearchLoading = false);
    }
  }

  Future<void> _initializeData() async {
    final language = await _firebaseService.getLanguage();
    setState(() {
      _isLoading = false;
      _isTrendingLoading = false;
      _isDiscoverLoading = false;
      _movies.clear();
      _trendingMovies.clear();
      _discoverMovies.clear();
      _currentPage = 1;
      _discoverPage = 1;
      _isSearching = false;
      _searchController.clear();
    });
    _fetchGenres();
    _fetchTrending(languageCode: language);
    _fetchDiscover(page: 1, languageCode: language);
    _fetchDiscoverTab(page: 1, languageCode: language);
    _fetchUpcomingMovies(page: 1);
  }

  Future<void> _fetchUpcomingMovies({int page = 1}) async {
    if (mounted) setState(() => _isUpcomingLoading = true);
    try {
      final data = await _apiService.fetchUpcoming(_libraryType, page);
      final List results = data['results'] ?? [];
      final List<Movie> newMovies = results
          .map((json) => Movie.fromJson(json))
          .toList();
      if (mounted) {
        setState(() {
          if (page == 1) _upcomingMovies.clear();
          _upcomingMovies.addAll(newMovies);
          _upcomingPage = page;
          _upcomingTotalPages = data['total_pages'] ?? 1;
          _isUpcomingLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isUpcomingLoading = false);
    }
  }

  Future<void> _fetchGenres() async {
    if (mounted) setState(() => _isGenresLoading = true);
    try {
      final data = await _apiService.fetchGenres(_discoverType);
      if (mounted) {
        setState(() {
          _genres = data['genres'] ?? [];
          _isGenresLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isGenresLoading = false);
    }
  }

  Future<void> _fetchTrending({String? languageCode}) async {
    final lang = languageCode ?? await _firebaseService.getLanguage();
    if (mounted) setState(() => _isTrendingLoading = true);
    try {
      final timeWindow = _homeType == 'tv' ? 'week' : 'day';
      Map<String, dynamic> data;
      if (lang == 'en') {
        data = await _apiService.fetchTrending(
          _homeType,
          1,
          timeWindow: timeWindow,
        );
      } else {
        data = await _apiService.fetchDiscover(
          _homeType,
          1,
          languageCode: lang,
        );
      }
      final List<dynamic> results = data['results'] ?? [];
      final List<Movie> newMovies = results
          .map((json) => Movie.fromJson(json))
          .toList();
      if (mounted) {
        setState(() {
          _trendingMovies = newMovies;
          _isTrendingLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isTrendingLoading = false);
    }
  }

  Future<void> _fetchDiscover({int page = 1, String? languageCode}) async {
    final lang = languageCode ?? await _firebaseService.getLanguage();
    if (mounted) setState(() => _isLoading = true);
    try {
      final data = await _apiService.fetchDiscover(
        _libraryType,
        page,
        languageCode: lang,
        region: 'IN',
      );
      final List results = data['results'] ?? [];
      if (results.length == 20) {
        final nextData = await _apiService.fetchDiscover(
          _libraryType,
          page + 1,
          languageCode: lang,
          region: 'IN',
        );
        final List nextResults = nextData['results'] ?? [];
        if (nextResults.isNotEmpty) results.add(nextResults[0]);
      }
      final List<Movie> newMovies = results
          .map((json) => Movie.fromJson(json))
          .toList();
      if (mounted) {
        setState(() {
          _movies.clear();
          _movies.addAll(newMovies);
          _currentPage = page;
          _totalPages = data['total_pages'] ?? 1;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchDiscoverTab({int page = 1, String? languageCode}) async {
    final lang = languageCode ?? await _firebaseService.getLanguage();
    if (mounted) setState(() => _isDiscoverLoading = true);
    try {
      final data = await _apiService.fetchDiscover(
        _discoverType,
        page,
        genreId: _selectedGenreId,
        languageCode: lang,
      );
      final List results = data['results'] ?? [];
      if (results.length == 20) {
        final nextData = await _apiService.fetchDiscover(
          _discoverType,
          page + 1,
          genreId: _selectedGenreId,
          languageCode: lang,
        );
        final List nextResults = nextData['results'] ?? [];
        if (nextResults.isNotEmpty) results.add(nextResults[0]);
      }
      final List<Movie> newMovies = results
          .map((json) => Movie.fromJson(json))
          .toList();
      if (mounted) {
        setState(() {
          _discoverMovies.clear();
          _discoverMovies.addAll(newMovies);
          _discoverPage = page;
          _discoverTotalPages = data['total_pages'] ?? 1;
          _isDiscoverLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isDiscoverLoading = false);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: _buildBodyContent()),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.black,
        selectedItemColor: Colors.white,
        unselectedItemColor: Colors.white38,
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.video_library_rounded),
            label: 'Library',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore_rounded),
            label: 'Discover',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Stats',
          ),
        ],
      ),
    );
  }

  Widget _buildBodyContent() {
    switch (_selectedIndex) {
      case 0:
        return _buildHomeTab();
      case 1:
        return _buildLibraryTab();
      case 2:
        return _buildDiscoverTab();
      case 3:
        return _buildStatsTab();
      default:
        return const Center(
          child: Text('Coming Soon', style: TextStyle(color: Colors.white)),
        );
    }
  }

  Widget _buildHomeTab() {
    return StreamBuilder<Map<String, dynamic>>(
      stream: _firebaseService.getLibraryStats(),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? {};
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 25),
                _buildStatsRow(stats),
                const SizedBox(height: 30),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'TRENDING THIS WEEK',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    _buildTypeDropdown(_homeType, (val) {
                      if (val != null) {
                        setState(() {
                          _homeType = val;
                          _trendingMovies.clear();
                        });
                        _fetchTrending();
                      }
                    }),
                  ],
                ),
                const SizedBox(height: 20),
                _buildTrendingGrid(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLibraryTab() {
    return NestedScrollView(
      headerSliverBuilder: (context, innerBoxIsScrolled) {
        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Library',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  _buildTypeDropdown(_libraryType, (val) {
                    if (val != null) {
                      setState(() {
                        _libraryType = val;
                        _movies.clear();
                        _currentPage = 1;
                      });
                      _fetchDiscover(page: 1);
                      _fetchUpcomingMovies(page: 1);
                    }
                  }),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _SliverAppBarDelegate(
              Column(
                children: [
                  const SizedBox(height: 10),
                  TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    indicatorColor: Colors.white,
                    indicatorSize: TabBarIndicatorSize.label,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white38,
                    dividerColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    tabs: const [
                      Tab(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('All'),
                        ),
                      ),
                      Tab(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('Watched'),
                        ),
                      ),
                      Tab(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('Rewatch'),
                        ),
                      ),
                      Tab(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('Bucket List'),
                        ),
                      ),
                      Tab(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('Favorite'),
                        ),
                      ),
                      Tab(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text('Upcoming'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ];
      },
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildMovieGrid(
            movies: _movies,
            type: _libraryType,
            isLoading: _isLoading,
            currentPage: _currentPage,
            totalPages: _totalPages,
            onPageChanged: (p) => _fetchDiscover(page: p),
          ),
          _buildLocalStreamGrid(
            _firebaseService.getWatchHistoryStream(),
            icon: Icons.check_circle_outline_rounded,
            title: 'No Movies Watched',
            subtitle: 'Start logging your sessions to see them here.',
          ),
          _buildLocalStreamGrid(
            _firebaseService.getWatchHistoryStream(),
            icon: Icons.replay_rounded,
            title: 'No Rewatches Yet',
            subtitle: 'Movies you watch more than once will appear here.',
            filter: (data) => (data['sessions'] as List? ?? []).length > 1,
          ),
          _buildLocalStreamGrid(
            _firebaseService.getWatchlistStream(),
            icon: Icons.bookmark_add_rounded,
            title: 'Bucket List is Clear',
            subtitle: 'Add stories you want to explore later.',
          ),
          _buildFavoritesTab(),
          _buildUpcomingTab(),
        ],
      ),
    );
  }

  Widget _buildUpcomingTab() {
    return _buildMovieGrid(
      movies: _upcomingMovies,
      type: _libraryType,
      isLoading: _isUpcomingLoading,
      currentPage: _upcomingPage,
      totalPages: _upcomingTotalPages,
      onPageChanged: (p) => _fetchUpcomingMovies(page: p),
    );
  }

  Widget _buildLocalStreamGrid(
    Stream<List<Map<String, dynamic>>> stream, {
    required IconData icon,
    required String title,
    required String subtitle,
    bool Function(Map<String, dynamic>)? filter,
  }) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildCinematicPlaceholder(
            icon: Icons.error_outline_rounded,
            title: 'Vault Connection Lost',
            subtitle: 'We couldn\'t reach your library.',
          );
        }
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        final allItems = snapshot.data ?? [];
        final items = allItems.where((data) {
          final type = data['type'] ?? 'movie';
          if (filter != null && !filter(data)) return false;
          if (_libraryType == 'tv') {
            return type == 'tv' || type == 'episode' || type == 'season';
          }
          return type == 'movie';
        }).toList();
        if (items.isEmpty) {
          return _buildCinematicPlaceholder(
            icon: icon,
            title: title,
            subtitle: subtitle,
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 0.65,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final data = items[index];
            final movie = Movie(
              id: data['id'] ?? 0,
              title: data['title'] ?? data['name'] ?? 'Unknown',
              posterPath: data['poster_path'] ?? data['still_path'] ?? '',
              releaseDate: '',
              voteAverage: 0,
              overview: '',
            );
            return _buildMovieCard(movie, data['type'] ?? 'movie');
          },
        );
      },
    );
  }

  Widget _buildFavoritesTab() {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _firebaseService.getFavoritesStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _buildPlaceholder('Error loading data');
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        final allItems = snapshot.data ?? [];
        final favItems = allItems.where((data) {
          final type = data['type'] ?? 'movie';
          if (_libraryType == 'tv') {
            return type == 'tv' || type == 'episode' || type == 'season';
          }
          return type == 'movie';
        }).toList();
        if (favItems.isEmpty) {
          return _buildCinematicPlaceholder(
            icon: Icons.favorite_rounded,
            title: 'Cinematic Soulmates',
            subtitle: 'Heart the movies you love.',
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            childAspectRatio: 0.65,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
          ),
          itemCount: favItems.length,
          itemBuilder: (context, index) {
            final data = favItems[index];
            final movie = Movie(
              id: data['id'] ?? 0,
              title: data['title'] ?? data['name'] ?? 'Unknown',
              posterPath: data['poster_path'] ?? data['still_path'] ?? '',
              releaseDate: '',
              voteAverage: 0,
              overview: '',
            );
            return _buildMovieCard(movie, data['type'] ?? 'movie');
          },
        );
      },
    );
  }

  Widget _buildDiscoverTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isSearching ? 'Results' : 'Discover',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (!_isSearching)
                _buildTypeDropdown(_discoverType, (val) {
                  if (val != null) {
                    setState(() {
                      _discoverType = val;
                      _discoverMovies.clear();
                      _discoverPage = 1;
                      _selectedGenreId = null;
                    });
                    _fetchGenres();
                    _fetchDiscoverTab(page: 1);
                  }
                }),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _searchController,
            onChanged: (val) => _performSearch(val, page: 1),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search shows & Movies',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon: const Icon(Icons.search, color: Colors.white38),
              suffixIcon: _isSearching
                  ? IconButton(
                      icon: const Icon(Icons.close, color: Colors.white38),
                      onPressed: () {
                        _searchController.clear();
                        _performSearch('', page: 1);
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFF1E1E1E),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 20,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (!_isSearching) ...[const SizedBox(height: 15), _buildGenreTabBar()],
        const SizedBox(height: 10),
        Expanded(
          child: _isSearching
              ? _buildMovieGrid(
                  movies: _searchResults,
                  type: 'movie',
                  isLoading: _isSearchLoading,
                  currentPage: _searchPage,
                  totalPages: _searchTotalPages,
                  onPageChanged: (p) =>
                      _performSearch(_searchController.text, page: p),
                )
              : _buildMovieGrid(
                  movies: _discoverMovies,
                  type: _discoverType,
                  isLoading: _isDiscoverLoading,
                  currentPage: _discoverPage,
                  totalPages: _discoverTotalPages,
                  onPageChanged: (p) => _fetchDiscoverTab(page: p),
                ),
        ),
      ],
    );
  }

  Widget _buildGenreTabBar() {
    if (_isGenresLoading) return const SizedBox(height: 35);
    return SizedBox(
      height: 35,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: _genres.length + 1,
        separatorBuilder: (c, i) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final bool isAll = index == 0;
          final genre = isAll ? null : _genres[index - 1];
          final bool isSelected = isAll
              ? _selectedGenreId == null
              : _selectedGenreId == genre['id'];
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedGenreId = isAll ? null : genre['id'];
                _discoverMovies.clear();
                _discoverPage = 1;
              });
              _fetchDiscoverTab(page: 1);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.white.withAlpha(20),
                borderRadius: BorderRadius.circular(20),
                border: isSelected ? null : Border.all(color: Colors.white24),
              ),
              child: Center(
                child: Text(
                  isAll ? 'All' : genre['name'],
                  style: TextStyle(
                    color: isSelected ? Colors.black : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeDropdown(String value, Function(String?) onChanged) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: DropdownButton<String>(
        value: value,
        dropdownColor: const Color(0xFF1E1E1E),
        underline: const SizedBox(),
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: Colors.white54,
          size: 18,
        ),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
        onChanged: onChanged,
        items: const [
          DropdownMenuItem(value: 'movie', child: Text('Movies')),
          DropdownMenuItem(value: 'tv', child: Text('Series')),
        ],
      ),
    );
  }

  Widget _buildStatsTab() {
    return StreamBuilder<Map<String, dynamic>>(
      stream: _firebaseService.getLibraryStats(),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? {};
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your Stats',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 25),
              _buildMainWatchTimeCard(stats['watchTimeHrs'] ?? '0.0'),
              const SizedBox(height: 25),
              _buildWatchTimeBreakdown(
                stats['movieMinutes'] ?? 0,
                stats['tvMinutes'] ?? 0,
              ),
              const SizedBox(height: 25),
              _buildCompletionCard(stats['completionRate'] ?? 0.0),
              const SizedBox(height: 35),

              _buildSectionTitle('Episodes Logged'),
              _buildEpisodeMilestone(stats['episodes'] ?? 0),
              const SizedBox(height: 35),

              _buildSectionTitle('CINEMATIC LEGENDS'),
              _buildHallOfFame(stats['topRewatched'] as List?),
              const SizedBox(height: 35),

              _buildSectionTitle('Language DNA'),
              _buildLanguageDNA(stats['languageStats'] as List?),
              const SizedBox(height: 35),

              _buildSectionTitle('Rewatch Intensity'),
              _buildRewatchIntensity(stats),
              const SizedBox(height: 35),

              _buildSectionTitle('Platform Distribution'),
              _buildPlatformDistribution(stats['platformStats'] as List?),
              const SizedBox(height: 35),

              _buildSectionTitle('Weekly Watch Trends'),
              _buildWeeklyLineChart(stats['weeklyData'] as Map<int, int>?),
              const SizedBox(height: 35),

              _buildSectionTitle('Bucket List Status'),
              _buildBucketListDashboard(stats),
              const SizedBox(height: 20),
              _buildBucketListChart(stats),
              const SizedBox(height: 35),

              _buildSectionTitle('Recently Favorited'),
              _buildRecentFavorites(stats['recentFavs'] as List?),
              const SizedBox(height: 35),

              _buildSectionTitle('Your Cinema DNA'),
              _buildCinemaArchetype(stats['allFavGenres'] as List?),
              const SizedBox(height: 15),
              _buildFavoriteRadarChart(stats['allFavGenres'] as List?),
              const SizedBox(height: 25),
              _buildGenreDNAChips(stats['allFavGenres'] as List?),
              const SizedBox(height: 35),

              _buildSectionTitle('Movie Genre Breakdown'),
              _buildFavoriteRadarChart(
                stats['allMovieGenres'] as List?,
                color: Colors.blueAccent,
                label: 'at least 3 movies',
              ),
              const SizedBox(height: 20),
              _buildFullGenreReport(stats['allMovieGenres'] as List?),
              const SizedBox(height: 35),

              _buildSectionTitle('Series Genre Breakdown'),
              _buildFavoriteRadarChart(
                stats['allTvGenres'] as List?,
                color: Colors.pinkAccent,
                label: 'at least 3 series',
              ),
              const SizedBox(height: 20),
              _buildFullGenreReport(stats['allTvGenres'] as List?),
              const SizedBox(height: 50),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRewatchIntensity(Map<String, dynamic> stats) {
    final int mTotal = stats['movies'] ?? 0;
    final int mRewatch = stats['movieRewatch'] ?? 0;
    final int sTotal = stats['series'] ?? 0;
    final int sRewatch = stats['seriesRewatch'] ?? 0;

    final double mRate = mTotal == 0 ? 0.0 : (mRewatch / mTotal) * 100;
    final double sRate = sTotal == 0 ? 0.0 : (sRewatch / sTotal) * 100;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildIntensityCard('Movies', mRate, Colors.blueAccent),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: _buildIntensityCard('Series', sRate, Colors.orangeAccent),
            ),
          ],
        ),
        const SizedBox(height: 25),
        Container(
          height: 200,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(20),
          ),
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (v, m) => Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        v == 0 ? 'MOVIES' : 'SERIES',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              barGroups: [
                _buildIntensityGroup(0, mTotal.toDouble(), mRewatch.toDouble()),
                _buildIntensityGroup(1, sTotal.toDouble(), sRewatch.toDouble()),
              ],
            ),
          ),
        ),
        const SizedBox(height: 15),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildPulseLegend('TOTAL WATCHED', Colors.white.withAlpha(50)),
            const SizedBox(width: 25),
            _buildPulseLegend('REVISITED', Colors.amber),
          ],
        ),
      ],
    );
  }

  Widget _buildIntensityCard(String title, double rate, Color color) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withAlpha(30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '${rate.toInt()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 5),
              const Text(
                'Revisit',
                style: TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  BarChartGroupData _buildIntensityGroup(int x, double total, double rewatch) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: total,
          color: Colors.white.withAlpha(20),
          width: 15,
          borderRadius: BorderRadius.circular(4),
        ),
        BarChartRodData(
          toY: rewatch,
          color: Colors.amber,
          width: 15,
          borderRadius: BorderRadius.circular(4),
        ),
      ],
    );
  }

  Widget _buildHallOfFame(List? items) {
    if (items == null || items.isEmpty)
      return const Text(
        'No legends yet',
        style: TextStyle(color: Colors.white24),
      );
    return Container(
      height: 220, // Increased height to prevent clipping
      child: ListView.separated(
        padding: const EdgeInsets.only(
          bottom: 20,
        ), // Padding at bottom for badge
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (c, i) => const SizedBox(width: 15),
        itemBuilder: (context, index) {
          final item = items[index];
          final int count = (item['sessions'] as List? ?? []).length;
          return GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (c) => MovieDetailScreen(
                  movieId: item['id'],
                  contentType: item['type'] ?? 'movie',
                ),
              ),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 110,
                  height: 160, // Fixed height for poster
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    image: DecorationImage(
                      image: NetworkImage(
                        'https://image.tmdb.org/t/p/w342${item['poster_path'] ?? item['still_path']}',
                      ),
                      fit: BoxFit.cover,
                    ),
                    border: Border.all(
                      color: Colors.amber.withAlpha(50),
                      width: 1,
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15, // Adjusted to be fully visible
                  left: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.amber.withAlpha(100),
                          blurRadius: 10,
                          spreadRadius: -2,
                        ),
                        const BoxShadow(color: Colors.black54, blurRadius: 4),
                      ],
                    ),
                    child: Text(
                      '$count TIMES',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRewatchPulse(Map<String, dynamic> stats) {
    return _buildRewatchIntensity(stats);
  }

  BarChartGroupData _buildPulseGroup(int x, double y1, double y2) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y1 + y2,
          color: Colors.white.withAlpha(20),
          width: 40,
          borderRadius: BorderRadius.circular(8),
          rodStackItems: [
            BarChartRodStackItem(0, y1, Colors.white.withAlpha(40)),
            BarChartRodStackItem(y1, y1 + y2, Colors.amber),
          ],
        ),
      ],
    );
  }

  Widget _buildPulseLegend(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 9,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildLanguageDNA(List? languages) {
    if (languages == null || languages.isEmpty)
      return const SizedBox(
        height: 100,
        child: Center(
          child: Text(
            'No language data',
            style: TextStyle(color: Colors.white24),
          ),
        ),
      );
    return Column(
      children: languages.take(5).map((l) {
        final color = _getLanguageColor(l['lang']);
        final int count = l['count'] as int;
        final int total = languages
            .take(5)
            .fold(0, (sum, item) => sum + (item['count'] as int));
        final double pct = total == 0 ? 0.0 : count / total;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withAlpha(5)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: color.withAlpha(100),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        l['lang'].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${(pct * 100).toInt()}%',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 6,
                  backgroundColor: Colors.white.withAlpha(10),
                  color: color,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Color _getLanguageColor(String code) {
    switch (code) {
      case 'en':
        return Colors.blueAccent;
      case 'hi':
        return Colors.orangeAccent;
      case 'ko':
        return Colors.pinkAccent;
      case 'ja':
        return Colors.redAccent;
      case 'ta':
        return Colors.greenAccent;
      case 'te':
        return Colors.cyanAccent;
      case 'ml':
        return Colors.deepPurpleAccent;
      default:
        return Colors.amber;
    }
  }

  Widget _buildPlatformDistribution(List? platforms) {
    if (platforms == null || platforms.isEmpty) {
      return const SizedBox(
        height: 100,
        child: Center(
          child: Text(
            'No platform data yet',
            style: TextStyle(color: Colors.white24),
          ),
        ),
      );
    }

    final totalSessions = platforms.fold(
      0,
      (sum, p) => sum + (p['count'] as int),
    );

    return Column(
      children: platforms.map((p) {
        final String name = p['name'];
        final int count = p['count'];
        final double pct = totalSessions == 0 ? 0 : count / totalSessions;
        final color = _getPlatformColor(name);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: const Color(0xFF161616),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: color.withAlpha(30)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withAlpha(20),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_getPlatformIcon(name), color: color, size: 16),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                        Text(
                          '$count MOVIES / SERIES',
                          style: TextStyle(
                            color: Colors.white.withAlpha(100),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${(pct * 100).toInt()}%',
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 6,
                  backgroundColor: Colors.white.withAlpha(5),
                  color: color,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Color _getPlatformColor(String name) {
    final n = name.toLowerCase();
    if (n.contains('netflix')) return const Color(0xFFE50914);
    if (n.contains('disney') || n.contains('hotstar'))
      return const Color(0xFF0063E5);
    if (n.contains('prime')) return const Color(0xFF00A8E1);
    if (n.contains('sony')) return const Color(0xFF701FD1);
    if (n.contains('zee')) return const Color(0xFF00B9F1);
    if (n.contains('sun')) return const Color(0xFFFFD700);
    if (n.contains('jio')) return const Color(0xFFD32F2F);
    if (n.contains('download')) return Colors.greenAccent;
    return Colors.amber;
  }

  IconData _getPlatformIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('download')) return Icons.download_done_rounded;
    if (n.contains('cinema') || n.contains('theatre'))
      return Icons.theaters_rounded;
    return Icons.play_circle_fill_rounded;
  }

  Widget _buildEpisodeMilestone(int count) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blueAccent.withAlpha(20),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.playlist_add_check_rounded,
              color: Colors.blueAccent,
              size: 24,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count EPISODES',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'Total series episodes tracked in your hub.',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildMainWatchTimeCard(String watchTime) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white.withAlpha(10), Colors.white.withAlpha(5)],
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(
            '$watchTime hrs',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              fontWeight: FontWeight.w900,
            ),
          ),
          const Text(
            'TOTAL TIME WATCHED',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWatchTimeBreakdown(int movieMins, int tvMins) {
    final total = movieMins + tvMins;
    final moviePct = total == 0 ? 0.0 : movieMins / total;
    final tvPct = total == 0 ? 0.0 : tvMins / total;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Watch Time Breakdown',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                flex: (moviePct * 100).toInt().clamp(1, 100),
                child: Container(
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(6),
                      bottomLeft: Radius.circular(6),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Expanded(
                flex: (tvPct * 100).toInt().clamp(1, 100),
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(50),
                    borderRadius: const BorderRadius.only(
                      topRight: Radius.circular(6),
                      bottomRight: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildLegendItem(
                'Movies',
                Colors.white,
                '${(moviePct * 100).toInt()}%',
              ),
              _buildLegendItem(
                'Series',
                Colors.white.withAlpha(50),
                '${(tvPct * 100).toInt()}%',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color, String value) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildCompletionCard(double rate) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 60,
                height: 60,
                child: CircularProgressIndicator(
                  value: rate,
                  strokeWidth: 8,
                  backgroundColor: Colors.white10,
                  color: Colors.greenAccent,
                ),
              ),
              Text(
                '${(rate * 100).toInt()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Library Efficiency',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Percentage of your watchlist items that you have finished.',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallStatCard(String value, String label) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(15),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _firebaseService.getUserData(),
      builder: (context, snapshot) {
        final name = snapshot.data?['name'] ?? 'Alex Morgan';
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hello,',
                  style: TextStyle(color: Colors.white54, fontSize: 16),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (c) => const ProfileScreen()),
                );
                _initializeData();
              },
              child: const CircleAvatar(
                radius: 25,
                backgroundColor: Colors.white12,
                child: Icon(Icons.person, color: Colors.white, size: 30),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatsRow(Map<String, dynamic> stats) {
    final int shows = stats['series'] ?? 0;
    final int eps = stats['episodes'] ?? 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(stats['movies']?.toString() ?? '0', 'Movies'),
          _buildDivider(),
          _buildStatItem('$shows', 'Series', subValue: '$eps Eps'),
          _buildDivider(),
          _buildStatItem(stats['watchTimeHrs'] ?? '0.0', 'Hrs Watch'),
        ],
      ),
    );
  }

  Widget _buildStatItem(String value, String label, {String? subValue}) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
        if (subValue != null) ...[
          const SizedBox(height: 2),
          Text(
            subValue,
            style: TextStyle(
              color: Colors.amber.withAlpha(150),
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDivider() {
    return Container(height: 30, width: 1, color: Colors.white10);
  }

  Widget _buildTrendingGrid() {
    if (_isTrendingLoading)
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    if (_trendingMovies.isEmpty)
      return _buildPlaceholder('No Trending Content');
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.65,
        crossAxisSpacing: 15,
        mainAxisSpacing: 15,
      ),
      itemCount: _trendingMovies.length > 6 ? 6 : _trendingMovies.length,
      itemBuilder: (context, index) =>
          _buildMovieCard(_trendingMovies[index], _homeType),
    );
  }

  Widget _buildMovieGrid({
    List<Movie>? movies,
    required String type,
    bool isLoading = false,
    required int currentPage,
    required int totalPages,
    required Function(int) onPageChanged,
  }) {
    if (movies == null || movies.isEmpty) {
      if (isLoading)
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      return _buildCinematicPlaceholder(
        icon: _isSearching ? Icons.search_off_rounded : Icons.movie_outlined,
        title: _isSearching ? 'The Script is Missing' : 'The Theater is Empty',
        subtitle: _isSearching
            ? 'Try another title!'
            : 'Explore trending hits in Discover.',
      );
    }
    return Column(
      children: [
        Expanded(
          child: isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(20),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.65,
                    crossAxisSpacing: 15,
                    mainAxisSpacing: 15,
                  ),
                  itemCount: movies.length,
                  itemBuilder: (context, index) =>
                      _buildMovieCard(movies[index], type),
                ),
        ),
        _buildNumberedPagination(
          currentPage: currentPage,
          totalPages: totalPages,
          onPageChanged: onPageChanged,
        ),
      ],
    );
  }

  Widget _buildNumberedPagination({
    required int currentPage,
    required int totalPages,
    required Function(int) onPageChanged,
  }) {
    if (totalPages <= 1) return const SizedBox.shrink();
    List<int> pages = [];
    if (totalPages <= 5) {
      pages = List.generate(totalPages, (i) => i + 1);
    } else {
      if (currentPage <= 3) {
        pages = [1, 2, 3, 4, 5];
      } else if (currentPage >= totalPages - 2) {
        pages = [
          totalPages - 4,
          totalPages - 3,
          totalPages - 2,
          totalPages - 1,
          totalPages,
        ];
      } else {
        pages = [
          currentPage - 2,
          currentPage - 1,
          currentPage,
          currentPage + 1,
          currentPage + 2,
        ];
      }
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
      decoration: const BoxDecoration(
        color: Colors.black,
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildPageButton(
              label: 'Prev',
              onTap: currentPage > 1
                  ? () => onPageChanged(currentPage - 1)
                  : null,
              isActive: false,
            ),
            const SizedBox(width: 5),
            ...pages.map(
              (p) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _buildPageButton(
                  label: p.toString(),
                  onTap: () => onPageChanged(p),
                  isActive: p == currentPage,
                ),
              ),
            ),
            const SizedBox(width: 5),
            _buildPageButton(
              label: 'Next',
              onTap: currentPage < totalPages
                  ? () => onPageChanged(currentPage + 1)
                  : null,
              isActive: false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageButton({
    required String label,
    VoidCallback? onTap,
    required bool isActive,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.white.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isActive ? Colors.white : Colors.white24),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.black : Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildMovieCard(Movie movie, String type) {
    return GestureDetector(
      onTap: () {
        String effectiveType = type;
        if (_isSearching) {
          effectiveType = movie.title.isNotEmpty ? 'movie' : 'tv';
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailScreen(
              movieId: movie.id,
              contentType: effectiveType,
            ),
          ),
        );
      },
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              color: const Color(0xFF1E1E1E),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.network(
                movie.posterUrl,
                fit: BoxFit.cover,
                cacheWidth: 300,
                loadingBuilder: (c, ch, lp) {
                  if (lp == null) return ch;
                  return Container(
                    color: Colors.white10,
                    child: const Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white24,
                          strokeWidth: 2,
                        ),
                      ),
                    ),
                  );
                },
                errorBuilder: (c, e, st) =>
                    const Icon(Icons.movie, color: Colors.white24),
              ),
            ),
          ),
          Positioned(
            top: 5,
            left: 5,
            child: StreamBuilder<bool>(
              stream: _firebaseService.isWatched(movie.id),
              builder: (c, s) {
                if (s.data == true) {
                  return Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Colors.greenAccent,
                      size: 16,
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
          Positioned(
            top: 5,
            right: 5,
            child: StreamBuilder<bool>(
              stream: _firebaseService.isFavorited(movie.id),
              builder: (c, s) {
                if (s.data == true) {
                  return Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.favorite,
                      color: Colors.redAccent,
                      size: 16,
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCinematicPlaceholder({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Colors.amber.withAlpha(30), Colors.transparent],
                ),
              ),
              child: Icon(icon, size: 64, color: Colors.amber.withAlpha(180)),
            ),
            const SizedBox(height: 24),
            Text(
              title.toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withAlpha(120),
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(height: 30),
            Container(
              width: 40,
              height: 2,
              decoration: BoxDecoration(
                color: Colors.amber.withAlpha(100),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder(String text) {
    return Center(
      child: Text(text, style: const TextStyle(color: Colors.white54)),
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

Widget _buildWeeklyLineChart(Map<int, int>? data) {
  if (data == null) return const SizedBox(height: 150);
  final List<FlSpot> spots = [];
  for (int i = 1; i <= 7; i++) {
    spots.add(FlSpot(i.toDouble(), (data[i] ?? 0) / 60.0));
  }
  return Container(
    height: 200,
    padding: const EdgeInsets.only(right: 20, top: 20, bottom: 10),
    decoration: BoxDecoration(
      color: const Color(0xFF1E1E1E),
      borderRadius: BorderRadius.circular(20),
    ),
    child: LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (val, meta) {
                const days = [
                  '',
                  'Mon',
                  'Tue',
                  'Wed',
                  'Thu',
                  'Fri',
                  'Sat',
                  'Sun',
                ];
                final int index = val.toInt();
                if (index < 1 || index > 7) return const SizedBox.shrink();

                // Only show labels for integer values to avoid duplication
                if (val != index.toDouble()) return const SizedBox.shrink();

                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: Text(
                    days[index],
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              reservedSize: 30,
              showTitles: true,
              getTitlesWidget: (val, meta) => Text(
                '${val.toInt()}h',
                style: const TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.greenAccent,
            barWidth: 4,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [Colors.greenAccent.withAlpha(50), Colors.transparent],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _buildFavoriteRadarChart(
  List? genres, {
  Color color = Colors.amber,
  String label = 'at least 3 items',
}) {
  if (genres == null || genres.length < 3)
    return SizedBox(
      height: 100,
      child: Center(
        child: Text(
          'Log $label to unlock Radar Chart',
          style: const TextStyle(color: Colors.white24, fontSize: 12),
        ),
      ),
    );
  final topGenres = genres.take(6).toList();
  return Container(
    height: 280,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFF1E1E1E),
      borderRadius: BorderRadius.circular(25),
    ),
    child: RadarChart(
      RadarChartData(
        dataSets: [
          RadarDataSet(
            fillColor: color.withAlpha(50),
            borderColor: color,
            borderWidth: 2,
            entryRadius: 3,
            dataEntries: topGenres
                .map((e) => RadarEntry(value: (e['count'] as int).toDouble()))
                .toList(),
          ),
        ],
        radarBackgroundColor: Colors.transparent,
        borderData: FlBorderData(show: false),
        radarBorderData: const BorderSide(color: Colors.white10),
        titlePositionPercentageOffset: 0.2,
        titleTextStyle: const TextStyle(
          color: Colors.white54,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
        getTitle: (index, angle) =>
            RadarChartTitle(text: topGenres[index]['name'], angle: angle),
        tickCount: 3,
        ticksTextStyle: const TextStyle(color: Colors.transparent),
        gridBorderData: const BorderSide(color: Colors.white10, width: 1),
      ),
    ),
  );
}

Widget _buildFullGenreReport(List? genres) {
  if (genres == null || genres.isEmpty)
    return const Text(
      'No genre data available',
      style: TextStyle(color: Colors.white24),
    );
  return Column(
    children: genres
        .map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      g['name'],
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${g['count']} items (${(g['percentage'] * 100).toInt()}%)',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: g['percentage'],
                  backgroundColor: Colors.white.withAlpha(10),
                  color: Colors.white70,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          ),
        )
        .toList(),
  );
}

Widget _buildCinemaArchetype(List? genres) {
  if (genres == null || genres.isEmpty) return const SizedBox.shrink();
  final topGenre = genres[0]['name'];
  String archetype = "The Cinematic Explorer";
  String description =
      "You have a diverse taste and love exploring all kinds of stories.";
  switch (topGenre) {
    case 'Action':
      archetype = "The Action Aficionado";
      description = "Adrenaline is your middle name. You live for the thrills.";
      break;
    case 'Comedy':
      archetype = "The Laughter Seeker";
      description = "You believe a day without laughter is a day wasted.";
      break;
    case 'Drama':
      archetype = "The Soul Searcher";
      description = "You're drawn to deep, meaningful stories.";
      break;
    case 'Science Fiction':
      archetype = "The Future Voyager";
      description = "Your mind is always in the stars.";
      break;
    case 'Horror':
      archetype = "The Thrill Chaser";
      description = "You love the edge-of-your-seat excitement.";
      break;
  }
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [Colors.amber.withAlpha(40), Colors.transparent],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.amber.withAlpha(30)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          archetype.toUpperCase(),
          style: const TextStyle(
            color: Colors.amber,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

Color _getGenreColor(String name) {
  switch (name) {
    case 'Action':
      return Colors.redAccent;
    case 'Comedy':
      return Colors.orangeAccent;
    case 'Drama':
      return Colors.blueAccent;
    case 'Science Fiction':
      return Colors.cyanAccent;
    case 'Horror':
      return Colors.deepPurpleAccent;
    case 'Adventure':
      return Colors.greenAccent;
    case 'Animation':
      return Colors.pinkAccent;
    case 'Crime':
      return Colors.grey;
    case 'Fantasy':
      return Colors.indigoAccent;
    case 'Thriller':
      return Colors.tealAccent;
    case 'Documentary':
      return Colors.brown;
    case 'Mystery':
      return Colors.limeAccent;
    case 'Romance':
      return Colors.pink;
    case 'War':
      return Colors.blueGrey;
    case 'Western':
      return Colors.deepOrange;
    default:
      return Colors.amber;
  }
}

Widget _buildGenreDNAChips(List? genres) {
  if (genres == null || genres.isEmpty) return const SizedBox.shrink();
  return Wrap(
    spacing: 10,
    runSpacing: 10,
    children: genres.map((g) {
      final color = _getGenreColor(g['name']);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withAlpha(40)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 3,
              height: 15,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
                boxShadow: [
                  BoxShadow(
                    color: color.withAlpha(100),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              g['name'],
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '×${g['count']}',
              style: TextStyle(
                color: Colors.white.withAlpha(100),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }).toList(),
  );
}

Widget _buildRecentFavorites(List? recentFavs) {
  if (recentFavs == null || recentFavs.isEmpty)
    return const Text(
      'No favorites yet',
      style: TextStyle(color: Colors.white24),
    );
  return SizedBox(
    height: 150,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: recentFavs.length,
      separatorBuilder: (c, i) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final fav = recentFavs[index];
        final type = fav['type'] ?? 'movie';
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (c) =>
                  MovieDetailScreen(movieId: fav['id'], contentType: type),
            ),
          ),
          child: Container(
            width: 100,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              image: DecorationImage(
                image: NetworkImage(
                  'https://image.tmdb.org/t/p/w185${fav['poster_path'] ?? fav['still_path']}',
                ),
                fit: BoxFit.cover,
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _buildBucketListChart(Map<String, dynamic> stats) {
  final int pending = stats['watchlist'] ?? 0;
  final int completed = (stats['movies'] ?? 0) + (stats['series'] ?? 0);
  final int total = pending + completed;
  if (total == 0) return const SizedBox.shrink();
  return Container(
    height: 180,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: const Color(0xFF1E1E1E),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 2,
          child: PieChart(
            PieChartData(
              sectionsSpace: 4,
              centerSpaceRadius: 35,
              sections: [
                PieChartSectionData(
                  value: pending.toDouble(),
                  title: '',
                  color: Colors.white.withAlpha(50),
                  radius: 12,
                ),
                PieChartSectionData(
                  value: completed.toDouble(),
                  title: '',
                  color: Colors.greenAccent,
                  radius: 15,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          flex: 3,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildChartLegend('Completed', Colors.greenAccent, completed),
              const SizedBox(height: 12),
              _buildChartLegend(
                'Still in Bucket',
                Colors.white.withAlpha(50),
                pending,
              ),
              const Divider(height: 25, color: Colors.white12),
              Text(
                'Total Managed: $total',
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _buildChartLegend(String label, Color color, int count) {
  return Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      Text(
        count.toString(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    ],
  );
}

Widget _buildBucketListDashboard(Map<String, dynamic> stats) {
  return Row(
    children: [
      Expanded(
        child: _buildSmallStatCard(
          stats['watchlist']?.toString() ?? '0',
          'Pending in Bucket',
        ),
      ),
      const SizedBox(width: 15),
      Expanded(
        child: _buildSmallStatCard(
          '${((stats['completionRate'] ?? 0.0) * 100).toInt()}%',
          'Completion Velocity',
        ),
      ),
    ],
  );
}

Widget _buildSmallStatCard(String value, String label) {
  return Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: const Color(0xFF1E1E1E),
      borderRadius: BorderRadius.circular(15),
    ),
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}
