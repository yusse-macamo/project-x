/// Cidades onde a All with us funciona. Cada uma tem os seus serviços.
enum Cidade {
  vilankulos(nome: 'Vilankulos', codigo: 'vilankulos'),
  maputo(nome: 'Maputo', codigo: 'maputo');

  const Cidade({required this.nome, required this.codigo});

  final String nome;

  /// Valor guardado no servidor.
  final String codigo;

  static Cidade? deCodigo(Object? codigo) {
    for (final Cidade cidade in Cidade.values) {
      if (cidade.codigo == codigo) {
        return cidade;
      }
    }
    return null;
  }
}
