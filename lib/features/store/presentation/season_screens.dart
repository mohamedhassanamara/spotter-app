import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/theme/season_palette.dart';
import '../../../core/widgets/game_ui.dart';
import '../../../core/ui/ui.dart';
import '../data/reward_providers.dart';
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
  const _SeasonSurface({super.key, required this.look, required this.child, this.padding = const EdgeInsets.all(16), this.glow = false});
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
/// pouring out. Not reached yet: greyed. Ready to claim: it glows and bobs.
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
    if (widget.dim) {
      art = Opacity(
        opacity: 0.5,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0,
            0.33, 0.33, 0.33, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: art,
        ),
      );
    }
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
    final light = Color.lerp(color, ChestPalette.shine, 0.35)!;
    final dark = Color.lerp(color, ChestPalette.iron, 0.55)!;

    // The glow behind a chest ready to open.
    if (glow > 0) {
      canvas.drawCircle(
        Offset(s * 0.5, s * 0.55),
        s * 0.62,
        Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.55 * glow), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset(s * 0.5, s * 0.55), radius: s * 0.62)),
      );
    }
    // Shadow.
    canvas.drawOval(r(0.12, 0.86, 0.88, 0.97), Paint()..color = ChestPalette.shadow);

    // The body.
    final body = RRect.fromRectAndCorners(r(0.1, 0.5, 0.9, 0.9), bottomLeft: Radius.circular(s * 0.08), bottomRight: Radius.circular(s * 0.08));
    canvas.drawRRect(body, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color, dark]).createShader(body.outerRect));

    if (open) {
      // Light pouring out, then the dark inside, then the lid thrown back.
      final mouth = r(0.12, 0.44, 0.88, 0.56);
      canvas.drawPath(
        Path()
          ..moveTo(s * 0.16, s * 0.5)
          ..lineTo(s * 0.02, s * 0.02)
          ..lineTo(s * 0.98, s * 0.02)
          ..lineTo(s * 0.84, s * 0.5)
          ..close(),
        Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [light.withValues(alpha: 0.7), light.withValues(alpha: 0)]).createShader(r(0, 0, 1, 0.5)),
      );
      canvas.drawOval(mouth, Paint()..color = ChestPalette.inside);
      canvas.drawOval(r(0.2, 0.46, 0.8, 0.54), Paint()..color = light.withValues(alpha: 0.85));
      final lid = Path()
        ..moveTo(s * 0.1, s * 0.47)
        ..lineTo(s * 0.17, s * 0.2)
        ..quadraticBezierTo(s * 0.5, s * 0.1, s * 0.83, s * 0.2)
        ..lineTo(s * 0.9, s * 0.47)
        ..quadraticBezierTo(s * 0.5, s * 0.4, s * 0.1, s * 0.47)
        ..close();
      canvas.drawPath(lid, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [dark, Color.lerp(dark, ChestPalette.inside, 0.5)!]).createShader(r(0.1, 0.1, 0.9, 0.47)));
      for (final x in [0.28, 0.72]) {
        canvas.drawLine(Offset(s * (x + (x < 0.5 ? -0.03 : 0.03)), s * 0.45), Offset(s * x, s * 0.16), Paint()
          ..color = ChestPalette.iron
          ..strokeWidth = s * 0.07);
      }
    } else {
      // The domed lid.
      final lid = RRect.fromRectAndCorners(r(0.1, 0.18, 0.9, 0.52), topLeft: Radius.elliptical(s * 0.4, s * 0.2), topRight: Radius.elliptical(s * 0.4, s * 0.2));
      canvas.drawRRect(lid, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, color]).createShader(lid.outerRect));
      canvas.drawArc(r(0.2, 0.22, 0.8, 0.5), math.pi * 1.15, math.pi * 0.7, false, Paint()
        ..color = ChestPalette.shine.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03
        ..strokeCap = StrokeCap.round);
    }

    // Iron bands down the body (and the lid when shut), the rim between them.
    final band = Paint()..shader = const LinearGradient(colors: [ChestPalette.ironLight, ChestPalette.iron]).createShader(r(0, 0, 1, 1));
    for (final x in [0.24, 0.68]) {
      canvas.drawRect(r(x, open ? 0.5 : 0.2, x + 0.08, 0.9), band);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(r(0.07, 0.48, 0.93, 0.55), Radius.circular(s * 0.02)), Paint()..color = ChestPalette.iron);

    // The brass lock.
    final plate = RRect.fromRectAndRadius(r(0.41, open ? 0.5 : 0.44, 0.59, open ? 0.64 : 0.64), Radius.circular(s * 0.04));
    canvas.drawRRect(plate, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [ChestPalette.brass, ChestPalette.brassDark]).createShader(plate.outerRect));
    if (!open) {
      canvas.drawCircle(Offset(s * 0.5, s * 0.52), s * 0.03, Paint()..color = ChestPalette.inside);
      canvas.drawRect(r(0.49, 0.52, 0.51, 0.6), Paint()..color = ChestPalette.inside);
    }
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
            const Spacer(),
            Flexible(
              child: Text(
                past > 0
                    ? '$past chest${past == 1 ? '' : 's'} to open'
                    : next == null
                        ? 'All chests · open ${_opens(s.season)}'
                        : '${next.days - s.count} to ${next.name.split(' ').first}',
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

/// A season: the days trained against the chests, each chest and what it gives, the days trained by month, past seasons.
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
    final look = SeasonLook(s.season);
    final next = s.nextChest;
    final max = s.chests.last.days;
    return Scaffold(
      key: const ValueKey('season-screen'),
      appBar: AppBar(title: const Text('Season')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          _SeasonSurface(
            look: look,
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _Emblem(look: look, size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s.season.name} Season', style: AppType.titleL),
                    Text('${s.season.year} · ${_range(s.season)}', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                  ]),
                ),
              ]),
              const SizedBox(height: 18),
              Row(children: [
                _Ring(value: s.count / max, look: look, size: 124, child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${s.count}', key: const ValueKey('season-days'), style: AppType.displayXL.copyWith(fontSize: 40, height: 1, fontFeatures: AppType.tabular)),
                  const SizedBox(height: 2),
                  Text('of $max days', style: AppType.caption.copyWith(color: t.textSecondary)),
                ])),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _Fact(icon: Icons.timer_outlined, color: look.light, text: s.ended ? 'Season over' : '${s.season.daysLeft(now)} days left'),
                    _Fact(icon: Icons.lock_clock_rounded, color: look.light, text: s.ended ? 'Chests open now' : 'Chests open ${_opens(s.season)}'),
                    _Fact(
                      icon: next == null ? Icons.emoji_events_rounded : Icons.flag_rounded,
                      color: look.light,
                      text: next == null ? 'Every chest reached' : '${next.days - s.count} more day${next.days - s.count == 1 ? '' : 's'} for the ${next.name.toLowerCase()}',
                    ),
                  ]),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 22),
          Row(children: [
            Expanded(child: Text('Chests', style: AppType.titleL)),
            if (!s.ended) Text('Open ${_opens(s.season)}', style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          SCard(padding: const EdgeInsets.fromLTRB(12, 16, 12, 8), child: SeasonTrack(state: s, chestSize: 46)),
          const SizedBox(height: 12),
          for (final ch in s.chests) _ChestCard(state: s, chest: ch),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text('Days trained', style: AppType.titleL)),
            Container(width: 12, height: 12, decoration: BoxDecoration(color: look.main, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 6),
            Text('a day you trained', style: AppType.caption.copyWith(color: t.textSecondary)),
          ]),
          const SizedBox(height: 10),
          for (final m in s.season.months)
            if (!m.isAfter(now)) _MonthGrid(month: m, days: s.days, look: look, today: now),
          if (past.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Past seasons', style: AppType.titleL),
            const SizedBox(height: 10),
            for (final p in past)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SeasonSurface(
                  key: ValueKey('past-season-${p.season.key}'),
                  look: SeasonLook(p.season),
                  glow: p.claimableCount > 0,
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      _Emblem(look: SeasonLook(p.season), size: 30),
                      const SizedBox(width: 10),
                      Expanded(child: Text(p.season.label, style: AppType.title)),
                      Text('${p.count} days', style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w700)),
                    ]),
                    const SizedBox(height: 14),
                    SeasonTrack(state: p, chestSize: 34),
                    for (final ch in p.chests)
                      if (p.reached(ch)) _ChestCard(state: p, chest: ch, flat: true),
                  ]),
                ),
              ),
          ],
          const SizedBox(height: 8),
          Text(
            'The year has four seasons: Frost (January–March), Bloom (April–June), Blaze (July–September) and Harvest (October–December). '
            'Every day you train counts once, lifting or cardio. Chests open when the season ends and stay yours to claim after.',
            style: AppType.caption.copyWith(color: t.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: context.tokens.text))),
        ]),
      );
}

