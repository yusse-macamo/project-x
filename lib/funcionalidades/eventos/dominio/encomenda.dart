enum MetodoPagamento {
  mpesa('mpesa', 'M-Pesa'),
  emola('emola', 'e-Mola');

  const MetodoPagamento(this.codigo, this.nome);

  final String codigo;
  final String nome;

  static MetodoPagamento deCodigo(Object? codigo) => values.firstWhere(
    (MetodoPagamento m) => m.codigo == codigo,
    orElse: () => MetodoPagamento.mpesa,
  );
}

enum EstadoEncomenda {
  pendente('pendente', 'À espera do pagamento'),
  porConfirmar('por_confirmar', 'A confirmar o pagamento'),
  paga('paga', 'Paga'),
  rejeitada('rejeitada', 'Pagamento não confirmado'),
  cancelada('cancelada', 'Cancelada'),
  expirada('expirada', 'Expirada');

  const EstadoEncomenda(this.codigo, this.nome);

  final String codigo;
  final String nome;

  bool get emCurso => this == pendente || this == porConfirmar;

  static EstadoEncomenda deCodigo(Object? codigo) => values.firstWhere(
    (EstadoEncomenda e) => e.codigo == codigo,
    orElse: () => EstadoEncomenda.pendente,
  );
}

class EncomendaBilhetes {
  const EncomendaBilhetes({
    required this.id,
    required this.eventoId,
    required this.quantidade,
    required this.precoUnitario,
    required this.taxaUnitaria,
    required this.total,
    required this.referencia,
    required this.metodo,
    required this.estado,
    required this.criadaEm,
    required this.expiraEm,
    this.eventoTitulo,
    this.tipoNome,
    this.telefonePagamento,
    this.comprovativo,
    this.motivoRejeicao,
    this.descontoPercentual = 0,
    this.nomes = const <String>[],
    this.codigoEntrada,
  });

  final String id;
  final String eventoId;
  final String? eventoTitulo;
  final String? tipoNome;
  final int quantidade;
  final double precoUnitario;
  final double taxaUnitaria;
  final double total;
  final String referencia;
  final MetodoPagamento metodo;
  final EstadoEncomenda estado;
  final String? telefonePagamento;
  final String? comprovativo;
  final String? motivoRejeicao;
  final DateTime criadaEm;
  final DateTime expiraEm;
  final double descontoPercentual;

  /// Quem vai ao evento, um nome por bilhete.
  final List<String> nomes;

  /// O código do QR da compra, quando já está paga.
  final String? codigoEntrada;

  /// Passou o prazo sem "Já paguei": o lugar deixa de estar guardado, mas o
  /// servidor ainda aceita o pagamento se houver lugares.
  bool prazoTerminado(DateTime agora) =>
      estado == EstadoEncomenda.pendente && expiraEm.isBefore(agora);

  EncomendaBilhetes copiarCom({
    EstadoEncomenda? estado,
    String? telefonePagamento,
    String? comprovativo,
    String? motivoRejeicao,
    String? codigoEntrada,
  }) {
    return EncomendaBilhetes(
      id: id,
      eventoId: eventoId,
      eventoTitulo: eventoTitulo,
      tipoNome: tipoNome,
      quantidade: quantidade,
      precoUnitario: precoUnitario,
      taxaUnitaria: taxaUnitaria,
      total: total,
      referencia: referencia,
      metodo: metodo,
      estado: estado ?? this.estado,
      telefonePagamento: telefonePagamento ?? this.telefonePagamento,
      comprovativo: comprovativo ?? this.comprovativo,
      motivoRejeicao: motivoRejeicao ?? this.motivoRejeicao,
      criadaEm: criadaEm,
      expiraEm: expiraEm,
      descontoPercentual: descontoPercentual,
      nomes: nomes,
      codigoEntrada: codigoEntrada ?? this.codigoEntrada,
    );
  }
}

/// Para onde o cliente envia o dinheiro.
class DefinicoesPagamento {
  const DefinicoesPagamento({
    this.mpesaNumero,
    this.mpesaTitular,
    this.emolaNumero,
    this.emolaTitular,
  });

  final String? mpesaNumero;
  final String? mpesaTitular;
  final String? emolaNumero;
  final String? emolaTitular;

  String? numeroPara(MetodoPagamento metodo) => switch (metodo) {
    MetodoPagamento.mpesa => _vazioANulo(mpesaNumero),
    MetodoPagamento.emola => _vazioANulo(emolaNumero),
  };

  String? titularPara(MetodoPagamento metodo) => switch (metodo) {
    MetodoPagamento.mpesa => _vazioANulo(mpesaTitular),
    MetodoPagamento.emola => _vazioANulo(emolaTitular),
  };

  /// Métodos com número configurado: os outros não aparecem ao cliente.
  List<MetodoPagamento> get metodosDisponiveis => MetodoPagamento.values
      .where((MetodoPagamento m) => numeroPara(m) != null)
      .toList(growable: false);

  static String? _vazioANulo(String? texto) =>
      texto == null || texto.trim().isEmpty ? null : texto.trim();
}
