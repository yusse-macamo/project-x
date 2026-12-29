import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';

/// Validações do formulário de eventos (as mesmas regras que o servidor).
abstract final class RegrasEvento {
  static const int maximoBilhetesPorCompra = 10;

  static String? validarTitulo(String? valor) {
    final int tamanho = (valor ?? '').trim().length;
    if (tamanho < 3) {
      return 'Escreve o nome do evento (pelo menos 3 letras).';
    }
    if (tamanho > 120) {
      return 'Nome demasiado longo (máximo 120 caracteres).';
    }
    return null;
  }

  static String? validarLocal(String? valor) {
    if ((valor ?? '').trim().length < 2) {
      return 'Escreve onde vai ser o evento.';
    }
    return null;
  }

  static String? validarOrganizador(String? valor) {
    if ((valor ?? '').trim().length < 2) {
      return 'Escreve o nome do organizador.';
    }
    return null;
  }

  static double? lerValor(String? valor) => double.tryParse(
    (valor ?? '').trim().replaceAll(' ', '').replaceAll(',', '.'),
  );

  static String? validarPreco(String? valor) {
    final double? preco = lerValor(valor);
    if (preco == null || preco < 0) {
      return 'Escreve o preço em meticais (0 para grátis).';
    }
    return null;
  }

  static String? validarLotacao(String? valor) {
    final String texto = (valor ?? '').trim();
    if (texto.isEmpty) {
      return null;
    }
    final int? lotacao = int.tryParse(texto);
    if (lotacao == null || lotacao < 1) {
      return 'Escreve um número maior do que zero, ou deixa vazio.';
    }
    return null;
  }

  static String? validarComissao(String? valor) {
    final double? comissao = lerValor(valor);
    if (comissao == null || comissao < 0 || comissao > 50) {
      return 'Escreve uma percentagem entre 0 e 50.';
    }
    return null;
  }

  /// O que falta para o evento poder ser guardado, ou `null`.
  static String? validarEvento(Evento evento) {
    final DateTime? fim = evento.fim;
    if (fim != null && !fim.isAfter(evento.inicio)) {
      return 'O fim tem de ser depois do início.';
    }
    if (evento.tipos.isEmpty) {
      return 'Acrescenta pelo menos um tipo de bilhete.';
    }
    if (evento.numeroLotes < 1 || evento.numeroLotes > Evento.maximoLotes) {
      return 'Um evento pode ter de 1 a ${Evento.maximoLotes} lotes.';
    }
    if (evento.loteAtual > evento.numeroLotes) {
      return 'O lote à venda tem de continuar a existir. Muda de lote '
          'primeiro, no painel do evento.';
    }
    for (final TipoBilhete t in evento.tipos) {
      if (evento.temLotes && t.precosLotes.length != evento.numeroLotes) {
        return 'Escreve o preço de "${t.nome}" em todos os lotes.';
      }
      if (t.precosLotes.any((double p) => p < 0)) {
        return 'Os preços não podem ser negativos.';
      }
    }
    return null;
  }

  /// Para publicar, o evento tem de estar no futuro.
  static String? validarPublicacao(Evento evento, DateTime agora) {
    if (evento.terminou(agora)) {
      return 'Este evento já terminou. Muda a data antes de o publicar.';
    }
    return validarEvento(evento);
  }
}
