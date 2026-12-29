import 'dart:math';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/portaria.dart';
import 'package:project_x/funcionalidades/eventos/dominio/regras_compra.dart';

class _BilheteGuardado {
  _BilheteGuardado({
    required this.id,
    required this.codigo,
    required this.eventoId,
    required this.tipoId,
    this.encomendaId,
    this.loteId,
    this.titular,
  });

  final String id;
  final String codigo;
  final String eventoId;
  final String tipoId;
  final String? encomendaId;
  final String? loteId;
  final String? titular;
  EstadoBilhete estado = EstadoBilhete.valido;
  DateTime? usadoEm;
  final DateTime criadoEm = DateTime.now();
}

class _LoteGuardado {
  _LoteGuardado(
    this.id,
    this.eventoId,
    this.tipoId,
    this.quantidade,
    this.precoMt,
  );

  final String id;
  final String eventoId;
  final String tipoId;
  final int quantidade;

  /// O preço do tipo quando o lote foi gerado (conta para a comissão).
  final double precoMt;
  final DateTime criadoEm = DateTime.now();
}

/// Os dados dos eventos no modo simulado, em memória: o cliente, o painel e
/// a portaria veem as mesmas compras e os mesmos bilhetes. As regras são as
/// do servidor (lotação, comissão, códigos), para o fluxo poder ser testado
/// sem o Supabase.
class DadosEventosSimulados {
  DadosEventosSimulados() {
    final DateTime agora = DateTime.now();
    final DateTime hoje = DateTime(agora.year, agora.month, agora.day);
    DateTime proximo(int diaSemana, int hora) => hoje.add(
      Duration(
        days: (diaSemana - hoje.weekday) % 7 == 0
            ? 7
            : (diaSemana - hoje.weekday) % 7,
        hours: hora,
      ),
    );
    _eventos.addAll(<Evento>[
      Evento(
        id: 'evento-marrabenta',
        cidade: Cidade.vilankulos,
        titulo: 'Noite de Marrabenta',
        descricao:
            'Música ao vivo com bandas da província, à beira-mar. Traz os '
            'amigos e vem dançar até de madrugada.',
        localNome: 'Bar da Praia, Vilankulos',
        inicio: proximo(DateTime.friday, 20),
        organizadorNome: 'Som do Índico (exemplo)',
        organizadorTelefone: '841234567',
        comissaoPercentual: 10,
        estado: EstadoEvento.publicado,
        numeroLotes: 2,
        tipos: const <TipoBilhete>[
          TipoBilhete(
            id: 'tipo-m-normal',
            nome: 'Normal',
            precoMt: 300,
            precosLotes: <double>[300, 400],
          ),
          TipoBilhete(
            id: 'tipo-m-vip',
            nome: 'VIP',
            precoMt: 800,
            lotacao: 40,
            ordem: 1,
            precosLotes: <double>[800, 1000],
          ),
        ],
      ),
      Evento(
        id: 'evento-dhow',
        cidade: Cidade.vilankulos,
        titulo: 'Regata de Dhows',
        descricao:
            'Os barcos à vela tradicionais correm entre Vilankulos e a ilha '
            'de Magaruque. Há comida, música e lugares na bancada.',
        localNome: 'Praia de Vilankulos',
        inicio: proximo(DateTime.saturday, 9),
        fim: proximo(DateTime.saturday, 17),
        organizadorNome: 'Associação dos Pescadores (exemplo)',
        taxaPagaPeloCliente: true,
        estado: EstadoEvento.publicado,
        tipos: const <TipoBilhete>[
          TipoBilhete(
            id: 'tipo-d-bancada',
            nome: 'Bancada',
            precoMt: 150,
            lotacao: 200,
          ),
        ],
      ),
      Evento(
        id: 'evento-feira',
        cidade: Cidade.vilankulos,
        titulo: 'Feira da Riqueza da Terra',
        descricao:
            'Produtores da província vendem castanha de caju, mel, '
            'piri-piri e muito mais. Entrada livre com convite.',
        localNome: 'Mercado Municipal de Vilankulos',
        inicio: proximo(DateTime.sunday, 8),
        fim: proximo(DateTime.sunday, 14),
        organizadorNome: 'Cooperativa Agrícola (exemplo)',
        estado: EstadoEvento.publicado,
        tipos: const <TipoBilhete>[
          TipoBilhete(id: 'tipo-f-convite', nome: 'Convite', precoMt: 0),
        ],
      ),
      Evento(
        id: 'evento-rascunho',
        cidade: Cidade.vilankulos,
        titulo: 'Festival de Fim de Ano',
        localNome: 'Por confirmar',
        inicio: DateTime(agora.year, 12, 31, 21),
        organizadorNome: 'Por confirmar',
        tipos: const <TipoBilhete>[
          TipoBilhete(id: 'tipo-r-normal', nome: 'Normal', precoMt: 500),
        ],
      ),
    ]);
  }

