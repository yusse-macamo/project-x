import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/cartaz_evento.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Lista de eventos da cidade (rota de fase: abre-se pela grelha do Início).
class EcraEventos extends ConsumerStatefulWidget {
  const EcraEventos({required this.cidade, required this.aoVoltar, super.key});

  final Cidade cidade;

  /// Volta à grelha de serviços (o `redirect` faz o resto).
  final VoidCallback aoVoltar;

  @override
  ConsumerState<EcraEventos> createState() => _EcraEventosState();
}

class _EcraEventosState extends ConsumerState<EcraEventos> {
  FiltroEventos _filtro = FiltroEventos.todos;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Evento>> eventos = ref.watch(
      eventosDaCidadeProvider(widget.cidade),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool saiu, Object? _) {
        if (!saiu) {
          widget.aoVoltar();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Voltar aos serviços',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: widget.aoVoltar,
          ),
          title: Text('Eventos em ${widget.cidade.nome}'),
          actions: <Widget>[
            IconButton(
              tooltip: 'Os meus bilhetes',
              icon: const Icon(Icons.confirmation_number_outlined),
              onPressed: () => context.push(Rotas.meusBilhetes),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () =>
              ref.refresh(eventosDaCidadeProvider(widget.cidade).future),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Row(
                    children: <Widget>[
                      for (final FiltroEventos filtro in FiltroEventos.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(filtro.nome),
                            selected: filtro == _filtro,
                            onSelected: (_) => setState(() => _filtro = filtro),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ...eventos.when(
                skipLoadingOnRefresh: true,
                loading: () => <Widget>[
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: IndicadorCarregamento(
                      mensagem: 'A carregar os eventos',
                    ),
                  ),
                ],
                error: (Object erro, StackTrace _) => <Widget>[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: EstadoVazio(
                        icone: Icons.cloud_off_rounded,
                        titulo: 'Não foi possível carregar os eventos',
                        descricao: '$erro',
                        textoAcao: 'Tentar de novo',
                        aoTocarAcao: () => ref.invalidate(
                          eventosDaCidadeProvider(widget.cidade),
                        ),
                      ),
                    ),
                  ),
                ],
                data: (List<Evento> todos) {
                  final List<Evento> lista = FiltroEventos.aplicar(
                    todos,
                    _filtro,
                    DateTime.now(),
                  );
                  if (lista.isEmpty) {
                    return <Widget>[
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: EstadoVazio(
                            icone: Icons.event_busy_rounded,
                            titulo: _filtro == FiltroEventos.todos
                                ? 'Ainda não há eventos'
                                : 'Nenhum evento ${_filtro.nome.toLowerCase()}',
                            descricao: _filtro == FiltroEventos.todos
                                ? 'Quando houver eventos em '
                                      '${widget.cidade.nome}, aparecem aqui.'
                                : 'Experimenta ver todos os eventos.',
                            textoAcao: _filtro == FiltroEventos.todos
                                ? null
                                : 'Ver todos',
                            aoTocarAcao: _filtro == FiltroEventos.todos
                                ? null
                                : () => setState(
                                    () => _filtro = FiltroEventos.todos,
                                  ),
                          ),
                        ),
                      ),
                    ];
                  }
                  return <Widget>[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                      sliver: SliverList.separated(
                        itemCount: lista.length,
                        separatorBuilder: (BuildContext _, int _) =>
                            const SizedBox(height: 16),
                        itemBuilder: (BuildContext context, int i) =>
                            _CartaoEvento(
                              evento: lista[i],
                              aoTocar: () => context.push(
                                Rotas.detalheEvento(lista[i].id),
                              ),
                            ),
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartaoEvento extends StatelessWidget {
  const _CartaoEvento({required this.evento, required this.aoTocar});

  final Evento evento;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final double? desde = evento.precoMinimo;
    final String preco = desde == null
        ? ''
        : desde == 0
        ? 'Grátis'
        : 'Desde ${formatarMt(desde)}${evento.temLotes ? ' · ${Evento.nomeLote(evento.loteAtual)}' : ''}';

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CartazEvento(endereco: evento.cartazUrl),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: _DataEvento(inicio: evento.inicio),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    evento.titulo,
                    style: textos.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.place_outlined,
                        size: 16,
                        color: cores.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          evento.localNome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textos.bodyMedium?.copyWith(
                            color: cores.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Text(
                        formatarDataEvento(evento.inicio),
                        style: textos.bodyMedium,
                      ),
                      const Spacer(),
                      if (evento.estado == EstadoEvento.cancelado)
                        Text(
                          'Cancelado',
                          style: textos.labelLarge?.copyWith(
                            color: cores.error,
                          ),
                        )
                      else
                        Text(
                          preco,
                          style: textos.labelLarge?.copyWith(
                            color: cores.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dia e mês num quadrado dourado, no canto do cartaz.
class _DataEvento extends StatelessWidget {
  const _DataEvento({required this.inicio});

  final DateTime inicio;

  static const List<String> _meses = <String>[
    'JAN',
    'FEV',
    'MAR',
    'ABR',
    'MAI',
    'JUN',
    'JUL',
    'AGO',
    'SET',
    'OUT',
    'NOV',
    'DEZ',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: CoresApp.destaque,
        borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
      ),
      child: Column(
        children: <Widget>[
          Text(
            '${inicio.day}',
            style: const TextStyle(
              color: CoresApp.marinho,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.1,
            ),
          ),
          Text(
            _meses[inicio.month - 1],
            style: const TextStyle(
              color: CoresApp.marinho,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}
