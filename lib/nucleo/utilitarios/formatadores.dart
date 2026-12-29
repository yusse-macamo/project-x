import 'package:flutter/services.dart';

String formatarMt(double valor) => '${valor.round()} MT';

String formatarKm(double km) =>
    '${km.toStringAsFixed(1).replaceAll('.', ',')} km';

String formatarDistancia(double metros) =>
    metros < 1000 ? '${metros.round()} m' : formatarKm(metros / 1000);

String formatarHora(DateTime momento) =>
    '${momento.hour.toString().padLeft(2, '0')}:'
    '${momento.minute.toString().padLeft(2, '0')}';

const List<String> _meses = <String>[
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

/// "21 nov, 14:05".
String formatarData(DateTime momento) =>
    '${momento.day} ${_meses[momento.month - 1]}, ${formatarHora(momento)}';

const List<String> _diasSemana = <String>[
  'seg',
  'ter',
  'qua',
  'qui',
  'sex',
  'sáb',
  'dom',
];

/// "sáb, 3 jan · 20:00".
String formatarDataEvento(DateTime momento) =>
    '${_diasSemana[momento.weekday - 1]}, ${momento.day} '
    '${_meses[momento.month - 1]} · ${formatarHora(momento)}';

/// "3 jan 2027".
String formatarDiaCompleto(DateTime momento) =>
    '${momento.day} ${_meses[momento.month - 1]} ${momento.year}';

String formatarDuracao(int segundos) =>
    '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';

String formatarAvaliacao(double nota) =>
    nota.toStringAsFixed(1).replaceAll('.', ',');

class FormatadorCapitalizacaoPalavras extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue valorAntigo,
    TextEditingValue novoValor,
  ) {
    final String capitalizado = novoValor.text
        .split(' ')
        .map(
          (String palavra) => palavra.isEmpty
              ? palavra
              : palavra[0].toUpperCase() + palavra.substring(1),
        )
        .join(' ');
    return novoValor.copyWith(text: capitalizado);
  }
}

class FormatadorMaiusculas extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue valorAntigo,
    TextEditingValue novoValor,
  ) {
    return novoValor.copyWith(text: novoValor.text.toUpperCase());
  }
}
