import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/portaria.dart';

class EstadoPortaria {
  const EstadoPortaria({
    this.ultima,
    this.aConsultar = false,
    this.aEncerrar = false,
    this.entradasNestaSessao = 0,
    this.listaSemRede,
    this.listaDescarregadaEm,
    this.aDescarregar = false,
    this.porEnviar = const <EntradaSemRede>[],
    this.aviso,
  });

  /// O último código lido, à espera de "Encerrar entrada" se estiver por
  /// entrar.
  final Validacao? ultima;
  final bool aConsultar;
  final bool aEncerrar;

  /// Pessoas que entraram por esta porta desde que o ecrã abriu.
  final int entradasNestaSessao;

  /// Código → entrada, para quando a rede falha. `null` = não descarregada.
  final Map<String, BilhetePortaria>? listaSemRede;
  final DateTime? listaDescarregadaEm;
  final bool aDescarregar;

  /// Entradas encerradas sem rede, por enviar ao servidor.
  final List<EntradaSemRede> porEnviar;
  final String? aviso;

  bool get ocupado => aConsultar || aEncerrar;

  EstadoPortaria copiarCom({
    Validacao? ultima,
    bool limparUltima = false,
    bool? aConsultar,
    bool? aEncerrar,
    int? entradasNestaSessao,
    Map<String, BilhetePortaria>? listaSemRede,
    DateTime? listaDescarregadaEm,
    bool? aDescarregar,
    List<EntradaSemRede>? porEnviar,
    String? aviso,
    bool limparAviso = false,
  }) {
    return EstadoPortaria(
      ultima: limparUltima ? null : (ultima ?? this.ultima),
      aConsultar: aConsultar ?? this.aConsultar,
      aEncerrar: aEncerrar ?? this.aEncerrar,
      entradasNestaSessao: entradasNestaSessao ?? this.entradasNestaSessao,
      listaSemRede: listaSemRede ?? this.listaSemRede,
      listaDescarregadaEm: listaDescarregadaEm ?? this.listaDescarregadaEm,
      aDescarregar: aDescarregar ?? this.aDescarregar,
      porEnviar: porEnviar ?? this.porEnviar,
      aviso: limparAviso ? null : (aviso ?? this.aviso),
    );
  }
}