  static const Duration _atraso = Duration(milliseconds: 500);
  final Random _aleatorio = Random.secure();
  int _sequencia = 0;

  final List<Evento> _eventos = <Evento>[];
  final List<EncomendaBilhetes> _encomendas = <EncomendaBilhetes>[];
  final List<_BilheteGuardado> _bilhetes = <_BilheteGuardado>[];
  final List<_LoteGuardado> _lotes = <_LoteGuardado>[];
  final Map<String, List<Porteiro>> _porteiros = <String, List<Porteiro>>{};
  final Map<String, List<PagamentoAoOrganizador>> _pagamentos =
      <String, List<PagamentoAoOrganizador>>{};
  DefinicoesPagamento definicoes = const DefinicoesPagamento(
    mpesaNumero: '841234567',
    mpesaTitular: 'All with us (teste)',
    emolaNumero: '861234567',
    emolaTitular: 'All with us (teste)',
  );

  Future<void> esperar() => Future<void>.delayed(_atraso);

  String _novoId(String prefixo) => '$prefixo-${++_sequencia}';

  String _novoCodigo() {
    String codigo;
    do {
      codigo = String.fromCharCodes(
        List<int>.generate(
          10,
          (_) => alfabetoCodigoBilhete.codeUnitAt(
            _aleatorio.nextInt(alfabetoCodigoBilhete.length),
          ),
        ),
      );
    } while (_bilhetes.any((_BilheteGuardado b) => b.codigo == codigo) ||
        _encomendas.any((EncomendaBilhetes e) => e.codigoEntrada == codigo));
    return codigo;
  }

  Evento _evento(String id) => _eventos.firstWhere(
    (Evento e) => e.id == id,
    orElse: () => throw const ExcecaoEventos('Este evento já não existe.'),
  );

  ({Evento evento, TipoBilhete tipo}) _tipo(String tipoId) {
    for (final Evento e in _eventos) {
      for (final TipoBilhete t in e.tipos) {
        if (t.id == tipoId) {
          return (evento: e, tipo: t);
        }
      }
    }
    throw const ExcecaoEventos(
      'Este tipo de bilhete já não existe. Atualiza a página.',
    );
  }

  int _ocupados(String tipoId) {
    final DateTime agora = DateTime.now();
    final int encomendas = _encomendas
        .where(
          (EncomendaBilhetes e) =>
              _tipoDaEncomenda[e.id] == tipoId &&
              (e.estado == EstadoEncomenda.porConfirmar ||
                  e.estado == EstadoEncomenda.paga ||
                  (e.estado == EstadoEncomenda.pendente &&
                      e.expiraEm.isAfter(agora))),
        )
        .fold(0, (int t, EncomendaBilhetes e) => t + e.quantidade);
    final int papel = _lotes
        .where((_LoteGuardado l) => l.tipoId == tipoId)
        .fold(0, (int t, _LoteGuardado l) => t + l.quantidade);
    return encomendas + papel;
  }

  final Map<String, String> _tipoDaEncomenda = <String, String>{};
  final Map<String, int> _loteDaEncomenda = <String, int>{};

  void _garantirLugares(TipoBilhete tipo, int quantidade) {
    final int? lotacao = tipo.lotacao;
    if (lotacao != null && _ocupados(tipo.id) + quantidade > lotacao) {
      throw const ExcecaoEventos(
        'Já não há bilhetes suficientes deste tipo. Escolhe outro ou menos '
        'bilhetes.',
      );
    }
  }

  void _substituir(EncomendaBilhetes nova) {
    final int i = _encomendas.indexWhere(
      (EncomendaBilhetes e) => e.id == nova.id,
    );
    _encomendas[i] = nova;
  }

  EncomendaBilhetes _encomenda(String id) => _encomendas.firstWhere(
    (EncomendaBilhetes e) => e.id == id,
    orElse: () => throw const ExcecaoEventos('Não encontrámos esta compra.'),
  );

  /// Cria os bilhetes (um por nome) e dá à compra o código do QR.
  EncomendaBilhetes _emitir(EncomendaBilhetes paga) {
    final EncomendaBilhetes e = paga.copiarCom(codigoEntrada: _novoCodigo());
    _substituir(e);
    for (int i = 0; i < e.quantidade; i++) {
      _bilhetes.add(
        _BilheteGuardado(
          id: _novoId('bilhete'),
          codigo: _novoCodigo(),
          eventoId: e.eventoId,
          tipoId: _tipoDaEncomenda[e.id]!,
          encomendaId: e.id,
          titular: i < e.nomes.length ? e.nomes[i] : 'Tu',
        ),
      );
    }
    return e;
  }

  // ------------------------------------------------------------ cliente

  List<Evento> publicados(Cidade cidade) => _eventos
      .where(
        (Evento e) => e.cidade == cidade && e.estado == EstadoEvento.publicado,
      )
      .toList();

  Evento evento(String id) => _evento(id);

