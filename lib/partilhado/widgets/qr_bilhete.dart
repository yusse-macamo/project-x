import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:project_x/nucleo/tema/cores_app.dart';

/// O QR de um bilhete, sempre marinho sobre branco (nos dois temas), para
/// qualquer câmara o ler bem.
class QrBilhete extends StatelessWidget {
  const QrBilhete({required this.codigo, this.tamanho = 220, super.key});

  final String codigo;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'QR do bilhete',
      child: Container(
        color: CoresApp.branco,
        padding: EdgeInsets.all(tamanho * 0.06),
        child: QrImageView(
          data: codigo,
          size: tamanho,
          padding: EdgeInsets.zero,
          backgroundColor: CoresApp.branco,
          errorCorrectionLevel: QrErrorCorrectLevel.M,
          eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: CoresApp.marinho,
          ),
          dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: CoresApp.marinho,
          ),
        ),
      ),
    );
  }
}
