import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/regras_compra.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';

final AutoDisposeFutureProviderFamily<List<Evento>, Cidade>
eventosDaCidadeProvider = FutureProvider.autoDispose
    .family<List<Evento>, Cidade>(
      (Ref ref, Cidade cidade) =>
          ref.watch(repositorioEventosProvider).eventosPublicados(cidade),
    );

final AutoDisposeFutureProviderFamily<Evento, String> eventoProvider =
    FutureProvider.autoDispose.family<Evento, String>(
      (Ref ref, String id) => ref.watch(repositorioEventosProvider).evento(id),
    );

final AutoDisposeFutureProvider<DefinicoesPagamento>
definicoesPagamentoProvider = FutureProvider.autoDispose<DefinicoesPagamento>(
  (Ref ref) => ref.watch(repositorioEventosProvider).definicoesPagamento(),
);

class EstadoCompra {
  const EstadoCompra({this.aProcessar = false, this.erro});

  final bool aProcessar;
  final String? erro;
}

class ControladorCompraBilhetes extends AutoDisposeNotifier<EstadoCompra> {
  @override
  EstadoCompra build() => const EstadoCompra();

  /// Devolve a compra criada, ou `null` com a mensagem em [EstadoCompra.erro].
  Future<EncomendaBilhetes?> comprar({
    required TipoBilhete tipo,
    required int quantidade,
    required MetodoPagamento metodo,
    required List<String> nomes,
  }) async {
    if (quantidade < 1 || quantidade > 10) {
      state = const EstadoCompra(erro: 'Escolhe entre 1 e 10 bilhetes.');
      return null;
    }
    if (nomes.length != quantidade ||
        nomes.any((String n) => RegrasCompra.validarNome(n) != null)) {
      state = const EstadoCompra(
        erro: 'Escreve o nome de cada pessoa que vai ao evento.',
      );
      return null;
    }
    state = const EstadoCompra(aProcessar: true);
    try {
      final EncomendaBilhetes encomenda = await ref
          .read(repositorioEventosProvider)
          .comprar(
            tipoBilheteId: tipo.id,
            quantidade: quantidade,
            metodo: metodo,
            nomes: nomes.map(RegrasCompra.limparNome).toList(),
          );
      state = const EstadoCompra();
      ref.invalidate(controladorMeusBilhetesProvider);
      return encomenda;
    } on ExcecaoEventos catch (e) {
      state = EstadoCompra(erro: e.mensagem);
      return null;
    }
  }
}

final AutoDisposeNotifierProvider<ControladorCompraBilhetes, EstadoCompra>
controladorCompraBilhetesProvider =
    AutoDisposeNotifierProvider<ControladorCompraBilhetes, EstadoCompra>(
      ControladorCompraBilhetes.new,
    );

/// Uma compra em curso: consulta o servidor de 10 em 10 segundos enquanto
/// espera pelo pagamento, para os bilhetes aparecerem assim que o
/// administrador o confirmar.
class ControladorEncomenda
    extends AutoDisposeFamilyAsyncNotifier<EncomendaBilhetes, String> {
  static const Duration _intervalo = Duration(seconds: 10);
  Timer? _consulta;

  @override
  Future<EncomendaBilhetes> build(String id) async {
    ref.onDispose(() => _consulta?.cancel());
    final EncomendaBilhetes encomenda = await ref
        .read(repositorioEventosProvider)
        .encomenda(id);
    _acompanhar(encomenda);
    return encomenda;
  }

  void _acompanhar(EncomendaBilhetes encomenda) {
    _consulta?.cancel();
    if (!encomenda.estado.emCurso) {
      return;
    }
    _consulta = Timer.periodic(_intervalo, (_) async {
      try {
        final EncomendaBilhetes nova = await ref
            .read(repositorioEventosProvider)
            .encomenda(arg);
        if (nova.estado != state.valueOrNull?.estado) {
          state = AsyncData<EncomendaBilhetes>(nova);
          ref.invalidate(controladorMeusBilhetesProvider);
          _acompanhar(nova);
        }
      } on ExcecaoEventos {
        // Sem rede: tenta outra vez na próxima volta.
      }
    });
  }

  Future<void> recarregar() async {
    state = const AsyncLoading<EncomendaBilhetes>();
    state = await AsyncValue.guard(() async {
      final EncomendaBilhetes encomenda = await ref
          .read(repositorioEventosProvider)
          .encomenda(arg);
      _acompanhar(encomenda);
      return encomenda;
    });
  }

  /// Devolve a mensagem de erro, ou `null` se correu bem.
  Future<String?> indicarPagamento({
    required String telefone,
    String? comprovativo,
  }) async {
    final String? invalido = Validadores.validarTelefone(telefone);
    if (invalido != null) {
      return invalido;
    }
    try {
      final EncomendaBilhetes nova = await ref
          .read(repositorioEventosProvider)
          .indicarPagamento(
            encomendaId: arg,
            telefone: Validadores.apenasDigitos(telefone),
            comprovativo: comprovativo?.trim().isEmpty ?? true
                ? null
                : comprovativo!.trim(),
          );
      state = AsyncData<EncomendaBilhetes>(nova);
      _acompanhar(nova);
      ref.invalidate(controladorMeusBilhetesProvider);
      return null;
    } on ExcecaoEventos catch (e) {
      return e.mensagem;
    }
  }

  Future<String?> cancelar() async {
    try {
      await ref.read(repositorioEventosProvider).cancelarEncomenda(arg);
      final EncomendaBilhetes? atual = state.valueOrNull;
      if (atual != null) {
        state = AsyncData<EncomendaBilhetes>(
          atual.copiarCom(estado: EstadoEncomenda.cancelada),
        );
      }
      _consulta?.cancel();
      ref.invalidate(controladorMeusBilhetesProvider);
      return null;
    } on ExcecaoEventos catch (e) {
      return e.mensagem;
    }
  }
}

