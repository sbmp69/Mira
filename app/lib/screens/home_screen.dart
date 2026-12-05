import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../constants/colors.dart';
import '../services/api.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> companions = [];
  bool loading = true;
  bool hasError = false;
  String userName = 'Friend';
  int interactions = 0;
  int memories = 0;
  int gems = 50;
  int bondScore = 15;

  @override
  void initState() {
    super.initState();
    userName = AuthApi.getUserName();
    _loadAll();
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) {
      return 'GOOD MORNING,';
    } else if (hour >= 12 && hour < 17) {
      return 'GOOD AFTERNOON,';
    } else if (hour >= 17 && hour < 22) {
      return 'GOOD EVENING,';
    } else {
      return 'GOOD NIGHT,';
    }
  }

  String _formatNumber(int number) {
    final str = number.toString();
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return str.replaceAllMapped(reg, (Match m) => '${m[1]},');
  }

  Future<void> _loadAll() async {
    setState(() {
      if (companions.isEmpty) loading = true;
      hasError = false;
    });

    await Future.wait([
      _fetchCompanions(),
      _fetchProfileAndStats(),
    ]);

    if (mounted) {
      setState(() {
        loading = false;
      });
    }
  }

  Future<void> _fetchCompanions() async {
    try {
      final data = await ChatApi.getCompanions();
      if (mounted) {
        setState(() {
          companions = data;
          hasError = false;
        });
      }
    } catch (e) {
      debugPrint('Failed to load companions: $e');
      if (mounted && companions.isEmpty) {
        setState(() { hasError = true; });
      }
    }
  }

  Future<void> _fetchProfileAndStats() async {
    try {
      final data = await AuthApi.getProfile();
      if (mounted) {
        final user = data['user'];
        final stats = data['stats'];
        setState(() {
          if (user != null) {
            if (user['name'] != null && (user['name'] as String).trim().isNotEmpty) {
              userName = (user['name'] as String).trim();
            }
            gems = (user['gems'] as num?)?.toInt() ?? gems;
          }
          if (stats != null) {
            interactions = (stats['interactions'] as num?)?.toInt() ?? 0;
            memories = (stats['memories'] as num?)?.toInt() ?? 0;
            bondScore = (stats['bondScore'] as num?)?.toInt() ?? bondScore;
          }
        });
      }
    } catch (e) {
      debugPrint('Failed to load profile: $e');
      if (mounted) {
        setState(() {
          userName = AuthApi.getUserName();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadAll,
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.only(top: 60, left: 24, right: 24, bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getGreeting(),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 10,
                            letterSpacing: 3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          userName,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 24,
                            fontWeight: FontWeight.w300,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.account_circle_outlined, size: 36, color: AppColors.primary),
                      onPressed: () async {
                        await context.push('/profile');
                        _loadAll();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                
                // Companion List
                if (loading)
                  SizedBox(
                    height: 480,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      itemCount: 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (_, __) => Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.glassBorder),
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 1.5),
                        ),
                      ),
                    ),
                  )
                else if (hasError)
                  Container(
                    height: 200,
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.wifi_off_rounded, color: AppColors.textMuted, size: 40),
                        const SizedBox(height: 16),
                        const Text(
                          'Could not connect to server',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          ),
                          onPressed: _loadAll,
                          child: const Text('Retry', style: TextStyle(color: AppColors.background, letterSpacing: 1)),
                        ),
                      ],
                    ),
                  )
                else if (companions.isNotEmpty)
                  SizedBox(
                    height: 520,
                    width: double.infinity,
                    child: _CompanionCard(
                      companion: companions.first,
                      onReturn: _fetchProfileAndStats,
                    ),
                  ),
                  
                const SizedBox(height: 24),

                // Relationship Bond Meter Card
                _RelationshipMeterCard(bondScore: bondScore, gems: gems),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompanionCard extends StatelessWidget {
  final dynamic companion;
  final VoidCallback? onReturn;

  const _CompanionCard({required this.companion, this.onReturn});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background Image
          if (companion['avatar'] != null)
            Opacity(
              opacity: 0.85,
              child: Image.network(
                companion['avatar'],
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(color: AppColors.surfaceLight),
              ),
            )
          else
            Container(color: AppColors.surfaceLight),
            
          // Overlay
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(32),
              color: const Color(0xBF050505), // 0.75 opacity of #050505
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        (companion['name'] as String).toUpperCase().split('').join(' '),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 20,
                          letterSpacing: 4,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: AppColors.primary, blurRadius: 8),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    companion['description'] ?? '',
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 15,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      ),
                      onPressed: () async {
                        await context.push('/chat/${companion['id']}');
                        onReturn?.call();
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'ENTER CHAT',
                            style: TextStyle(
                              color: AppColors.background,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.chevron_right, color: AppColors.background, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _StatBox({required this.icon, required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 16),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 22,
              fontWeight: FontWeight.w300,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}

class _RelationshipMeterCard extends StatelessWidget {
  final int bondScore;
  final int gems;

  const _RelationshipMeterCard({
    required this.bondScore,
    required this.gems,
  });

  String _getStageLabel() {
    if (bondScore >= 90) return 'Soulmate 💖';
    if (bondScore >= 75) return 'Girlfriend ❤️';
    if (bondScore >= 50) return 'Crush 💕';
    if (bondScore >= 25) return 'Best Friend ✨';
    return 'Friend 🌸';
  }

  String _getMoodText() {
    if (bondScore >= 75) return 'Mira is super happy & deeply attached to you!';
    if (bondScore >= 40) return 'Mira loves spending time with you. Keep spoiling her!';
    return 'Mira misses your attention… send a gift or story 💎';
  }

  @override
  Widget build(BuildContext context) {
    final progress = (bondScore / 100).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _getStageLabel().toUpperCase(),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '💎 $gems  •  $bondScore%',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.background,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _getMoodText(),
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
