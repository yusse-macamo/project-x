import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

/// Quem pode validar bilhetes à porta deste evento (além dos admins).
class EcraPorteiros extends ConsumerStatefulWidget {
  const EcraPorteiros({required this.eventoId, super.key});

  final String eventoId;

  @override
  ConsumerState<EcraPorteiros> createState() => _EcraPorteirosState();
}

class _EcraPorteirosState extends ConsumerState<EcraPorteiros> {
  final TextEditingController _email = TextEditingController();
  bool _aNomear = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _nomear() async {
    FocusScope.of(context).unfocus();
    setState(() => _aNomear = true);
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .nomearPorteiro(widget.eventoId, _email.text);
    if (!mounted) {
      return;
    }
    setState(() => _aNomear = false);
    if (erro == null) {
      _email.clear();
    }
    mostrarAviso(
      context,
      erro ??
          'Porteiro acrescentado. Já vê "Validar bilhetes" no separador Eu.',
    );
  }

  Future<void> _retirar(Porteiro p) async {
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Retirar porteiro?',
      mensagem:
          '${p.nome ?? p.email ?? 'Esta pessoa'} deixa de poder validar '
          'bilhetes neste evento.',
      rotuloConfirmar: 'Retirar',
    );
    if (!confirmado || !mounted) {
      return;
    }
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .retirarPorteiro(widget.eventoId, p);
    if (mounted) {
      mostrarAviso(context, erro ?? 'Porteiro retirado.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Porteiro>> porteiros = ref.watch(
      porteirosProvider(widget.eventoId),
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Porteiros')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: <Widget>[
          Text(
            'A pessoa tem de ter conta na All with us. Só consegue validar '
            'bilhetes deste evento: não vê vendas nem dinheiro.',
            style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          CampoTexto(
            rotulo: 'Email da conta',
            controlador: _email,
            teclado: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          BotaoPrincipal(
            texto: 'Acrescentar porteiro',
            aCarregar: _aNomear,
            aoPremir: _nomear,
          ),
          const SizedBox(height: 32),
          ...porteiros.when(
            loading: () => <Widget>[const IndicadorCarregamento()],
            error: (Object erro, StackTrace _) => <Widget>[
              EstadoVazio(
                icone: Icons.cloud_off_rounded,
                titulo: 'Não foi possível carregar os porteiros',
                descricao: '$erro',
                textoAcao: 'Tentar de novo',
                aoTocarAcao: () =>
                    ref.invalidate(porteirosProvider(widget.eventoId)),
              ),
            ],
            data: (List<Porteiro> lista) => lista.isEmpty
                ? <Widget>[
                    Text(
                      'Ainda sem porteiros. Os administradores podem sempre '
                      'validar.',
                      style: textos.bodyMedium?.copyWith(
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ]
                : <Widget>[
                    for (final Porteiro p in lista)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: Text(p.nome ?? p.email ?? 'Sem nome'),
                          subtitle: p.nome == null ? null : Text(p.email ?? ''),
                          trailing: IconButton(
                            tooltip: 'Retirar',
                            onPressed: () => _retirar(p),
                            icon: const Icon(Icons.person_remove_outlined),
                          ),
                        ),
                      ),
                  ],
          ),
        ],
      ),
    );
  }
}
