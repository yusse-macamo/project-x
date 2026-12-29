import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/administracao/apresentacao/ecras/ecra_admin_administradores.dart';
import 'package:project_x/funcionalidades/administracao/apresentacao/ecras/ecra_admin_motoristas.dart';
import 'package:project_x/funcionalidades/administracao/apresentacao/ecras/ecra_admin_servicos.dart';
import 'package:project_x/funcionalidades/administracao/apresentacao/ecras/ecra_administracao.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_completar_perfil.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_escolher_tipo.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_boas_vindas.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_criar_conta.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_entrar.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_nova_senha.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/ecras/ecra_splash.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';
import 'package:project_x/funcionalidades/cadastro_motoqueiro/apresentacao/controladores/controlador_cadastro.dart';
import 'package:project_x/funcionalidades/cadastro_motoqueiro/apresentacao/ecras/ecra_aguarda_aprovacao.dart';
import 'package:project_x/funcionalidades/cadastro_motoqueiro/apresentacao/ecras/ecra_cadastro_a_carregar.dart';
import 'package:project_x/funcionalidades/cadastro_motoqueiro/apresentacao/ecras/ecra_cadastro_motorista.dart';
import 'package:project_x/funcionalidades/cadastro_motoqueiro/apresentacao/ecras/ecra_painel_motoqueiro.dart';
import 'package:project_x/funcionalidades/capulana/apresentacao/ecras/ecra_escolher_capulana.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/controladores/controlador_corrida.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/controladores/controlador_pedidos_motoqueiro.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_a_procurar_motorista.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_avaliar_corrida.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_corrida_motoqueiro.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_em_viagem.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_motoqueiro_a_caminho.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_pedido_motoqueiro.dart';
import 'package:project_x/funcionalidades/corrida/apresentacao/ecras/ecra_sinal.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_bilhete.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_compra.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_detalhe_evento.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_meus_bilhetes.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_portaria.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/ecra_validar_bilhetes.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_admin_evento.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_admin_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_admin_pagamentos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_bilhetes_papel.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_editar_evento.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_imprimir_lote.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_porteiros.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/ecras/gestao/ecra_relatorio_evento.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_ajustar_ponto.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/controladores/controlador_inicio.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_creditos_imagens.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_inicio.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_mapa_inicio.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_paragens.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_perfil.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_permissao_localizacao.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_pesquisa_destino.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/ecras/ecra_viagens.dart';
import 'package:project_x/funcionalidades/inicio/dominio/servico.dart';
import 'package:project_x/funcionalidades/inicio/dominio/tipo_veiculo.dart';
import 'package:project_x/funcionalidades/localizacao/apresentacao/controladores/controlador_mapa.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/estado_permissao_localizacao.dart';
import 'package:project_x/funcionalidades/paragens/apresentacao/ecras/ecra_gravar_paragem.dart';

abstract final class Rotas {
  static const String splash = '/';
  static const String boasVindas = '/boas-vindas';
  static const String criarConta = '/criar-conta';
  static const String login = '/entrar';
  static const String novaSenha = '/nova-senha';
  static const String completarPerfil = '/perfil';
  static const String escolherTipo = '/tipo';
  static const String inicio = '/inicio';
  static const String taxi = '/taxi';
  static const String permissaoLocalizacao = '/permissao-localizacao';
  static const String pesquisaDestino = '/pesquisa-destino';
  static const String ajustarPonto = '/ajustar-ponto';
  static const String cadastroACarregar = '/cadastro';
  static const String cadastroMota = '/cadastro/mota';
  static const String cadastroTxopela = '/cadastro/txopela';
  static const String cadastroTaxi = '/cadastro/taxi';
  static const String cadastroAprovacao = '/cadastro/aprovacao';
  static const String motoqueiro = '/motoqueiro';
  static const String pedidoMotoqueiro = '/motoqueiro/pedido';
  static const String corridaMotoqueiro = '/motoqueiro/corrida';
  static const String aProcurarMotorista = '/corrida/a-procurar';
  static const String motoqueiroACaminho = '/corrida/a-caminho';
  static const String emViagem = '/corrida/em-viagem';
  static const String avaliarCorrida = '/corrida/avaliar';
  static const String sinal = '/corrida/sinal';
  static const String capulana = '/capulana';
  static const String gravarParagem = '/paragem/gravar';
  static const String perfilPassageiro = '/conta/perfil';
  static const String viagens = '/conta/viagens';
  static const String paragens = '/conta/paragens';
  static const String creditosImagens = '/conta/creditos-imagens';
  static const String administracao = '/admin';
  static const String adminServicos = '/admin/servicos';
  static const String adminMotoristas = '/admin/motoristas';
  static const String adminAdministradores = '/admin/administradores';
  static const String eventos = '/eventos';
  static const String meusBilhetes = '/bilhetes';
  static const String portaria = '/portaria';
  static const String adminEventos = '/admin/eventos';
  static const String adminEventoNovo = '/admin/eventos/novo';
  static const String adminPagamentos = '/admin/pagamentos';

