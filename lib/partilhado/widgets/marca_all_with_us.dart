import 'dart:math';

import 'package:flutter/material.dart';

import 'package:project_x/nucleo/tema/cores_app.dart';

/// Gradiente dourado da marca, usado no emblema e nas letras.
const LinearGradient gradienteDourado = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: <Color>[
    CoresApp.douradoClaro,
    CoresApp.destaque,
    CoresApp.destaqueEscura,
  ],
  stops: <double>[0, 0.55, 1],
);

/// Emblema e nome da All with us, para fundos marinho.
class MarcaAllWithUs extends StatelessWidget {
  const MarcaAllWithUs({
    this.tamanhoEmblema = 72,
    this.mostrarLema = true,
    super.key,
  });

  final double tamanhoEmblema;
  final bool mostrarLema;

  @override
  Widget build(BuildContext context) {
    final double letra = tamanhoEmblema * 0.44;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        EmblemaAllWithUs(tamanho: tamanhoEmblema),
        SizedBox(height: tamanhoEmblema * 0.16),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              const TextSpan(
                text: 'ALL ',
                style: TextStyle(color: CoresApp.branco),
              ),
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: ShaderMask(
                  shaderCallback: (Rect area) =>
                      gradienteDourado.createShader(area),
                  child: Text(
                    'WITH',
                    style: TextStyle(
                      color: CoresApp.branco,
                      fontSize: letra,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
              const TextSpan(
                text: ' US',
                style: TextStyle(color: CoresApp.branco),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: letra,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        if (mostrarLema) ...<Widget>[
          SizedBox(height: tamanhoEmblema * 0.08),
          Text(
            'Tudo num só lugar',
            style: TextStyle(
              color: CoresApp.branco.withValues(alpha: 0.85),
              fontSize: letra * 0.42,
              fontStyle: FontStyle.italic,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ],
    );
  }
}

/// Sol a nascer sobre duas ondas: a costa onde a plataforma nasceu.
class EmblemaAllWithUs extends StatelessWidget {
  const EmblemaAllWithUs({this.tamanho = 72, super.key});

  final double tamanho;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: tamanho,
      child: const CustomPaint(painter: _PintorEmblema()),
    );
  }
}

class _PintorEmblema extends CustomPainter {
  const _PintorEmblema();

  @override
  void paint(Canvas canvas, Size tamanho) {
    final double s = tamanho.shortestSide;
    final Rect area = Offset.zero & tamanho;
    final Shader dourado = gradienteDourado.createShader(area);

    final Paint arco = Paint()
      ..shader = dourado
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(s * 0.5, s * 0.64), radius: s * 0.4),
      pi * 1.08,
      pi * 0.84,
      false,
      arco,
    );

    canvas.drawCircle(
      Offset(s * 0.5, s * 0.5),
      s * 0.13,
      Paint()..shader = dourado,
    );

    _onda(canvas, s, s * 0.7, CoresApp.branco, null);
    _onda(canvas, s, s * 0.84, null, dourado);
  }

  void _onda(Canvas canvas, double s, double y, Color? cor, Shader? shader) {
    final Paint pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    if (shader != null) {
      pincel.shader = shader;
    } else {
      pincel.color = cor!;
    }
    final double amplitude = s * 0.045;
    final Path caminho = Path()
      ..moveTo(s * 0.1, y)
      ..cubicTo(
        s * 0.3,
        y - amplitude * 2,
        s * 0.4,
        y + amplitude * 2,
        s * 0.6,
        y,
      )
      ..cubicTo(
        s * 0.72,
        y - amplitude * 1.4,
        s * 0.82,
        y - amplitude,
        s * 0.9,
        y,
      );
    canvas.drawPath(caminho, pincel);
  }

  @override
  bool shouldRepaint(covariant _PintorEmblema antigo) => false;
}
