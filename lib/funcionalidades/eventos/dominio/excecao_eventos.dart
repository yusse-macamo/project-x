class ExcecaoEventos implements Exception {
  const ExcecaoEventos(this.mensagem, {this.semLigacao = false});

  final String mensagem;

  /// O pedido nem chegou ao servidor: a portaria passa a usar a lista
  /// descarregada.
  final bool semLigacao;

  @override
  String toString() => mensagem;
}
