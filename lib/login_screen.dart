import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';
import 'dashboard_screen.dart';

class GetStartedScreen extends StatefulWidget {
  const GetStartedScreen({super.key});

  @override
  State<GetStartedScreen> createState() => _GetStartedScreenState();
}

class LoginScreen extends GetStartedScreen {
  const LoginScreen({super.key});
}

class _GetStartedScreenState extends State<GetStartedScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late ScrollController _scrollController1;
  late ScrollController _scrollController2;
  late ScrollController _scrollController3;

  final ApiService _apiService = ApiService();
  List<String> _trendingPosters = [];
  Timer? _scrollTimer;

  @override
  void initState() {
    super.initState();
    _scrollController1 = ScrollController();
    _scrollController2 = ScrollController();
    _scrollController3 = ScrollController();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );

    _fetchTrendingPosters();
    _fadeController.forward();
  }

  Future<void> _fetchTrendingPosters() async {
    try {
      final data = await _apiService.fetchTrending('movie', 1);
      final List results = data['results'] ?? [];
      if (mounted) {
        setState(() {
          _trendingPosters = results
              .map((m) => 'https://image.tmdb.org/t/p/w342${m['poster_path']}')
              .where((url) => !url.contains('null'))
              .toList();
        });
        if (_trendingPosters.length >= 18) {
          _startAutoScroll();
        }
      }
    } catch (e) {
      debugPrint('Error fetching posters: $e');
    }
  }

  void _startAutoScroll() {
    _scrollTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (_scrollController1.hasClients) {
        _scrollController1.animateTo(
          _scrollController1.offset + 1,
          duration: const Duration(milliseconds: 50),
          curve: Curves.linear,
        );
        if (_scrollController1.offset >=
            _scrollController1.position.maxScrollExtent) {
          _scrollController1.jumpTo(0);
        }
      }
      if (_scrollController2.hasClients) {
        _scrollController2.animateTo(
          _scrollController2.offset + 1.5,
          duration: const Duration(milliseconds: 50),
          curve: Curves.linear,
        );
        if (_scrollController2.offset >=
            _scrollController2.position.maxScrollExtent) {
          _scrollController2.jumpTo(0);
        }
      }
      if (_scrollController3.hasClients) {
        _scrollController3.animateTo(
          _scrollController3.offset + 0.8,
          duration: const Duration(milliseconds: 50),
          curve: Curves.linear,
        );
        if (_scrollController3.offset >=
            _scrollController3.position.maxScrollExtent) {
          _scrollController3.jumpTo(0);
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollTimer?.cancel();
    _fadeController.dispose();
    _scrollController1.dispose();
    _scrollController2.dispose();
    _scrollController3.dispose();
    super.dispose();
  }

  Future<void> _handleGetStarted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_started', true);
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const DashboardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_trendingPosters.length >= 18)
            Row(
              children: [
                Expanded(
                  child: _buildScrollColumn(
                    _scrollController1,
                    _trendingPosters.sublist(0, 6),
                  ),
                ),
                Expanded(
                  child: _buildScrollColumn(
                    _scrollController2,
                    _trendingPosters.sublist(6, 12),
                  ),
                ),
                Expanded(
                  child: _buildScrollColumn(
                    _scrollController3,
                    _trendingPosters.sublist(12, 18),
                  ),
                ),
              ],
            ),

          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.4, 0.7, 1.0],
                colors: [
                  Colors.black.withAlpha(120),
                  Colors.black.withAlpha(160),
                  Colors.black.withAlpha(220),
                  Colors.black,
                ],
              ),
            ),
          ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
            child: Container(color: Colors.transparent),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(height: 20),

                    Column(
                      children: [
                        const Text(
                          'MY MOVIE',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                            letterSpacing: 8,
                            fontWeight: FontWeight.w300,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 10),
                            ],
                          ),
                        ),
                        const Text(
                          'HUB',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 72,
                            height: 1.0,
                            letterSpacing: -2,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 20),
                              Shadow(
                                color: Colors.amber,
                                blurRadius: 40,
                                offset: Offset(0, 0),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: 50,
                          height: 3,
                          decoration: BoxDecoration(
                            color: Colors.amber,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.amber.withAlpha(200),
                                blurRadius: 15,
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 25),
                        const Text(
                          'Track movies & TV shows, log watch sessions, and explore cinema with zero connection required.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.5,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),

                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: _handleGetStarted,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber,
                            foregroundColor: Colors.black,
                            elevation: 10,
                            shadowColor: Colors.amber.withAlpha(150),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'GET STARTED',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                ),
                              ),
                              SizedBox(width: 10),
                              Icon(Icons.arrow_forward_rounded, size: 22),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScrollColumn(
    ScrollController controller,
    List<String> posters,
  ) {
    return ListView.builder(
      controller: controller,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        final posterUrl = posters[index % posters.length];
        return Padding(
          padding: const EdgeInsets.all(6.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              posterUrl,
              fit: BoxFit.cover,
              height: 180,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 180,
                color: Colors.white10,
                child: const Icon(Icons.movie, color: Colors.white24),
              ),
            ),
          ),
        );
      },
    );
  }
}
