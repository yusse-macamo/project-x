import 'package:flutter/material.dart';

import 'package:project_x/partilhado/widgets/estado_vazio.dart';

class AbaMensagens extends StatelessWidget {
  const AbaMensagens({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
            child: Text('Mensagens', style: textos.headlineSmall),
          ),
          const Expanded(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: EstadoVazio(
                icone: Icons.chat_bubble_outline_rounded,
                titulo: 'Ainda não tens mensagens',
                descricao:
                    'Aqui vais falar com motoristas, lojas e profissionais '
                    'quando usares os serviços.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
