class ExcecaoServicos implements Exception {
  const ExcecaoServicos(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}
