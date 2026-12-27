import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/theme/season_palette.dart';
import '../../../core/widgets/game_ui.dart';
import '../../../core/ui/ui.dart';
import '../data/reward_providers.dart';
import '../domain/rewards.dart' show RewardBundle;
import '../domain/seasons.dart';
import 'reward_widgets.dart';

// ───────────────────────────── The season's look ─────────────────────────────

/// A season's colours and emblem: Frost's snowflake on ice blue, Bloom's flower on pink, Blaze's sun on orange, Harvest's leaf on
/// amber.
class SeasonLook {
  SeasonLook(Season s)
      : deep = SeasonPalette.deep[s.quarter - 1],
        main = SeasonPalette.main[s.quarter - 1],
        light = SeasonPalette.light[s.quarter - 1],
        icon = const [Icons.ac_unit_rounded, Icons.local_florist_rounded, Icons.wb_sunny_rounded, Icons.eco_rounded][s.quarter - 1];
  final Color deep, main, light;
  final IconData icon;
}

/// The chest's own metal, by its place on the track: bronze, silver, gold, diamond.
Color chestColor(int index) => ChestPalette.metals[index.clamp(0, ChestPalette.metals.length - 1)];

String _range(Season s) {
  final f = DateFormat('MMM d');
  return '${f.format(s.start)} – ${f.format(s.end.subtract(const Duration(days: 1)))}';
}

String _opens(Season s) => DateFormat('MMM d').format(s.end);

/// Training days still possible in the season; today counts when nothing was logged yet.
int _possibleDays(SeasonState s, DateTime now) => s.season.daysLeft(now) + (s.days.contains(DateTime(now.year, now.month, now.day)) ? 0 : 1);

class _Emblem extends StatelessWidget {
  const _Emblem({required this.look, required this.size});
  final SeasonLook look;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [look.light, look.main], center: const Alignment(-0.3, -0.4), radius: 0.9),
          boxShadow: [BoxShadow(color: look.main.withValues(alpha: 0.45), blurRadius: size * 0.35)],
        ),
        alignment: Alignment.center,
        child: Icon(look.icon, size: size * 0.56, color: look.deep),
      );
}

/// The season's card surface: its deep colour washing in from the top-left, its emblem large and faint in the corner.
class _SeasonSurface extends StatelessWidget {
  const _SeasonSurface({required this.look, required this.child, this.padding = const EdgeInsets.all(16), this.glow = false});
  final SeasonLook look;
  final Widget child;
  final EdgeInsets padding;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final r = BorderRadius.circular(t.cardRadius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [look.deep, t.card], stops: const [0, 0.75]),
        border: Border.all(color: (glow ? t.mint : look.main).withValues(alpha: glow ? 0.9 : 0.35), width: glow ? 1.5 : 1),
        boxShadow: [BoxShadow(color: (glow ? t.mint : look.main).withValues(alpha: 0.18), blurRadius: 22, offset: const Offset(0, 6))],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(children: [
          Positioned(right: -34, top: -34, child: Icon(look.icon, size: 170, color: look.main.withValues(alpha: 0.08))),
          Padding(padding: padding, child: child),
        ]),
      ),
    );
  }
}

// ───────────────────────────── The chest ─────────────────────────────

/// A treasure chest, drawn: a domed lid with iron bands and a brass lock, in its metal. Open: the lid thrown back and light
/// pouring out. Not reached yet: in the shade. Ready to claim: it glows and bobs.
class ChestArt extends StatefulWidget {
  const ChestArt({super.key, required this.color, required this.size, this.open = false, this.dim = false, this.ready = false});
  final Color color;
  final double size;
  final bool open, dim, ready;

  @override
  State<ChestArt> createState() => _ChestArtState();
}

class _ChestArtState extends State<ChestArt> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    _c.value = 0.5;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ChestArt old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final run = widget.ready && !reduceMotion(context);
    if (run && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!run && _c.isAnimating) {
      _c.stop();
      _c.value = 0.5;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget art = AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final v = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, widget.ready ? -widget.size * 0.05 * v : 0),
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _ChestPainter(color: widget.color, open: widget.open, glow: widget.ready ? 0.55 + 0.45 * v : 0),
          ),
        );
      },
    );
    // Not reached yet: its own metal still, only in the shade.
    if (widget.dim) art = Opacity(opacity: 0.45, child: art);
    return SizedBox.square(dimension: widget.size, child: art);
  }
}

