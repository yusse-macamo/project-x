import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/partilhado/widgets/fundo_vilankulos.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';

/// Primeiro ecrã de quem não tem sessão. É sempre marinho, nos dois temas,
/// como a identidade da marca.
class EcraBoasVindas extends ConsumerWidget {
  const EcraBoasVindas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ControladorAutenticacao controlador = ref.read(
      controladorAutenticacaoProvider.notifier,
    );
    final double alturaEcra = MediaQuery.sizeOf(context).height;

    return Theme(
      data: TemaApp.escuro,
      child: Builder(
        builder: (BuildContext context) {
          final TextTheme textos = Theme.of(context).textTheme;
          return Scaffold(
            backgroundColor: CoresApp.marinho,
            body: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const CustomPaint(painter: _PintorFaixasDouradas()),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints limites) {
                      return SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: limites.maxHeight,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const SizedBox(height: 32),
                                const Center(
                                  child: MarcaAllWithUs(tamanhoEmblema: 76),
                                ),
                                const SizedBox(height: 32),
                                _CartaoPaisagem(altura: alturaEcra * 0.26),
                                const SizedBox(height: 32),
                                Text(
                                  'Boas-vindas à All with us',
                                  textAlign: TextAlign.center,
                                  style: textos.headlineSmall?.copyWith(
                                    color: CoresApp.branco,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Táxi, comida, farmácias, xitique e muito '
                                  'mais. Tudo o que precisas, numa só app.',
                                  textAlign: TextAlign.center,
                                  style: textos.bodyLarge?.copyWith(
                                    color: CoresApp.branco.withValues(
                                      alpha: 0.8,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                BotaoPrincipal(
                                  texto: 'Entrar',
                                  aoPremir: controlador.irParaEntrar,
                                ),
                                const SizedBox(height: 12),
                                BotaoSecundario(
                                  texto: 'Criar conta',
                                  aoPremir: controlador.irParaCriarConta,
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CartaoPaisagem extends StatelessWidget {
  const _CartaoPaisagem({required this.altura});

  final double altura;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: altura,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(
          color: CoresApp.destaque.withValues(alpha: 0.6),
          width: 1.5,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const FundoVilankulos(),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    CoresApp.marinho.withValues(alpha: 0),
                    CoresApp.marinho.withValues(alpha: 0.75),
                  ],
                ),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.location_on_rounded,
                    size: 18,
                    color: CoresApp.destaque,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Vilankulos · Maputo',
                    style: TextStyle(
                      color: CoresApp.branco,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Faixas douradas em diagonal nos cantos, como nos materiais da marca.
class _PintorFaixasDouradas extends CustomPainter {
  const _PintorFaixasDouradas();

  @override
  void paint(Canvas canvas, Size tamanho) {
    final double l = tamanho.width;
    final double a = tamanho.height;
    final Shader dourado = gradienteDourado.createShader(Offset.zero & tamanho);

    final Paint brilho = Paint()
      ..shader =
          RadialGradient(
            colors: <Color>[
              CoresApp.marinhoClaro,
              CoresApp.marinho.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(center: Offset(l * 0.5, a * 0.2), radius: l * 0.9),
          );
    canvas.drawRect(Offset.zero & tamanho, brilho);

    void faixa(double y0, double y1, double espessura) {
      final Path caminho = Path()
        ..moveTo(-l * 0.1, y0)
        ..quadraticBezierTo(l * 0.55, (y0 + y1) / 2 + a * 0.04, l * 1.1, y1);
      canvas.drawPath(
        caminho,
        Paint()
          ..shader = dourado
          ..style = PaintingStyle.stroke
          ..strokeWidth = espessura,
      );
    }

    faixa(a * 1.02, a * 0.86, 10);
    faixa(a * 1.06, a * 0.92, 4);

    final Paint canto = Paint()
      ..shader = dourado
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawPath(
      Path()
        ..moveTo(l * 0.62, -4)
        ..quadraticBezierTo(l * 0.86, a * 0.06, l + 4, a * 0.03),
      canto,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorFaixasDouradas antigo) => false;
}
