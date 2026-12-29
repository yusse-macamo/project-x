import 'package:flutter/material.dart';

import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/partilhado/widgets/imagem_local.dart';

/// O cartaz de um evento: do servidor (endereço http), do telemóvel (modo
/// simulado ou acabado de escolher) ou, sem imagem, um fundo marinho com o
/// ícone de festa.
class CartazEvento extends StatelessWidget {
  const CartazEvento({this.endereco, this.tamanhoIcone = 40, super.key});

  final String? endereco;
  final double tamanhoIcone;

  @override
  Widget build(BuildContext context) {
    final Widget semImagem = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[CoresApp.marinhoClaro, CoresApp.marinho],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.celebration_rounded,
          size: tamanhoIcone,
          color: CoresApp.destaque,
        ),
      ),
    );
    final String? caminho = endereco;
    if (caminho == null || caminho.isEmpty) {
      return semImagem;
    }
    if (caminho.startsWith('http')) {
      return Image.network(
        caminho,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext _, Object _, StackTrace? _) => semImagem,
        loadingBuilder:
            (BuildContext _, Widget filho, ImageChunkEvent? progresso) =>
                progresso == null ? filho : semImagem,
      );
    }
    return ImagemLocal(caminho: caminho, alternativa: semImagem);
  }
}