class _ChestPainter extends CustomPainter {
  _ChestPainter({required this.color, required this.open, required this.glow});
  final Color color;
  final bool open;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Rect r(double l, double t, double rr, double b) => Rect.fromLTRB(l * s, t * s, rr * s, b * s);
    final light = Color.lerp(color, ChestPalette.shine, 0.45)!;
    final dark = Color.lerp(color, ChestPalette.iron, 0.6)!;
    final edge = Color.lerp(color, ChestPalette.inside, 0.82)!;
    final fine = s >= 34; // planks and rivets only where they can be seen
    final outline = Paint()
      ..color = edge
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.028
      ..strokeJoin = StrokeJoin.round;
    Paint down(Rect b, List<Color> c) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c).createShader(b);

    if (glow > 0) {
      final c = Offset(s * 0.5, s * 0.55);
      canvas.drawCircle(c, s * 0.62,
          Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.55 * glow), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: s * 0.62)));
    }
    canvas.drawOval(r(0.08, 0.85, 0.92, 0.98), Paint()..color = ChestPalette.shadow);

    // The body narrows a little toward the floor; the light comes from the top left.
    final body = Path()
      ..moveTo(s * 0.09, s * 0.5)
      ..lineTo(s * 0.91, s * 0.5)
      ..lineTo(s * 0.87, s * 0.87)
      ..quadraticBezierTo(s * 0.865, s * 0.91, s * 0.82, s * 0.91)
      ..lineTo(s * 0.18, s * 0.91)
      ..quadraticBezierTo(s * 0.135, s * 0.91, s * 0.13, s * 0.87)
      ..close();
    canvas.drawPath(body, down(r(0, 0.5, 1, 0.91), [color, dark]));
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(r(0, 0.5, 0.5, 0.95), Paint()..shader = LinearGradient(colors: [light.withValues(alpha: 0.45), light.withValues(alpha: 0)]).createShader(r(0.09, 0.5, 0.5, 0.95)));
    if (fine) {
      final plank = Paint()
        ..color = edge.withValues(alpha: 0.45)
        ..strokeWidth = s * 0.014;
      for (final y in [0.66, 0.78]) {
        canvas.drawLine(Offset(0, s * y), Offset(s, s * y), plank);
      }
    }
    canvas.restore();
    canvas.drawPath(body, outline);

    if (open) {
      // Light pouring out, the dark inside with the gold in it, the lid thrown back.
      canvas.drawPath(
        Path()
          ..moveTo(s * 0.16, s * 0.5)
          ..lineTo(s * 0.0, 0)
          ..lineTo(s * 1.0, 0)
          ..lineTo(s * 0.84, s * 0.5)
          ..close(),
        Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [light.withValues(alpha: 0.7), light.withValues(alpha: 0)]).createShader(r(0, 0, 1, 0.5)),
      );
      final lid = Path()
        ..moveTo(s * 0.09, s * 0.46)
        ..lineTo(s * 0.16, s * 0.2)
        ..quadraticBezierTo(s * 0.5, s * 0.08, s * 0.84, s * 0.2)
        ..lineTo(s * 0.91, s * 0.46)
        ..quadraticBezierTo(s * 0.5, s * 0.38, s * 0.09, s * 0.46)
        ..close();
      canvas.drawPath(lid, down(r(0, 0.1, 1, 0.46), [dark, Color.lerp(dark, ChestPalette.inside, 0.6)!]));
      canvas.drawPath(lid, outline);
      canvas.drawOval(r(0.12, 0.42, 0.88, 0.56), Paint()..color = ChestPalette.inside);
      for (final (x, y) in const [(0.3, 0.485), (0.7, 0.485), (0.42, 0.46), (0.58, 0.46), (0.5, 0.49)]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(s * x, s * y), width: s * 0.17, height: s * 0.08), Paint()..color = ChestPalette.brassDark);
        canvas.drawOval(Rect.fromCenter(center: Offset(s * x, s * (y - 0.012)), width: s * 0.16, height: s * 0.065), Paint()..color = ChestPalette.brass);
      }
    } else {
      final lid = Path()
        ..moveTo(s * 0.07, s * 0.5)
        ..lineTo(s * 0.07, s * 0.36)
        ..cubicTo(s * 0.09, s * 0.2, s * 0.2, s * 0.14, s * 0.34, s * 0.14)
        ..lineTo(s * 0.66, s * 0.14)
        ..cubicTo(s * 0.8, s * 0.14, s * 0.91, s * 0.2, s * 0.93, s * 0.36)
        ..lineTo(s * 0.93, s * 0.5)
        ..close();
      canvas.drawPath(lid, Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, color, Color.lerp(color, dark, 0.45)!], stops: const [0, 0.5, 1]).createShader(r(0, 0.14, 1, 0.5)));
      canvas.save();
      canvas.clipPath(lid);
      // The curve of the lid catches the light in one soft streak.
      canvas.drawRRect(RRect.fromRectAndRadius(r(0.16, 0.195, 0.84, 0.25), Radius.circular(s * 0.03)), Paint()..color = ChestPalette.shine.withValues(alpha: 0.38));
      if (fine) canvas.drawLine(Offset(0, s * 0.35), Offset(s, s * 0.35), Paint()..color = edge.withValues(alpha: 0.4)..strokeWidth = s * 0.014);
      canvas.restore();
      canvas.drawPath(lid, outline);
    }

    // Iron straps with their rivets, and the rim where the lid meets the body.
    for (final x in const [0.2, 0.7]) {
      final top = open ? 0.52 : 0.145;
      final strap = r(x, top, x + 0.1, 0.905);
      canvas.drawRect(strap, Paint()..shader = const LinearGradient(colors: [ChestPalette.ironLight, ChestPalette.iron]).createShader(strap));
      if (fine) {
        for (final y in [if (!open) 0.29, 0.66, 0.82]) {
          canvas.drawCircle(Offset(s * (x + 0.05), s * y), s * 0.018, Paint()..color = light);
        }
      }
    }
    final rim = RRect.fromRectAndRadius(r(0.05, 0.485, 0.95, 0.565), Radius.circular(s * 0.025));
    canvas.drawRRect(rim, down(rim.outerRect, const [ChestPalette.ironLight, ChestPalette.iron]));
    canvas.drawRRect(rim, outline);

    // The brass lock: a shield with its keyhole.
    final plate = Path()
      ..moveTo(s * 0.39, s * 0.45)
      ..lineTo(s * 0.61, s * 0.45)
      ..lineTo(s * 0.61, s * 0.6)
      ..quadraticBezierTo(s * 0.6, s * 0.69, s * 0.5, s * 0.72)
      ..quadraticBezierTo(s * 0.4, s * 0.69, s * 0.39, s * 0.6)
      ..close();
    canvas.drawPath(plate, down(r(0.39, 0.45, 0.61, 0.72), const [ChestPalette.brass, ChestPalette.brassDark]));
    canvas.drawPath(plate, outline);
    canvas.drawCircle(Offset(s * 0.5, s * 0.55), s * 0.034, Paint()..color = ChestPalette.inside);
    canvas.drawPath(
      Path()
        ..moveTo(s * 0.49, s * 0.55)
        ..lineTo(s * 0.51, s * 0.55)
        ..lineTo(s * 0.525, s * 0.645)
        ..lineTo(s * 0.475, s * 0.645)
        ..close(),
      Paint()..color = ChestPalette.inside,
    );
  }

  @override
  bool shouldRepaint(_ChestPainter old) => old.color != color || old.open != open || old.glow != glow;
}

