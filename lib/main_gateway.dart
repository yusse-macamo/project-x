import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/gateway_sms/apresentacao/controladores/controlador_gateway.dart';
import 'package:project_x/funcionalidades/gateway_sms/apresentacao/ecras/ecra_entrada_gateway.dart';
import 'package:project_x/funcionalidades/gateway_sms/apresentacao/ecras/ecra_painel_gateway.dart';
import 'package:project_x/nucleo/configuracao/configuracao_supabase.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

/// App do telemóvel que envia as SMS do login pelo SIM da ROTA. Só Android,
/// nunca publicada:
///
/// ```
/// flutter run --flavor gateway -t lib/main_gateway.dart --dart-define-from-file=env/dev.json
/// ```
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (ConfiguracaoSupabase.configurado) {
    await Supabase.initialize(
      url: ConfiguracaoSupabase.url,
      publishableKey: ConfiguracaoSupabase.chavePublicavel,
    );
  }
  // O controlador arranca aqui, não num widget: quando o Android reabre o
  // serviço em segundo plano não há ecrã, e o gateway tem de se religar.
  final ProviderContainer contentor = ProviderContainer();
  if (ConfiguracaoSupabase.configurado) {
    unawaited(contentor.read(controladorGatewayProvider.notifier).verificar());
  }
  runApp(
    UncontrolledProviderScope(container: contentor, child: const _AppGateway()),
  );
}

class _AppGateway extends StatelessWidget {
  const _AppGateway();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vila Rota Gateway',
      debugShowCheckedModeBanner: false,
      theme: TemaApp.claro,
      darkTheme: TemaApp.escuro,
      themeMode: ThemeMode.system,
      home: ConfiguracaoSupabase.configurado
          ? const _RaizGateway()
          : const Scaffold(
              body: EstadoVazio(
                icone: Icons.cloud_off,
                titulo: 'Sem servidor configurado',
                descricao:
                    'O gateway precisa do Supabase. Compila com '
                    '--dart-define-from-file=env/dev.json.',
              ),
            ),
    );
  }
}

/// Sem GoRouter: são só dois ecrãs, escolhidos pela fase do controlador.
class _RaizGateway extends ConsumerWidget {
  const _RaizGateway();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FaseGateway fase = ref.watch(
      controladorGatewayProvider.select((EstadoGateway e) => e.fase),
    );
    return switch (fase) {
      FaseGateway.aVerificar => const Scaffold(body: IndicadorCarregamento()),
      FaseGateway.semSessao => const EcraEntradaGateway(),
      FaseGateway.pronto => const EcraPainelGateway(),
    };
  }
}
