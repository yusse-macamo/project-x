enum EstadoBilhete {
  valido('valido', 'Válido'),
  usado('usado', 'Usado'),
  anulado('anulado', 'Anulado');

  const EstadoBilhete(this.codigo, this.nome);

  final String codigo;
  final String nome;

  static EstadoBilhete deCodigo(Object? codigo) => values.firstWhere(
    (EstadoBilhete e) => e.codigo == codigo,
    orElse: () => EstadoBilhete.valido,
  );
}

/// O que o cliente mostra à porta: um QR por compra, com todos os nomes.
class Bilhete {
  const Bilhete({
    required this.id,
    required this.codigo,
    required this.eventoId,
    required this.eventoTitulo,
    required this.eventoInicio,
    required this.localNome,
    required this.tipoNome,
    required this.quantidade,
    required this.porEntrar,
    this.nomes = const <String>[],
    this.encerradoEm,
  });

  /// O id da compra.
  final String id;

  /// Sem separadores, como no servidor (`VLK7K4Q92X`).
  final String codigo;
  final String eventoId;
  final String eventoTitulo;
  final DateTime eventoInicio;
  final String localNome;
  final String tipoNome;
  final int quantidade;

  /// Bilhetes desta compra que ainda não entraram.
  final int porEntrar;
  final List<String> nomes;
  final DateTime? encerradoEm;

  bool get encerrado => porEntrar == 0;

  EstadoBilhete get estado =>
      encerrado ? EstadoBilhete.usado : EstadoBilhete.valido;

  String get codigoFormatado => formatarCodigoBilhete(codigo);
}

/// O que o porteiro escreve: sem espaços nem traços, em maiúsculas.
String normalizarCodigoBilhete(String entrada) =>
    entrada.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

/// `VLK7K4Q92X` → `VLK-7K4Q-92X`.
String formatarCodigoBilhete(String codigo) {
  final String c = normalizarCodigoBilhete(codigo);
  if (c.length != 10) {
    return c;
  }
  return '${c.substring(0, 3)}-${c.substring(3, 7)}-${c.substring(7)}';
}

/// Os mesmos caracteres que o servidor usa (sem 0/O, 1/I/L).
const String alfabetoCodigoBilhete = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
