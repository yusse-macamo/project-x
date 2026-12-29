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

  Future<void> _mudarLote(Evento evento) async {
    final int? lote = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext contexto) => _FolhaLotes(evento: evento),
    );
    if (lote == null || lote == evento.loteAtual || !mounted) {
      return;
    }
    final String precos = evento.tipos
        .map(
          (TipoBilhete t) => '${t.nome} passa a ${_preco(t.precoNoLote(lote))}',
        )
        .join(', ');
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Passar ao ${Evento.nomeLote(lote)}?',
      mensagem:
          '$precos. As compras já feitas, e as que estão à espera de '
          'pagamento, ficam com o preço antigo.',
      rotuloConfirmar: 'Passar ao ${Evento.nomeLote(lote)}',
      rotuloCancelar: 'Voltar',
    );
    if (!confirmado || !mounted) {
      return;
    }
    setState(() => _aMudar = true);
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .mudarLote(evento, lote);
    if (!mounted) {
      return;
    }
    setState(() => _aMudar = false);
    mostrarAviso(context, erro ?? 'À venda: ${Evento.nomeLote(lote)}.');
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
            '• ${t.nome}: ${_preco(t.precoMt)}'
            '${t.lotacao == null ? '' : ' · ${t.lotacao} lugares'}',
            style: textos.bodyMedium,
          ),
        if (e.temLotes) ...<Widget>[
          const SizedBox(height: 24),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Lotes de preço', style: textos.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    'À venda: ${Evento.nomeLote(e.loteAtual)} '
                    'de ${e.numeroLotes}',
                    style: textos.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    e.loteAtual < e.numeroLotes
                        ? 'Quando quiseres subir os preços, passa ao '
                              '${Evento.nomeLote(e.loteAtual + 1)}.'
                        : 'É o último lote.',
                    style: textos.bodySmall?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  BotaoSecundario(
                    texto: 'Mudar de lote',
                    aCarregar: _aMudar,
                    aoPremir: () => _mudarLote(e),
                  ),
                ],
              ),
            ),
          ),
        ],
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

String _preco(double preco) => preco == 0 ? 'grátis' : formatarMt(preco);

/// Os lotes com os preços de cada tipo; devolve o lote escolhido.
class _FolhaLotes extends StatelessWidget {
  const _FolhaLotes({required this.evento});

  final Evento evento;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        children: <Widget>[
          Text('Que lote está à venda?', style: textos.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Os clientes passam a pagar os preços do lote que escolheres.',
            style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          for (int lote = 1; lote <= evento.numeroLotes; lote++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: lote == evento.loteAtual ? cores.secondaryContainer : null,
              child: ListTile(
                title: Text(Evento.nomeLote(lote)),
                subtitle: Text(
                  evento.tipos
                      .map(
                        (TipoBilhete t) =>
                            '${t.nome} ${_preco(t.precoNoLote(lote))}',
                      )
                      .join(' · '),
                ),
                trailing: lote == evento.loteAtual
                    ? Text(
                        'À venda',
                        style: textos.labelLarge?.copyWith(
                          color: cores.onSecondaryContainer,
                        ),
                      )
                    : const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).pop(lote),
              ),
            ),
        ],
      ),
    );
  }
}