/// A porta de um evento, em dois passos: ler o código só mostra quantos
/// bilhetes e os nomes; "Encerrar entrada" fecha a compra inteira. Assim,
/// ler o mesmo QR duas vezes nunca deixa entrar duas vezes.
///
/// Sem rede, usa a lista descarregada e guarda as entradas para enviar
/// quando a ligação voltar.
class ControladorPortaria
    extends AutoDisposeFamilyNotifier<EstadoPortaria, String> {
  @override
  EstadoPortaria build(String eventoId) => const EstadoPortaria();

  RepositorioPortaria get _repositorio => ref.read(repositorioPortariaProvider);

  Future<void> consultar(String entrada) async {
    final String codigo = normalizarCodigoBilhete(entrada);
    if (codigo.length != 10) {
      state = state.copiarCom(
        aviso:
            'O código tem 10 letras e números, como VLK-7K4Q-92X. '
            'Confirma e tenta de novo.',
      );
      return;
    }
    if (state.ocupado) {
      return;
    }
    state = state.copiarCom(aConsultar: true, limparAviso: true);
    try {
      final Validacao v = await _repositorio.consultar(
        eventoId: arg,
        codigo: codigo,
      );
      state = state.copiarCom(ultima: v, aConsultar: false);
      if (state.porEnviar.isNotEmpty) {
        await enviarEntradasSemRede();
      }
    } on ExcecaoEventos catch (e) {
      final Map<String, BilhetePortaria>? lista = state.listaSemRede;
      if (e.semLigacao && lista != null) {
        state = state.copiarCom(
          ultima: _daLista(lista, codigo),
          aConsultar: false,
        );
      } else {
        state = state.copiarCom(
          aConsultar: false,
          aviso: e.semLigacao
              ? 'Sem rede e sem a lista do evento. Liga-te à internet ou, '
                    'quando houver rede, carrega em "Descarregar lista".'
              : e.mensagem,
        );
      }
    }
  }

  Validacao _daLista(Map<String, BilhetePortaria> lista, String codigo) {
    final BilhetePortaria? b = lista[codigo];
    if (b == null) {
      return Validacao(
        codigo: codigo,
        resultado: ResultadoValidacao.inexistente,
        semRede: true,
      );
    }
    final EntradaSemRede? guardada = state.porEnviar
        .where((EntradaSemRede e) => e.codigo == codigo)
        .firstOrNull;
    return b.comoValidacao(
      b.encerrado ? ResultadoValidacao.encerrado : ResultadoValidacao.porEntrar,
      em: guardada?.em,
    );
  }

  /// Fecha a compra que está no ecrã (todos os bilhetes de uma vez).
  Future<void> encerrar() async {
    final Validacao? atual = state.ultima;
    if (atual == null || !atual.resultado.podeEncerrar || state.ocupado) {
      return;
    }
    state = state.copiarCom(aEncerrar: true, limparAviso: true);
    try {
      final Validacao v = await _repositorio.encerrar(
        eventoId: arg,
        codigo: atual.codigo,
      );
      _marcarNaLista(v.codigo);
      state = state.copiarCom(
        ultima: v,
        aEncerrar: false,
        entradasNestaSessao:
            state.entradasNestaSessao +
            (v.resultado == ResultadoValidacao.encerradoAgora
                ? v.quantidade
                : 0),
      );
    } on ExcecaoEventos catch (e) {
      final Map<String, BilhetePortaria>? lista = state.listaSemRede;
      if (e.semLigacao && lista != null) {
        _encerrarSemRede(lista, atual.codigo);
      } else {
        state = state.copiarCom(aEncerrar: false, aviso: e.mensagem);
      }
    }
  }

  void _marcarNaLista(String codigo) {
    final Map<String, BilhetePortaria>? lista = state.listaSemRede;
    final BilhetePortaria? b = lista?[codigo];
    if (lista != null && b != null) {
      state = state.copiarCom(
        listaSemRede: <String, BilhetePortaria>{...lista, codigo: b.encerrar()},
      );
    }
  }

  void _encerrarSemRede(Map<String, BilhetePortaria> lista, String codigo) {
    final BilhetePortaria? b = lista[codigo];
    if (b == null || b.encerrado) {
      state = state.copiarCom(
        aEncerrar: false,
        ultima: _daLista(lista, codigo),
      );
      return;
    }
    final DateTime agora = DateTime.now();
    state = state.copiarCom(
      aEncerrar: false,
      listaSemRede: <String, BilhetePortaria>{...lista, codigo: b.encerrar()},
      porEnviar: <EntradaSemRede>[
        ...state.porEnviar,
        EntradaSemRede(codigo: codigo, em: agora),
      ],
      ultima: b.comoValidacao(ResultadoValidacao.encerradoAgora, em: agora),
      entradasNestaSessao: state.entradasNestaSessao + b.quantidade,
    );
  }

  /// Limpa o cartão para ler o próximo.
  void proximo() => state = state.copiarCom(limparUltima: true);

  Future<void> descarregarLista() async {
    state = state.copiarCom(aDescarregar: true, limparAviso: true);
    try {
      final List<BilhetePortaria> lista = await _repositorio.listaSemRede(arg);
      final Set<String> jaEntraram = state.porEnviar
          .map((EntradaSemRede e) => e.codigo)
          .toSet();
      final int pessoas = lista.fold(
        0,
        (int t, BilhetePortaria b) => t + b.quantidade,
      );
      state = state.copiarCom(
        aDescarregar: false,
        listaDescarregadaEm: DateTime.now(),
        listaSemRede: <String, BilhetePortaria>{
          for (final BilhetePortaria b in lista)
            b.codigo: jaEntraram.contains(b.codigo) ? b.encerrar() : b,
        },
        aviso:
            'Lista descarregada: ${lista.length} códigos, $pessoas pessoas. '
            'Já podes validar mesmo sem rede.',
      );
    } on ExcecaoEventos catch (e) {
      state = state.copiarCom(aDescarregar: false, aviso: e.mensagem);
    }
  }

  Future<void> enviarEntradasSemRede() async {
    final List<EntradaSemRede> pendentes = state.porEnviar;
    if (pendentes.isEmpty) {
      return;
    }
    try {
      final List<String> conflitos = await _repositorio.enviarEntradasSemRede(
        eventoId: arg,
        entradas: pendentes,
      );
      state = state.copiarCom(
        porEnviar: state.porEnviar
            .where((EntradaSemRede e) => !pendentes.contains(e))
            .toList(),
        aviso: conflitos.isEmpty
            ? '${pendentes.length} entregas sem rede enviadas.'
            : '${pendentes.length} entregas enviadas. Estes códigos já '
                  'tinham sido entregues noutra porta: '
                  '${conflitos.map(formatarCodigoBilhete).join(', ')}.',
      );
    } on ExcecaoEventos catch (e) {
      state = state.copiarCom(
        aviso: e.semLigacao
            ? 'Ainda sem rede. As entradas ficam guardadas e seguem quando '
                  'a ligação voltar.'
            : e.mensagem,
      );
    }
  }

  void limparAviso() => state = state.copiarCom(limparAviso: true);
}

final AutoDisposeNotifierProviderFamily<
  ControladorPortaria,
  EstadoPortaria,
  String
>
controladorPortariaProvider = NotifierProvider.autoDispose
    .family<ControladorPortaria, EstadoPortaria, String>(
      ControladorPortaria.new,
    );
