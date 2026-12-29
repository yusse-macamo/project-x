import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/regras_evento.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';

final AutoDisposeFutureProvider<List<Evento>> todosEventosProvider =
    FutureProvider.autoDispose<List<Evento>>(
      (Ref ref) => ref.watch(repositorioGestaoEventosProvider).todosEventos(),
    );

final AutoDisposeFutureProvider<List<PagamentoPorConfirmar>>
pagamentosPorConfirmarProvider =
    FutureProvider.autoDispose<List<PagamentoPorConfirmar>>(
      (Ref ref) =>
          ref.watch(repositorioGestaoEventosProvider).pagamentosPorConfirmar(),
    );

final AutoDisposeFutureProvider<DefinicoesPagamento>
definicoesPagamentoGestaoProvider =
    FutureProvider.autoDispose<DefinicoesPagamento>(
      (Ref ref) =>
          ref.watch(repositorioGestaoEventosProvider).definicoesPagamento(),
    );

final AutoDisposeFutureProviderFamily<RelatorioEvento, String>
relatorioEventoProvider = FutureProvider.autoDispose
    .family<RelatorioEvento, String>(
      (Ref ref, String id) =>
          ref.watch(repositorioGestaoEventosProvider).relatorio(id),
    );

final AutoDisposeFutureProviderFamily<List<LotePapel>, String>
lotesPapelProvider = FutureProvider.autoDispose.family<List<LotePapel>, String>(
  (Ref ref, String id) => ref.watch(repositorioGestaoEventosProvider).lotes(id),
);

final AutoDisposeFutureProviderFamily<List<BilhetePapel>, String>
bilhetesDoLoteProvider = FutureProvider.autoDispose
    .family<List<BilhetePapel>, String>(
      (Ref ref, String loteId) =>
          ref.watch(repositorioGestaoEventosProvider).bilhetesDoLote(loteId),
    );

final AutoDisposeFutureProviderFamily<List<Porteiro>, String>
porteirosProvider = FutureProvider.autoDispose.family<List<Porteiro>, String>(
  (Ref ref, String id) =>
      ref.watch(repositorioGestaoEventosProvider).porteiros(id),
);

/// As ações do painel de eventos. Cada uma devolve a mensagem de erro, ou
/// `null` se correu bem, e atualiza as listas que mudaram.
class ControladorGestaoEventos extends AutoDisposeNotifier<void> {
  @override
  void build() {}

  RepositorioGestaoEventos get _repositorio =>
      ref.read(repositorioGestaoEventosProvider);

  Future<String?> _executar(
    Future<void> Function() acao, {
    String? eventoId,
  }) async {
    try {
      await acao();
    } on ExcecaoEventos catch (e) {
      return e.mensagem;
    }
    ref
      ..invalidate(todosEventosProvider)
      ..invalidate(eventosDaCidadeProvider)
      ..invalidate(eventosParaValidarProvider);
    if (eventoId != null) {
      ref
        ..invalidate(eventoProvider(eventoId))
        ..invalidate(relatorioEventoProvider(eventoId))
        ..invalidate(lotesPapelProvider(eventoId))
        ..invalidate(porteirosProvider(eventoId));
    }
    return null;
  }

  /// Devolve o evento guardado, ou lança [ExcecaoEventos].
  Future<Evento> guardar(Evento evento, {String? cartazLocal}) async {
    final String? invalido = RegrasEvento.validarEvento(evento);
    if (invalido != null) {
      throw ExcecaoEventos(invalido);
    }
    final Evento guardado = await _repositorio.guardarEvento(
      evento,
      cartazLocal: cartazLocal,
    );
    await _executar(() async {}, eventoId: guardado.id);
    return guardado;
  }

  Future<String?> mudarEstado(Evento evento, EstadoEvento estado) {
    if (estado == EstadoEvento.publicado) {
      final String? invalido = RegrasEvento.validarPublicacao(
        evento,
        DateTime.now(),
      );
      if (invalido != null) {
        return Future<String?>.value(invalido);
      }
    }
    return _executar(
      () => _repositorio.mudarEstado(evento.id, estado),
      eventoId: evento.id,
    );
  }