// ───────────────────────────── The track ─────────────────────────────

/// The four chests evenly along a bar that fills, chest by chest, with the days trained; a thumb shows the count.
class SeasonTrack extends StatelessWidget {
  const SeasonTrack({super.key, required this.state, this.chestSize = 40});
  final SeasonState state;
  final double chestSize;

  @override
  Widget build(BuildContext context) {
    final chests = state.chests;
    // How far along, in chest steps: a full step per chest reached, then the part of the way to the next one.
    var pos = 0.0;
    for (var k = 0; k < chests.length; k++) {
      final prev = k == 0 ? 0 : chests[k - 1].days;
      final seg = ((state.count - prev) / (chests[k].days - prev)).clamp(0.0, 1.0);
      pos += seg;
      if (seg < 1) break;
    }
    // The bar and its thumb slide on to a new day.
    return FollowValue(value: pos / chests.length, duration: Motion.emphasized, builder: (context, frac) => _track(context, frac, pos < chests.length));
  }

  Widget _track(BuildContext context, double frac, bool more) {
    final t = context.tokens;
    final look = SeasonLook(state.season);
    final chests = state.chests;
    const bar = 8.0, thumb = 24.0;
    return LayoutBuilder(builder: (context, c) {
      final m = chestSize / 2;
      final span = c.maxWidth - 2 * m;
      double x(double f) => m + span * f;
      final barTop = chestSize + 10;
      return SizedBox(
        height: barTop + bar + 26,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: x(0),
            width: span,
            top: barTop,
            height: bar,
            child: DecoratedBox(decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(bar))),
          ),
          Positioned(
            left: x(0),
            width: span * frac,
            top: barTop,
            height: bar,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [look.main, look.light]),
                borderRadius: BorderRadius.circular(bar),
                boxShadow: [BoxShadow(color: look.main.withValues(alpha: 0.5), blurRadius: 8)],
              ),
            ),
          ),
          for (final ch in chests) ...[
            Positioned(
              left: x((ch.index + 1) / chests.length) - chestSize / 2,
              top: 0,
              child: ChestArt(
                key: ValueKey('track-chest-${state.season.key}-${ch.index}'),
                color: chestColor(ch.index),
                size: chestSize,
                open: state.claimed.contains(ch.index),
                dim: !state.reached(ch),
                ready: state.claimable(ch),
              ),
            ),
            Positioned(
              left: x((ch.index + 1) / chests.length) - 20,
              width: 40,
              top: barTop + bar + 6,
              child: Text('${ch.days}',
                  textAlign: TextAlign.center,
                  style: AppType.caption.copyWith(fontWeight: FontWeight.w800, color: state.reached(ch) ? look.light : t.textTertiary)),
            ),
          ],
          // The start: the season's emblem, small.
          Positioned(left: x(0) - 6, top: barTop - 2, child: _Emblem(look: look, size: 12)),
          if (more)
            Positioned(
              left: x(frac) - thumb / 2,
              top: barTop + bar / 2 - thumb / 2,
              child: Container(
                width: thumb,
                height: thumb,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: look.light, border: Border.all(color: look.deep, width: 2)),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text('${state.count}', style: AppType.caption.copyWith(fontWeight: FontWeight.w900, color: look.deep)),
                  ),
                ),
              ),
            ),
        ]),
      );
    });
  }
}