  EncomendaBilhetes comprar(
    String tipoId,
    int quantidade,
    MetodoPagamento metodo,
    List<String> nomes,
  ) {
    if (quantidade < 1 || quantidade > 10) {
      throw const ExcecaoEventos('Escolhe entre 1 e 10 bilhetes.');
    }
    final List<String> limpos = nomes.map(RegrasCompra.limparNome).toList();
    if (limpos.length != quantidade ||
        limpos.any((String n) => RegrasCompra.validarNome(n) != null)) {
      throw const ExcecaoEventos(
        'Escreve o nome de cada pessoa (pelo menos 2 letras, um por bilhete).',
      );
    }
    final ({Evento evento, TipoBilhete tipo}) escolhido = _tipo(tipoId);
    final Evento ev = escolhido.evento;
    final TipoBilhete tipo = escolhido.tipo;
    if (!ev.aVenda(DateTime.now())) {
      throw const ExcecaoEventos('Este evento já não está à venda.');
    }
    _garantirLugares(tipo, quantidade);
    if (_encomendas
            .where(
              (EncomendaBilhetes e) =>
                  e.estado == EstadoEncomenda.pendente &&
                  e.expiraEm.isAfter(DateTime.now()),
            )
            .length >=
        3) {
      throw const ExcecaoEventos(
        'Tens 3 compras à espera de pagamento. Paga ou cancela uma antes de '
        'fazer outra.',
      );
    }
    final double preco = Evento.precoComDesconto(tipo, quantidade);
    final double comissao =
        (preco * ev.comissaoPercentual).roundToDouble() / 100;
    final double taxa = ev.taxaPagaPeloCliente ? comissao : 0;
    final DateTime agora = DateTime.now();
    final String id = _novoId('encomenda');
    _tipoDaEncomenda[id] = tipo.id;
    _loteDaEncomenda[id] = ev.loteAtual;
    EncomendaBilhetes nova = EncomendaBilhetes(
      id: id,
      eventoId: ev.id,
      eventoTitulo: ev.titulo,
      tipoNome: tipo.nome,
      quantidade: quantidade,
      precoUnitario: tipo.precoMt,
      taxaUnitaria: taxa,
      total: (preco + taxa) * quantidade,
      referencia: 'EV-${_novoCodigo().substring(0, 5)}',
      metodo: metodo,
      estado: EstadoEncomenda.pendente,
      criadaEm: agora,
      expiraEm: agora.add(const Duration(hours: 2)),
      descontoPercentual: Evento.descontoGrupo(quantidade),
      nomes: limpos,
    );
    _encomendas.insert(0, nova);
    _comissaoDaEncomenda[id] = comissao * quantidade;
    _organizadorDaEncomenda[id] =
        (preco - (ev.taxaPagaPeloCliente ? 0 : comissao)) * quantidade;
    if (nova.total == 0) {
      nova = _emitir(nova.copiarCom(estado: EstadoEncomenda.paga));
    }
    return nova;
  }

  final Map<String, double> _comissaoDaEncomenda = <String, double>{};
  final Map<String, double> _organizadorDaEncomenda = <String, double>{};

  EncomendaBilhetes encomenda(String id) => _encomenda(id);

  EncomendaBilhetes indicarPagamento(
    String id,
    String telefone,
    String? comprovativo,
  ) {
    final EncomendaBilhetes e = _encomenda(id);
    if (e.estado != EstadoEncomenda.pendente) {
      throw const ExcecaoEventos(
        'Esta compra já mudou de estado. Atualiza e tenta de novo.',
      );
    }
    if (e.prazoTerminado(DateTime.now())) {
      _garantirLugares(_tipo(_tipoDaEncomenda[id]!).tipo, e.quantidade);
    }
    final EncomendaBilhetes nova = e.copiarCom(
      estado: EstadoEncomenda.porConfirmar,
      telefonePagamento: telefone,
      comprovativo: comprovativo,
    );
    _substituir(nova);
    return nova;
  }

  void cancelar(String id) {
    final EncomendaBilhetes e = _encomenda(id);
    if (e.estado != EstadoEncomenda.pendente) {
      throw const ExcecaoEventos(
        'Esta compra já mudou de estado. Atualiza e tenta de novo.',
      );
    }
    _substituir(e.copiarCom(estado: EstadoEncomenda.cancelada));
  }

  List<EncomendaBilhetes> get encomendas =>
      List<EncomendaBilhetes>.unmodifiable(_encomendas);

  List<_BilheteGuardado> _daCompra(String encomendaId) => _bilhetes
      .where((_BilheteGuardado b) => b.encomendaId == encomendaId)
      .toList();

  List<Bilhete> meusBilhetes() => <Bilhete>[
    for (final EncomendaBilhetes e in _encomendas)
      if (e.estado == EstadoEncomenda.paga && e.codigoEntrada != null)
        _bilheteDaCompra(e),
  ];

