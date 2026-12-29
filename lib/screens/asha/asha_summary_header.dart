import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/app_enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_text.dart';
import '../../core/utils/pregnancy_utils.dart';
import '../../models/mother_model.dart';

/// The day at a glance, at the top of the ASHA dashboard: risk levels, recent
/// health checks and the next check-up.
class AshaSummaryHeader extends StatelessWidget {
  const AshaSummaryHeader({
    required this.mothers,
    required this.checkUps,
    required this.onOpenSchedule,
    this.topBar,
    this.emergencyBanner,
    super.key,
  });

  /// Null while loading.
  final List<MotherModel>? mothers;
  final Stream<List<Map<String, dynamic>>> checkUps;
  final VoidCallback onOpenSchedule;
  final Widget? topBar;
  final Widget? emergencyBanner;

  /// How far back a health check still counts as recent.
  static const recentDays = 30;

  // Lighter than RiskColors, so they can be read on the dark background.
  static const _riskColors = {
    RiskLevel.high: Color(0xFFFCA5A5),
    RiskLevel.moderate: Color(0xFFFDBA74),
    RiskLevel.low: Color(0xFF86EFAC),
  };

  static TextStyle _text(double size, FontWeight weight, Color color) =>
      GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF134E4A), AshaColors.primaryDark],
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?topBar,
            ?emergencyBanner,
            const SizedBox(height: 22),
            _risks(),
            const SizedBox(height: 20),
            _recentChecks(),
            const SizedBox(height: 16),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: checkUps,
              builder: (context, snapshot) => _schedule(snapshot),
            ),
          ],
        ),
      ),
    ),
  );

  int _count(RiskLevel level) =>
      mothers?.where((m) => m.riskLevel == level).length ?? 0;

  Widget _risks() {
    final total = mothers?.length;
    final attention = _count(RiskLevel.high) + _count(RiskLevel.moderate);
    final title = total == null
        ? 'Loading…'
        : total == 0
        ? 'No mothers yet'
        : attention == 0
        ? 'All at low risk'
        : attention == 1
        ? '1 mother needs attention'
        : '$attention mothers need attention';
    return Row(
      children: [
        SizedBox(
          width: 116,
          height: 116,
          child: CustomPaint(
            painter: _RingPainter([
              for (final entry in _riskColors.entries)
                (_count(entry.key), entry.value),
            ]),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text(
                      total == null ? '–' : '$total',
                      style: _text(
                        36,
                        FontWeight.w800,
                        Colors.white,
                      ).copyWith(height: 1),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      total == 1 ? 'MOTHER' : 'MOTHERS',
                      style: _text(
                        11,
                        FontWeight.w600,
                        Colors.white70,
                      ).copyWith(letterSpacing: 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _text(20, FontWeight.w700, Colors.white)),
              const SizedBox(height: 8),
              for (final entry in _riskColors.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Icon(entry.key.icon, size: 16, color: entry.value),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.key.label,
                          style: _text(14, FontWeight.w500, Colors.white),
                        ),
                      ),
                      Text(
                        '${_count(entry.key)}',
                        style: _text(16, FontWeight.w700, entry.value),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _recentChecks() {
    final all = mothers ?? const [];
    final since = DateTime.now().subtract(const Duration(days: recentDays));
    final recent = all
        .where((m) => m.lastCheckAt?.isAfter(since) ?? false)
        .length;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Health check in the last $recentDays days',
                style: _text(13, FontWeight.w500, Colors.white70),
              ),
            ),
            Text(
              '$recent of ${all.length}',
              style: _text(13, FontWeight.w700, Colors.white),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: all.isEmpty ? 0 : recent / all.length,
            minHeight: 10,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation(Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _schedule(AsyncSnapshot<List<Map<String, dynamic>>> snapshot) {
    final now = DateTime.now();
    DateTime dateOf(Map<String, dynamic> row) =>
        (row['date'] as Timestamp).toDate();
    final rows = snapshot.data;
    final upcoming = [
      for (final row in rows ?? const <Map<String, dynamic>>[])
        if (dateOf(row).isAfter(now)) row,
    ];
    final weekEnd = now.add(const Duration(days: 7));
    final thisWeek = upcoming
        .where((row) => dateOf(row).isBefore(weekEnd))
        .length;
    final dueSoon = mothers
        ?.where((m) => PregnancyUtils.isNearTerm(m.gestationalWeeks))
        .length;
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tile(
                rows == null ? null : thisWeek,
                'Check-ups in 7 days',
                onTap: onOpenSchedule,
              ),
              const SizedBox(width: 10),
              _tile(
                rows == null ? null : rows.length - upcoming.length,
                'Past check-ups to update',
                onTap: onOpenSchedule,
              ),
              const SizedBox(width: 10),
              _tile(dueSoon, 'Babies due soon'),
            ],
          ),
        ),
        if (rows != null || snapshot.hasError) ...[
          const SizedBox(height: 12),
          _next(upcoming.firstOrNull, failed: snapshot.hasError),
        ],
      ],
    );
  }

  Widget _tile(int? value, String label, {VoidCallback? onTap}) => Expanded(
    child: Material(
      color: Colors.white12,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Column(
            children: [
              Text(
                value == null ? '–' : '$value',
                style: _text(20, FontWeight.w700, Colors.white),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: _text(11.5, FontWeight.w500, Colors.white70),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _next(Map<String, dynamic>? row, {required bool failed}) {
    final date = (row?['date'] as Timestamp?)?.toDate();
    final place = '${row?['facilityName'] ?? ''}'.trim();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpenSchedule,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AshaColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: date == null
                    ? const Icon(
                        Icons.event_available,
                        color: AshaColors.primaryDark,
                      )
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          children: [
                            Text(
                              '${date.day}',
                              style: _text(
                                24,
                                FontWeight.w800,
                                AshaColors.primaryDark,
                              ).copyWith(height: 1.1),
                            ),
                            Text(
                              PregnancyUtils.monthName(date).toUpperCase(),
                              style: _text(
                                11,
                                FontWeight.w700,
                                AshaColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Next check-up',
                      style: _text(12, FontWeight.w500, AshaColors.inkMuted),
                    ),
                    Text(
                      failed
                          ? 'Could not load check-ups'
                          : row == null
                          ? 'None planned'
                          : '${row['motherName'] ?? 'Unknown'}',
                      style: _text(17, FontWeight.w700, AshaColors.ink),
                    ),
                    if (date != null)
                      Text(
                        [
                          '${daysAwayText(date)}, ${clockText(date)}',
                          if (place.isNotEmpty) place,
                        ].join(' • '),
                        style: _text(13, FontWeight.w400, AshaColors.inkMuted),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AshaColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A ring split by how many mothers are at each risk level.
class _RingPainter extends CustomPainter {
  _RingPainter(this.parts);

  final List<(int, Color)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 11.0;
    final area = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final total = parts.fold(0, (sum, part) => sum + part.$1);
    if (total == 0) {
      canvas.drawArc(area, 0, 2 * pi, false, paint..color = Colors.white24);
      return;
    }
    final gap = parts.where((part) => part.$1 > 0).length > 1 ? 0.06 : 0.0;
    var start = -pi / 2;
    for (final (count, color) in parts) {
      if (count == 0) continue;
      final sweep = 2 * pi * count / total;
      canvas.drawArc(
        area,
        start + gap / 2,
        sweep - gap,
        false,
        paint..color = color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.parts.toString() != parts.toString();
}