// ───────────────────────────── Profile's card ─────────────────────────────

/// Profile's season card: the season and its dates, days left, the chest track, what the next chest needs.
class SeasonCard extends ConsumerWidget {
  const SeasonCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentSeasonProvider);
    return StableSlot(id: 'season-card', estimate: 196, child: s == null ? null : _card(context, ref, s));
  }

  Widget _card(BuildContext context, WidgetRef ref, SeasonState s) {
    final t = context.tokens;
    final look = SeasonLook(s.season);
    final past = ref.watch(pastSeasonsProvider).fold<int>(0, (a, x) => a + x.claimableCount);
    final now = ref.watch(clockProvider)();
    final next = s.nextChest;
    return Pressable(
      key: const ValueKey('season-card'),
      onTap: onTap,
      semanticLabel: '${s.season.label}, ${s.count} days trained',
      child: _SeasonSurface(
        look: look,
        glow: past > 0,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Emblem(look: look, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.season.name} Season', style: AppType.title),
                Text('${s.season.year} · ${_range(s.season)}', style: AppType.caption.copyWith(color: t.textSecondary)),
              ]),
            ),
            _DaysLeft(days: s.season.daysLeft(now), look: look),
          ]),
          const SizedBox(height: 16),
          SeasonTrack(state: s, chestSize: 38),
          const SizedBox(height: 6),
          Row(children: [
            RollingText('${s.count}', style: AppType.titleL.copyWith(color: look.light, fontFeatures: AppType.tabular)),
            const SizedBox(width: 6),
            Text('days trained', style: AppType.bodyS.copyWith(color: t.textSecondary)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                past > 0
                    ? '$past chest${past == 1 ? '' : 's'} to open'
                    : next == null
                        ? 'All chests · open ${_opens(s.season)}'
                        : next.days - s.count > _possibleDays(s, now)
                            ? '${s.chests.where(s.reached).length} of ${s.chests.length} chests'
                            : '${next.days - s.count} to go',
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodyS.copyWith(color: past > 0 ? t.mint : t.text, fontWeight: FontWeight.w800),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.textSecondary),
          ]),
        ]),
      ),
    );
  }
}

class _DaysLeft extends StatelessWidget {
  const _DaysLeft({required this.days, required this.look});
  final int days;
  final SeasonLook look;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: look.main.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: look.main.withValues(alpha: 0.4))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.timer_outlined, size: 14, color: look.light),
          const SizedBox(width: 4),
          Text(days == 0 ? 'Last day' : '$days days left', style: AppType.caption.copyWith(fontWeight: FontWeight.w800, color: look.light)),
        ]),
      );
}

// ───────────────────────────── The screen ─────────────────────────────

