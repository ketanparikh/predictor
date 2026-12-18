import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum HomeWish { christmas, newYear }

/// Christmas on 25 December and New Year on 1 January, local time.
/// Any other date, including the following day, returns null.
HomeWish? homeWishFor(DateTime date) {
  if (date.month == 12 && date.day == 25) return HomeWish.christmas;
  if (date.month == 1 && date.day == 1) return HomeWish.newYear;
  return null;
}

class HomeWishCarousel extends StatefulWidget {
  final HomeWish wish;
  final int year;

  const HomeWishCarousel({
    super.key,
    required this.wish,
    required this.year,
  });

  @override
  State<HomeWishCarousel> createState() => _HomeWishCarouselState();
}

class _HomeWishCarouselState extends State<HomeWishCarousel>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _motion;
  Timer? _timer;
  int _index = 0;

  List<_WishSlide> get _slides => widget.wish == HomeWish.christmas
      ? const [
          _WishSlide(
            title: 'Merry Christmas',
            subtitle: 'From everyone at JCPL',
            colors: [Color(0xFFB91C1C), Color(0xFF166534), Color(0xFF14532D)],
            variant: 0,
          ),
          _WishSlide(
            title: 'Merry Christmas',
            subtitle: 'Have a bright and joyful day',
            colors: [Color(0xFF7F1D1D), Color(0xFFB45309), Color(0xFF166534)],
            variant: 1,
          ),
        ]
      : [
          const _WishSlide(
            title: 'Happy New Year',
            subtitle: 'Let the celebrations begin',
            colors: [Color(0xFF1E1B4B), Color(0xFF6D28D9), Color(0xFFDB2777)],
            variant: 0,
          ),
          const _WishSlide(
            title: 'Happy New Year',
            subtitle: 'A fresh start with JCPL',
            colors: [Color(0xFF0F172A), Color(0xFF7C2D12), Color(0xFFF59E0B)],
            variant: 1,
          ),
        ];

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients || _slides.length < 2) return;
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
    _motion.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: PageView.builder(
            controller: _pageController,
            itemCount: slides.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) {
              return AnimatedBuilder(
                animation: _motion,
                builder: (context, _) => _WishCard(
                  slide: slides[index],
                  wish: widget.wish,
                  motion: _motion.value,
                  year: widget.year,
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(slides.length, (index) {
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: _index == index ? 20 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _index == index
                      ? const Color(0xFFB45309)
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

class _WishSlide {
  final String title;
  final String subtitle;
  final List<Color> colors;
  final int variant;

  const _WishSlide({
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.variant,
  });
}

class _WishCard extends StatelessWidget {
  final _WishSlide slide;
  final HomeWish wish;
  final double motion;
  final int year;

  const _WishCard({
    required this.slide,
    required this.wish,
    required this.motion,
    required this.year,
  });

  @override
  Widget build(BuildContext context) {
    final christmas = wish == HomeWish.christmas;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: slide.colors,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: slide.colors.first.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _FestivePainter(
                wish: wish,
                variant: slide.variant,
                t: motion,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    christmas ? Icons.ac_unit : Icons.celebration,
                    color: const Color(0xFFFDE68A),
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      slide.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        height: 1,
                        shadows: [
                          Shadow(
                            color: Color(0x99000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!christmas) ...[
                    const SizedBox(height: 4),
                    Text(
                      '$year',
                      style: const TextStyle(
                        color: Color(0xFFFDE68A),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    slide.subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.95),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FestivePainter extends CustomPainter {
  final HomeWish wish;
  final int variant;
  final double t;

  const _FestivePainter({
    required this.wish,
    required this.variant,
    required this.t,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (wish == HomeWish.christmas) {
      _paintChristmas(canvas, size);
    } else {
      _paintNewYear(canvas, size);
    }
  }

  void _paintChristmas(Canvas canvas, Size size) {
    _tree(canvas, Offset(28, size.height - 8), 54, const Color(0xFF14532D));
    _tree(canvas, Offset(size.width - 28, size.height - 6), 64, const Color(0xFF166534));
    _star(canvas, Offset(28, size.height - 62), 7, const Color(0xFFFDE68A));
    _star(canvas, Offset(size.width - 28, size.height - 70), 8, const Color(0xFFFDE68A));

    final ornament = Paint()..style = PaintingStyle.fill;
    final spots = [
      Offset(size.width * 0.18, 28),
      Offset(size.width * 0.82, 36),
      Offset(size.width * 0.12, size.height * 0.42),
      Offset(size.width * 0.9, size.height * 0.38),
    ];
    const colors = [
      Color(0xFFFDE68A),
      Color(0xFFFECACA),
      Color(0xFF86EFAC),
      Color(0xFFFBBF24),
    ];
    for (var i = 0; i < spots.length; i++) {
      ornament.color = colors[(i + variant) % colors.length];
      canvas.drawCircle(spots[i], 7, ornament);
    }

    final snow = Paint()..color = const Color(0xEEFFFFFF);
    for (var i = 0; i < 26; i++) {
      final x = (i * 37.0 + variant * 18) % size.width;
      final start = (i * 19.0) % size.height;
      final y = (start + t * size.height) % size.height;
      canvas.drawCircle(Offset(x, y), (i % 3) + 1.1, snow);
    }
  }

  void _tree(Canvas canvas, Offset base, double height, Color color) {
    final paint = Paint()..color = color;
    final width = height * 0.72;
    final path = Path()
      ..moveTo(base.dx, base.dy - height)
      ..lineTo(base.dx - width / 2, base.dy)
      ..lineTo(base.dx + width / 2, base.dy)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(base.dx, base.dy + 3),
        width: 8,
        height: 10,
      ),
      Paint()..color = const Color(0xFF78350F),
    );
  }

  void _star(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? radius : radius * 0.42;
      final point = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _paintNewYear(Canvas canvas, Size size) {
    final bursts = [
      Offset(size.width * 0.18, size.height * 0.28),
      Offset(size.width * 0.84, size.height * 0.32),
      Offset(size.width * 0.72, size.height * 0.78),
      Offset(size.width * 0.16, size.height * 0.74),
    ];
    const colors = [
      Color(0xFFFDE68A),
      Color(0xFFF9A8D4),
      Color(0xFF93C5FD),
      Color(0xFFFDBA74),
    ];
    for (var i = 0; i < bursts.length; i++) {
      final phase = (t + i * 0.23) % 1.0;
      _burst(canvas, bursts[i], 18 + phase * 36, colors[(i + variant) % colors.length], 1 - phase);
    }

    for (var i = 0; i < 18; i++) {
      final x = (i * 41.0 + variant * 12) % size.width;
      final y = (size.height - ((i * 23.0 + t * size.height) % size.height));
      final paint = Paint()..color = colors[i % colors.length].withValues(alpha: 0.9);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(i + t * math.pi * 2);
      canvas.drawRect(const Rect.fromLTWH(-3, -5, 6, 10), paint);
      canvas.restore();
    }
  }

  void _burst(Canvas canvas, Offset center, double radius, Color color, double alpha) {
    final paint = Paint()
      ..color = color.withValues(alpha: alpha.clamp(0.15, 1))
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6 + t;
      final inner = Offset(math.cos(angle), math.sin(angle)) * (radius * 0.35);
      final outer = Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawLine(center + inner, center + outer, paint);
    }
    canvas.drawCircle(
      center,
      3,
      Paint()..color = color.withValues(alpha: alpha.clamp(0.2, 1)),
    );
  }

  @override
  bool shouldRepaint(covariant _FestivePainter oldDelegate) {
    return oldDelegate.t != t ||
        oldDelegate.wish != wish ||
        oldDelegate.variant != variant;
  }
}
