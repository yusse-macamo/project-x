import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';

enum EstadoEvento {
  rascunho('rascunho', 'Rascunho'),
  publicado('publicado', 'Publicado'),
  cancelado('cancelado', 'Cancelado');

  const EstadoEvento(this.codigo, this.nome);

  final String codigo;
  final String nome;

  static EstadoEvento deCodigo(Object? codigo) => values.firstWhere(
    (EstadoEvento e) => e.codigo == codigo,
    orElse: () => EstadoEvento.rascunho,
  );
}

class TipoBilhete {
  const TipoBilhete({
    required this.id,
    required this.nome,
    required this.precoMt,
    this.lotacao,
    this.ordem = 0,
    this.precosLotes = const <double>[],
  });

  /// Vazio num tipo novo ainda não guardado.
  final String id;
  final String nome;

  /// O preço do lote que está à venda (é este que se cobra).
  final double precoMt;

  /// O preço em cada lote, do 1.º ao último. Vazio = um só preço,
  /// [precoMt].
  final List<double> precosLotes;

  /// `null` = sem limite.
  final int? lotacao;
  final int ordem;

  bool get gratis => precoMt == 0;

  /// O preço no [lote] (1 = 1.º lote). Um lote que falte usa o último.
  double precoNoLote(int lote) {
    if (precosLotes.isEmpty) {
      return precoMt;
    }
    return precosLotes[lote.clamp(1, precosLotes.length) - 1];
  }

  TipoBilhete copiarCom({
    String? id,
    String? nome,
    double? precoMt,
    int? lotacao,
    bool semLotacao = false,
    int? ordem,
    List<double>? precosLotes,
  }) {
    return TipoBilhete(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      precoMt: precoMt ?? this.precoMt,
      lotacao: semLotacao ? null : (lotacao ?? this.lotacao),
      ordem: ordem ?? this.ordem,
      precosLotes: precosLotes ?? this.precosLotes,
    );
  }
}

class Evento {
  const Evento({
    required this.id,
    required this.cidade,
    required this.titulo,
    required this.localNome,
    required this.inicio,
    required this.organizadorNome,
    this.descricao = '',
    this.fim,
    this.cartazCaminho,
    this.cartazUrl,
    this.organizadorTelefone,
    this.comissaoPercentual = 8,
    this.taxaPagaPeloCliente = false,
    this.estado = EstadoEvento.rascunho,
    this.tipos = const <TipoBilhete>[],
    this.numeroLotes = 1,
    this.loteAtual = 1,
  });

  /// Até quantos lotes de preço um evento pode ter (o mesmo que o servidor).
  static const int maximoLotes = 5;

  /// "1.º lote", "2.º lote"…
  static String nomeLote(int lote) => '$lote.º lote';

  /// Um evento sem fim marcado conta como terminado 6 horas depois do
  /// início (o mesmo que o servidor usa para parar as vendas).
  static const Duration duracaoPorOmissao = Duration(hours: 6);

  final String id;
  final Cidade cidade;
  final String titulo;
  final String descricao;
  final String localNome;
  final DateTime inicio;
  final DateTime? fim;

  /// Caminho no Storage (ou no telemóvel, no modo simulado).
  final String? cartazCaminho;

  /// Endereço para mostrar o cartaz.
  final String? cartazUrl;
  final String organizadorNome;
  final String? organizadorTelefone;
  final double comissaoPercentual;
  final bool taxaPagaPeloCliente;
  final EstadoEvento estado;
  final List<TipoBilhete> tipos;

  /// Quantos lotes de preço o evento tem (1 = preço único).
  final int numeroLotes;

  /// O lote à venda agora. Só um admin o muda, à mão.
  final int loteAtual;

  bool get temLotes => numeroLotes > 1;

  /// O mesmo evento com [lote] à venda: cada tipo passa a custar o preço
  /// desse lote.
  Evento noLote(int lote) {
    final int escolhido = lote.clamp(1, numeroLotes);
    return copiarCom(
      loteAtual: escolhido,
      tipos: <TipoBilhete>[
        for (final TipoBilhete t in tipos)
          t.copiarCom(precoMt: t.precoNoLote(escolhido)),
      ],
    );
  }

  DateTime get fimEfetivo => fim ?? inicio.add(duracaoPorOmissao);

  bool terminou(DateTime agora) => fimEfetivo.isBefore(agora);

  bool aVenda(DateTime agora) =>
      estado == EstadoEvento.publicado && !terminou(agora) && tipos.isNotEmpty;

  /// O preço mais baixo, para "desde 300 MT". `null` sem bilhetes.
  double? get precoMinimo {
    if (tipos.isEmpty) {
      return null;
    }
    return tipos
        .map((TipoBilhete t) => t.precoMt)
        .reduce((double a, double b) => a < b ? a : b);
  }