/// A season: its scene with how far you are, the four chests as one path, the days trained, past seasons folded.
class SeasonScreen extends ConsumerWidget {
  const SeasonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final s = ref.watch(currentSeasonProvider);
    final past = ref.watch(pastSeasonsProvider);
    final now = ref.watch(clockProvider)();
    if (s == null) {
      return Scaffold(key: const ValueKey('season-screen'), appBar: AppBar(title: const Text('Season')), body: const SkeletonList());
    }
    final waiting = [for (final p in past) if (p.claimableCount > 0) p];
    final done = [for (final p in past) if (p.claimableCount == 0) p];
    return Scaffold(
      key: const ValueKey('season-screen'),
      appBar: AppBar(title: const Text('Season')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          _SeasonHero(state: s, now: now),
          // Chests of a finished season wait to be opened: nothing here is more worth a tap.
          for (final p in waiting) Padding(padding: const EdgeInsets.only(top: 12), child: _PastSeason(state: p, open: true)),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Chests', style: AppType.titleL)),
            Icon(Icons.lock_clock_rounded, size: 16, color: t.textSecondary),
            const SizedBox(width: 5),
            Text('Open ${_opens(s.season)}', style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 12),
          _ChestPath(state: s, possible: _possibleDays(s, now)),
          const SizedBox(height: 24),
          Text('Days trained', style: AppType.titleL),
          const SizedBox(height: 12),
          _SeasonDays(state: s, today: now),
          if (done.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Past seasons', style: AppType.titleL),
            const SizedBox(height: 12),
            for (final p in done) Padding(padding: const EdgeInsets.only(bottom: 10), child: _PastSeason(state: p)),
          ],
          const SizedBox(height: 16),
          Text(
            'Every day you train counts once, lifting or cardio. A season lasts three months; its chests open when it ends and stay yours to claim.',
            style: AppType.caption.copyWith(color: t.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// The top of the screen: the season's own landscape with the chest you are after standing in it, and the one progress bar.
class _SeasonHero extends StatelessWidget {
  const _SeasonHero({required this.state, required this.now});
  final SeasonState state;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final look = SeasonLook(state.season);
    final next = state.nextChest;
    final goal = next ?? state.chests.last;
    final left = goal.days - state.count;
    final possible = _possibleDays(state, now);
    final earned = state.chests.where(state.reached).length;
    final r = BorderRadius.circular(t.cardRadius);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: [BoxShadow(color: look.main.withValues(alpha: 0.2), blurRadius: 24, offset: const Offset(0, 6))]),
      child: ClipRRect(
        borderRadius: r,
        child: Container(
          foregroundDecoration: BoxDecoration(borderRadius: r, border: Border.all(color: look.main.withValues(alpha: 0.4))),
          color: t.card,
          child: Column(children: [
            SizedBox(
              height: 190,
              child: Stack(fit: StackFit.expand, children: [
                SeasonScene(quarter: state.season.quarter, look: look, ground: t.card),
                Positioned(right: 18, bottom: 4, child: ChestArt(color: chestColor(goal.index), size: 112, ready: next == null)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _DaysLeft(days: state.season.daysLeft(now), look: look),
                    const Spacer(),
                    Text(state.season.name, style: AppType.displayL.copyWith(color: AppColors.textPrimary)),
                    Text('${state.season.year} · ${_range(state.season)}', style: AppType.bodyS.copyWith(color: look.light, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 14),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text('${state.count}', key: const ValueKey('season-days'), style: AppType.displayL.copyWith(height: 1, fontFeatures: AppType.tabular)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('day${state.count == 1 ? '' : 's'} trained', style: AppType.bodyS.copyWith(color: t.textSecondary))),
                ]),
                const SizedBox(height: 12),
                _NotchedBar(state: state, look: look),
                const SizedBox(height: 10),
                Text(
                  next == null
                      ? 'Every chest reached. They open ${_opens(state.season)}.'
                      : left > possible
                          ? earned == 0
                              ? 'Too few days left for a chest. The next season starts ${_opens(state.season)}.'
                              : '$earned chest${earned == 1 ? '' : 's'} earned. The ${next.name.toLowerCase()} is out of reach this season.'
                          : '$left more day${left == 1 ? '' : 's'} to the ${next.name.toLowerCase()}',
                  style: AppType.body.copyWith(fontWeight: FontWeight.w700),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Days trained on their real scale, a notch where each chest is reached.
class _NotchedBar extends StatelessWidget {
  const _NotchedBar({required this.state, required this.look});
  final SeasonState state;
  final SeasonLook look;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final max = state.chests.last.days;
    const h = 12.0;
    return LayoutBuilder(
      builder: (context, c) => SizedBox(
        height: h,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(h),
          child: Stack(fit: StackFit.expand, children: [
            ColoredBox(color: t.track),
            FollowValue(
              value: (state.count / max).clamp(0.0, 1.0),
              duration: Motion.emphasized,
              builder: (context, v) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: c.maxWidth * v,
                  height: h,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(h), gradient: LinearGradient(colors: [look.main, look.light])),
                ),
              ),
            ),
            for (final ch in state.chests)
              if (ch.days < max) Positioned(left: c.maxWidth * ch.days / max - 1.5, top: 0, bottom: 0, width: 3, child: ColoredBox(color: t.card)),
          ]),
        ),
      ),
    );
  }
}

/// The season's landscape: its sky and light, hills with what grows on them, and what is in the air (snow, petals, embers, leaves)
/// drifting slowly. Still under Reduce Motion.
class SeasonScene extends StatefulWidget {
  const SeasonScene({super.key, required this.quarter, required this.look, required this.ground});
  final int quarter;
  final SeasonLook look;
  final Color ground;

  static final bool _hostTest = Platform.environment.containsKey('FLUTTER_TEST');

  @override
  State<SeasonScene> createState() => _SeasonSceneState();
}

class _SeasonSceneState extends State<SeasonScene> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24), value: 0.3);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run = !reduceMotion(context) && !SeasonScene._hostTest;
    if (run && !_c.isAnimating) _c.repeat();
    if (!run && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: _LandPainter(widget.quarter, widget.look, widget.ground))),
        RepaintBoundary(child: CustomPaint(painter: _AirPainter(widget.quarter, widget.look, _c))),
      ]);
}

class _LandPainter extends CustomPainter {
  _LandPainter(this.quarter, this.look, this.ground);
  final int quarter;
  final SeasonLook look;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, all = Offset.zero & size;
    canvas.clipRect(all);
    canvas.drawRect(all, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [look.deep, Color.lerp(look.deep, look.main, 0.5)!], stops: const [0, 0.85]).createShader(all));
    // The sun (a pale moon in Frost), low behind the hills.
    final sun = Offset(w * 0.6, h * 0.42);
    // Bloom's second colour is a leaf green: its sun is a pale pink instead.
    final shine = quarter == 2 ? Color.lerp(look.main, ChestPalette.shine, 0.62)! : Color.lerp(look.light, look.main, 0.12)!;
    final sr = h * (quarter == 3 ? 0.25 : 0.19);
    canvas.drawCircle(sun, sr * 3, Paint()..shader = RadialGradient(colors: [shine.withValues(alpha: 0.4), shine.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: sun, radius: sr * 3)));
    canvas.drawCircle(sun, sr, Paint()..color = shine.withValues(alpha: 0.92));

    void hills(double base, double wave, double phase, Color c, double tree) {
      double y(double x) => h * base + math.sin(x / w * math.pi * 2.3 + phase) * h * wave;
      final p = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w + 8; x += 8) {
        p.lineTo(x, y(x));
      }
      p
        ..lineTo(w + 8, h)
        ..close();
      final paint = Paint()..color = c;
      if (tree > 0) {
        final rnd = math.Random(quarter * 7 + (phase * 10).round());
        for (var x = w * 0.03; x < w; x += tree * h * (0.9 + rnd.nextDouble() * 1.5)) {
          _tree(canvas, Offset(x, y(x) + 2), h * tree * (0.75 + rnd.nextDouble() * 0.6), paint);
        }
      }
      canvas.drawPath(p, paint);
    }