final AutoDisposeAsyncNotifierProviderFamily<
  ControladorEncomenda,
  EncomendaBilhetes,
  String
>
controladorEncomendaProvider = AsyncNotifierProvider.autoDispose
    .family<ControladorEncomenda, EncomendaBilhetes, String>(
      ControladorEncomenda.new,
    );

class MeusBilhetes {
  const MeusBilhetes({
    required this.comprasEmCurso,
    required this.bilhetes,
    required this.comprasRecusadas,
  });

  final List<EncomendaBilhetes> comprasEmCurso;
  final List<Bilhete> bilhetes;

  /// Rejeitadas nos últimos dias, para o cliente saber o que aconteceu.
  final List<EncomendaBilhetes> comprasRecusadas;

  bool get vazio =>
      comprasEmCurso.isEmpty && bilhetes.isEmpty && comprasRecusadas.isEmpty;

  /// Primeiro os de eventos que ainda vão acontecer, do mais próximo.
  List<Bilhete> bilhetesPorVir(DateTime agora) =>
      bilhetes
          .where(
            (Bilhete b) => b.eventoInicio.isAfter(
              agora.subtract(const Duration(hours: 12)),
            ),
          )
          .toList()
        ..sort(
          (Bilhete a, Bilhete b) => a.eventoInicio.compareTo(b.eventoInicio),
        );

  List<Bilhete> bilhetesPassados(DateTime agora) => bilhetes
      .where(
        (Bilhete b) =>
            !b.eventoInicio.isAfter(agora.subtract(const Duration(hours: 12))),
      )
      .toList();
}

class ControladorMeusBilhetes extends AutoDisposeAsyncNotifier<MeusBilhetes> {
  @override
  Future<MeusBilhetes> build() => _carregar();

  Future<MeusBilhetes> _carregar() async {
    final RepositorioEventos repositorio = ref.read(repositorioEventosProvider);
    final List<EncomendaBilhetes> encomendas = await repositorio
        .minhasEncomendas();
    final List<Bilhete> bilhetes = await repositorio.meusBilhetes();
    final DateTime limite = DateTime.now().subtract(const Duration(days: 7));
    return MeusBilhetes(
      comprasEmCurso: encomendas
          .where((EncomendaBilhetes e) => e.estado.emCurso)
          .toList(),
      bilhetes: bilhetes,
      comprasRecusadas: encomendas
          .where(
            (EncomendaBilhetes e) =>
                e.estado == EstadoEncomenda.rejeitada &&
                e.criadaEm.isAfter(limite),
          )
          .toList(),
    );
  }

  Future<void> recarregar() async {
    state = const AsyncLoading<MeusBilhetes>();
    state = await AsyncValue.guard(_carregar);
  }
}

final AutoDisposeAsyncNotifierProvider<ControladorMeusBilhetes, MeusBilhetes>
controladorMeusBilhetesProvider =
    AutoDisposeAsyncNotifierProvider<ControladorMeusBilhetes, MeusBilhetes>(
      ControladorMeusBilhetes.new,
    );

final AutoDisposeFutureProviderFamily<Bilhete, String> bilheteProvider =
    FutureProvider.autoDispose.family<Bilhete, String>((
      Ref ref,
      String id,
    ) async {
      final MeusBilhetes meus = await ref.watch(
        controladorMeusBilhetesProvider.future,
      );
      return meus.bilhetes.firstWhere(
        (Bilhete b) => b.id == id,
        orElse: () => throw const ExcecaoEventos(
          'Não encontrámos este bilhete na tua conta.',
        ),
      );
    });
