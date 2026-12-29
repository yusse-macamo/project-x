import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';

class EcraCriarConta extends ConsumerStatefulWidget {
  const EcraCriarConta({super.key});

  @override
  ConsumerState<EcraCriarConta> createState() => _EcraCriarContaState();
}

class _EcraCriarContaState extends ConsumerState<EcraCriarConta> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  final TextEditingController _nome = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _senha = TextEditingController();
  Cidade? _cidade;
  bool _senhaVisivel = false;
  bool _cidadeEmFalta = false;

  @override
  void dispose() {
    _nome.dispose();
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  ControladorAutenticacao get _controlador =>
      ref.read(controladorAutenticacaoProvider.notifier);

  void _criarConta() {
    FocusScope.of(context).unfocus();
    final bool camposValidos = _formulario.currentState?.validate() ?? false;
    final Cidade? cidade = _cidade;
    setState(() => _cidadeEmFalta = cidade == null);
    if (!camposValidos || cidade == null) {
      return;
    }
    _controlador.criarConta(
      nome: _nome.text,
      email: _email.text,
      senha: _senha.text,
      cidade: cidade,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<EstadoAutenticacao>(controladorAutenticacaoProvider, (
      EstadoAutenticacao? anterior,
      EstadoAutenticacao atual,
    ) {
      if (atual.erro != null && atual.erro != anterior?.erro) {
        mostrarAviso(context, atual.erro!);
      }
    });

    final bool aProcessar = ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao estado) => estado.aProcessar,
      ),
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool saiu, Object? _) {
        if (!saiu && !aProcessar) {
          _controlador.voltarAsBoasVindas();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Voltar',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: aProcessar ? null : _controlador.voltarAsBoasVindas,
          ),
        ),
        body: SafeArea(
          top: false,
          child: AutofillGroup(
            child: Form(
              key: _formulario,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                children: <Widget>[
                  Text('Criar conta', style: textos.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Uma só conta para todos os serviços.',
                    style: textos.bodyLarge?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _CartaoSobreNos(),
                  const SizedBox(height: 32),
                  CampoTexto(
                    rotulo: 'Nome completo',
                    controlador: _nome,
                    dica: 'Ex.: Ana Macuácua',
                    validador: Validadores.validarNome,
                    teclado: TextInputType.name,
                    dicasPreenchimento: const <String>[AutofillHints.name],
                  ),
                  const SizedBox(height: 12),
                  CampoTexto(
                    rotulo: 'Email',
                    controlador: _email,
                    dica: 'nome@exemplo.com',
                    validador: Validadores.validarEmail,
                    teclado: TextInputType.emailAddress,
                    dicasPreenchimento: const <String>[AutofillHints.email],
                  ),
                  const SizedBox(height: 12),
                  CampoTexto(
                    rotulo: 'Senha',
                    controlador: _senha,
                    dica:
                        'Pelo menos ${Validadores.tamanhoMinimoSenha} '
                        'caracteres',
                    validador: Validadores.validarSenha,
                    ocultar: !_senhaVisivel,
                    dicasPreenchimento: const <String>[
                      AutofillHints.newPassword,
                    ],
                    sufixo: IconButton(
                      tooltip: _senhaVisivel ? 'Esconder senha' : 'Ver senha',
                      icon: Icon(
                        _senhaVisivel
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                      onPressed: () =>
                          setState(() => _senhaVisivel = !_senhaVisivel),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'És de Vilankulos ou de Maputo?',
                    style: textos.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Mostramos os serviços da tua cidade. Podes mudar depois.',
                    style: textos.bodyMedium?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _OpcaoCidade(
                    cidade: Cidade.vilankulos,
                    icone: Icons.beach_access_rounded,
                    descricao: 'Sede da All with us · todos os serviços',
                    selecionada: _cidade == Cidade.vilankulos,
                    aoTocar: () => setState(() {
                      _cidade = Cidade.vilankulos;
                      _cidadeEmFalta = false;
                    }),
                  ),
                  const SizedBox(height: 8),
                  _OpcaoCidade(
                    cidade: Cidade.maputo,
                    icone: Icons.location_city_rounded,
                    descricao: 'Para já, xitique',
                    selecionada: _cidade == Cidade.maputo,
                    aoTocar: () => setState(() {
                      _cidade = Cidade.maputo;
                      _cidadeEmFalta = false;
                    }),
                  ),
                  if (_cidadeEmFalta) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      'Escolhe a tua cidade para continuar.',
                      style: textos.bodySmall?.copyWith(color: cores.error),
                    ),
                  ],
                  const SizedBox(height: 32),
                  BotaoPrincipal(
                    texto: 'Criar conta',
                    aoPremir: _criarConta,
                    aCarregar: aProcessar,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Ao criar conta, aceitas os Termos e a Política de '
                    'Privacidade.',
                    textAlign: TextAlign.center,
                    style: textos.bodySmall?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text('Já tens conta?', style: textos.bodyMedium),
                      TextButton(
                        onPressed: aProcessar
                            ? null
                            : _controlador.irParaEntrar,
                        child: const Text('Entrar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sempre marinho, nos dois temas, como a marca.
class _CartaoSobreNos extends StatelessWidget {
  const _CartaoSobreNos();

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CoresApp.marinho,
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(color: CoresApp.destaque.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const EmblemaAllWithUs(tamanho: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Sobre nós',
                  style: textos.titleMedium?.copyWith(
                    color: CoresApp.destaque,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'A All with us é uma plataforma moçambicana de turismo. '
                  'Numa só app encontras alojamento, transporte, entrega de '
                  'comida, profissionais qualificados, diversão e muito '
                  'mais. A nossa sede é em Vilankulos.',
                  style: textos.bodyMedium?.copyWith(
                    color: CoresApp.branco.withValues(alpha: 0.9),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpcaoCidade extends StatelessWidget {
  const _OpcaoCidade({
    required this.cidade,
    required this.icone,
    required this.descricao,
    required this.selecionada,
    required this.aoTocar,
  });

  final Cidade cidade;
  final IconData icone;
  final String descricao;
  final bool selecionada;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;
    return Semantics(
      selected: selecionada,
      button: true,
      child: Material(
        color: selecionada
            ? cores.primaryContainer
            : cores.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
          side: BorderSide(
            color: selecionada ? cores.primary : cores.outline,
            width: selecionada ? 2 : 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: CoresApp.marinho,
                    borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
                  ),
                  child: Icon(icone, color: CoresApp.destaque),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        cidade.nome,
                        style: textos.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        descricao,
                        style: textos.bodySmall?.copyWith(
                          color: cores.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selecionada
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selecionada ? cores.primary : cores.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