  Future<String?> mudarLote(Evento evento, int lote) {
    if (lote < 1 || lote > evento.numeroLotes) {
      return Future<String?>.value(
        'Esse lote não existe. Acrescenta-o em "Editar evento".',
      );
    }
    return _executar(
      () => _repositorio.mudarLote(evento.id, lote),
      eventoId: evento.id,
    );
  }

  Future<String?> decidirPagamento(
    PagamentoPorConfirmar pagamento, {
    required bool aprovar,
    String? motivo,
  }) async {
    if (!aprovar && (motivo ?? '').trim().isEmpty) {
      return 'Escreve o motivo para o cliente saber o que fazer.';
    }
    final String? erro = await _executar(
      () => _repositorio.decidirPagamento(
        encomendaId: pagamento.encomendaId,
        aprovar: aprovar,
        motivo: motivo?.trim(),
      ),
    );
    ref
      ..invalidate(pagamentosPorConfirmarProvider)
      ..invalidate(relatorioEventoProvider);
    return erro;
  }

  Future<String?> guardarDefinicoes({
    required String mpesaNumero,
    required String mpesaTitular,
    required String emolaNumero,
    required String emolaTitular,
  }) async {
    String? numero(String texto) {
      final String digitos = Validadores.apenasDigitos(texto);
      return digitos.isEmpty ? null : digitos;
    }

    for (final String texto in <String>[mpesaNumero, emolaNumero]) {
      if (texto.trim().isNotEmpty) {
        final String? invalido = Validadores.validarTelefone(texto);
        if (invalido != null) {
          return invalido;
        }
      }
    }
    final String? erro = await _executar(
      () => _repositorio.guardarDefinicoes(
        DefinicoesPagamento(
          mpesaNumero: numero(mpesaNumero),
          mpesaTitular: mpesaTitular.trim().isEmpty
              ? null
              : mpesaTitular.trim(),
          emolaNumero: numero(emolaNumero),
          emolaTitular: emolaTitular.trim().isEmpty
              ? null
              : emolaTitular.trim(),
        ),
      ),
    );
    ref
      ..invalidate(definicoesPagamentoGestaoProvider)
      ..invalidate(definicoesPagamentoProvider);
    return erro;
  }

  /// Devolve o id do lote, ou lança [ExcecaoEventos].
  Future<String> gerarLote({
    required String eventoId,
    required TipoBilhete tipo,
    required int quantidade,
  }) async {
    if (quantidade < 1 || quantidade > 1000) {
      throw const ExcecaoEventos('Escolhe entre 1 e 1000 bilhetes.');
    }
    final String lote = await _repositorio.gerarLote(
      tipoBilheteId: tipo.id,
      quantidade: quantidade,
    );
    await _executar(() async {}, eventoId: eventoId);
    return lote;
  }

  Future<String?> registarPagamentoOrganizador({
    required String eventoId,
    required String valor,
    String? nota,
  }) {
    final double? numero = RegrasEvento.lerValor(valor);
    if (numero == null || numero <= 0) {
      return Future<String?>.value('Escreve um valor maior do que zero.');
    }
    return _executar(
      () => _repositorio.registarPagamentoOrganizador(
        eventoId: eventoId,
        valor: numero,
        nota: (nota ?? '').trim().isEmpty ? null : nota!.trim(),
      ),
      eventoId: eventoId,
    );
  }

  Future<String?> nomearPorteiro(String eventoId, String email) {
    final String? invalido = Validadores.validarEmail(email);
    if (invalido != null) {
      return Future<String?>.value(invalido);
    }
    return _executar(
      () => _repositorio.nomearPorteiro(
        eventoId: eventoId,
        email: email.trim().toLowerCase(),
      ),
      eventoId: eventoId,
    );
  }

  Future<String?> retirarPorteiro(String eventoId, Porteiro porteiro) =>
      _executar(
        () => _repositorio.retirarPorteiro(
          eventoId: eventoId,
          porteiroId: porteiro.id,
        ),
        eventoId: eventoId,
      );
}

final AutoDisposeNotifierProvider<ControladorGestaoEventos, void>
controladorGestaoEventosProvider =
    AutoDisposeNotifierProvider<ControladorGestaoEventos, void>(
      ControladorGestaoEventos.new,
    );