  Bilhete _bilheteDaCompra(EncomendaBilhetes e) {
    final ({Evento evento, TipoBilhete tipo}) t = _tipo(
      _tipoDaEncomenda[e.id]!,
    );
    final List<_BilheteGuardado> daCompra = _daCompra(e.id);
    return Bilhete(
      id: e.id,
      codigo: e.codigoEntrada!,
      eventoId: e.eventoId,
      eventoTitulo: t.evento.titulo,
      eventoInicio: t.evento.inicio,
      localNome: t.evento.localNome,
      tipoNome: t.tipo.nome,
      quantidade: daCompra.length,
      porEntrar: daCompra
          .where((_BilheteGuardado b) => b.estado == EstadoBilhete.valido)
          .length,
      nomes: <String>[
        for (final _BilheteGuardado b in daCompra) b.titular ?? '',
      ],
      encerradoEm: daCompra
          .map((_BilheteGuardado b) => b.usadoEm)
          .whereType<DateTime>()
          .fold<DateTime?>(
            null,
            (DateTime? m, DateTime d) => m == null || d.isAfter(m) ? d : m,
          ),
    );
  }

  // ------------------------------------------------------------ gestão

  List<Evento> todos() =>
      List<Evento>.of(_eventos)
        ..sort((Evento a, Evento b) => b.inicio.compareTo(a.inicio));

  Evento guardar(Evento evento, String? cartazLocal) {
    final String id = evento.id.isEmpty ? _novoId('evento') : evento.id;
    final Evento? antigo = _eventos.where((Evento e) => e.id == id).firstOrNull;
    final Set<String> mantidos = evento.tipos
        .map((TipoBilhete t) => t.id)
        .toSet();
    for (final TipoBilhete apagado
        in antigo?.tipos.where((TipoBilhete t) => !mantidos.contains(t.id)) ??
            const <TipoBilhete>[]) {
      if (_tipoDaEncomenda.containsValue(apagado.id) ||
          _lotes.any((_LoteGuardado l) => l.tipoId == apagado.id)) {
        throw const ExcecaoEventos(
          'Este tipo de bilhete já tem vendas e não pode ser apagado. Deixa-o '
          'ficar ou muda só o nome.',
        );
      }
    }
    final Evento guardado = evento
        .copiarCom(
          id: id,
          estado: antigo?.estado ?? EstadoEvento.rascunho,
          cartazCaminho: cartazLocal ?? antigo?.cartazCaminho,
          cartazUrl: cartazLocal ?? antigo?.cartazUrl,
          tipos: <TipoBilhete>[
            for (int i = 0; i < evento.tipos.length; i++)
              evento.tipos[i].copiarCom(
                id: evento.tipos[i].id.isEmpty
                    ? _novoId('tipo')
                    : evento.tipos[i].id,
                ordem: i,
              ),
          ],
        )
        .noLote(antigo?.loteAtual ?? evento.loteAtual);
    _eventos.removeWhere((Evento e) => e.id == id);
    _eventos.add(guardado);
    return guardado;
  }

  void mudarLote(String id, int lote) {
    final Evento e = _evento(id);
    if (lote < 1 || lote > e.numeroLotes) {
      throw const ExcecaoEventos(
        'Esse lote não existe. Acrescenta-o em "Editar evento".',
      );
    }
    _eventos
      ..remove(e)
      ..add(e.noLote(lote));
  }

  void mudarEstado(String id, EstadoEvento estado) {
    final Evento e = _evento(id);
    _eventos
      ..remove(e)
      ..add(e.copiarCom(estado: estado));
  }

  List<PagamentoPorConfirmar> porConfirmar() {
    final DateTime agora = DateTime.now();
    final List<EncomendaBilhetes> lista =
        _encomendas
            .where(
              (EncomendaBilhetes e) =>
                  e.estado == EstadoEncomenda.porConfirmar ||
                  (e.estado == EstadoEncomenda.pendente &&
                      e.expiraEm.isAfter(agora)),
            )
            .toList()
          ..sort(
            (EncomendaBilhetes a, EncomendaBilhetes b) =>
                (a.estado == EstadoEncomenda.porConfirmar ? 0 : 1) -
                (b.estado == EstadoEncomenda.porConfirmar ? 0 : 1),
          );
    return <PagamentoPorConfirmar>[
      for (final EncomendaBilhetes e in lista)
        PagamentoPorConfirmar(
          encomendaId: e.id,
          referencia: e.referencia,
          eventoTitulo: e.eventoTitulo ?? '',
          tipoNome: e.tipoNome ?? '',
          quantidade: e.quantidade,
          total: e.total,
          metodo: e.metodo,
          estado: e.estado,
          compradorNome: 'Conta de Teste',
          telefonePagamento: e.telefonePagamento,
          comprovativo: e.comprovativo,
          criadaEm: e.criadaEm,
        ),
    ];
  }