/// A progress ring in the season's colours.
class _Ring extends StatelessWidget {
  const _Ring({required this.value, required this.look, required this.size, required this.child});
  final double value;
  final SeasonLook look;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: FollowValue(value: value.clamp(0.0, 1.0), duration: Motion.emphasized, builder: (context, v) => CustomPaint(
          painter: _RingPainter(value: v, track: context.tokens.raised, a: look.main, b: look.light),
          child: Center(child: child),
        )),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.track, required this.a, required this.b});
  final double value;
  final Color track, a, b;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 10.0;
    final rect = (Offset.zero & size).deflate(w / 2 + 2);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = w);
    if (value <= 0) return;
    final sweep = math.pi * 2 * value;
    final paint = Paint()
      ..shader = SweepGradient(startAngle: 0, endAngle: math.max(sweep, 0.01), colors: [a, b], transform: const GradientRotation(-math.pi / 2)).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.a != a || old.track != track;
}

class _ChestCard extends ConsumerWidget {
  const _ChestCard({required this.state, required this.chest, this.flat = false});
  final SeasonState state;
  final SeasonChest chest;
  final bool flat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final look = SeasonLook(state.season);
    final metal = chestColor(chest.index);
    final claimed = state.claimed.contains(chest.index);
    final reached = state.reached(chest);
    final status = claimed
        ? _Status(icon: Icons.check_circle_rounded, color: t.mint, text: 'Claimed')
        : state.claimable(chest)
            ? ClaimButton(
                key: ValueKey('chest-claim-${state.season.key}-${chest.index}'),
                claimable: true,
                claimed: false,
                onClaim: () => runClaim(context, () => ref.read(rewardActionsProvider).claimChest(state, chest), title: chest.name, hero: (open) => ChestArt(color: metal, size: 116, open: open, ready: true)),
              )
            : reached
                ? _Status(icon: Icons.lock_clock_rounded, color: look.light, text: 'Opens\n${_opens(state.season)}')
                : _Status(value: '${chest.days - state.count}', color: t.text, text: 'days to go');
    final content = Row(children: [
      ChestArt(color: metal, size: 58, open: claimed, dim: !reached, ready: state.claimable(chest)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(chest.name, style: AppType.title.copyWith(fontSize: 16)),
            RarityTag(chest.rarity),
          ]),
          const SizedBox(height: 6),
          if (reached)
            Text('${chest.days} days · reached', style: AppType.caption.copyWith(color: t.mint, fontWeight: FontWeight.w700))
          else
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: FollowValue(value: state.count / chest.days, builder: (context, v) => LinearProgressIndicator(value: v, minHeight: 5, color: look.main, backgroundColor: t.raised)),
                ),
              ),
              const SizedBox(width: 8),
              Text('${state.count}/${chest.days}', style: AppType.caption.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular)),
            ]),
          const SizedBox(height: 8),
          RewardChips(chest.reward, size: 13, dim: claimed),
        ]),
      ),
      const SizedBox(width: 10),
      SizedBox(width: 78, child: Center(child: Swap(id: (claimed, state.claimable(chest), reached), alignment: Alignment.center, child: status))),
    ]);
    if (flat) return Padding(key: ValueKey('chest-${state.season.key}-${chest.index}'), padding: const EdgeInsets.only(top: 12), child: content);
    return Padding(
      key: ValueKey('chest-${state.season.key}-${chest.index}'),
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.cardRadius),
          gradient: LinearGradient(colors: [metal.withValues(alpha: reached ? 0.16 : 0.06), t.card], stops: const [0, 0.6]),
          border: Border.all(color: metal.withValues(alpha: reached ? 0.45 : 0.14)),
        ),
        child: Padding(padding: const EdgeInsets.all(12), child: content),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({this.icon, this.value, required this.color, required this.text});
  final IconData? icon;
  final String? value;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Icon(icon, color: color, size: 24),
        if (value != null) Text(value!, style: AppType.titleL.copyWith(color: color, height: 1.1, fontFeatures: AppType.tabular)),
        const SizedBox(height: 2),
        Text(text, textAlign: TextAlign.center, style: AppType.caption.copyWith(color: context.tokens.textSecondary, fontWeight: FontWeight.w700)),
      ]);
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.days, required this.look, required this.today});
  final DateTime month;
  final Set<DateTime> days;
  final SeasonLook look;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final lead = DateTime(month.year, month.month).weekday % 7; // Sunday first
    final trained = days.where((d) => d.year == month.year && d.month == month.month).length;
    final todayKey = DateTime(today.year, today.month, today.day);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(DateFormat('MMMM').format(month), style: AppType.title)),
            Text('$trained day${trained == 1 ? '' : 's'}', style: AppType.bodyS.copyWith(color: look.light, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
              Expanded(child: Center(child: Text(d, style: AppType.caption.copyWith(color: t.textTertiary, fontWeight: FontWeight.w700)))),
          ]),
          const SizedBox(height: 6),
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 5,
            crossAxisSpacing: 5,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (var d = 1; d <= count; d++)
                () {
                  final day = DateTime(month.year, month.month, d);
                  final done = days.contains(day);
                  final future = day.isAfter(todayKey);
                  final isToday = day == todayKey;
                  return Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: done ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [look.light, look.main]) : null,
                      color: done ? null : (future ? null : t.raised.withValues(alpha: 0.5)),
                      border: isToday ? Border.all(color: look.light, width: 1.5) : null,
                    ),
                    alignment: Alignment.center,
                    child: done
                        ? Icon(Icons.check_rounded, size: 16, color: look.deep)
                        : Text('$d', style: AppType.caption.copyWith(color: future ? t.textTertiary.withValues(alpha: 0.5) : t.textTertiary)),
                  );
                }(),
            ],
          ),
        ]),
      ),
    );
  }
}
