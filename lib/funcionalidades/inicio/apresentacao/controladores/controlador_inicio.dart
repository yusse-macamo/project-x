import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/inicio/dominio/servico.dart';

class EstadoInicio {
  const EstadoInicio({
    required this.cidade,
    this.pesquisa = '',
    this.servicoAberto,
  });

  final Cidade cidade;
  final String pesquisa;

  /// Serviço com ecrãs próprios aberto agora. O `redirect` leva para as rotas
  /// dele; `null` é a grelha de serviços.
  final Servico? servicoAberto;

  EstadoInicio copiarCom({
    Cidade? cidade,
    String? pesquisa,
    Servico? servicoAberto,
    bool fecharServico = false,
  }) {
    return EstadoInicio(
      cidade: cidade ?? this.cidade,
      pesquisa: pesquisa ?? this.pesquisa,
      servicoAberto: fecharServico
          ? null
          : (servicoAberto ?? this.servicoAberto),
    );
  }
}

class ControladorInicio extends Notifier<EstadoInicio> {
  @override
  EstadoInicio build() {
    // Cada sessão começa na grelha, com a cidade escolhida no registo.
    final Cidade? cidade = ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao estado) => estado.utilizador?.cidade,
      ),
    );
    ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao estado) => estado.utilizador?.id,
      ),
    );
    return EstadoInicio(cidade: cidade ?? Cidade.vilankulos);
  }

  void mudarCidade(Cidade cidade) {
    state = EstadoInicio(cidade: cidade);
  }

  void pesquisar(String termo) {
    state = state.copiarCom(pesquisa: termo);
  }

  /// Devolve `false` quando o serviço ainda não abre nesta cidade, para o
  /// ecrã mostrar o aviso "Em breve".
  bool abrirServico(ServicoNaCidade entrada) {
    if (!entrada.abre || entrada.cidade != state.cidade) {
      return false;
    }
    state = state.copiarCom(servicoAberto: entrada.servico);
    return true;
  }

  void fecharServico() {
    state = state.copiarCom(fecharServico: true);
  }
}

final NotifierProvider<ControladorInicio, EstadoInicio>
controladorInicioProvider = NotifierProvider<ControladorInicio, EstadoInicio>(
  ControladorInicio.new,
);