    hills(0.62, 0.07, 0.4, Color.lerp(look.deep, look.main, 0.34)!, 0);
    hills(0.74, 0.05, 2.6, Color.lerp(look.deep, look.main, 0.16)!, quarter == 3 ? 0 : 0.17);
    hills(0.9, 0.025, 4.4, Color.lerp(look.deep, ground, 0.35)!, 0);
    // Into the card below, and a shade behind the words.
    canvas.drawRect(all, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ground.withValues(alpha: 0), ground], stops: const [0.8, 1]).createShader(all));
    canvas.drawRect(all, Paint()..shader = LinearGradient(colors: [look.deep.withValues(alpha: 0.75), look.deep.withValues(alpha: 0)], stops: const [0, 0.55]).createShader(all));
  }

  /// A pine in Frost, a round crown otherwise; [at] is the foot of the trunk.
  void _tree(Canvas canvas, Offset at, double s, Paint p) {
    canvas.drawRect(Rect.fromLTWH(at.dx - s * 0.05, at.dy - s * 0.4, s * 0.1, s * 0.4), p);
    if (quarter == 1) {
      for (var i = 0; i < 3; i++) {
        final top = at.dy - s * (1.15 - i * 0.26), half = s * (0.2 + i * 0.09);
        canvas.drawPath(Path()..moveTo(at.dx, top)..lineTo(at.dx + half, top + s * 0.42)..lineTo(at.dx - half, top + s * 0.42)..close(), p);
      }
    } else {
      canvas.drawCircle(Offset(at.dx, at.dy - s * 0.72), s * 0.32, p);
      canvas.drawCircle(Offset(at.dx - s * 0.22, at.dy - s * 0.54), s * 0.22, p);
      canvas.drawCircle(Offset(at.dx + s * 0.22, at.dy - s * 0.54), s * 0.22, p);
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) => old.quarter != quarter || old.ground != ground;
}

