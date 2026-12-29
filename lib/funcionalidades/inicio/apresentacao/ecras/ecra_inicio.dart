import 'package:flutter/material.dart';

import 'package:project_x/funcionalidades/inicio/apresentacao/widgets/aba_eu.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/widgets/aba_mensagens.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/widgets/aba_servicos.dart';

/// Ecrã principal, com três separadores como no WeChat: Início (serviços),
/// Mensagens e Eu.
class EcraInicio extends StatefulWidget {
  const EcraInicio({super.key});

  @override
  State<EcraInicio> createState() => _EcraInicioState();
}

class _EcraInicioState extends State<EcraInicio> {
  int _separador = 0;

  void _irPara(int separador) {
    FocusScope.of(context).unfocus();
    setState(() => _separador = separador);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Noutro separador, o voltar regressa ao Início antes de sair da app.
      canPop: _separador == 0,
      onPopInvokedWithResult: (bool saiu, Object? _) {
        if (!saiu) {
          _irPara(0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _separador,
          children: <Widget>[
            AbaServicos(aoAbrirEu: () => _irPara(2)),
            const AbaMensagens(),
            const AbaEu(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _separador,
          onDestinationSelected: _irPara,
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Início',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline_rounded),
              selectedIcon: Icon(Icons.chat_bubble_rounded),
              label: 'Mensagens',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Eu',
            ),
          ],
        ),
      ),
    );
  }
}
