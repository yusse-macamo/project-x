import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/controladores/controlador_inicio.dart';

Future<void> mostrarSeletorCidade(BuildContext context, WidgetRef ref) async {
  final Cidade atual = ref.read(controladorInicioProvider).cidade;
  final Cidade? escolhida = await showModalBottomSheet<Cidade>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext context) {
      final TextTheme textos = Theme.of(context).textTheme;
      final ColorScheme cores = Theme.of(context).colorScheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Escolhe a cidade', style: textos.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Mostramos os serviços que já existem nessa cidade.',
                style: textos.bodyMedium?.copyWith(
                  color: cores.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              for (final Cidade cidade in Cidade.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    cidade == Cidade.vilankulos
                        ? Icons.beach_access_rounded
                        : Icons.location_city_rounded,
                    color: cores.primary,
                  ),
                  title: Text(cidade.nome),
                  trailing: cidade == atual
                      ? Icon(Icons.check_circle_rounded, color: cores.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop(cidade),
                ),
            ],
          ),
        ),
      );
    },
  );
  if (escolhida != null && escolhida != atual) {
    ref.read(controladorInicioProvider.notifier).mudarCidade(escolhida);
  }
}