  void decidir(String id, bool aprovar, String? motivo) {
    final EncomendaBilhetes e = _encomenda(id);
    if (!e.estado.emCurso) {
      throw const ExcecaoEventos(
        'Esta compra já mudou de estado. Atualiza e tenta de novo.',
      );
    }
    if (!aprovar && (motivo == null || motivo.trim().isEmpty)) {
      throw const ExcecaoEventos(
        'Escreve o motivo para o cliente saber o que fazer.',
      );
    }
    if (aprovar && e.prazoTerminado(DateTime.now())) {
      _garantirLugares(_tipo(_tipoDaEncomenda[id]!).tipo, e.quantidade);
    }
    final EncomendaBilhetes nova = e.copiarCom(
      estado: aprovar ? EstadoEncomenda.paga : EstadoEncomenda.rejeitada,
      motivoRejeicao: aprovar ? null : motivo!.trim(),
    );
    _substituir(nova);
    if (aprovar) {
      _emitir(nova);
    }
  }

  List<LotePapel> lotes(String eventoId) => <LotePapel>[
    for (final _LoteGuardado l in _lotes.reversed)
      if (l.eventoId == eventoId)
        LotePapel(
          id: l.id,
          tipoNome: _tipo(l.tipoId).tipo.nome,
          quantidade: l.quantidade,
          criadoEm: l.criadoEm,
        ),
  ];

  String gerarLote(String tipoId, int quantidade) {
    if (quantidade < 1 || quantidade > 1000) {
      throw const ExcecaoEventos('Escolhe entre 1 e 1000 bilhetes.');
    }
    final ({Evento evento, TipoBilhete tipo}) t = _tipo(tipoId);
    _garantirLugares(t.tipo, quantidade);
    final _LoteGuardado lote = _LoteGuardado(
      _novoId('lote'),
      t.evento.id,
      tipoId,
      quantidade,
      t.tipo.precoMt,
    );
    _lotes.add(lote);
    for (int i = 0; i < quantidade; i++) {
      _bilhetes.add(
        _BilheteGuardado(
          id: _novoId('bilhete'),
          codigo: _novoCodigo(),
          eventoId: t.evento.id,
          tipoId: tipoId,
          loteId: lote.id,
        ),
      );
    }
    return lote.id;
  }

  List<BilhetePapel> bilhetesDoLote(String loteId) => <BilhetePapel>[
    for (final _BilheteGuardado b in _bilhetes)
      if (b.loteId == loteId)
        BilhetePapel(codigo: b.codigo, tipoNome: _tipo(b.tipoId).tipo.nome),
  ];

  RelatorioEvento relatorio(String eventoId) {
    final Evento ev = _evento(eventoId);
    final List<LinhaRelatorio> linhas = <LinhaRelatorio>[];
    for (final TipoBilhete t in ev.tipos) {
      final Iterable<EncomendaBilhetes> pagas = _encomendas.where(
        (EncomendaBilhetes e) =>
            _tipoDaEncomenda[e.id] == t.id && e.estado == EstadoEncomenda.paga,
      );
      final Iterable<_BilheteGuardado> papel = _bilhetes.where(
        (_BilheteGuardado b) => b.tipoId == t.id && b.loteId != null,
      );
      final int papelUsados = papel
          .where((_BilheteGuardado b) => b.estado == EstadoBilhete.usado)
          .length;
      linhas.add(
        LinhaRelatorio(
          tipoNome: t.nome,
          preco: t.precoMt,
          vendidosApp: pagas.fold(
            0,
            (int s, EncomendaBilhetes e) => s + e.quantidade,
          ),
          recebidoApp: pagas.fold(
            0,
            (double s, EncomendaBilhetes e) => s + e.total,
          ),
          organizadorApp: pagas.fold(
            0,
            (double s, EncomendaBilhetes e) =>
                s + (_organizadorDaEncomenda[e.id] ?? 0),
          ),
          comissaoApp: pagas.fold(
            0,
            (double s, EncomendaBilhetes e) =>
                s + (_comissaoDaEncomenda[e.id] ?? 0),
          ),
          papelGerados: papel.length,
          papelUsados: papelUsados,
          comissaoPapel: papel
              .where((_BilheteGuardado b) => b.estado == EstadoBilhete.usado)
              .fold(0, (double s, _BilheteGuardado b) {
                final double preco = _lotes
                    .firstWhere((_LoteGuardado l) => l.id == b.loteId)
                    .precoMt;
                return s +
                    (preco * ev.comissaoPercentual).roundToDouble() / 100;
              }),
          entradas: _bilhetes
              .where(
                (_BilheteGuardado b) =>
                    b.tipoId == t.id && b.estado == EstadoBilhete.usado,
              )
              .length,
        ),
      );
    }
    final List<VendaPorLote> porLote = <VendaPorLote>[];
    for (final TipoBilhete t in ev.tipos) {
      for (int lote = 1; lote <= ev.numeroLotes; lote++) {
        final Iterable<EncomendaBilhetes> pagas = _encomendas.where(
          (EncomendaBilhetes e) =>
              _tipoDaEncomenda[e.id] == t.id &&
              (_loteDaEncomenda[e.id] ?? 1) == lote &&
              e.estado == EstadoEncomenda.paga,
        );
        if (pagas.isNotEmpty) {
          porLote.add(
            VendaPorLote(
              tipoNome: t.nome,
              lote: lote,
              vendidos: pagas.fold(
                0,
                (int s, EncomendaBilhetes e) => s + e.quantidade,
              ),
              recebido: pagas.fold(
                0,
                (double s, EncomendaBilhetes e) => s + e.total,
              ),
            ),
          );
        }
      }
    }
    return RelatorioEvento(
      vendasPorLote: porLote,
      linhas: linhas,
      pagamentos: List<PagamentoAoOrganizador>.of(
        _pagamentos[eventoId] ?? const <PagamentoAoOrganizador>[],
      ),
    );
  }