class _AirPainter extends CustomPainter {
  _AirPainter(this.quarter, this.look, this.t) : super(repaint: t);
  final int quarter;
  final SeasonLook look;
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(11 + quarter);
    for (var i = 0; i < 20; i++) {
      final x0 = rnd.nextDouble(), y0 = rnd.nextDouble(), near = 0.5 + rnd.nextDouble() * 0.5;
      final laps = 1 + rnd.nextInt(2), swing = rnd.nextDouble() * math.pi * 2;
      // Whole laps in one turn of the clock, so the loop has no seam. Embers rise, everything else falls.
      final fall = (y0 + t.value * laps) % 1;
      final y = (quarter == 3 ? 1 - fall : fall) * size.height;
      final x = (x0 + math.sin(t.value * math.pi * 2 * (laps + 1) + swing) * 0.03) * size.width;
      final fade = math.sin(fall * math.pi);
      final paint = Paint()..color = Color.lerp(look.light, look.main, rnd.nextDouble() * (quarter == 1 ? 0.3 : 1))!.withValues(alpha: 0.75 * near * fade);
      final r = 5.0 * near;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(math.sin(t.value * math.pi * 2 * (laps + 1) + swing) * 0.9 + swing);
      switch (quarter) {
        case 1:
          canvas.drawCircle(Offset.zero, r * 0.45, paint);
        case 3:
          canvas.drawCircle(Offset.zero, r * 0.35, paint);
        default:
          // A petal, or a pointed leaf with its rib.
          canvas.drawPath(
            Path()
              ..moveTo(-r, 0)
              ..quadraticBezierTo(0, -r * (quarter == 2 ? 1.1 : 0.9), r, 0)
              ..quadraticBezierTo(0, r * (quarter == 2 ? 1.1 : 0.9), -r, 0)
              ..close(),
            paint,
          );
          if (quarter == 4) canvas.drawLine(Offset(-r * 1.4, 0), Offset(r * 0.6, 0), Paint()..color = look.deep.withValues(alpha: 0.5 * fade)..strokeWidth = 0.8);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_AirPainter old) => old.quarter != quarter;
}

/// The four chests on one line that fills as they are reached.
class _ChestPath extends StatelessWidget {
  const _ChestPath({required this.state, required this.possible});
  final SeasonState state;

  /// Training days still possible before the season ends.
  final int possible;

  @override
  Widget build(BuildContext context) {
    final next = state.nextChest;
    return SCard(
      padding: const EdgeInsets.fromLTRB(12, 6, 14, 6),
      child: Column(children: [
        for (final ch in state.chests)
          _ChestStop(
            key: ValueKey('chest-${state.season.key}-${ch.index}'),
            state: state,
            chest: ch,
            isNext: ch.index == next?.index,
            outOfReach: ch.days - state.count > possible,
            last: ch.index == state.chests.length - 1,
          ),
      ]),
    );
  }
}

class _ChestStop extends ConsumerWidget {
  const _ChestStop({super.key, required this.state, required this.chest, this.isNext = false, this.outOfReach = false, this.last = true});
  final SeasonState state;
  final SeasonChest chest;
  final bool isNext, outOfReach, last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final look = SeasonLook(state.season);
    final metal = chestColor(chest.index);
    final claimed = state.claimed.contains(chest.index);
    final reached = state.reached(chest);
    final claimable = state.claimable(chest);
    final left = chest.days - state.count;
    final title = chest.reward.unlocks.map(seasonTitleName).nonNulls.firstOrNull;
    final after = state.chests.elementAtOrNull(chest.index + 1);
    // How much of the line below this chest is walked already.
    final walked = !reached || after == null ? 0.0 : ((state.count - chest.days) / (after.days - chest.days)).clamp(0.0, 1.0);

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 68,
          child: Stack(alignment: Alignment.topCenter, children: [
            if (!last)
              Positioned(
                top: 74,
                bottom: 0,
                width: 4,
                child: LayoutBuilder(
                  builder: (context, c) => Stack(children: [
                    Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(color: t.track, borderRadius: BorderRadius.circular(2)))),
                    Container(height: c.maxHeight * walked, decoration: BoxDecoration(color: look.main, borderRadius: BorderRadius.circular(2))),
                  ]),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Stack(clipBehavior: Clip.none, children: [
                ChestArt(color: metal, size: 60, open: claimed, dim: !reached && !isNext, ready: claimable),
                if (reached && !claimed && !claimable)
                  Positioned(
                    right: -5,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: t.card),
                      child: Icon(Icons.check_circle_rounded, size: 20, color: t.mint),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(chest.name, style: AppType.title.copyWith(color: reached || isNext ? t.text : t.textSecondary)),
                  const SizedBox(height: 2),
                  Text(
                    claimed ? 'Claimed' : reached ? 'Day ${chest.days} reached' : 'Reached on day ${chest.days}',
                    style: AppType.caption.copyWith(color: reached && !claimed ? t.mint : t.textSecondary, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  RewardChips(RewardBundle(credits: chest.reward.credits, xp: chest.reward.xp, items: chest.reward.items), size: 14, dim: claimed),
                  if (title != null) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(Icons.workspace_premium_rounded, size: 17, color: AppColors.warning),
                      const SizedBox(width: 5),
                      Expanded(child: Text('Title: $title', style: AppType.bodyS.copyWith(color: AppColors.warning, fontWeight: FontWeight.w700))),
                    ]),
                  ],
                ]),
              ),
              if (claimable) ...[
                const SizedBox(width: 10),
                ClaimButton(
                  key: ValueKey('chest-claim-${state.season.key}-${chest.index}'),
                  claimable: true,
                  claimed: false,
                  onClaim: () => runClaim(context, () => ref.read(rewardActionsProvider).claimChest(state, chest), title: chest.name, hero: (open) => ChestArt(color: metal, size: 116, open: open, ready: true)),
                ),
              ] else if (isNext && !outOfReach) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: look.main.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('$left', style: AppType.number.copyWith(color: look.light)),
                    Text('day${left == 1 ? '' : 's'} to go', style: AppType.caption.copyWith(color: look.light)),
                  ]),
                ),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

