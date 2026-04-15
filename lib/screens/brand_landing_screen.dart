import 'package:flutter/material.dart';

import '../services/gemma_service.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';
import 'gemma_setup_screen.dart';
import 'profiles_home_screen.dart';

class BrandLandingScreen extends StatelessWidget {
  const BrandLandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final modelReady = GemmaService().isLoaded;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFF9FBFF),
              Color(0xFFE9F2FF),
              Color(0xFFF6F2FF),
              Color(0xFFFFF7EC),
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const Positioned(
                top: -100,
                right: -90,
                child: _Orb(size: 240, color: Color(0x332F6BFF)),
              ),
              const Positioned(
                top: 150,
                left: -80,
                child: _Orb(size: 180, color: Color(0x2212A57A)),
              ),
              const Positioned(
                bottom: 60,
                right: -50,
                child: _Orb(size: 220, color: Color(0x22F59E0B)),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TopLine(modelReady: modelReady),
                        const SizedBox(height: 16),
                        _HeroCard(
                          modelReady: modelReady,
                          onOpenLearners: () {
                            Navigator.pushReplacement(
                              context,
                              buildStandardRoute(const ProfilesHomeScreen()),
                            );
                          },
                          onModelSettings: () {
                            Navigator.push(
                              context,
                              buildStandardRoute(const GemmaSetupScreen()),
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        const _FeatureStrip(),
                        const SizedBox(height: 18),
                        const _FooterCredit(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopLine extends StatelessWidget {
  final bool modelReady;

  const _TopLine({required this.modelReady});

  @override
  Widget build(BuildContext context) {
    final label = modelReady ? 'AI ready' : 'Model preparing';
    final color = modelReady ? AppTheme.accentGreen : AppTheme.accentGold;

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE3EAF7)),
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            color: AppTheme.accentBlue,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SLD Assistant',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.darkText.withValues(alpha: 0.62),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Learner screening',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.darkText,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  final bool modelReady;
  final VoidCallback onOpenLearners;
  final VoidCallback onModelSettings;

  const _HeroCard({
    required this.modelReady,
    required this.onOpenLearners,
    required this.onModelSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF103B8A),
            Color(0xFF2563EB),
            Color(0xFF15A0B5),
            Color(0xFFF59E0B),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentBlue.withValues(alpha: 0.24),
            blurRadius: 28,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.analytics_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const Spacer(),
                _GlowPill(
                  text: modelReady ? 'Ready' : 'Preparing',
                  color: modelReady ? AppTheme.accentGreen : AppTheme.accentGold,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Screening for SLD, built for quick mobile use.',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontSize: 30,
                height: 1.02,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Open a learner, run the screening, and keep the workflow clear from start to report.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
                height: 1.42,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: const [
                _MiniTag(text: 'Reading'),
                _MiniTag(text: 'Writing'),
                _MiniTag(text: 'Attention'),
              ],
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final primary = FilledButton(
                  onPressed: onOpenLearners,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.accentBlue,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: const Text('Open learners'),
                );
                final secondary = OutlinedButton(
                  onPressed: onModelSettings,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: const Text('Model settings'),
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      primary,
                      const SizedBox(height: 10),
                      secondary,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: primary),
                    const SizedBox(width: 12),
                    Expanded(child: secondary),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String text;

  const _MiniTag({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _GlowPill extends StatelessWidget {
  final String text;
  final Color color;

  const _GlowPill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _FeatureStrip extends StatelessWidget {
  const _FeatureStrip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE6ECF5)),
      ),
      child: const Row(
        children: [
          Expanded(child: _FeatureChip(label: 'Simple flow')),
          SizedBox(width: 10),
          Expanded(child: _FeatureChip(label: 'Adaptive tasks')),
          SizedBox(width: 10),
          Expanded(child: _FeatureChip(label: 'Fast report')),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final String label;

  const _FeatureChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: AppTheme.darkText.withValues(alpha: 0.82),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _FooterCredit extends StatelessWidget {
  const _FooterCredit();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Image.asset(
          'assets/images/bannari_amman_logo.jfif',
          height: 72,
          fit: BoxFit.contain,
        ),
        const SizedBox(height: 10),
        Text(
          'Created by students of Bannari Amman Institute of Technology',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppTheme.darkText.withValues(alpha: 0.56),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  final double size;
  final Color color;

  const _Orb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0.02)]),
      ),
    );
  }
}
