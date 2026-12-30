import 'package:daily_mind/core/design_system/tokens.dart';
import 'package:daily_mind/core/design_system/widgets/dm_button.dart';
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
      title: 'Five games every day',
      body:
          'Each UTC day picks 5 perception, precision, memory, and rhythm games from 10. 20 points each, 100 max.',
    ),
    (
      title: 'Three attempts',
      body:
          'Play up to 3 times a day. Only your highest accepted attempt hits the daily leaderboard.',
    ),
    (
      title: 'No accounts',
      body:
          'Zero signups, emails, or passwords. Works offline and syncs automatically when you reconnect.',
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
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(DmSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          CircleAvatar(
                            radius: 5,
                            backgroundColor: DmColors.accent,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Daily Mind',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: DmColors.textPrimary,
                            ),
                          ),
                        ],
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
                    height: 180,
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (idx) => setState(() => _step = idx),
                      itemCount: _slides.length,
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '0${index + 1}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: DmColors.accentBright,
                              ),
                            ),
                            const SizedBox(height: DmSpacing.sm),
                            Text(
                              slide.title,
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontSize: 32,
                                letterSpacing: -0.8,
                              ),
                            ),
                            const SizedBox(height: DmSpacing.md),
                            Text(
                              slide.body,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: DmColors.textSecondary,
                                height: 1.5,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: DmSpacing.xl),
                  Row(
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: DmDurations.fast,
                          margin: const EdgeInsets.only(right: 6),
                          width: i == _step ? 22 : 6,
                          height: 4,
                          decoration: BoxDecoration(
                            color: i == _step
                                ? DmColors.textPrimary
                                : DmColors.borderStrong,
                            borderRadius: BorderRadius.circular(DmRadius.pill),
                          ),
                        ),
                    ],
                  ),
                  const Spacer(),
                  DmButton(
                    label: isLast ? 'Start Playing' : 'Continue',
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
