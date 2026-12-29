import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/news_model.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _opacityAnimation;
  late final Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _rotationAnimation = Tween<double>(
      begin: math.pi / 2,
      end: 0.0,
    ).animate(curved);

    _startSplash();
  }

  Future<void> _startSplash() async {
    final animationDone = _controller.forward().orCancel.catchError((_) {});
    final preloadDone = _preloadHomeData();

    final results = await Future.wait<dynamic>([animationDone, preloadDone]);
    if (!mounted) return;

    final data = results[1] as _PreloadedHomeData;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (context, animation, secondaryAnimation) => HomeScreen(
          hasPreloadedData: true,
          initialMatchesData: data.matchesData,
          initialMatchesError: data.matchesError,
          initialLiveMatchesData: data.liveMatchesData,
          initialLiveMatchesError: data.liveMatchesError,
          initialNews: data.news,
          initialNewsError: data.newsError,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  Future<_PreloadedHomeData> _preloadHomeData() async {
    final api = ApiService();
    Map<String, dynamic>? matchesData;
    var matchesError = false;
    Map<String, dynamic>? liveMatchesData;
    var liveMatchesError = false;
    List<NewsModel> news = const [];
    var newsError = false;

    await Future.wait([
      () async {
        try {
          matchesData = await api.fetchMatches();
        } catch (error) {
          matchesError = true;
          debugPrint('Splash preload matches error: $error');
        }
      }(),
      () async {
        try {
          liveMatchesData = await api.fetchLiveMatches();
        } catch (error) {
          liveMatchesError = true;
          debugPrint('Splash preload live matches error: $error');
        }
      }(),
      () async {
        try {
          news = await api.fetchNews();
        } catch (error) {
          newsError = true;
          debugPrint('Splash preload news error: $error');
        }
      }(),
    ]);

    return _PreloadedHomeData(
      matchesData: matchesData,
      matchesError: matchesError,
      liveMatchesData: liveMatchesData,
      liveMatchesError: liveMatchesError,
      news: news,
      newsError: newsError,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _opacityAnimation.value,
                      child: Transform.rotate(
                        angle: _rotationAnimation.value,
                        child: Transform.scale(
                          scale: _scaleAnimation.value,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: Image.asset(
                    'assets/images/CricketLive.png',
                    width: 180,
                    height: 180,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 20,
              child: Center(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.appPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreloadedHomeData {
  final Map<String, dynamic>? matchesData;
  final bool matchesError;
  final Map<String, dynamic>? liveMatchesData;
  final bool liveMatchesError;
  final List<NewsModel> news;
  final bool newsError;

  const _PreloadedHomeData({
    required this.matchesData,
    required this.matchesError,
    required this.liveMatchesData,
    required this.liveMatchesError,
    required this.news,
    required this.newsError,
  });
}
