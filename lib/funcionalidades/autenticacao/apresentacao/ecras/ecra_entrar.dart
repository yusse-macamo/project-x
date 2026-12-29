import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dados/repositorio_autenticacao.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';

class EcraEntrar extends ConsumerStatefulWidget {
  const EcraEntrar({super.key});

  @override
  ConsumerState<EcraEntrar> createState() => _EcraEntrarState();
}

class _EcraEntrarState extends ConsumerState<EcraEntrar> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: ref.read(controladorAutenticacaoProvider).emailPorConfirmar,
  );
  final TextEditingController _senha = TextEditingController();
  bool _senhaVisivel = false;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  ControladorAutenticacao get _controlador =>
      ref.read(controladorAutenticacaoProvider.notifier);

  void _entrar() {
    FocusScope.of(context).unfocus();
    if (!(_formulario.currentState?.validate() ?? false)) {
      return;
    }
    _controlador.entrar(email: _email.text, senha: _senha.text);
  }

  void _preencherContaDeTeste(ContaDeTeste conta) {
    setState(() {
      _email.text = conta.email;
      _senha.text = conta.senha;
    });
  }

  Future<void> _esqueciSenha() async {
    final String? email = await showDialog<String>(
      context: context,
      builder: (BuildContext context) =>
          _DialogoNovaSenha(emailInicial: _email.text.trim()),
    );
    if (email == null || !mounted) {
      return;
    }
    final bool enviado = await _controlador.pedirNovaSenha(email);
    if (enviado && mounted) {
      mostrarAviso(
        context,
        'Enviámos um email para $email. Abre o link para criares uma '
        'senha nova.',
      );
    }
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

    final EstadoAutenticacao estado = ref.watch(
      controladorAutenticacaoProvider,
    );
    final bool aProcessar = estado.aProcessar;
    final List<ContaDeTeste> contasDeTeste = _controlador.contasDeTeste;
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
                  const _CabecalhoMarca(),
                  const SizedBox(height: 32),
                  Text('Entrar', style: textos.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Entra com o email e a senha da tua conta.',
                    style: textos.bodyLarge?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                  if (estado.emailPorConfirmar != null) ...<Widget>[
                    const SizedBox(height: 24),
                    _AvisoConfirmarEmail(email: estado.emailPorConfirmar!),
                  ],
                  if (contasDeTeste.isNotEmpty) const SizedBox(height: 16),
                  for (final ContaDeTeste conta in contasDeTeste) ...<Widget>[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: aProcessar
                          ? null
                          : () => _preencherContaDeTeste(conta),
                      child: FaixaModoTeste(
                        mensagem:
                            'Modo de teste (${conta.rotulo}): toca para usar '
                            '${conta.email} / ${conta.senha}.',
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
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
                    validador: (String? valor) =>
                        (valor ?? '').isEmpty ? 'Introduz a tua senha.' : null,
                    ocultar: !_senhaVisivel,
                    dicasPreenchimento: const <String>[AutofillHints.password],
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: aProcessar ? null : _esqueciSenha,
                      child: const Text('Esqueceste a senha?'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BotaoPrincipal(
                    texto: 'Entrar',
                    aoPremir: _entrar,
                    aCarregar: aProcessar,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text('Ainda não tens conta?', style: textos.bodyMedium),
                      TextButton(
                        onPressed: aProcessar
                            ? null
                            : _controlador.irParaCriarConta,
                        child: const Text('Criar conta'),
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

/// Faixa marinho com o emblema, como o topo do ecrã de boas-vindas.
class _CabecalhoMarca extends StatelessWidget {
  const _CabecalhoMarca();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: CoresApp.marinho,
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(color: CoresApp.destaque.withValues(alpha: 0.5)),
      ),
      child: const Center(child: MarcaAllWithUs(tamanhoEmblema: 56)),
    );
  }
}

/// A conta foi criada mas falta confirmar o email: explica o que fazer e
/// deixa reenviar o email, no máximo uma vez por minuto (o Supabase recusa
/// pedidos mais seguidos).
class _AvisoConfirmarEmail extends ConsumerStatefulWidget {
  const _AvisoConfirmarEmail({required this.email});

  final String email;

  @override
  ConsumerState<_AvisoConfirmarEmail> createState() =>
      _AvisoConfirmarEmailState();
}

class _AvisoConfirmarEmailState extends ConsumerState<_AvisoConfirmarEmail> {
  static const int _esperaSegundos = 60;

  Timer? _relogio;
  int _faltam = 0;
  bool _aEnviar = false;

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  void _comecarEspera() {
    _relogio?.cancel();
    setState(() => _faltam = _esperaSegundos);
    _relogio = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted || _faltam <= 1) {
        t.cancel();
        if (mounted) {
          setState(() => _faltam = 0);
        }
        return;
      }
      setState(() => _faltam--);
    });
  }

  Future<void> _reenviar() async {
    setState(() => _aEnviar = true);
    final bool enviado = await ref
        .read(controladorAutenticacaoProvider.notifier)
        .reenviarConfirmacao();
    if (!mounted) {
      return;
    }
    setState(() => _aEnviar = false);
    if (enviado) {
      _comecarEspera();
      mostrarAviso(context, 'Email reenviado para ${widget.email}.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;
    final TextStyle? estilo = textos.bodyMedium?.copyWith(
      color: cores.onPrimaryContainer,
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: BoxDecoration(
        color: cores.primaryContainer,
        borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                Icons.mark_email_read_rounded,
                color: cores.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Falta confirmar a conta. Enviámos um email para '
                  '${widget.email}: abre o link e depois entra aqui. Se não '
                  'o vires, procura também em Spam ou Promoções.',
                  style: estilo,
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: cores.onPrimaryContainer,
              ),
              onPressed: _aEnviar || _faltam > 0 ? null : _reenviar,
              child: Text(
                _aEnviar
                    ? 'A enviar…'
                    : _faltam > 0
                    ? 'Reenviar email (${_faltam}s)'
                    : 'Reenviar email',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogoNovaSenha extends StatefulWidget {
  const _DialogoNovaSenha({required this.emailInicial});

  final String emailInicial;

  @override
  State<_DialogoNovaSenha> createState() => _DialogoNovaSenhaState();
}

class _DialogoNovaSenhaState extends State<_DialogoNovaSenha> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(
    text: widget.emailInicial,
  );

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _enviar() {
    if (_formulario.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_email.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Criar senha nova'),
      content: Form(
        key: _formulario,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Enviamos-te um email com um link para criares uma senha nova.',
            ),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Email',
              controlador: _email,
              dica: 'nome@exemplo.com',
              validador: Validadores.validarEmail,
              teclado: TextInputType.emailAddress,
              autoFoco: widget.emailInicial.isEmpty,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _enviar,
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}
