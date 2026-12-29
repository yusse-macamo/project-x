import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/administracao/apresentacao/controladores/controladores_administracao.dart';
import 'package:project_x/funcionalidades/administracao/dominio/administracao.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';

/// Só o master chega aqui (o `redirect` devolve os outros).
class EcraAdminAdministradores extends ConsumerWidget {
  const EcraAdminAdministradores({super.key});

  Future<void> _nomear(BuildContext context, WidgetRef ref) async {
    final String? email = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => const _DialogoNomear(),
    );
    if (email == null || !context.mounted) {
      return;
    }
    final String? erro = await ref
        .read(controladorAdministradoresProvider.notifier)
        .nomear(email);
    if (context.mounted) {
      mostrarAviso(context, erro ?? '$email passou a ser administrador.');
    }
  }

  Future<void> _retirar(
    BuildContext context,
    WidgetRef ref,
    Administrador administrador,
  ) async {
    final String nome =
        administrador.nome ?? administrador.email ?? 'Esta pessoa';
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Retirar administrador?',
      mensagem: '$nome deixa de ver o painel de administração.',
      rotuloConfirmar: 'Retirar',
    );
    if (!confirmado || !context.mounted) {
      return;
    }
    final String? erro = await ref
        .read(controladorAdministradoresProvider.notifier)
        .retirar(administrador);
    if (context.mounted) {
      mostrarAviso(context, erro ?? '$nome deixou de ser administrador.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Administrador>> administradores = ref.watch(
      controladorAdministradoresProvider,
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Administradores')),
      body: SafeArea(
        top: false,
        child: administradores.when(
          skipLoadingOnRefresh: false,
          loading: () => const IndicadorCarregamento(
            mensagem: 'A carregar os administradores',
          ),
          error: (Object erro, StackTrace _) => Padding(
            padding: const EdgeInsets.all(24),
            child: EstadoVazio(
              icone: Icons.cloud_off_rounded,
              titulo: 'Não foi possível carregar os administradores',
              descricao: '$erro',
              textoAcao: 'Tentar de novo',
              aoTocarAcao: ref
                  .read(controladorAdministradoresProvider.notifier)
                  .recarregar,
            ),
          ),
          data: (List<Administrador> lista) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            children: <Widget>[
              Text(
                'Só tu, o master, nomeias e retiras administradores. Eles '
                'gerem os conteúdos, mas não nomeiam ninguém.',
                style: textos.bodyMedium?.copyWith(
                  color: cores.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              BotaoPrincipal(
                texto: 'Nomear administrador',
                icone: Icons.person_add_alt_1_rounded,
                aoPremir: () => _nomear(context, ref),
              ),
              const SizedBox(height: 32),
              Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    for (final Administrador a in lista) ...<Widget>[
                      if (a != lista.first)
                        Divider(height: 1, indent: 72, color: cores.outline),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: a.master
                              ? CoresApp.destaque
                              : cores.surfaceContainerHighest,
                          foregroundColor: a.master
                              ? CoresApp.marinho
                              : cores.onSurface,
                          child: Text(
                            (a.nome ?? a.email ?? '?').characters.first
                                .toUpperCase(),
                          ),
                        ),
                        title: Text(a.nome ?? 'Sem nome'),
                        subtitle: Text(a.email ?? ''),
                        trailing: a.master
                            ? const _SeloMaster()
                            : IconButton(
                                tooltip: 'Retirar administrador',
                                icon: Icon(
                                  Icons.person_remove_rounded,
                                  color: cores.error,
                                ),
                                onPressed: () => _retirar(context, ref, a),
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeloMaster extends StatelessWidget {
  const _SeloMaster();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        gradient: gradienteDourado,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'MASTER',
        style: TextStyle(
          color: CoresApp.marinho,
          fontWeight: FontWeight.w900,
          fontSize: 11,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _DialogoNomear extends StatefulWidget {
  const _DialogoNomear();

  @override
  State<_DialogoNomear> createState() => _DialogoNomearState();
}

class _DialogoNomearState extends State<_DialogoNomear> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _nomear() {
    if (_formulario.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_email.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nomear administrador'),
      content: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'A pessoa já tem de ter conta na All with us. Escreve o email '
              'com que entra.',
            ),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Email',
              controlador: _email,
              dica: 'nome@exemplo.com',
              validador: Validadores.validarEmail,
              teclado: TextInputType.emailAddress,
              autoFoco: true,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _nomear,
          child: const Text('Nomear'),
        ),
      ],
    );
  }
}
