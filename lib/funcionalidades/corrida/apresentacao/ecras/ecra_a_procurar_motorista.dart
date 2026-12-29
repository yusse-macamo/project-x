import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/corrida/apresentacao/controladores/controlador_corrida.dart';
import 'package:project_x/funcionalidades/corrida/dominio/corrida.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/ilustracao_veiculo.dart';
import 'package:project_x/partilhado/widgets/mapa_rota.dart';
import 'package:project_x/partilhado/widgets/marcadores_mapa.dart';

/// Depois de pedir e antes de um motorista aceitar. O controlador muda de
/// fase sozinho quando o servidor disser que alguém aceitou.
class EcraAProcurarMotorista extends ConsumerStatefulWidget {
  const EcraAProcurarMotorista({super.key});

  @override
  ConsumerState<EcraAProcurarMotorista> createState() =>
      _EcraAProcurarMotoristaState();
}

class _EcraAProcurarMotoristaState extends ConsumerState<EcraAProcurarMotorista>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();
  late final DateTime _inicio = DateTime.now();
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _pulso.dispose();
    super.dispose();
  }

  Future<void> _cancelar() async {
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Cancelar o pedido?',
      mensagem: 'Os motoristas deixam de ver o teu pedido.',
      rotuloConfirmar: 'Cancelar pedido',
      rotuloCancelar: 'Continuar à espera',
    );
    if (confirmado) {
      await ref.read(controladorCorridaProvider.notifier).cancelar();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      controladorCorridaProvider.select((EstadoCorrida e) => e.erro),
      (String? anterior, String? erro) {
        if (erro != null) {
          mostrarAviso(context, erro);
          ref.read(controladorCorridaProvider.notifier).limparErro();
        }
      },
    );

    final EstadoCorrida estado = ref.watch(controladorCorridaProvider);
    final PedidoCorrida? pedido = estado.pedido;
    final PedidoEnviado? enviado = estado.enviado;
    if (pedido == null || enviado == null) {
      return const Scaffold();
    }
    final bool modoDeTeste = ref
        .read(controladorCorridaProvider.notifier)
        .modoDeTeste;
    final Duration passou = DateTime.now().difference(_inicio);
    final String tempo =
        '${passou.inMinutes}:${(passou.inSeconds % 60).toString().padLeft(2, '0')}';
    final ColorScheme cores = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool saiu, Object? _) {
        if (!saiu && !estado.aProcessar) {
          _cancelar();
        }
      },
      child: Scaffold(
        body: Column(
          children: <Widget>[
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  MapaRota(
                    centro: pedido.origem,
                    zoom: 15.5,
                    marcadores: <Marker>[
                      Marker(
                        point: paraLatLng(pedido.origem),
                        width: 220,
                        height: 220,
                        child: AnimatedBuilder(
                          animation: _pulso,
                          builder: (BuildContext context, Widget? _) =>
                              CustomPaint(
                                painter: _PintorRadar(
                                  progresso: _pulso.value,
                                  cor: cores.primary,
                                ),
                                child: const Center(child: MarcadorPosicao()),
                              ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Material(
              color: cores.surface,
              elevation: 8,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TemaApp.raio + 8),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (modoDeTeste) ...<Widget>[
                        const FaixaModoTeste(
                          mensagem: 'Modo de teste: o motorista é simulado.',
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'À procura de motorista',
                              style: textos.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            tempo,
                            style: textos.titleMedium?.copyWith(
                              color: cores.onSurfaceVariant,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Estamos a avisar os motoristas perto de ti. '
                        'Costuma levar menos de um minuto.',
                        style: textos.bodyMedium?.copyWith(
                          color: cores.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cores.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(TemaApp.raio),
                        ),
                        child: Row(
                          children: <Widget>[
                            IlustracaoVeiculo(
                              tipo: pedido.tipoVeiculo,
                              tamanho: 40,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    pedido.destinoNome,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textos.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${pedido.tipoVeiculo.nome} · '
                                    '${formatarKm(enviado.distanciaKm)} · '
                                    '${pedido.formaPagamento.nome}',
                                    style: textos.bodySmall?.copyWith(
                                      color: cores.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatarMt(enviado.preco),
                              style: textos.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      BotaoSecundario(
                        texto: 'Cancelar pedido',
                        aCarregar: estado.aProcessar,
                        aoPremir: estado.aProcessar ? null : _cancelar,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Círculos que crescem e se apagam a partir do ponto de recolha.
class _PintorRadar extends CustomPainter {
  const _PintorRadar({required this.progresso, required this.cor});

  final double progresso;
  final Color cor;

  @override
  void paint(Canvas canvas, Size tamanho) {
    final Offset centro = tamanho.center(Offset.zero);
    final double raioMaximo = tamanho.shortestSide / 2;
    for (int i = 0; i < 3; i++) {
      final double fase = (progresso + i / 3) % 1;
      canvas.drawCircle(
        centro,
        raioMaximo * fase,
        Paint()..color = cor.withValues(alpha: 0.28 * (1 - fase)),
      );
    }
  }

  @override
  bool shouldRepaint(_PintorRadar antigo) => antigo.progresso != progresso;
}