  void registarPagamento(String eventoId, double valor, String? nota) {
    if (valor <= 0) {
      throw const ExcecaoEventos('Escreve um valor maior do que zero.');
    }
    (_pagamentos[eventoId] ??= <PagamentoAoOrganizador>[]).insert(
      0,
      PagamentoAoOrganizador(valor: valor, nota: nota, em: DateTime.now()),
    );
  }

  List<Porteiro> porteiros(String eventoId) =>
      List<Porteiro>.of(_porteiros[eventoId] ?? const <Porteiro>[]);

  void nomearPorteiro(String eventoId, String email) {
    final String chave = email.trim().toLowerCase();
    // Como no servidor, só uma conta que já existe pode ser porteira.
    const Set<String> contas = <String>{
      'teste@allwithus.co.mz',
      'admin@allwithus.co.mz',
    };
    if (!contas.contains(chave)) {
      throw const ExcecaoEventos(
        'Não existe nenhuma conta com esse email. A pessoa tem de criar '
        'conta primeiro.',
      );
    }
    final List<Porteiro> lista = _porteiros[eventoId] ??= <Porteiro>[];
    if (lista.every((Porteiro p) => p.email != chave)) {
      lista.add(
        Porteiro(
          id: 'utilizador-$chave',
          nome: chave.startsWith('teste') ? 'Conta de Teste' : 'Admin Master',
          email: chave,
        ),
      );
    }
  }

  void retirarPorteiro(String eventoId, String porteiroId) =>
      _porteiros[eventoId]?.removeWhere((Porteiro p) => p.id == porteiroId);

  // ------------------------------------------------------------ portaria

  /// No simulado, qualquer conta valida (como um admin no servidor).
  List<Evento> paraValidar() =>
      _eventos
          .where(
            (Evento e) =>
                e.estado == EstadoEvento.publicado &&
                e.fimEfetivo.isAfter(
                  DateTime.now().subtract(const Duration(days: 1)),
                ),
          )
          .toList()
        ..sort((Evento a, Evento b) => a.inicio.compareTo(b.inicio));

  static const String _porteiroDeTeste = 'Porteiro (teste)';

