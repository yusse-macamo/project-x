import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/gateway_sms/apresentacao/controladores/controlador_gateway.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';

class EcraEntradaGateway extends ConsumerStatefulWidget {
  const EcraEntradaGateway({super.key});

  @override
  ConsumerState<EcraEntradaGateway> createState() => _EcraEntradaGatewayState();
}

class _EcraEntradaGatewayState extends ConsumerState<EcraEntradaGateway> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _palavraPasse = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _palavraPasse.dispose();
    super.dispose();
  }

  void _entrar() {
    FocusScope.of(context).unfocus();
    ref
        .read(controladorGatewayProvider.notifier)
        .entrar(email: _email.text, palavraPasse: _palavraPasse.text);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<EstadoGateway>(controladorGatewayProvider, (
      EstadoGateway? anterior,
      EstadoGateway atual,
    ) {
      if (atual.erro != null && atual.erro != anterior?.erro) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(atual.erro!)));
      }
    });

    final bool aProcessar = ref.watch(
      controladorGatewayProvider.select((EstadoGateway e) => e.aProcessar),
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: 32),
              Icon(Icons.cell_tower, size: 48, color: cores.primary),
              const SizedBox(height: 12),
              Text(
                'Vila Rota Gateway',
                style: textos.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Este telemóvel envia os códigos de entrada da Vila Rota pelo '
                'teu cartão SIM. Entra com a conta do gateway.',
                style: textos.bodyMedium?.copyWith(
                  color: cores.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              CampoTexto(
                rotulo: 'Email',
                controlador: _email,
                teclado: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              CampoTexto(
                rotulo: 'Palavra-passe',
                controlador: _palavraPasse,
                ocultar: true,
              ),
              const SizedBox(height: 32),
              BotaoPrincipal(
                texto: 'Entrar',
                aCarregar: aProcessar,
                aoPremir: aProcessar ? null : _entrar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
