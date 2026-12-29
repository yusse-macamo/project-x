/// Cadastro de motorista à espera de decisão do administrador.
class CadastroPendente {
  const CadastroPendente({
    required this.id,
    required this.nome,
    required this.tipoVeiculo,
    required this.fotos,
    this.email,
    this.telefone,
    this.matricula,
    this.marca,
    this.modelo,
    this.cor,
    this.submetidoEm,
  });

  final String id;
  final String nome;

  /// Código do servidor: `mota`, `txopela` ou `carro`.
  final String tipoVeiculo;
  final String? email;
  final String? telefone;
  final String? matricula;
  final String? marca;
  final String? modelo;
  final String? cor;
  final DateTime? submetidoEm;

  /// Tipo do documento → URL temporário da fotografia (`null` se não houver
  /// URL, por exemplo no modo simulado).
  final Map<String, String?> fotos;

  String get nomeVeiculo => switch (tipoVeiculo) {
    'mota' => 'Mota',
    'txopela' => 'Txopela',
    'carro' => 'Táxi',
    _ => tipoVeiculo,
  };

  static String nomeDocumento(String tipo) => switch (tipo) {
    'foto_motorista' => 'Foto do motorista',
    'veiculo_frente' => 'Veículo de frente',
    'veiculo_traseira' => 'Veículo de trás, com a placa',
    'carta_conducao' => 'Carta de condução',
    _ => tipo,
  };
}

class Administrador {
  const Administrador({
    required this.id,
    required this.master,
    this.nome,
    this.email,
  });

  final String id;
  final bool master;
  final String? nome;
  final String? email;
}

class ExcecaoAdministracao implements Exception {
  const ExcecaoAdministracao(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}
