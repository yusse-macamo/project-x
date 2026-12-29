import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';

enum TipoUtilizador { passageiro, motoqueiro }

/// Decidido só no servidor (tabela `administradores`). Na app serve apenas
/// para mostrar o painel; cada ação volta a ser verificada lá.
enum PapelAdministracao { administrador, master }

class Utilizador {
  const Utilizador({
    required this.id,
    required this.telefone,
    this.tipo,
    this.nome,
    this.urlFoto,
    this.email,
    this.cidade,
    this.administracao,
  });

  final String id;
  final String telefone;

  /// `null` enquanto a pessoa não escolheu se usa a app como passageiro ou
  /// como motorista. Pode mudar a qualquer momento pelo menu.
  final TipoUtilizador? tipo;
  final String? nome;
  final String? urlFoto;
  final String? email;
  final Cidade? cidade;
  final PapelAdministracao? administracao;

  bool get ehAdministrador => administracao != null;
  bool get ehMaster => administracao == PapelAdministracao.master;

  bool get perfilCompleto => (nome?.length ?? 0) >= 3;

  String get primeiroNome {
    final String? valor = nome;
    if (valor == null || valor.isEmpty) {
      return '';
    }
    return valor.split(' ').first;
  }

  Utilizador copiarCom({
    String? id,
    String? telefone,
    TipoUtilizador? tipo,
    String? nome,
    String? urlFoto,
    String? email,
    Cidade? cidade,
    PapelAdministracao? administracao,
  }) {
    return Utilizador(
      id: id ?? this.id,
      telefone: telefone ?? this.telefone,
      tipo: tipo ?? this.tipo,
      nome: nome ?? this.nome,
      urlFoto: urlFoto ?? this.urlFoto,
      email: email ?? this.email,
      cidade: cidade ?? this.cidade,
      administracao: administracao ?? this.administracao,
    );
  }
}

class ExcecaoAutenticacao implements Exception {
  const ExcecaoAutenticacao(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// A conta existe mas o email ainda não foi confirmado: a app oferece
/// reenviar o email de confirmação.
class ExcecaoEmailPorConfirmar extends ExcecaoAutenticacao {
  const ExcecaoEmailPorConfirmar(super.mensagem);
}
