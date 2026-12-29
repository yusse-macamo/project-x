class SmsPendente {
  const SmsPendente({
    required this.id,
    required this.telefone,
    required this.mensagem,
  });

  final int id;

  /// Em formato internacional, com `+`.
  final String telefone;
  final String mensagem;
}

class RegistoEnvio {
  const RegistoEnvio({
    required this.hora,
    required this.telefone,
    required this.sucesso,
    this.falha,
  });

  final DateTime hora;
  final String telefone;
  final bool sucesso;
  final String? falha;

  /// Mostra só o indicativo e os últimos dígitos: o registo fica no ecrã de
  /// um telemóvel que pode estar à vista de outras pessoas.
  String get telefoneMascarado {
    final String digitos = telefone.replaceAll(RegExp(r'\D'), '');
    if (digitos.length < 7) {
      return telefone;
    }
    return '+${digitos.substring(0, 3)} ••• ${digitos.substring(digitos.length - 4)}';
  }
}

class CartaoSim {
  const CartaoSim({
    required this.id,
    required this.ranhura,
    this.operadora,
    this.numero,
  });

  /// Identificador da subscrição no Android (não é a ranhura).
  final int id;

  /// 1 ou 2.
  final int ranhura;
  final String? operadora;

  /// Muitos cartões não guardam o próprio número: pode vir vazio.
  final String? numero;

  String get nome => <String>['SIM $ranhura', ?operadora, ?numero].join(' · ');
}

class ExcecaoGateway implements Exception {
  const ExcecaoGateway(this.mensagem, {this.semPermissao = false});

  final String mensagem;

  /// A conta não está registada como gateway: não adianta tentar de novo.
  final bool semPermissao;

  @override
  String toString() => mensagem;
}

class ExcecaoEnvioSms implements Exception {
  const ExcecaoEnvioSms(this.codigo);

  /// Chave estável vinda do lado Android (`sem_rede_movel`, `modo_aviao`, …).
  final String codigo;

  String get descricao => switch (codigo) {
    'sem_permissao' => 'Sem permissão para enviar SMS.',
    'sem_rede_movel' => 'Sem rede móvel.',
    'modo_aviao' => 'O modo de avião está ligado.',
    'limite_excedido' => 'O Android bloqueou: demasiadas SMS seguidas.',
    'numero_nao_permitido' => 'A operadora não deixa enviar para este número.',
    'sem_resposta' => 'O telemóvel não confirmou o envio.',
    'sim_indisponivel' =>
      'O cartão SIM escolhido não está ativo. Escolhe outro.',
    _ => 'A SMS não saiu. Confirma o saldo e a rede.',
  };

  @override
  String toString() => descricao;
}