  /// Ler (e, com [encerrar], fechar) um código: o QR de uma compra paga ou
  /// um bilhete em papel. As mesmas respostas do servidor.
  Validacao estadoEntrada(
    String eventoId,
    String entrada, {
    required bool encerrar,
  }) {
    final String codigo = normalizarCodigoBilhete(entrada);
    final EncomendaBilhetes? compra = _encomendas
        .where((EncomendaBilhetes e) => e.codigoEntrada == codigo)
        .firstOrNull;
    if (compra != null) {
      final String tipo = _tipo(_tipoDaEncomenda[compra.id]!).tipo.nome;
      final List<_BilheteGuardado> daCompra = _daCompra(compra.id);
      Validacao resposta(ResultadoValidacao r, {DateTime? em, String? por}) =>
          Validacao(
            codigo: codigo,
            resultado: r,
            quantidade: daCompra.length,
            nomes: <String>[
              for (final _BilheteGuardado b in daCompra) b.titular ?? '',
            ],
            tipoNome: tipo,
            comprador: 'Conta de Teste',
            encerradoEm: em,
            encerradoPor: por,
          );
      if (compra.eventoId != eventoId) {
        return Validacao(
          codigo: codigo,
          resultado: ResultadoValidacao.outroEvento,
          quantidade: compra.quantidade,
          tipoNome: tipo,
        );
      }
      final List<_BilheteGuardado> porEntrar = daCompra
          .where((_BilheteGuardado b) => b.estado == EstadoBilhete.valido)
          .toList();
      if (porEntrar.isEmpty) {
        return resposta(
          ResultadoValidacao.encerrado,
          em: daCompra.first.usadoEm,
          por: _porteiroDeTeste,
        );
      }
      if (!encerrar) {
        return resposta(ResultadoValidacao.porEntrar);
      }
      final DateTime agora = DateTime.now();
      for (final _BilheteGuardado b in porEntrar) {
        b
          ..estado = EstadoBilhete.usado
          ..usadoEm = agora;
      }
      return resposta(
        ResultadoValidacao.encerradoAgora,
        em: agora,
        por: _porteiroDeTeste,
      );
    }

    final _BilheteGuardado? b = _bilhetes
        .where((_BilheteGuardado x) => x.codigo == codigo)
        .firstOrNull;
    if (b == null) {
      return Validacao(
        codigo: codigo,
        resultado: ResultadoValidacao.inexistente,
      );
    }
    final String tipo = _tipo(b.tipoId).tipo.nome;
    if (b.eventoId != eventoId) {
      return Validacao(
        codigo: codigo,
        resultado: ResultadoValidacao.outroEvento,
        quantidade: 1,
        tipoNome: tipo,
        papel: true,
      );
    }
    if (b.estado == EstadoBilhete.usado) {
      return Validacao(
        codigo: codigo,
        resultado: ResultadoValidacao.encerrado,
        quantidade: 1,
        tipoNome: tipo,
        encerradoEm: b.usadoEm,
        encerradoPor: _porteiroDeTeste,
        papel: true,
      );
    }
    if (!encerrar) {
      return Validacao(
        codigo: codigo,
        resultado: ResultadoValidacao.porEntrar,
        quantidade: 1,
        tipoNome: tipo,
        papel: true,
      );
    }
    b
      ..estado = EstadoBilhete.usado
      ..usadoEm = DateTime.now();
    return Validacao(
      codigo: codigo,
      resultado: ResultadoValidacao.encerradoAgora,
      quantidade: 1,
      tipoNome: tipo,
      encerradoEm: b.usadoEm,
      encerradoPor: _porteiroDeTeste,
      papel: true,
    );
  }

  List<BilhetePortaria> listaSemRede(String eventoId) => <BilhetePortaria>[
    for (final EncomendaBilhetes e in _encomendas)
      if (e.eventoId == eventoId &&
          e.estado == EstadoEncomenda.paga &&
          e.codigoEntrada != null)
        BilhetePortaria(
          codigo: e.codigoEntrada!,
          quantidade: _daCompra(e.id).length,
          encerrado: _daCompra(
            e.id,
          ).every((_BilheteGuardado b) => b.estado == EstadoBilhete.usado),
          tipoNome: _tipo(_tipoDaEncomenda[e.id]!).tipo.nome,
          nomes: <String>[
            for (final _BilheteGuardado b in _daCompra(e.id)) b.titular ?? '',
          ],
        ),
    for (final _BilheteGuardado b in _bilhetes)
      if (b.eventoId == eventoId &&
          b.loteId != null &&
          b.estado != EstadoBilhete.anulado)
        BilhetePortaria(
          codigo: b.codigo,
          quantidade: 1,
          encerrado: b.estado == EstadoBilhete.usado,
          tipoNome: _tipo(b.tipoId).tipo.nome,
          papel: true,
        ),
  ];

  List<String> enviarEntradas(String eventoId, List<EntradaSemRede> entradas) {
    final List<String> conflitos = <String>[];
    for (final EntradaSemRede entrada in entradas) {
      final Validacao v = estadoEntrada(
        eventoId,
        entrada.codigo,
        encerrar: true,
      );
      switch (v.resultado) {
        case ResultadoValidacao.encerradoAgora:
          for (final _BilheteGuardado b in _bilhetes) {
            if (b.codigo == v.codigo ||
                _encomendas.any(
                  (EncomendaBilhetes e) =>
                      e.codigoEntrada == v.codigo && e.id == b.encomendaId,
                )) {
              b.usadoEm = entrada.em;
            }
          }
        case ResultadoValidacao.encerrado:
          conflitos.add(v.codigo);
        default:
          break;
      }
    }
    return conflitos;
  }
}

class RepositorioEventosSimulado implements RepositorioEventos {
  RepositorioEventosSimulado(this._dados);

  final DadosEventosSimulados _dados;

  @override
  Future<List<Evento>> eventosPublicados(Cidade cidade) async {
    await _dados.esperar();
    return _dados.publicados(cidade);
  }

  @override
  Future<Evento> evento(String id) async {
    await _dados.esperar();
    return _dados.evento(id);
  }

  @override
  Future<DefinicoesPagamento> definicoesPagamento() async {
    await _dados.esperar();
    return _dados.definicoes;
  }

  @override
  Future<EncomendaBilhetes> comprar({
    required String tipoBilheteId,
    required int quantidade,
    required MetodoPagamento metodo,
    required List<String> nomes,
  }) async {
    await _dados.esperar();
    return _dados.comprar(tipoBilheteId, quantidade, metodo, nomes);
  }

  @override
  Future<EncomendaBilhetes> encomenda(String id) async {
    await _dados.esperar();
    return _dados.encomenda(id);
  }

