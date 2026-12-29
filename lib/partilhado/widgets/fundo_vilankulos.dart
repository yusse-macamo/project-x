import 'dart:math';

import 'package:flutter/material.dart';

import 'package:project_x/nucleo/tema/cores_app.dart';

/// A baía de Vilankulos ao pôr do sol: céu, sol a tocar no mar, as ilhas do
/// Bazaruto ao fundo, um dhow de vela latina e a praia. Desenhado em código,
/// sem imagens, para não pesar na app.
class FundoVilankulos extends StatelessWidget {
  const FundoVilankulos({super.key});

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: CustomPaint(painter: _PintorVilankulos(), size: Size.infinite),
    );
  }
}

class _PintorVilankulos extends CustomPainter {
  const _PintorVilankulos();

  /// Altura do horizonte, em fração do ecrã.
  static const double _horizonte = 0.6;

  @override
  void paint(Canvas canvas, Size tamanho) {
    final double l = tamanho.width;
    final double a = tamanho.height;
    final double yHorizonte = a * _horizonte;
    final Offset centroSol = Offset(l * 0.62, yHorizonte);
    final double raioSol = l * 0.16;
    // O brilho do sol é maior do que o desenho: sem isto, pinta fora.
    canvas.clipRect(Offset.zero & tamanho);

    _ceu(canvas, l, yHorizonte);
    _sol(canvas, centroSol, raioSol);
    _ilhas(canvas, l, yHorizonte);
    _mar(canvas, l, a, yHorizonte);
    _reflexo(canvas, centroSol, raioSol, a);
    _dhow(canvas, Offset(l * 0.26, yHorizonte + (a - yHorizonte) * 0.32), l);
    _praia(canvas, l, a);
  }

