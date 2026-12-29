import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/eventos/dados/dados_eventos_simulados.dart';
import 'package:project_x/funcionalidades/eventos/dados/repositorios_eventos_supabase.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/portaria.dart';
import 'package:project_x/nucleo/configuracao/configuracao_supabase.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

/// O que o cliente faz: ver eventos, comprar, ver os seus bilhetes. Todas
/// as falhas chegam como `ExcecaoEventos`.
abstract interface class RepositorioEventos {
  Future<List<Evento>> eventosPublicados(Cidade cidade);
  Future<Evento> evento(String id);
  Future<DefinicoesPagamento> definicoesPagamento();
  Future<EncomendaBilhetes> comprar({
    required String tipoBilheteId,
    required int quantidade,
    required MetodoPagamento metodo,

    /// Um nome por bilhete, de quem vai ao evento.
    required List<String> nomes,
  });
  Future<EncomendaBilhetes> encomenda(String id);
  Future<EncomendaBilhetes> indicarPagamento({
    required String encomendaId,
    required String telefone,
    String? comprovativo,
  });
  Future<void> cancelarEncomenda(String id);
  Future<List<EncomendaBilhetes>> minhasEncomendas();
  Future<List<Bilhete>> meusBilhetes();
}

/// O que o administrador faz. O servidor recusa quem não é admin.
abstract interface class RepositorioGestaoEventos {
  Future<List<Evento>> todosEventos();

  /// Cria (id vazio) ou atualiza, com os tipos de bilhete. [cartazLocal] é
  /// o caminho de uma imagem nova escolhida no telemóvel/browser.
  Future<Evento> guardarEvento(Evento evento, {String? cartazLocal});
  Future<void> mudarEstado(String eventoId, EstadoEvento estado);

  /// Passa o evento inteiro ao [lote] (1 = 1.º lote): os preços mudam logo.
  Future<void> mudarLote(String eventoId, int lote);
  Future<List<PagamentoPorConfirmar>> pagamentosPorConfirmar();
  Future<void> decidirPagamento({
    required String encomendaId,
    required bool aprovar,
    String? motivo,
  });
  Future<DefinicoesPagamento> definicoesPagamento();
  Future<void> guardarDefinicoes(DefinicoesPagamento definicoes);
  Future<List<LotePapel>> lotes(String eventoId);
  Future<String> gerarLote({
    required String tipoBilheteId,
    required int quantidade,
  });
  Future<List<BilhetePapel>> bilhetesDoLote(String loteId);
  Future<RelatorioEvento> relatorio(String eventoId);
  Future<void> registarPagamentoOrganizador({
    required String eventoId,
    required double valor,
    String? nota,
  });
  Future<List<Porteiro>> porteiros(String eventoId);
  Future<void> nomearPorteiro({
    required String eventoId,
    required String email,
  });
  Future<void> retirarPorteiro({
    required String eventoId,
    required String porteiroId,
  });
}

/// O que se faz à porta.
abstract interface class RepositorioPortaria {
  Future<List<Evento>> eventosParaValidar();

  /// Ler o QR: mostra os bilhetes e os nomes, sem mudar nada.
  Future<Validacao> consultar({
    required String eventoId,
    required String codigo,
  });

  /// O porteiro deixa entrar: fecha a compra inteira de uma vez.
  Future<Validacao> encerrar({
    required String eventoId,
    required String codigo,
  });
  Future<List<BilhetePortaria>> listaSemRede(String eventoId);

  /// Devolve os códigos que, entretanto, já tinham entrado por outra porta.
  Future<List<String>> enviarEntradasSemRede({
    required String eventoId,
    required List<EntradaSemRede> entradas,
  });
}

final Provider<DadosEventosSimulados> dadosEventosSimuladosProvider =
    Provider<DadosEventosSimulados>((Ref ref) => DadosEventosSimulados());

final Provider<RepositorioEventos> repositorioEventosProvider =
    Provider<RepositorioEventos>((Ref ref) {
      if (ConfiguracaoSupabase.configurado) {
        return RepositorioEventosSupabase(
          cliente: ref.watch(clienteSupabaseProvider),
        );
      }
      return RepositorioEventosSimulado(
        ref.watch(dadosEventosSimuladosProvider),
      );
    });

final Provider<RepositorioGestaoEventos> repositorioGestaoEventosProvider =
    Provider<RepositorioGestaoEventos>((Ref ref) {
      if (ConfiguracaoSupabase.configurado) {
        return RepositorioGestaoEventosSupabase(
          cliente: ref.watch(clienteSupabaseProvider),
        );
      }
      return RepositorioGestaoEventosSimulado(
        ref.watch(dadosEventosSimuladosProvider),
      );
    });

final Provider<RepositorioPortaria> repositorioPortariaProvider =
    Provider<RepositorioPortaria>((Ref ref) {
      if (ConfiguracaoSupabase.configurado) {
        return RepositorioPortariaSupabase(
          cliente: ref.watch(clienteSupabaseProvider),
        );
      }
      return RepositorioPortariaSimulado(
        ref.watch(dadosEventosSimuladosProvider),
      );
    });

/// Eventos em que esta conta valida bilhetes. Serve também para o separador
/// Eu decidir se mostra "Validar bilhetes".
final AutoDisposeFutureProvider<List<Evento>> eventosParaValidarProvider =
    FutureProvider.autoDispose<List<Evento>>(
      (Ref ref) => ref.watch(repositorioPortariaProvider).eventosParaValidar(),
    );
