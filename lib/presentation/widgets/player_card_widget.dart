import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utilities/color_utils.dart';
import '../../domain/models/player.dart';
import '../../domain/models/team.dart';

/// Metallic Bronze/Silver/Gold/Icon player card modeled after modern FC career cards.
class PlayerCardWidget extends StatelessWidget {
  final Player player;
  final Team club;
  final bool isStarter;

  const PlayerCardWidget({
    super.key,
    required this.player,
    required this.club,
    this.isStarter = false,
  });

  @override
  Widget build(BuildContext context) {
    final isIcon = player.overall >= 85;
    final isGold = player.overall >= 76 && player.overall < 85;

    final gradColors = isIcon
        ? const [Color(0xFF282C38), Color(0xFF5C6275), Color(0xFF1F232D)]
        : (isGold
            ? const [Color(0xFF5A4512), Color(0xFFD4AF37), Color(0xFF3E2E0B)]
            : const [Color(0xFF383E4A), Color(0xFF7B8494), Color(0xFF252A33)]);

    final borderColor = isIcon
        ? const Color(0xFFE0E6F0)
        : (isGold ? AppTheme.goldBright : const Color(0xFFB0BEC5));

    final clubColor = ColorUtils.fromHex(club.primaryColorHex);
    final clubAccent = ColorUtils.fromHex(club.secondaryColorHex);

    return Container(
      width: 215,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradColors,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: borderColor.withAlpha(45),
            blurRadius: 16,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Text(
                    '${player.overall}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      height: 1.0,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    player.position,
                    style: TextStyle(
                      color: borderColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '#${player.jerseyNumber}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: clubColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: clubAccent, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      club.shortName.substring(0, club.shortName.length >= 2 ? 2 : 1),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 7.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 92,
                  child: CustomPaint(
                    painter: _PlayerBustPainter(
                      player: player,
                      kitPrimary: clubColor,
                      kitSecondary: clubAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white24, height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  player.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (isStarter) ...[
                const SizedBox(width: 4),
                const Icon(Icons.star_rounded, color: AppTheme.neonLime, size: 14),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _statLine('HIZ', player.speed),
                  _statLine('ŞUT', player.shooting),
                  _statLine('PAS', player.passing),
                ],
              ),
              Container(width: 1, height: 42, color: Colors.white24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _statLine('DRİ', player.dribbling),
                  _statLine('SAV', player.defending),
                  _statLine('FİZ', player.physical),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statLine(String label, int val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Text(
            '$val',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerBustPainter extends CustomPainter {
  final Player player;
  final Color kitPrimary;
  final Color kitSecondary;

  static const _skins = [
    Color(0xFFF3C6A5),
    Color(0xFFE5B28A),
    Color(0xFFD2996C),
    Color(0xFFB5784B),
    Color(0xFF8D5534),
    Color(0xFF5D3822),
  ];
  static const _hairs = [
    Color(0xFF1A1614),
    Color(0xFF3E2723),
    Color(0xFF5D4037),
    Color(0xFFC89B54),
    Color(0xFF212121),
    Color(0xFF8D6E63),
    Color(0xFFD7CCC8),
    Color(0xFF4E342E),
  ];

  const _PlayerBustPainter({
    required this.player,
    required this.kitPrimary,
    required this.kitSecondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.52;
    final skin = _skins[player.skinVariant];
    final hair = _hairs[player.hairVariant];

    // Shoulders & kit
    final torsoPath = Path()
      ..moveTo(cx - 34, size.height)
      ..quadraticBezierTo(cx - 32, size.height * 0.56, cx - 12, size.height * 0.52)
      ..lineTo(cx + 12, size.height * 0.52)
      ..quadraticBezierTo(cx + 32, size.height * 0.56, cx + 34, size.height)
      ..close();
    canvas.drawPath(torsoPath, Paint()..color = kitPrimary);

    // Collar trim
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, size.height * 0.54), width: 24, height: 14),
      0,
      3.14,
      false,
      Paint()
        ..color = kitSecondary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );

    // Neck
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, size.height * 0.48), width: 12, height: 14),
      Paint()..color = skin,
    );

    // Head
    final headCenter = Offset(cx, size.height * 0.31);
    canvas.drawOval(
      Rect.fromCenter(center: headCenter, width: 28, height: 34),
      Paint()..color = skin,
    );

    // Hair
    canvas.drawArc(
      Rect.fromCenter(center: headCenter.translate(0, -6), width: 30, height: 26),
      3.14,
      3.14,
      true,
      Paint()..color = hair,
    );

    // Facial details
    final eyePaint = Paint()..color = const Color(0xFF1A1A1A);
    canvas.drawCircle(headCenter.translate(-5.5, -1), 1.6, eyePaint);
    canvas.drawCircle(headCenter.translate(5.5, -1), 1.6, eyePaint);
    canvas.drawLine(
      headCenter.translate(-4, 8),
      headCenter.translate(4, 8),
      Paint()
        ..color = const Color(0xFF5A3325)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PlayerBustPainter oldDelegate) =>
      oldDelegate.player.id != player.id;
}
