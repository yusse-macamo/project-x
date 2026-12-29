import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/corrida/apresentacao/controladores/controlador_pedidos_motoqueiro.dart';
import 'package:project_x/funcionalidades/corrida/dominio/corrida.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/fundo_capulana.dart';

class EcraCorridaMotoqueiro extends ConsumerStatefulWidget {
  const EcraCorridaMotoqueiro({super.key});

  @override
  ConsumerState<EcraCorridaMotoqueiro> createState() =>
      _EcraCorridaMotoqueiroState();
}

class _EcraCorridaMotoqueiroState extends ConsumerState<EcraCorridaMotoqueiro> {
  final TextEditingController _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _cancelar() async {
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Cancelar a corrida?',
      mensagem:
          'O passageiro fica sem motorista e tem de pedir outra vez. '
          'Cancela só se não conseguires mesmo ir.',
      rotuloConfirmar: 'Cancelar corrida',
      rotuloCancelar: 'Continuar',
    );
    if (confirmado) {
      await ref.read(controladorPedidosMotoqueiroProvider.notifier).cancelar();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      controladorPedidosMotoqueiroProvider.select(
        (EstadoPedidosMotoqueiro e) => e.erro,
      ),
      (String? anterior, String? erro) {
        if (erro != null) {
          mostrarAviso(context, erro);
          ref.read(controladorPedidosMotoqueiroProvider.notifier).limparErro();
        }
      },
    );

    final EstadoPedidosMotoqueiro estado = ref.watch(
      controladorPedidosMotoqueiroProvider,
    );
    final ControladorPedidosMotoqueiro controlador = ref.read(
      controladorPedidosMotoqueiroProvider.notifier,
    );
    final PedidoParaMotoqueiro? pedido = estado.pedido;
    if (pedido == null) {
      return const Scaffold();
    }
    final bool emViagem = estado.fase == FaseMotoqueiro.emViagem;
    final TextTheme textos = Theme.of(context).textTheme;
    final String? codigoDeTeste = controlador.codigoDeTeste;
    final String? telefone = pedido.passageiroTelefone;
    final double? troco = pedido.trocoALevar;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                emViagem ? 'A CAMINHO DO DESTINO' : 'VAI BUSCAR',
                style: textos.headlineSmall,
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 100,
                  child: FundoCapulana(padrao: pedido.capulanaPassageiro),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                emViagem ? pedido.destinoNome : pedido.origemNome,
                style: textos.titleLarge,
              ),
              Text(
                '${pedido.passageiroNome} · ${formatarMt(pedido.preco)} · '
                '${formatarKm(pedido.distanciaKm)}',
              ),
              const SizedBox(height: 8),
              Text(
                troco != null && troco > 0
                    ? 'Recebes em dinheiro (nota de ${pedido.notaPagamento} MT). '
                          'Leva ${formatarMt(troco)} de troco.'
                    : 'Recebes por ${pedido.formaPagamento.nome}.',
                style: textos.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (telefone != null) ...<Widget>[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => ligarOuCopiar(context, telefone),
                  icon: const Icon(Icons.call_outlined),
                  label: Text('Ligar a ${pedido.passageiroNome}'),
                ),
              ],
              const SizedBox(height: 32),
              if (emViagem)
                BotaoPrincipal(
                  texto: 'Terminar corrida',
                  aCarregar: estado.aProcessar,
                  aoPremir: controlador.terminar,
                )
              else ...<Widget>[
                if (codigoDeTeste != null) ...<Widget>[
                  FaixaModoTeste(
                    mensagem: 'Modo de teste: o código é $codigoDeTeste.',
                  ),
                  const SizedBox(height: 12),
                ],
                Text('Código do passageiro', style: textos.labelLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _codigo,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: textos.headlineSmall,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: const InputDecoration(hintText: '0000'),
                ),
                const SizedBox(height: 16),
                BotaoPrincipal(
                  texto: 'Iniciar corrida',
                  aCarregar: estado.aProcessar,
                  aoPremir: () => controlador.iniciar(_codigo.text),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: estado.aProcessar ? null : _cancelar,
                  child: const Text('Cancelar corrida'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
