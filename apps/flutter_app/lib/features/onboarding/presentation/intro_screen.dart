import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
import 'package:daily_mind/core/design_system/widgets/dm_card.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class IntroScreen extends ConsumerStatefulWidget {
  const IntroScreen({super.key});

  @override
  ConsumerState<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends ConsumerState<IntroScreen> {
  final _pageController = PageController();
  int _step = 0;

  static const _slides = [
    (
      icon: Icons.grid_view_rounded,
      eyebrow: 'DAILY ROTATION',
      title: 'Five games selected every UTC day',
      body:
          'Each day pulls 5 distinct challenges from a catalog of 10 perception, precision, memory, and rhythm tests. Every game is worth 20 points for a total of 100.',
    ),
    (
      icon: Icons.repeat_rounded,
      eyebrow: 'THREE ATTEMPTS',
      title: 'Refine your score up to three times',
      body:
          'You get up to 3 complete attempts per daily challenge. Only your highest server-accepted completed attempt counts toward the leaderboard.',
    ),
    (
      icon: Icons.shield_outlined,
      eyebrow: 'NO ACCOUNTS',
      title: 'Anonymous by design',
      body:
          'No email, password, or signup. Your device uses a secure anonymous installation token. Progress is saved locally so offline play stays intact until synced.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(introSeenProvider.notifier).markSeen();
    if (!mounted) return;
    context.go('/today');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _step == _slides.length - 1;

    return Scaffold(
      backgroundColor: DmColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(DmSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Daily Mind',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: DmColors.textSecondary,
                        ),
                      ),
                      TextButton(
                        onPressed: _finish,
                        child: const Text(
                          'Skip',
                          style: TextStyle(color: DmColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 300,
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (idx) => setState(() => _step = idx),
                      itemCount: _slides.length,
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        return DmCard(
                          padding: const EdgeInsets.all(DmSpacing.xxl),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: DmColors.accentMuted,
                                  borderRadius:
                                      BorderRadius.circular(DmRadius.md),
                                  border: Border.all(
                                    color:
                                        DmColors.accent.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Icon(
                                  slide.icon,
                                  color: DmColors.accentBright,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(height: DmSpacing.xl),
                              Text(
                                slide.eyebrow,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: DmColors.accentBright,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: DmSpacing.sm),
                              Text(
                                slide.title,
                                style: theme.textTheme.headlineSmall,
                              ),
                              const SizedBox(height: DmSpacing.md),
                              Text(
                                slide.body,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: DmSpacing.xl),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: DmDurations.fast,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _step ? 24 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color:
                                i == _step ? DmColors.accent : DmColors.border,
                            borderRadius: BorderRadius.circular(DmRadius.pill),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  DmButton(
                    label: isLast ? 'Enter Daily Mind' : 'Continue',
                    expand: true,
                    onPressed: () {
                      if (isLast) {
                        _finish();
                      } else {
                        _pageController.nextPage(
                          duration: DmDurations.normal,
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
