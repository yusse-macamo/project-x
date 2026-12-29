import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_admin_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Um evento no painel: estado, publicação e o caminho para relatório,
/// bilhetes em papel e porteiros.
class EcraAdminEvento extends ConsumerStatefulWidget {
  const EcraAdminEvento({required this.eventoId, super.key});

  final String eventoId;

  @override
  ConsumerState<EcraAdminEvento> createState() => _EcraAdminEventoState();
}

class _EcraAdminEventoState extends ConsumerState<EcraAdminEvento> {
  bool _aMudar = false;

  Future<void> _mudar(Evento evento, EstadoEvento estado) async {
    if (estado == EstadoEvento.cancelado) {
      final bool confirmado = await mostrarDialogoConfirmacao(
        context,
        titulo: 'Cancelar o evento?',
        mensagem:
            'Deixa de estar à venda e os clientes veem "Cancelado". Os '
            'bilhetes já pagos continuam no relatório para tratares dos '
            'reembolsos.',
        rotuloConfirmar: 'Cancelar evento',
        rotuloCancelar: 'Voltar',
      );
      if (!confirmado) {
        return;
      }
    }
    setState(() => _aMudar = true);
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .mudarEstado(evento, estado);
    if (!mounted) {
      return;
    }
    setState(() => _aMudar = false);
    mostrarAviso(
      context,
      erro ??
          switch (estado) {
            EstadoEvento.publicado => 'Evento publicado.',
            EstadoEvento.rascunho => 'O evento voltou a rascunho.',
            EstadoEvento.cancelado => 'Evento cancelado.',
          },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<Evento> evento = ref.watch(
      eventoProvider(widget.eventoId),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Evento')),
      body: evento.when(
        loading: () => const IndicadorCarregamento(),
        error: (Object erro, StackTrace _) => Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível abrir o evento',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () => ref.invalidate(eventoProvider(widget.eventoId)),
          ),
        ),
        data: (Evento e) => _corpo(context, e),
      ),
    );
  }

  Widget _corpo(BuildContext context, Evento e) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(e.titulo, style: textos.headlineSmall)),
            EtiquetaEstadoEvento(evento: e),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${e.cidade.nome} · ${formatarDataEvento(e.inicio)}\n'
          '${e.localNome}\nOrganizador: ${e.organizadorNome}',
          style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Text(
          'Comissão ${e.comissaoPercentual.toStringAsFixed(e.comissaoPercentual % 1 == 0 ? 0 : 1)}% · '
          '${e.taxaPagaPeloCliente ? 'paga pelo cliente (taxa de serviço)' : 'descontada ao organizador'}',
          style: textos.bodySmall,
        ),
        const SizedBox(height: 8),
        for (final TipoBilhete t in e.tipos)
          Text(
            '• ${t.nome}: ${t.gratis ? 'grátis' : formatarMt(t.precoMt)}'
            '${t.lotacao == null ? '' : ' · ${t.lotacao} lugares'}',
            style: textos.bodyMedium,
          ),
        const SizedBox(height: 32),
        switch (e.estado) {
          EstadoEvento.rascunho => BotaoPrincipal(
            texto: 'Publicar',
            icone: Icons.campaign_outlined,
            aCarregar: _aMudar,
            aoPremir: () => _mudar(e, EstadoEvento.publicado),
          ),
          EstadoEvento.publicado => BotaoSecundario(
            texto: 'Voltar a rascunho',
            aCarregar: _aMudar,
            aoPremir: () => _mudar(e, EstadoEvento.rascunho),
          ),
          EstadoEvento.cancelado => BotaoSecundario(
            texto: 'Reabrir como rascunho',
            aCarregar: _aMudar,
            aoPremir: () => _mudar(e, EstadoEvento.rascunho),
          ),
        },
        const SizedBox(height: 24),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Editar evento'),
                subtitle: const Text('Datas, local, cartaz e bilhetes'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Rotas.adminEventoEditar(e.id)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.bar_chart_rounded),
                title: const Text('Relatório e pagamentos'),
                subtitle: const Text('Vendas, comissão e saldo do organizador'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Rotas.adminEventoRelatorio(e.id)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.print_outlined),
                title: const Text('Bilhetes em papel'),
                subtitle: const Text('Gerar e imprimir com QR'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Rotas.adminEventoPapel(e.id)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Porteiros'),
                subtitle: const Text('Quem pode validar bilhetes à porta'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(Rotas.adminEventoPorteiros(e.id)),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.qr_code_scanner_rounded),
                title: const Text('Validar bilhetes'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () =>
                    context.push(Rotas.validarEvento(e.id), extra: e.titulo),
              ),
            ],
          ),
        ),
        if (e.estado != EstadoEvento.cancelado) ...<Widget>[
          const SizedBox(height: 32),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: cores.error),
            onPressed: _aMudar ? null : () => _mudar(e, EstadoEvento.cancelado),
            icon: const Icon(Icons.event_busy_rounded),
            label: const Text('Cancelar evento'),
          ),
        ],
      ],
    );
  }
}
