import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';

/// Uma compra à espera de o administrador ver o dinheiro.
class PagamentoPorConfirmar {
  const PagamentoPorConfirmar({
    required this.encomendaId,
    required this.referencia,
    required this.eventoTitulo,
    required this.tipoNome,
    required this.quantidade,
    required this.total,
    required this.metodo,
    required this.estado,
    required this.criadaEm,
    this.compradorNome,
    this.telefonePagamento,
    this.comprovativo,
    this.pagamentoIndicadoEm,
  });

  final String encomendaId;
  final String referencia;
  final String eventoTitulo;
  final String tipoNome;
  final int quantidade;
  final double total;
  final MetodoPagamento metodo;
  final EstadoEncomenda estado;
  final String? compradorNome;
  final String? telefonePagamento;
  final String? comprovativo;
  final DateTime? pagamentoIndicadoEm;
  final DateTime criadaEm;
}

class LinhaRelatorio {
  const LinhaRelatorio({
    required this.tipoNome,
    required this.preco,
    required this.vendidosApp,
    required this.recebidoApp,
    required this.organizadorApp,
    required this.comissaoApp,
    required this.papelGerados,
    required this.papelUsados,
    required this.comissaoPapel,
    required this.entradas,
  });

  final String tipoNome;
  final double preco;
  final int vendidosApp;

  /// Tudo o que os clientes pagaram na app (com a taxa, se houver).
  final double recebidoApp;

  /// A parte do organizador nas vendas da app.
  final double organizadorApp;
  final double comissaoApp;
  final int papelGerados;
  final int papelUsados;

  /// Comissão dos bilhetes em papel que entraram (o dinheiro do papel fica
  /// com o organizador).
  final double comissaoPapel;
  final int entradas;
}

/// Quantos bilhetes de um tipo se venderam na app num lote.
class VendaPorLote {
  const VendaPorLote({
    required this.tipoNome,
    required this.lote,
    required this.vendidos,
    required this.recebido,
  });

  final String tipoNome;
  final int lote;
  final int vendidos;
  final double recebido;
}

class PagamentoAoOrganizador {
  const PagamentoAoOrganizador({
    required this.valor,
    required this.em,
    this.nota,
  });

  final double valor;
  final DateTime em;
  final String? nota;
}

class RelatorioEvento {
  const RelatorioEvento({
    required this.linhas,
    required this.pagamentos,
    this.vendasPorLote = const <VendaPorLote>[],
  });

  final List<LinhaRelatorio> linhas;
  final List<PagamentoAoOrganizador> pagamentos;

  /// Vendas pagas na app, por tipo e lote (só as linhas com vendas).
  final List<VendaPorLote> vendasPorLote;

  double _soma(double Function(LinhaRelatorio) campo) =>
      linhas.fold(0, (double total, LinhaRelatorio l) => total + campo(l));

  int get vendidosApp =>
      linhas.fold(0, (int t, LinhaRelatorio l) => t + l.vendidosApp);
  int get papelGerados =>
      linhas.fold(0, (int t, LinhaRelatorio l) => t + l.papelGerados);
  int get entradas =>
      linhas.fold(0, (int t, LinhaRelatorio l) => t + l.entradas);
  double get recebidoApp => _soma((LinhaRelatorio l) => l.recebidoApp);
  double get organizadorApp => _soma((LinhaRelatorio l) => l.organizadorApp);
  double get comissaoApp => _soma((LinhaRelatorio l) => l.comissaoApp);
  double get comissaoPapel => _soma((LinhaRelatorio l) => l.comissaoPapel);
  double get comissaoTotal => comissaoApp + comissaoPapel;
  double get jaPago =>
      pagamentos.fold(0, (double t, PagamentoAoOrganizador p) => t + p.valor);

  /// Positivo: a All with us deve ao organizador. Negativo: o organizador
  /// deve comissão (bilhetes em papel acima das vendas da app).
  double get saldoOrganizador => organizadorApp - comissaoPapel - jaPago;
}

class Porteiro {
  const Porteiro({required this.id, this.nome, this.email});

  final String id;
  final String? nome;
  final String? email;
}

class LotePapel {
  const LotePapel({
    required this.id,
    required this.tipoNome,
    required this.quantidade,
    required this.criadoEm,
  });

  final String id;
  final String tipoNome;
  final int quantidade;
  final DateTime criadoEm;
}

class BilhetePapel {
  const BilhetePapel({required this.codigo, required this.tipoNome});

  final String codigo;
  final String tipoNome;
}
