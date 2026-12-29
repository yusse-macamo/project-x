import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/widgets/folha_compra_bilhetes.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/cartaz_evento.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

class EcraDetalheEvento extends ConsumerWidget {
  const EcraDetalheEvento({
    required this.eventoId,
    this.nomeComprador,
    super.key,
  });

  final String eventoId;

  /// Para preencher o primeiro nome na compra.
  final String? nomeComprador;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Evento> evento = ref.watch(eventoProvider(eventoId));
    return evento.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const IndicadorCarregamento(mensagem: 'A abrir o evento'),
      ),
      error: (Object erro, StackTrace _) => Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível abrir o evento',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () => ref.invalidate(eventoProvider(eventoId)),
          ),
        ),
      ),
      data: (Evento e) => _Detalhe(evento: e, nomeComprador: nomeComprador),
    );
  }
}

class _Detalhe extends ConsumerWidget {
  const _Detalhe({required this.evento, this.nomeComprador});

  final Evento evento;
  final String? nomeComprador;

  void _abrirCompra(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext _) =>
          FolhaCompraBilhetes(evento: evento, nomeComprador: nomeComprador),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final DateTime agora = DateTime.now();
    final String? telefone = evento.organizadorTelefone;
    final String? motivoSemVenda = switch (evento) {
      Evento(estado: EstadoEvento.cancelado) => 'Este evento foi cancelado.',
      Evento(estado: EstadoEvento.rascunho) =>
        'Rascunho: só os administradores o veem.',
      _ when evento.terminou(agora) => 'Este evento já terminou.',
      _ when evento.tipos.isEmpty => 'Os bilhetes ainda não estão à venda.',
      _ => null,
    };

    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar(
            pinned: true,
            expandedHeight: 240,
            flexibleSpace: FlexibleSpaceBar(
              background: CartazEvento(
                endereco: evento.cartazUrl,
                tamanhoIcone: 64,
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            sliver: SliverList.list(
              children: <Widget>[
                Text(evento.titulo, style: textos.headlineSmall),
                const SizedBox(height: 16),
                _Linha(
                  icone: Icons.event_rounded,
                  texto: formatarDataEvento(evento.inicio),
                  detalhe: evento.fim == null
                      ? null
                      : 'Até ${formatarDataEvento(evento.fim!)}',
                ),
                _Linha(icone: Icons.place_outlined, texto: evento.localNome),
                _Linha(
                  icone: Icons.groups_rounded,
                  texto: evento.organizadorNome,
                  detalhe: 'Organizador',
                ),
                if (evento.descricao.trim().isNotEmpty) ...<Widget>[
                  const SizedBox(height: 16),
                  Text(evento.descricao, style: textos.bodyLarge),
                ],
                const SizedBox(height: 32),
                Text(
                  'Bilhetes',
                  style: textos.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (evento.temLotes) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    _textoLote(evento),
                    style: textos.bodyMedium?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (evento.tipos.isEmpty)
                  Text(
                    'Ainda sem bilhetes à venda.',
                    style: textos.bodyMedium?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                for (final TipoBilhete tipo in evento.tipos)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.confirmation_number_outlined),
                      title: Text(tipo.nome),
                      subtitle: evento.taxaPagaPeloCliente && !tipo.gratis
                          ? Text(
                              '+ ${formatarMt(evento.taxaServico(tipo))} de '
                              'taxa de serviço',
                            )
                          : null,
                      trailing: Text(
                        tipo.gratis ? 'Grátis' : formatarMt(tipo.precoMt),
                        style: textos.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: cores.primary,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                if (motivoSemVenda != null)
                  Text(
                    motivoSemVenda,
                    textAlign: TextAlign.center,
                    style: textos.bodyLarge?.copyWith(color: cores.error),
                  )
                else ...<Widget>[
                  if (evento.tipos.any((TipoBilhete t) => !t.gratis))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.groups_rounded, color: cores.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Vem em grupo: com '
                              '${Evento.minimoDescontoGrupo} ou mais bilhetes '
                              'tens '
                              '${Evento.percentagemDescontoGrupo.toStringAsFixed(0)}% '
                              'de desconto.',
                              style: textos.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  BotaoPrincipal(
                    texto: 'Comprar bilhetes',
                    icone: Icons.shopping_bag_outlined,
                    aoPremir: () => _abrirCompra(context),
                  ),
                ],
                if (telefone != null && telefone.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  BotaoSecundario(
                    texto: 'Ligar ao organizador',
                    icone: Icons.call_outlined,
                    aoPremir: () => ligarOuCopiar(context, telefone),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha({required this.icone, required this.texto, this.detalhe});

  final IconData icone;
  final String texto;
  final String? detalhe;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icone, color: cores.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(texto, style: textos.bodyLarge),
                if (detalhe != null)
                  Text(
                    detalhe!,
                    style: textos.bodySmall?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "À venda: 1.º lote. No próximo lote os preços sobem."
String _textoLote(Evento evento) {
  final String atual = 'À venda: ${Evento.nomeLote(evento.loteAtual)}.';
  final int proximo = evento.loteAtual + 1;
  final bool sobem =
      proximo <= evento.numeroLotes &&
      evento.tipos.any((TipoBilhete t) => t.precoNoLote(proximo) > t.precoMt);
  return sobem ? '$atual No próximo lote os preços sobem.' : atual;
}
