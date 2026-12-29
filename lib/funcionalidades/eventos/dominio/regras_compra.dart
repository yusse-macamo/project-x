/// Validação dos nomes de quem vai ao evento (as mesmas regras do servidor).
abstract final class RegrasCompra {
  static String limparNome(String nome) =>
      nome.trim().replaceAll(RegExp(r'\s+'), ' ');

  static String? validarNome(String? valor) {
    final int tamanho = limparNome(valor ?? '').length;
    if (tamanho < 2) {
      return 'Escreve o nome de quem vai usar este bilhete.';
    }
    if (tamanho > 80) {
      return 'Nome demasiado longo (máximo 80 caracteres).';
    }
    return null;
  }
}
