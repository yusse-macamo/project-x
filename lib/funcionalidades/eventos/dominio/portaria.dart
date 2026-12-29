/// O que o servidor responde ao ler (ou encerrar) um código à porta.
enum ResultadoValidacao {
  porEntrar('por_entrar'),
  encerrado('encerrado'),
  encerradoAgora('encerrado_agora'),
  porPagar('por_pagar'),
  inexistente('inexistente'),
  anulado('anulado'),
  outroEvento('outro_evento');

  const ResultadoValidacao(this.codigo);

  final String codigo;

  /// O porteiro pode carregar em "Encerrar entrada".
  bool get podeEncerrar => this == porEntrar;

  static ResultadoValidacao deCodigo(Object? codigo) => values.firstWhere(
    (ResultadoValidacao r) => r.codigo == codigo,
    orElse: () => ResultadoValidacao.inexistente,
  );
}

class Validacao {
  const Validacao({
    required this.codigo,
    required this.resultado,
    this.quantidade = 0,
    this.nomes = const <String>[],
    this.tipoNome,
    this.comprador,
    this.encerradoEm,
    this.encerradoPor,
    this.papel = false,
    this.semRede = false,
  });

  final String codigo;
  final ResultadoValidacao resultado;
  final int quantidade;
  final List<String> nomes;
  final String? tipoNome;
  final String? comprador;
  final DateTime? encerradoEm;
  final String? encerradoPor;

  /// Bilhete em papel (uma entrada) em vez do QR de uma compra.
  final bool papel;

  /// Decidida com a lista descarregada, à espera de ir para o servidor.
  final bool semRede;
}

/// Uma linha da lista descarregada para validar sem rede: o QR de uma
/// compra (com os nomes) ou um bilhete em papel.
class BilhetePortaria {
  const BilhetePortaria({
    required this.codigo,
    required this.quantidade,
    required this.encerrado,
    required this.tipoNome,
    this.nomes = const <String>[],
    this.papel = false,
  });

  final String codigo;
  final int quantidade;
  final bool encerrado;
  final String tipoNome;
  final List<String> nomes;
  final bool papel;

  BilhetePortaria encerrar() => BilhetePortaria(
    codigo: codigo,
    quantidade: quantidade,
    encerrado: true,
    tipoNome: tipoNome,
    nomes: nomes,
    papel: papel,
  );

  Validacao comoValidacao(ResultadoValidacao resultado, {DateTime? em}) =>
      Validacao(
        codigo: codigo,
        resultado: resultado,
        quantidade: quantidade,
        nomes: nomes,
        tipoNome: tipoNome,
        encerradoEm: em,
        papel: papel,
        semRede: true,
      );
}

/// Entrada encerrada sem rede, por enviar ao servidor.
class EntradaSemRede {
  const EntradaSemRede({required this.codigo, required this.em});

  final String codigo;
  final DateTime em;
}
