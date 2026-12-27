import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/colors.dart';
import '../database/local_db.dart';
import '../widgets/app_bars/primary_app_bar.dart';

class QiblaScreen extends StatefulWidget {
  final bool isActive;

  const QiblaScreen({Key? key, this.isActive = false}) : super(key: key);

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  static const _methodChannel = MethodChannel('nuun/qibla');
  static const _eventChannel = EventChannel('nuun/qibla_stream');

  static const double _kaabaLat = 21.422487;
  static const double _kaabaLon = 39.826206;

  StreamSubscription<dynamic>? _sensorSub;

  double? _lat;
  double? _lon;
  double _declination = 0.0;
  bool _loadingLoc = false;
  bool _hasRequestedOnce = false;
  String? _locError;

  double _smoothSin = 0.0;
  double _smoothCos = 1.0;
  bool _hasCompassReading = false;
  double _headingTrue = 0.0;
  double _pitchDeg = 0.0;
  double _rollDeg = 0.0;
  double _fieldUt = 45.0;
  int _accuracy = 2;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _lat = LocalDb.getQiblaLat;
    _lon = LocalDb.getQiblaLon;
    _declination = LocalDb.getQiblaDeclination;
    if (widget.isActive) {
      _activateQibla();
    }
  }

  @override
  void didUpdateWidget(covariant QiblaScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _activateQibla();
    } else if (!widget.isActive && oldWidget.isActive) {
      _sensorSub?.cancel();
      _sensorSub = null;
    }
  }

  void _activateQibla() {
    if (kIsWeb) return;
    _startCompass();
    if ((_lat == null || _lon == null) && !_hasRequestedOnce) {
      _hasRequestedOnce = true;
      _refreshGpsLocation();
    }
  }

  @override
  void dispose() {
    _sensorSub?.cancel();
    super.dispose();
  }

  void _startCompass() {
    _sensorSub?.cancel();
    _sensorSub = _eventChannel.receiveBroadcastStream().listen(
      (dynamic raw) {
        if (raw is! Map) return;
        final magAzimuth = (raw['azimuth'] as num?)?.toDouble();
        if (magAzimuth == null) return;

        final trueDeg = (magAzimuth + _declination + 360.0) % 360.0;
        final rad = trueDeg * math.pi / 180.0;

        const alpha = 0.16;
        if (!_hasCompassReading) {
          _smoothSin = math.sin(rad);
          _smoothCos = math.cos(rad);
          _hasCompassReading = true;
        } else {
          _smoothSin = _smoothSin + alpha * (math.sin(rad) - _smoothSin);
          _smoothCos = _smoothCos + alpha * (math.cos(rad) - _smoothCos);
        }

        final smoothedDeg =
            (math.atan2(_smoothSin, _smoothCos) * 180.0 / math.pi + 360.0) %
                360.0;

        final pitch = (raw['pitch'] as num?)?.toDouble() ?? 0.0;
        final roll = (raw['roll'] as num?)?.toDouble() ?? 0.0;
        final ut = (raw['fieldUt'] as num?)?.toDouble() ?? 45.0;
        final acc = (raw['accuracy'] as num?)?.toInt() ?? 2;

        final qiblaBearing = _computeQiblaBearing();
        if (qiblaBearing != null) {
          final diff = _shortestAngleDiff(smoothedDeg, qiblaBearing).abs();
          final aligned = diff <= 3.0;
          if (aligned && !_wasAligned) {
            HapticFeedback.mediumImpact();
          }
          _wasAligned = aligned;
        }

        if (mounted) {
          setState(() {
            _headingTrue = smoothedDeg;
            _pitchDeg = pitch;
            _rollDeg = roll;
            _fieldUt = ut;
            _accuracy = acc;
          });
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _refreshGpsLocation() async {
    if (kIsWeb) return;
    setState(() {
      _loadingLoc = true;
      _locError = null;
    });
    try {
      final res = await _methodChannel.invokeMethod<dynamic>('getLocation');
      if (res is Map) {
        final lat = (res['lat'] as num?)?.toDouble();
        final lon = (res['lon'] as num?)?.toDouble();
        final decl = (res['declination'] as num?)?.toDouble() ?? 0.0;
        if (lat != null && lon != null) {
          await LocalDb.setQiblaLocation(lat, lon, decl);
          if (mounted) {
            setState(() {
              _lat = lat;
              _lon = lon;
              _declination = decl;
              _loadingLoc = false;
            });
          }
          return;
        }
      }
      if (mounted) {
        setState(() {
          _loadingLoc = false;
          _locError = 'Location unavailable';
        });
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _loadingLoc = false;
          _locError = e.message ?? 'Location permission needed';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingLoc = false;
          _locError = 'Location unavailable';
        });
      }
    }
  }

  double? _computeQiblaBearing() {
    if (_lat == null || _lon == null) return null;
    final phi1 = _lat! * math.pi / 180.0;
    final phi2 = _kaabaLat * math.pi / 180.0;
    final dLambda = (_kaabaLon - _lon!) * math.pi / 180.0;

    final y = math.sin(dLambda);
    final x = math.cos(phi1) * math.tan(phi2) - math.sin(phi1) * math.cos(dLambda);
    return (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  }

  double _shortestAngleDiff(double fromDeg, double toDeg) {
    return ((toDeg - fromDeg + 540.0) % 360.0) - 180.0;
  }

  String _cardinal(double deg) {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return dirs[((deg + 22.5) % 360 ~/ 45) % 8];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.white : AppColors.beigeInk;
    final muted = isDark ? AppColors.grey3 : AppColors.beigeInkMuted;
    final surface = isDark ? AppColors.black2 : AppColors.beigeSurface;
    final border = isDark ? Colors.white12 : AppColors.beigeBorder;
    final alignedColor =
        isDark ? const Color(0xFF7FD1AE) : const Color(0xFF1F6A4A);
    final warnColor =
        isDark ? const Color(0xFFE9B872) : const Color(0xFFA86400);

    final qiblaBearing = _computeQiblaBearing();
    final double? deltaDeg = (qiblaBearing != null && _hasCompassReading)
        ? _shortestAngleDiff(_headingTrue, qiblaBearing)
        : null;
    final bool isAligned = deltaDeg != null && deltaDeg.abs() <= 3.0;
    final bool hasInterference =
        _hasCompassReading && (_fieldUt < 22.0 || _fieldUt > 72.0);
    final bool lowAccuracy = _hasCompassReading && _accuracy <= 1;
    final bool isFlat = _pitchDeg.abs() <= 15.0 && _rollDeg.abs() <= 15.0;

    // Only show a subtle warning if something actually needs attention
    String? subtleNote;
    Color noteColor = muted;
    if (kIsWeb) {
      subtleNote = 'Available on Android';
    } else if (_locError != null && qiblaBearing == null) {
      subtleNote = _locError;
      noteColor = warnColor;
    } else if (hasInterference) {
      subtleNote = 'Move away from metal';
      noteColor = warnColor;
    } else if (!isFlat && _hasCompassReading) {
      subtleNote = 'Hold flat';
      noteColor = muted;
    } else if (lowAccuracy) {
      subtleNote = 'Calibrate · figure-8';
      noteColor = warnColor;
    }

    return Scaffold(
      appBar: const PrimaryAppBar(title: 'Nūn'),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),

            // Minimal angle readout
            if (qiblaBearing != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${qiblaBearing.round()}°',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                      letterSpacing: -0.8,
                      color: isAligned ? alignedColor : ink,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _cardinal(qiblaBearing),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: isAligned ? alignedColor : muted,
                    ),
                  ),
                ],
              )
            else
              Text(
                'Qibla',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w400,
                  color: ink,
                ),
              ),

            const SizedBox(height: 28),

            // Clean minimal compass dial
            SizedBox(
              width: 264,
              height: 264,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 0,
                    child: Container(
                      width: 2.5,
                      height: 11,
                      decoration: BoxDecoration(
                        color: isAligned ? alignedColor : ink,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Container(
                    width: 236,
                    height: 236,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: surface,
                      border: Border.all(
                        color: isAligned ? alignedColor : border,
                        width: isAligned ? 2.0 : 0.9,
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: -_headingTrue * math.pi / 180.0,
                    child: SizedBox(
                      width: 220,
                      height: 220,
                      child: CustomPaint(
                        painter: _CompassDialPainter(
                          ink: ink,
                          muted: muted,
                          border: border,
                        ),
                      ),
                    ),
                  ),
                  if (qiblaBearing != null)
                    Transform.rotate(
                      angle: ((qiblaBearing - _headingTrue) * math.pi / 180.0),
                      child: SizedBox(
                        width: 220,
                        height: 220,
                        child: CustomPaint(
                          painter: _QiblaNeedlePainter(
                            color: isAligned ? alignedColor : ink,
                          ),
                        ),
                      ),
                    ),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isFlat ? border : warnColor.withOpacity(0.5),
                        width: 0.9,
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: Offset(
                      (_rollDeg.clamp(-25.0, 25.0) / 25.0) * 10.0,
                      (-_pitchDeg.clamp(-25.0, 25.0) / 25.0) * 10.0,
                    ),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isAligned
                            ? alignedColor
                            : (isFlat ? ink : warnColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Single quiet status or locate action (no cluttered text)
            SizedBox(
              height: 36,
              child: Center(
                child: subtleNote != null
                    ? Text(
                        subtleNote,
                        style: TextStyle(fontSize: 13, color: noteColor),
                      )
                    : (isAligned
                        ? Icon(
                            Icons.check_rounded,
                            size: 20,
                            color: alignedColor,
                          )
                        : const SizedBox.shrink()),
              ),
            ),

            const Spacer(flex: 2),

            // Quiet single locate button
            if (!kIsWeb)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: InkWell(
                  onTap: _loadingLoc ? null : _refreshGpsLocation,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: border, width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.my_location_rounded,
                          size: 15,
                          color: muted,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _loadingLoc ? 'Locating…' : 'Locate',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CompassDialPainter extends CustomPainter {
  final Color ink;
  final Color muted;
  final Color border;

  _CompassDialPainter({
    required this.ink,
    required this.muted,
    required this.border,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final tickPaint = Paint()
      ..color = border
      ..strokeWidth = 0.9;
    final majorPaint = Paint()
      ..color = muted.withOpacity(0.55)
      ..strokeWidth = 1.3;

    for (int deg = 0; deg < 360; deg += 15) {
      final rad = (deg - 90) * math.pi / 180.0;
      final isMajor = deg % 90 == 0;
      final inner = radius - (isMajor ? 9 : 4.5);
      canvas.drawLine(
        Offset(center.dx + inner * math.cos(rad),
            center.dy + inner * math.sin(rad)),
        Offset(center.dx + radius * math.cos(rad),
            center.dy + radius * math.sin(rad)),
        isMajor ? majorPaint : tickPaint,
      );
    }

    const labels = {'N': 0, 'E': 90, 'S': 180, 'W': 270};
    labels.forEach((label, deg) {
      final rad = (deg - 90) * math.pi / 180.0;
      final pos = Offset(
        center.dx + (radius - 22) * math.cos(rad),
        center.dy + (radius - 22) * math.sin(rad),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: label == 'N' ? FontWeight.w700 : FontWeight.w500,
            color: label == 'N' ? ink : muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    });
  }

  @override
  bool shouldRepaint(covariant _CompassDialPainter oldDelegate) =>
      oldDelegate.ink != ink || oldDelegate.muted != muted;
}

class _QiblaNeedlePainter extends CustomPainter {
  final Color color;
  _QiblaNeedlePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const topY = 18.0;

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx, center.dy - 17),
      Offset(center.dx, topY + 12),
      linePaint,
    );

    final path = Path()
      ..moveTo(center.dx, topY)
      ..lineTo(center.dx - 7, topY + 14)
      ..lineTo(center.dx, topY + 10)
      ..lineTo(center.dx + 7, topY + 14)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _QiblaNeedlePainter oldDelegate) =>
      oldDelegate.color != color;
}