  static String detalheEvento(String id) => '$eventos/$id';
  static String compra(String id) => '/compras/$id';
  static String bilhete(String id) => '$meusBilhetes/$id';
  static String validarEvento(String id) => '$portaria/$id';
  static String adminEvento(String id) => '$adminEventos/$id';
  static String adminEventoEditar(String id) => '$adminEventos/$id/editar';
  static String adminEventoRelatorio(String id) =>
      '$adminEventos/$id/relatorio';
  static String adminEventoPapel(String id) => '$adminEventos/$id/papel';
  static String adminEventoLote(String id, String lote) =>
      '$adminEventos/$id/papel/$lote';
  static String adminEventoPorteiros(String id) =>
      '$adminEventos/$id/porteiros';

  static const Set<String> rotasEmpilhadas = <String>{
    pesquisaDestino,
    ajustarPonto,
    sinal,
    capulana,
    gravarParagem,
    perfilPassageiro,
    viagens,
    paragens,
    creditosImagens,
    administracao,
    adminServicos,
    adminMotoristas,
    adminAdministradores,
    meusBilhetes,
    portaria,
    adminEventos,
    adminPagamentos,
  };

  /// Rotas com parâmetros (um evento, um bilhete…) empilhadas por cima.
  static const List<String> _prefixosEmpilhados = <String>[
    '$eventos/',
    '/compras/',
    '$meusBilhetes/',
    '$portaria/',
    '$adminEventos/',
  ];

  static bool ehEmpilhada(String local) =>
      rotasEmpilhadas.contains(local) ||
      _prefixosEmpilhados.any(local.startsWith);
}

class _NotificadorNavegacao extends ChangeNotifier {
  _NotificadorNavegacao(Ref ref) {
    _faseAutenticacao = ref.read(controladorAutenticacaoProvider).fase;
    _tipoUtilizador = ref
        .read(controladorAutenticacaoProvider)
        .utilizador
        ?.tipo;
    _faseCadastro = ref.read(controladorCadastroProvider).fase;
    final EstadoMapa estadoMapaInicial = ref.read(controladorMapaProvider);
    _permissaoLocalizacao = estadoMapaInicial.permissao;
    _podeContinuarSemPosicao = estadoMapaInicial.podeContinuarSemPosicao;
    _temDestino = estadoMapaInicial.destino != null;
    _faseCorrida = ref.read(controladorCorridaProvider).fase;
    _faseMotoqueiro = ref.read(controladorPedidosMotoqueiroProvider).fase;
    _servicoAberto = ref.read(controladorInicioProvider).servicoAberto;
    ref.listen<EstadoInicio>(controladorInicioProvider, (
      EstadoInicio? anterior,
      EstadoInicio atual,
    ) {
      if (atual.servicoAberto != _servicoAberto) {
        _servicoAberto = atual.servicoAberto;
        notifyListeners();
      }
    });
    ref.listen<EstadoCorrida>(controladorCorridaProvider, (
      EstadoCorrida? anterior,
      EstadoCorrida atual,
    ) {
      if (atual.fase != _faseCorrida) {
        _faseCorrida = atual.fase;
        notifyListeners();
      }
    });
    ref.listen<EstadoPedidosMotoqueiro>(controladorPedidosMotoqueiroProvider, (
      EstadoPedidosMotoqueiro? anterior,
      EstadoPedidosMotoqueiro atual,
    ) {
      if (atual.fase != _faseMotoqueiro) {
        _faseMotoqueiro = atual.fase;
        notifyListeners();
      }
    });
    ref.listen<EstadoAutenticacao>(controladorAutenticacaoProvider, (
      EstadoAutenticacao? anterior,
      EstadoAutenticacao atual,
    ) {
      if (atual.fase != _faseAutenticacao ||
          atual.utilizador?.tipo != _tipoUtilizador) {
        _faseAutenticacao = atual.fase;
        _tipoUtilizador = atual.utilizador?.tipo;
        notifyListeners();
      }
    });
    ref.listen<EstadoCadastro>(controladorCadastroProvider, (
      EstadoCadastro? anterior,
      EstadoCadastro atual,
    ) {
      if (atual.fase != _faseCadastro ||
          atual.aprovacaoConfirmada != _aprovacaoConfirmada ||
          atual.tipoVeiculoAtual != _tipoVeiculoCadastro) {
        _faseCadastro = atual.fase;
        _aprovacaoConfirmada = atual.aprovacaoConfirmada;
        _tipoVeiculoCadastro = atual.tipoVeiculoAtual;
        notifyListeners();
      }
    });
    ref.listen<EstadoMapa>(controladorMapaProvider, (
      EstadoMapa? anterior,
      EstadoMapa atual,
    ) {
      final bool temDestino = atual.destino != null;
      if (atual.permissao != _permissaoLocalizacao ||
          atual.podeContinuarSemPosicao != _podeContinuarSemPosicao ||
          temDestino != _temDestino) {
        _permissaoLocalizacao = atual.permissao;
        _podeContinuarSemPosicao = atual.podeContinuarSemPosicao;
        _temDestino = temDestino;
        notifyListeners();
      }
    });
  }