  void _ceu(Canvas canvas, double l, double yHorizonte) {
    final Rect ceu = Rect.fromLTWH(0, 0, l, yHorizonte);
    canvas.drawRect(
      ceu,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            CoresApp.marinho,
            CoresApp.marinhoClaro,
            CoresApp.terracota,
            CoresApp.destaque,
          ],
          stops: <double>[0, 0.38, 0.78, 1],
        ).createShader(ceu),
    );
  }

  void _sol(Canvas canvas, Offset centro, double raio) {
    canvas.drawCircle(
      centro,
      raio * 3,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            CoresApp.destaqueClara.withValues(alpha: 0.55),
            CoresApp.destaque.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: centro, radius: raio * 3)),
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, centro.dx * 4, centro.dy));
    canvas.drawCircle(centro, raio, Paint()..color = CoresApp.destaqueClara);
    canvas.restore();
  }

  /// Bazaruto e Benguerra: dunas baixas e compridas na linha do horizonte.
  void _ilhas(Canvas canvas, double l, double yHorizonte) {
    final Paint tinta = Paint()
      ..color = CoresApp.marinho.withValues(alpha: 0.75);
    final Path ilhas = Path()
      ..moveTo(-l * 0.05, yHorizonte)
      ..quadraticBezierTo(
        l * 0.08,
        yHorizonte - l * 0.045,
        l * 0.2,
        yHorizonte - l * 0.03,
      )
      ..quadraticBezierTo(l * 0.3, yHorizonte - l * 0.02, l * 0.38, yHorizonte)
      ..close()
      ..moveTo(l * 0.78, yHorizonte)
      ..quadraticBezierTo(
        l * 0.86,
        yHorizonte - l * 0.03,
        l * 0.95,
        yHorizonte - l * 0.022,
      )
      ..quadraticBezierTo(
        l * 1.02,
        yHorizonte - l * 0.015,
        l * 1.05,
        yHorizonte,
      )
      ..close();
    canvas.drawPath(ilhas, tinta);
  }

  void _mar(Canvas canvas, double l, double a, double yHorizonte) {
    final Rect mar = Rect.fromLTWH(0, yHorizonte, l, a - yHorizonte);
    canvas.drawRect(
      mar,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            CoresApp.primaria,
            CoresApp.primariaEscura,
            CoresApp.marinho,
          ],
          stops: <double>[0, 0.45, 1],
        ).createShader(mar),
    );
    final Paint ondas = Paint()
      ..color = CoresApp.primariaClara.withValues(alpha: 0.12)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final Random aleatorio = Random(7);
    for (int i = 0; i < 26; i++) {
      final double y = yHorizonte + (a - yHorizonte) * (0.06 + i * 0.03);
      final double x = aleatorio.nextDouble() * l;
      final double comprimento = l * (0.04 + aleatorio.nextDouble() * 0.1);
      canvas.drawLine(Offset(x, y), Offset(x + comprimento, y), ondas);
    }
  }

  /// O caminho de luz do sol sobre a água: traços que se estreitam e se
  /// apagam para perto.
  void _reflexo(Canvas canvas, Offset sol, double raio, double a) {
    final Paint luz = Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 14; i++) {
      final double y = sol.dy + 6 + i * 9.0;
      if (y > a * 0.86) {
        break;
      }
      final double meia = raio * (1 - i * 0.055) * (i.isEven ? 1 : 0.7);
      luz.color = CoresApp.destaqueClara.withValues(
        alpha: (0.85 - i * 0.055).clamp(0, 1),
      );
      canvas.drawLine(Offset(sol.dx - meia, y), Offset(sol.dx + meia, y), luz);
    }
  }

  /// Dhow em contraluz: casco baixo e vela latina triangular.
  void _dhow(Canvas canvas, Offset base, double l) {
    final double e = l * 0.0011;
    final Paint sombra = Paint()..color = CoresApp.marinho;
    final Path casco = Path()
      ..moveTo(base.dx - 62 * e, base.dy - 10 * e)
      ..lineTo(base.dx + 70 * e, base.dy - 14 * e)
      ..quadraticBezierTo(
        base.dx + 50 * e,
        base.dy + 6 * e,
        base.dx + 20 * e,
        base.dy + 6 * e,
      )
      ..lineTo(base.dx - 40 * e, base.dy + 6 * e)
      ..quadraticBezierTo(
        base.dx - 55 * e,
        base.dy + 2 * e,
        base.dx - 62 * e,
        base.dy - 10 * e,
      )
      ..close();
    canvas.drawPath(casco, sombra);

    canvas.drawLine(
      Offset(base.dx, base.dy - 12 * e),
      Offset(base.dx - 4 * e, base.dy - 120 * e),
      sombra..strokeWidth = 3 * e,
    );
    final Path vela = Path()
      ..moveTo(base.dx - 60 * e, base.dy - 150 * e)
      ..quadraticBezierTo(
        base.dx + 40 * e,
        base.dy - 110 * e,
        base.dx + 62 * e,
        base.dy - 20 * e,
      )
      ..lineTo(base.dx - 6 * e, base.dy - 18 * e)
      ..close();
    canvas.drawPath(vela, Paint()..color = CoresApp.marinho);

    canvas.drawLine(
      Offset(base.dx - 70 * e, base.dy + 12 * e),
      Offset(base.dx + 75 * e, base.dy + 10 * e),
      Paint()
        ..color = CoresApp.destaqueClara.withValues(alpha: 0.35)
        ..strokeWidth = 1.5 * e,
    );
  }

  void _praia(Canvas canvas, double l, double a) {
    final Path areia = Path()
      ..moveTo(0, a * 0.9)
      ..quadraticBezierTo(l * 0.45, a * 0.85, l, a * 0.88)
      ..lineTo(l, a)
      ..lineTo(0, a)
      ..close();
    canvas.drawPath(
      areia,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            CoresApp.terracotaEscura.withValues(alpha: 0.9),
            CoresApp.marinho,
          ],
        ).createShader(Rect.fromLTWH(0, a * 0.85, l, a * 0.15)),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, a * 0.9)
        ..quadraticBezierTo(l * 0.45, a * 0.85, l, a * 0.88),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = CoresApp.creme.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_PintorVilankulos antigo) => false;
}