  @override
  Future<EncomendaBilhetes> indicarPagamento({
    required String encomendaId,
    required String telefone,
    String? comprovativo,
  }) async {
    await _dados.esperar();
    return _dados.indicarPagamento(encomendaId, telefone, comprovativo);
  }

  @override
  Future<void> cancelarEncomenda(String id) async {
    await _dados.esperar();
    _dados.cancelar(id);
  }

  @override
  Future<List<EncomendaBilhetes>> minhasEncomendas() async {
    await _dados.esperar();
    return _dados.encomendas;
  }

  @override
  Future<List<Bilhete>> meusBilhetes() async {
    await _dados.esperar();
    return _dados.meusBilhetes();
  }
}

class RepositorioGestaoEventosSimulado implements RepositorioGestaoEventos {
  RepositorioGestaoEventosSimulado(this._dados);

  final DadosEventosSimulados _dados;

  @override
  Future<List<Evento>> todosEventos() async {
    await _dados.esperar();
    return _dados.todos();
  }

  @override
  Future<Evento> guardarEvento(Evento evento, {String? cartazLocal}) async {
    await _dados.esperar();
    return _dados.guardar(evento, cartazLocal);
  }

  @override
  Future<void> mudarEstado(String eventoId, EstadoEvento estado) async {
    await _dados.esperar();
    _dados.mudarEstado(eventoId, estado);
  }

  @override
  Future<void> mudarLote(String eventoId, int lote) async {
    await _dados.esperar();
    _dados.mudarLote(eventoId, lote);
  }

  @override
  Future<List<PagamentoPorConfirmar>> pagamentosPorConfirmar() async {
    await _dados.esperar();
    return _dados.porConfirmar();
  }

  @override
  Future<void> decidirPagamento({
    required String encomendaId,
    required bool aprovar,
    String? motivo,
  }) async {
    await _dados.esperar();
    _dados.decidir(encomendaId, aprovar, motivo);
  }

  @override
  Future<DefinicoesPagamento> definicoesPagamento() async {
    await _dados.esperar();
    return _dados.definicoes;
  }

  @override
  Future<void> guardarDefinicoes(DefinicoesPagamento definicoes) async {
    await _dados.esperar();
    _dados.definicoes = definicoes;
  }

  @override
  Future<List<LotePapel>> lotes(String eventoId) async {
    await _dados.esperar();
    return _dados.lotes(eventoId);
  }

  @override
  Future<String> gerarLote({
    required String tipoBilheteId,
    required int quantidade,
  }) async {
    await _dados.esperar();
    return _dados.gerarLote(tipoBilheteId, quantidade);
  }

  @override
  Future<List<BilhetePapel>> bilhetesDoLote(String loteId) async {
    await _dados.esperar();
    return _dados.bilhetesDoLote(loteId);
  }

  @override
  Future<RelatorioEvento> relatorio(String eventoId) async {
    await _dados.esperar();
    return _dados.relatorio(eventoId);
  }

  @override
  Future<void> registarPagamentoOrganizador({
    required String eventoId,
    required double valor,
    String? nota,
  }) async {
    await _dados.esperar();
    _dados.registarPagamento(eventoId, valor, nota);
  }

  @override
  Future<List<Porteiro>> porteiros(String eventoId) async {
    await _dados.esperar();
    return _dados.porteiros(eventoId);
  }

  @override
  Future<void> nomearPorteiro({
    required String eventoId,
    required String email,
  }) async {
    await _dados.esperar();
    _dados.nomearPorteiro(eventoId, email);
  }

  @override
  Future<void> retirarPorteiro({
    required String eventoId,
    required String porteiroId,
  }) async {
    await _dados.esperar();
    _dados.retirarPorteiro(eventoId, porteiroId);
  }
}

class RepositorioPortariaSimulado implements RepositorioPortaria {
  RepositorioPortariaSimulado(this._dados);

  final DadosEventosSimulados _dados;

  @override
  Future<List<Evento>> eventosParaValidar() async {
    await _dados.esperar();
    return _dados.paraValidar();
  }

  @override
  Future<Validacao> consultar({
    required String eventoId,
    required String codigo,
  }) async {
    await _dados.esperar();
    return _dados.estadoEntrada(eventoId, codigo, encerrar: false);
  }

  @override
  Future<Validacao> encerrar({
    required String eventoId,
    required String codigo,
  }) async {
    await _dados.esperar();
    return _dados.estadoEntrada(eventoId, codigo, encerrar: true);
  }

  @override
  Future<List<BilhetePortaria>> listaSemRede(String eventoId) async {
    await _dados.esperar();
    return _dados.listaSemRede(eventoId);
  }

  @override
  Future<List<String>> enviarEntradasSemRede({
    required String eventoId,
    required List<EntradaSemRede> entradas,
  }) async {
    await _dados.esperar();
    return _dados.enviarEntradas(eventoId, entradas);
  }
}