  late FaseAutenticacao _faseAutenticacao;
  TipoUtilizador? _tipoUtilizador;
  late FaseCadastro _faseCadastro;
  bool _aprovacaoConfirmada = false;
  TipoVeiculo? _tipoVeiculoCadastro;
  late EstadoPermissaoLocalizacao _permissaoLocalizacao;
  bool _podeContinuarSemPosicao = false;
  bool _temDestino = false;
  late FaseCorrida _faseCorrida;
  late FaseMotoqueiro _faseMotoqueiro;
  Servico? _servicoAberto;
}

final Provider<GoRouter> roteadorProvider = Provider<GoRouter>((Ref ref) {
  final _NotificadorNavegacao notificador = _NotificadorNavegacao(ref);
  ref.onDispose(notificador.dispose);

  String destinoParaMotoqueiro() {
    final EstadoCadastro estadoCadastro = ref.read(controladorCadastroProvider);
    final String? formulario = switch (estadoCadastro.tipoVeiculoAtual) {
      TipoVeiculo.mota => Rotas.cadastroMota,
      TipoVeiculo.txopela => Rotas.cadastroTxopela,
      TipoVeiculo.carro => Rotas.cadastroTaxi,
      TipoVeiculo.camioneta || null => null,
    };
    return switch (estadoCadastro.fase) {
      FaseCadastro.inicial => formulario ?? Rotas.cadastroACarregar,
      // Sem cadastro guardado e sem tipo escolhido: volta à escolha.
      FaseCadastro.formulario => formulario ?? Rotas.escolherTipo,
      FaseCadastro.pendente => Rotas.cadastroAprovacao,
      FaseCadastro.rejeitado => Rotas.cadastroAprovacao,
      FaseCadastro.aprovado =>
        estadoCadastro.aprovacaoConfirmada
            ? switch (ref.read(controladorPedidosMotoqueiroProvider).fase) {
                FaseMotoqueiro.livre => Rotas.motoqueiro,
                FaseMotoqueiro.pedidoRecebido => Rotas.pedidoMotoqueiro,
                FaseMotoqueiro.aCaminhoDaRecolha ||
                FaseMotoqueiro.emViagem => Rotas.corridaMotoqueiro,
              }
            : Rotas.cadastroAprovacao,
    };
  }

  String destinoParaPassageiro() {
    final FaseCorrida faseCorrida = ref.read(controladorCorridaProvider).fase;
    final Servico? aberto = ref.read(controladorInicioProvider).servicoAberto;
    // Uma corrida a meio (por exemplo, retomada ao reabrir a app) passa à
    // frente da grelha de serviços.
    if (aberto != Servico.taxi && faseCorrida == FaseCorrida.semCorrida) {
      return aberto == Servico.eventos ? Rotas.eventos : Rotas.inicio;
    }
    // O táxi abre logo o mapa de Vilankulos; o próprio mapa pede a
    // localização, sem ecrã de permissão pelo meio.
    return switch (faseCorrida) {
      FaseCorrida.aProcurar => Rotas.aProcurarMotorista,
      FaseCorrida.motoqueiroACaminho => Rotas.motoqueiroACaminho,
      FaseCorrida.emViagem => Rotas.emViagem,
      FaseCorrida.avaliacao => Rotas.avaliarCorrida,
      FaseCorrida.semCorrida => Rotas.taxi,
    };
  }

  String destinoAutenticado(Utilizador? utilizador) {
    if (utilizador?.tipo != TipoUtilizador.motoqueiro) {
      return destinoParaPassageiro();
    }
    return destinoParaMotoqueiro();
  }

  String? redirect(BuildContext context, GoRouterState state) {
    final EstadoAutenticacao estadoAuth = ref.read(
      controladorAutenticacaoProvider,
    );
    final String local = state.matchedLocation;
    final bool soAdministradores =
        (local.startsWith(Rotas.administracao) &&
            !(estadoAuth.utilizador?.ehAdministrador ?? false)) ||
        (local == Rotas.adminAdministradores &&
            !(estadoAuth.utilizador?.ehMaster ?? false));
    if (estadoAuth.fase == FaseAutenticacao.autenticado &&
        Rotas.ehEmpilhada(local) &&
        !soAdministradores) {
      return null;
    }
    final String destino = switch (estadoAuth.fase) {
      FaseAutenticacao.inicial => Rotas.splash,
      FaseAutenticacao.semSessao => Rotas.boasVindas,
      FaseAutenticacao.criarConta => Rotas.criarConta,
      FaseAutenticacao.entrar => Rotas.login,
      FaseAutenticacao.escolherTipo => Rotas.escolherTipo,
      FaseAutenticacao.perfilIncompleto => Rotas.completarPerfil,
      FaseAutenticacao.novaSenha => Rotas.novaSenha,
      FaseAutenticacao.autenticado => destinoAutenticado(estadoAuth.utilizador),
    };
    return state.matchedLocation == destino ? null : destino;
  }

  return GoRouter(
    initialLocation: Rotas.splash,
    refreshListenable: notificador,
    redirect: redirect,
    routes: <RouteBase>[
      GoRoute(
        path: Rotas.splash,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraSplash(),
      ),
      GoRoute(
        path: Rotas.boasVindas,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraBoasVindas(),
      ),
      GoRoute(
        path: Rotas.criarConta,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCriarConta(),
      ),
      GoRoute(
        path: Rotas.login,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraEntrar(),
      ),
      GoRoute(
        path: Rotas.novaSenha,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraNovaSenha(),
      ),
      GoRoute(
        path: Rotas.escolherTipo,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraEscolherTipo(),
      ),
      GoRoute(
        path: Rotas.completarPerfil,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCompletarPerfil(),
      ),
      GoRoute(
        path: Rotas.inicio,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraInicio(),
      ),
      GoRoute(
        path: Rotas.taxi,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraMapaInicio(),
      ),
      GoRoute(
        path: Rotas.permissaoLocalizacao,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraPermissaoLocalizacao(),
      ),
      GoRoute(
        path: Rotas.pesquisaDestino,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraPesquisaDestino(),
      ),
      GoRoute(
        path: Rotas.ajustarPonto,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAjustarPonto(),
      ),
      GoRoute(
        path: Rotas.cadastroACarregar,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCadastroACarregar(),
      ),
      GoRoute(
        path: Rotas.cadastroMota,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCadastroMotorista(tipo: TipoVeiculo.mota),
      ),
      GoRoute(
        path: Rotas.cadastroTxopela,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCadastroMotorista(tipo: TipoVeiculo.txopela),
      ),
      GoRoute(
        path: Rotas.cadastroTaxi,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCadastroMotorista(tipo: TipoVeiculo.carro),
      ),
      GoRoute(
        path: Rotas.cadastroAprovacao,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAguardaAprovacao(),
      ),
      GoRoute(
        path: Rotas.motoqueiro,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraPainelMotoqueiro(),
      ),
      GoRoute(
        path: Rotas.pedidoMotoqueiro,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraPedidoMotoqueiro(),
      ),
      GoRoute(
        path: Rotas.corridaMotoqueiro,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCorridaMotoqueiro(),
      ),
      GoRoute(
        path: Rotas.aProcurarMotorista,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAProcurarMotorista(),
      ),
      GoRoute(
        path: Rotas.motoqueiroACaminho,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraMotoqueiroACaminho(),
      ),
      GoRoute(
        path: Rotas.emViagem,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraEmViagem(),
      ),
      GoRoute(
        path: Rotas.avaliarCorrida,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAvaliarCorrida(),
      ),
      GoRoute(
        path: Rotas.sinal,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraSinal(),
      ),
      GoRoute(
        path: Rotas.capulana,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraEscolherCapulana(),
      ),
      GoRoute(
        path: Rotas.gravarParagem,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraGravarParagem(),
      ),
      GoRoute(
        path: Rotas.perfilPassageiro,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraPerfil(),
      ),
      GoRoute(
        path: Rotas.viagens,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraViagens(),
      ),
      GoRoute(
        path: Rotas.paragens,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraParagens(),
      ),
      GoRoute(
        path: Rotas.administracao,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAdministracao(),
      ),
      GoRoute(
        path: Rotas.adminServicos,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAdminServicos(),
      ),
      GoRoute(
        path: Rotas.adminMotoristas,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAdminMotoristas(),
      ),
      GoRoute(
        path: Rotas.adminAdministradores,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAdminAdministradores(),
      ),
      GoRoute(
        path: Rotas.eventos,
        builder: (BuildContext context, GoRouterState state) => EcraEventos(
          cidade: ref.read(controladorInicioProvider).cidade,
          aoVoltar: ref.read(controladorInicioProvider.notifier).fecharServico,
        ),
      ),
      GoRoute(
        path: '${Rotas.eventos}/:id',
        builder: (BuildContext context, GoRouterState state) =>
            EcraDetalheEvento(
              eventoId: state.pathParameters['id']!,
              nomeComprador: ref
                  .read(controladorAutenticacaoProvider)
                  .utilizador
                  ?.nome,
            ),
      ),
      GoRoute(
        path: '/compras/:id',
        builder: (BuildContext context, GoRouterState state) =>
            EcraCompra(encomendaId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Rotas.meusBilhetes,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraMeusBilhetes(),
      ),
      GoRoute(
        path: '${Rotas.meusBilhetes}/:id',
        builder: (BuildContext context, GoRouterState state) =>
            EcraBilhete(bilheteId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Rotas.portaria,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraPortaria(),
      ),
      GoRoute(
        path: '${Rotas.portaria}/:id',
        builder: (BuildContext context, GoRouterState state) =>
            EcraValidarBilhetes(
              eventoId: state.pathParameters['id']!,
              titulo: state.extra is String ? state.extra! as String : null,
            ),
      ),
      GoRoute(
        path: Rotas.adminPagamentos,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAdminPagamentos(),
      ),
      GoRoute(
        path: Rotas.adminEventos,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraAdminEventos(),
      ),
      GoRoute(
        path: Rotas.adminEventoNovo,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraEditarEvento(),
      ),
      GoRoute(
        path: '${Rotas.adminEventos}/:id',
        builder: (BuildContext context, GoRouterState state) =>
            EcraAdminEvento(eventoId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${Rotas.adminEventos}/:id/editar',
        builder: (BuildContext context, GoRouterState state) =>
            EcraEditarEvento(eventoId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '${Rotas.adminEventos}/:id/relatorio',
        builder: (BuildContext context, GoRouterState state) =>
            EcraRelatorioEvento(eventoId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${Rotas.adminEventos}/:id/papel',
        builder: (BuildContext context, GoRouterState state) =>
            EcraBilhetesPapel(eventoId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '${Rotas.adminEventos}/:id/papel/:lote',
        builder: (BuildContext context, GoRouterState state) =>
            EcraImprimirLote(
              eventoId: state.pathParameters['id']!,
              loteId: state.pathParameters['lote']!,
            ),
      ),
      GoRoute(
        path: '${Rotas.adminEventos}/:id/porteiros',
        builder: (BuildContext context, GoRouterState state) =>
            EcraPorteiros(eventoId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Rotas.creditosImagens,
        builder: (BuildContext context, GoRouterState state) =>
            const EcraCreditosImagens(),
      ),
    ],
  );
});