  /// Desconto de grupo: 5% a partir de 5 bilhetes (o mesmo que o servidor).
  static const int minimoDescontoGrupo = 5;
  static const double percentagemDescontoGrupo = 5;

  static double descontoGrupo(int quantidade) =>
      quantidade >= minimoDescontoGrupo ? percentagemDescontoGrupo : 0;

  static double _centimos(double valor) => (valor * 100).roundToDouble() / 100;

  /// Preço de um bilhete com o desconto de grupo, se houver.
  static double precoComDesconto(TipoBilhete tipo, int quantidade) =>
      _centimos(tipo.precoMt * (100 - descontoGrupo(quantidade)) / 100);

  /// Só para mostrar ao cliente: o valor cobrado decide-o o servidor.
  double taxaServico(TipoBilhete tipo, [int quantidade = 1]) =>
      taxaPagaPeloCliente
      ? _centimos(precoComDesconto(tipo, quantidade) * comissaoPercentual / 100)
      : 0;

  /// Só para mostrar antes de comprar: o total cobrado vem do servidor.
  double totalEstimado(TipoBilhete tipo, int quantidade) =>
      (precoComDesconto(tipo, quantidade) + taxaServico(tipo, quantidade)) *
      quantidade;

  /// Quanto o desconto de grupo poupa nesta compra (0 sem desconto).
  double poupancaEstimada(TipoBilhete tipo, int quantidade) =>
      (tipo.precoMt - precoComDesconto(tipo, quantidade)) * quantidade;

  Evento copiarCom({
    String? id,
    Cidade? cidade,
    String? titulo,
    String? descricao,
    String? localNome,
    DateTime? inicio,
    DateTime? fim,
    bool semFim = false,
    String? cartazCaminho,
    String? cartazUrl,
    String? organizadorNome,
    String? organizadorTelefone,
    double? comissaoPercentual,
    bool? taxaPagaPeloCliente,
    EstadoEvento? estado,
    List<TipoBilhete>? tipos,
    int? numeroLotes,
    int? loteAtual,
  }) {
    return Evento(
      id: id ?? this.id,
      cidade: cidade ?? this.cidade,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      localNome: localNome ?? this.localNome,
      inicio: inicio ?? this.inicio,
      fim: semFim ? null : (fim ?? this.fim),
      cartazCaminho: cartazCaminho ?? this.cartazCaminho,
      cartazUrl: cartazUrl ?? this.cartazUrl,
      organizadorNome: organizadorNome ?? this.organizadorNome,
      organizadorTelefone: organizadorTelefone ?? this.organizadorTelefone,
      comissaoPercentual: comissaoPercentual ?? this.comissaoPercentual,
      taxaPagaPeloCliente: taxaPagaPeloCliente ?? this.taxaPagaPeloCliente,
      estado: estado ?? this.estado,
      tipos: tipos ?? this.tipos,
      numeroLotes: numeroLotes ?? this.numeroLotes,
      loteAtual: loteAtual ?? this.loteAtual,
    );
  }
}

/// Filtros da lista de eventos.
enum FiltroEventos {
  todos('Todos'),
  hoje('Hoje'),
  fimDeSemana('Fim de semana'),
  proximos('Próximos 30 dias');

  const FiltroEventos(this.nome);

  final String nome;

  bool aceita(Evento evento, DateTime agora) {
    final DateTime hoje = DateTime(agora.year, agora.month, agora.day);
    final DateTime dia = DateTime(
      evento.inicio.year,
      evento.inicio.month,
      evento.inicio.day,
    );
    switch (this) {
      case FiltroEventos.todos:
        return true;
      case FiltroEventos.hoje:
        return dia == hoje ||
            (evento.inicio.isBefore(agora) && !evento.terminou(agora));
      case FiltroEventos.fimDeSemana:
        // De sexta a domingo: o fim de semana em curso ou o próximo.
        final int diasAteSexta = DateTime.friday - hoje.weekday;
        final DateTime inicioFds = hoje.add(Duration(days: diasAteSexta));
        final DateTime fimFds = inicioFds.add(const Duration(days: 3));
        return !dia.isBefore(inicioFds) && dia.isBefore(fimFds);
      case FiltroEventos.proximos:
        return dia.isBefore(hoje.add(const Duration(days: 31)));
    }
  }

  /// Eventos que ainda não terminaram, do mais próximo para o mais longe.
  static List<Evento> aplicar(
    List<Evento> eventos,
    FiltroEventos filtro,
    DateTime agora,
  ) {
    return eventos
        .where((Evento e) => !e.terminou(agora) && filtro.aceita(e, agora))
        .toList()
      ..sort((Evento a, Evento b) => a.inicio.compareTo(b.inicio));
  }
}
