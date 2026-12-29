/// Secções do painel de administração. As de conteúdo ganham ecrã à medida
/// que cada serviço for desenvolvido.
enum SeccaoAdministracao {
  servicos(
    nome: 'Serviços por cidade',
    descricao: 'Mostrar, esconder ou abrir serviços',
  ),
  motoristas(nome: 'Motoristas', descricao: 'Aprovar ou rejeitar cadastros'),
  administradores(
    nome: 'Administradores',
    descricao: 'Nomear ou retirar administradores',
    soMaster: true,
  ),
  pagamentos(
    nome: 'Pagamentos',
    descricao: 'Confirmar M-Pesa e e-Mola, números da conta',
  ),
  eventos(
    nome: 'Eventos',
    descricao: 'Eventos, bilhetes em papel, porteiros e relatórios',
  ),
  farmacias(nome: 'Farmácias', descricao: 'Adicionar e editar farmácias'),
  comida(nome: 'Comida', descricao: 'Restaurantes e menus'),
  profissionais(
    nome: 'Profissionais',
    descricao: 'Profissionais e as suas áreas',
  ),
  riquezaNossaTerra(
    nome: 'Riqueza Nossa Terra',
    descricao: 'Produtos alimentares moçambicanos',
  ),
  xitique(nome: 'Xitique', descricao: 'Grupos de poupança');

  const SeccaoAdministracao({
    required this.nome,
    required this.descricao,
    this.soMaster = false,
  });

  final String nome;
  final String descricao;
  final bool soMaster;

  /// Secções de gestão da plataforma; as restantes são conteúdo de um serviço.
  bool get ehGestao =>
      this == servicos ||
      this == motoristas ||
      this == administradores ||
      this == pagamentos;

  /// As de conteúdo ganham ecrã quando o serviço for desenvolvido.
  bool get pronta => ehGestao || this == eventos;

  static List<SeccaoAdministracao> visiveisPara({required bool master}) =>
      values
          .where((SeccaoAdministracao s) => master || !s.soMaster)
          .toList(growable: false);
}
