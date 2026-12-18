import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class _ScheduleSlide {
  final String kicker;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;

  const _ScheduleSlide({
    required this.kicker,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
  });
}

/// Home announcement shown only after an admin publishes the schedule.
class ScheduleDeclaredCarousel extends StatefulWidget {
  final VoidCallback? onOpenSchedule;

  const ScheduleDeclaredCarousel({super.key, this.onOpenSchedule});

  @override
  State<ScheduleDeclaredCarousel> createState() =>
      _ScheduleDeclaredCarouselState();
}

class _ScheduleDeclaredCarouselState extends State<ScheduleDeclaredCarousel> {
  static const _slides = [
    _ScheduleSlide(
      kicker: 'JCPL-4',
      title: 'Schedule is declared',
      subtitle: 'Fixtures are published. Tap to open the full list.',
      icon: Icons.campaign_rounded,
      colors: [Color(0xFF1E40AF), Color(0xFF6D28D9), Color(0xFFDB2777)],
    ),
    _ScheduleSlide(
      kicker: '8–17 January 2027',
      title: 'Opening night to the finals',
      subtitle: 'Starts 8 Jan with the opening ceremony. Finals on 17 Jan.',
      icon: Icons.event_available_rounded,
      colors: [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF7C3AED)],
    ),
    _ScheduleSlide(
      kicker: 'Trooferz',
      title: 'Men, Women, Boys and Girls',
      subtitle: 'Matches on Ground A and Ground B across every category.',
      icon: Icons.sports_cricket,
      colors: [Color(0xFF14532D), Color(0xFF0F766E), Color(0xFF1E40AF)],
    ),
  ];

  final PageController _pageController = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_index + 1) % _slides.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 168,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _slides.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              return _ScheduleCard(
                slide: _slides[index],
                onTap: widget.onOpenSchedule,
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_slides.length, (index) {
              final selected = _index == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: selected ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primaryColor
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  final _ScheduleSlide slide;
  final VoidCallback? onTap;

  const _ScheduleCard({required this.slide, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: slide.colors,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: slide.colors.first.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -8,
                  bottom: -18,
                  child: Icon(
                    slide.icon,
                    size: 110,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(slide.icon, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            slide.kicker.toUpperCase(),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        slide.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        slide.subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13,
                          height: 1.3,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Text(
                            'View schedule',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.95),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