/// The season's three months next to each other, a filled square for every day trained.
class _SeasonDays extends StatelessWidget {
  const _SeasonDays({required this.state, required this.today});
  final SeasonState state;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final look = SeasonLook(state.season);
    return SCard(
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, m) in state.season.months.indexed) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: _month(context, m, look)),
        ],
      ]),
    );
  }

  Widget _month(BuildContext context, DateTime m, SeasonLook look) {
    final t = context.tokens;
    final length = DateTime(m.year, m.month + 1, 0).day;
    final lead = DateTime(m.year, m.month).weekday % 7; // Sunday first
    final trained = state.days.where((d) => d.year == m.year && d.month == m.month).length;
    final now = DateTime(today.year, today.month, today.day);
    return Semantics(
      label: '${DateFormat('MMMM').format(m)}: $trained day${trained == 1 ? '' : 's'} trained',
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(DateFormat('MMM').format(m), style: AppType.title)),
          Text('$trained', style: AppType.title.copyWith(color: look.light, fontFeatures: AppType.tabular)),
        ]),
        const SizedBox(height: 10),
        GridView.count(
          padding: EdgeInsets.zero,
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 3,
          crossAxisSpacing: 3,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= length; d++)
              () {
                final day = DateTime(m.year, m.month, d);
                final done = state.days.contains(day);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3.5),
                    color: done ? look.main : t.track.withValues(alpha: day.isAfter(now) ? 0.35 : 1),
                    border: day == now ? Border.all(color: AppColors.textPrimary, width: 1.5) : null,
                  ),
                );
              }(),
          ],
        ),
      ]),
    );
  }
}

/// A finished season on one line; a tap shows its chests. [open] from the start when there is something to claim.
class _PastSeason extends StatefulWidget {
  _PastSeason({required this.state, this.open = false}) : super(key: ValueKey('past-season-${state.season.key}'));
  final SeasonState state;
  final bool open;

  @override
  State<_PastSeason> createState() => _PastSeasonState();
}

class _PastSeasonState extends State<_PastSeason> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = widget.state;
    final look = SeasonLook(p.season);
    final reached = [for (final ch in p.chests) if (p.reached(ch)) ch];
    final n = p.claimableCount;
    return _SeasonSurface(
      look: look,
      glow: n > 0,
      padding: EdgeInsets.zero,
      child: Column(children: [
        Pressable(
          onTap: reached.isEmpty ? null : () => setState(() => _open = !_open),
          semanticLabel: '${p.season.label}, ${p.count} days trained',
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              _Emblem(look: look, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p.season.name} ${p.season.year}', style: AppType.title),
                  Text(
                    n > 0 ? '$n chest${n == 1 ? '' : 's'} to open' : '${p.count} days · ${reached.length} of ${p.chests.length} chests',
                    style: AppType.caption.copyWith(color: n > 0 ? t.mint : t.textSecondary, fontWeight: n > 0 ? FontWeight.w700 : null),
                  ),
                ]),
              ),
              if (reached.isNotEmpty)
                AnimatedRotation(turns: _open ? 0.5 : 0, duration: motion(context, Motion.quick), child: Icon(Icons.expand_more_rounded, color: t.textSecondary)),
            ]),
          ),
        ),
        SExpand(
          open: _open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 14, 8),
            child: Column(children: [
              for (final ch in reached) _ChestStop(key: ValueKey('chest-${p.season.key}-${ch.index}'), state: p, chest: ch),
            ]),
          ),
        ),
      ]),
    );
  }
}
