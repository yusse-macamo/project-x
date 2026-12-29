import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';

/// Aberto pelo link do email "senha nova" (fase `novaSenha`).
class EcraNovaSenha extends ConsumerStatefulWidget {
  const EcraNovaSenha({super.key});

  @override
  ConsumerState<EcraNovaSenha> createState() => _EcraNovaSenhaState();
}

class _EcraNovaSenhaState extends ConsumerState<EcraNovaSenha> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  final TextEditingController _senha = TextEditingController();
  final TextEditingController _confirmacao = TextEditingController();
  bool _senhaVisivel = false;

  ControladorAutenticacao get _controlador =>
      ref.read(controladorAutenticacaoProvider.notifier);

  @override
  void dispose() {
    _senha.dispose();
    _confirmacao.dispose();
    super.dispose();
  }

  void _guardar() {
    FocusScope.of(context).unfocus();
    if (_formulario.currentState?.validate() ?? false) {
      _controlador.definirNovaSenha(_senha.text);
    }
  }

  String? _validarConfirmacao(String? valor) {
    if (valor == null || valor.isEmpty) {
      return 'Escreve a senha outra vez.';
    }
    if (valor != _senha.text) {
      return 'As senhas não são iguais. Confirma e tenta de novo.';
    }
    return null;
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

    final Widget botaoVer = IconButton(
      tooltip: _senhaVisivel ? 'Esconder senha' : 'Ver senha',
      icon: Icon(
        _senhaVisivel ? Icons.visibility_off_rounded : Icons.visibility_rounded,
      ),
      onPressed: () => setState(() => _senhaVisivel = !_senhaVisivel),
    );

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: AutofillGroup(
            child: Form(
              key: _formulario,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                children: <Widget>[
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: EmblemaAllWithUs(tamanho: 56),
                  ),
                  const SizedBox(height: 24),
                  Text('Senha nova', style: textos.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Escolhe a senha com que vais entrar a partir de agora.',
                    style: textos.bodyLarge?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 32),
                  CampoTexto(
                    rotulo: 'Senha nova',
                    controlador: _senha,
                    dica:
                        'Pelo menos ${Validadores.tamanhoMinimoSenha} '
                        'caracteres',
                    validador: Validadores.validarSenha,
                    ocultar: !_senhaVisivel,
                    autoFoco: true,
                    dicasPreenchimento: const <String>[
                      AutofillHints.newPassword,
                    ],
                    sufixo: botaoVer,
                  ),
                  const SizedBox(height: 12),
                  CampoTexto(
                    rotulo: 'Confirmar senha',
                    controlador: _confirmacao,
                    validador: _validarConfirmacao,
                    ocultar: !_senhaVisivel,
                    dicasPreenchimento: const <String>[
                      AutofillHints.newPassword,
                    ],
                  ),
                  const SizedBox(height: 32),
                  BotaoPrincipal(
                    texto: 'Guardar senha',
                    aoPremir: _guardar,
                    aCarregar: aProcessar,
                  ),
                  const SizedBox(height: 12),
                  BotaoSecundario(
                    texto: 'Cancelar',
                    aoPremir: aProcessar
                        ? null
                        : _controlador.cancelarNovaSenha,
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
