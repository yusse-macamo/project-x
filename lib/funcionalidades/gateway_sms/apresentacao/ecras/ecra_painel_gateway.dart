import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/gateway_sms/apresentacao/controladores/controlador_gateway.dart';
import 'package:project_x/funcionalidades/gateway_sms/dominio/sms_pendente.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';

class EcraPainelGateway extends ConsumerStatefulWidget {
  const EcraPainelGateway({super.key});

  @override
  ConsumerState<EcraPainelGateway> createState() => _EcraPainelGatewayState();
}

class _EcraPainelGatewayState extends ConsumerState<EcraPainelGateway>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A permissão e a exceção da bateria mudam-se nas definições do sistema.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      ref.read(controladorGatewayProvider.notifier).atualizarPermissoes();
    }
  }

  Future<void> _sair() async {
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Sair da conta?',
      mensagem:
          'Este telemóvel deixa de enviar os códigos. Ninguém consegue '
          'entrar na Vila Rota até um gateway voltar a estar ligado.',
      rotuloConfirmar: 'Sair',
    );
    if (confirmado) {
      await ref.read(controladorGatewayProvider.notifier).sair();
    }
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

    final EstadoGateway estado = ref.watch(controladorGatewayProvider);
    final ControladorGateway controlador = ref.read(
      controladorGatewayProvider.notifier,
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vila Rota Gateway'),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Sair da conta',
            onPressed: estado.aProcessar ? null : _sair,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: <Widget>[
            _CartaoEstado(estado: estado),
            if (!estado.temPermissao) ...<Widget>[
              const SizedBox(height: 12),
              _Aviso(
                texto:
                    'Faltam permissões para enviar SMS e ver os cartões SIM.',
                rotuloAcao: 'Dar permissão',
                aoPremir: controlador.pedirPermissao,
              ),
            ],
            if (!estado.bateriaSemRestricoes) ...<Widget>[
              const SizedBox(height: 12),
              _Aviso(
                texto:
                    'Tira a Vila Rota Gateway da poupança de bateria, para o '
                    'Android não a parar.',
                rotuloAcao: 'Abrir definições',
                aoPremir: controlador.pedirBateriaSemRestricoes,
              ),
            ],
            const SizedBox(height: 32),
            if (estado.ligado)
              BotaoSecundario(
                texto: 'Desligar',
                icone: Icons.pause,
                aoPremir: controlador.desligar,
              )
            else
              BotaoPrincipal(
                texto: 'Ligar',
                icone: Icons.play_arrow,
                aoPremir: controlador.ligar,
              ),
            const SizedBox(height: 8),
            Text(
              'Podes fechar a app: continua a enviar em segundo plano. '
              'Deixa o telemóvel ligado ao carregador.',
              textAlign: TextAlign.center,
              style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
            const SizedBox(height: 32),
            Text(
              'Cartão SIM',
              style: textos.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _EscolhaSim(
              sims: estado.sims,
              escolhido: estado.simEscolhido,
              temPermissao: estado.temPermissao,
              aoEscolher: controlador.escolherSim,
            ),
            const SizedBox(height: 32),
            Row(
              children: <Widget>[
                Expanded(
                  child: _Metrica(
                    rotulo: 'Enviadas',
                    valor: estado.enviadas,
                    cor: CoresApp.sucesso,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Metrica(
                    rotulo: 'Falhadas',
                    valor: estado.falhadas,
                    cor: cores.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              'Últimos envios',
              style: textos.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (estado.registos.isEmpty)
              const EstadoVazio(
                icone: Icons.sms_outlined,
                titulo: 'Ainda não saiu nenhuma SMS',
                descricao:
                    'Quando alguém pedir um código na Vila Rota, aparece aqui.',
              )
            else
              for (final RegistoEnvio registo in estado.registos)
                _LinhaRegisto(registo: registo),
          ],
        ),
      ),
    );
  }
}

String _hora(DateTime hora) {
  String doisDigitos(int n) => n.toString().padLeft(2, '0');
  return '${doisDigitos(hora.hour)}:${doisDigitos(hora.minute)}:'
      '${doisDigitos(hora.second)}';
}

class _CartaoEstado extends StatelessWidget {
  const _CartaoEstado({required this.estado});

  final EstadoGateway estado;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    final (IconData icone, Color cor, String titulo) = switch (estado) {
      EstadoGateway(ligado: false) => (
        Icons.pause_circle,
        cores.onSurfaceVariant,
        'Desligado',
      ),
      EstadoGateway(semLigacao: true) => (
        Icons.wifi_off,
        CoresApp.aviso,
        'Sem internet',
      ),
      _ => (Icons.check_circle, CoresApp.sucesso, 'A enviar códigos'),
    };
    final DateTime? ultima = estado.ultimaVerificacao;
    final String detalhe = !estado.ligado
        ? 'Os códigos ficam à espera até ligares.'
        : estado.semLigacao
        ? 'Os códigos ficam à espera. Confirma os dados móveis ou o Wi-Fi.'
        : ultima == null
        ? 'A ligar…'
        : 'Última verificação às ${_hora(ultima)}.';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(TemaApp.raio),
      ),
      child: Row(
        children: <Widget>[
          Icon(icone, color: cor, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  titulo,
                  style: textos.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detalhe,
                  style: textos.bodySmall?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
                if (estado.email != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    estado.email!,
                    style: textos.bodySmall?.copyWith(
                      color: cores.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EscolhaSim extends StatelessWidget {
  const _EscolhaSim({
    required this.sims,
    required this.escolhido,
    required this.temPermissao,
    required this.aoEscolher,
  });

  final List<CartaoSim> sims;
  final int? escolhido;
  final bool temPermissao;
  final ValueChanged<int?> aoEscolher;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    if (!temPermissao) {
      return Text(
        'Dá as permissões acima para ver os cartões deste telemóvel.',
        style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
      );
    }

    final bool escolhidoAusente =
        escolhido != null && sims.every((CartaoSim s) => s.id != escolhido);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'As SMS saem deste cartão e são cobradas no tarifário dele.',
          style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        RadioGroup<int?>(
          groupValue: escolhido,
          onChanged: aoEscolher,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: cores.outlineVariant),
              borderRadius: BorderRadius.circular(TemaApp.raio),
            ),
            child: Column(
              children: <Widget>[
                for (final CartaoSim sim in sims)
                  RadioListTile<int?>(value: sim.id, title: Text(sim.nome)),
                const RadioListTile<int?>(
                  value: null,
                  title: Text('Predefinido do telemóvel'),
                  subtitle: Text('O cartão escolhido nas definições de SMS.'),
                ),
              ],
            ),
          ),
        ),
        if (sims.isEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'Não encontrámos nenhum cartão SIM ativo. Confirma que o cartão '
            'está bem colocado.',
            style: textos.bodySmall?.copyWith(color: cores.error),
          ),
        ],
        if (escolhidoAusente) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'O cartão escolhido já não está ativo. Escolhe outro, senão as '
            'SMS não saem.',
            style: textos.bodySmall?.copyWith(color: cores.error),
          ),
        ],
      ],
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({
    required this.texto,
    required this.rotuloAcao,
    required this.aoPremir,
  });

  final String texto;
  final String rotuloAcao;
  final VoidCallback aoPremir;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: cores.errorContainer,
        borderRadius: BorderRadius.circular(TemaApp.raio),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.warning_amber, color: cores.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texto, style: TextStyle(color: cores.onErrorContainer)),
          ),
          TextButton(onPressed: aoPremir, child: Text(rotuloAcao)),
        ],
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica({
    required this.rotulo,
    required this.valor,
    required this.cor,
  });

  final String rotulo;
  final int valor;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: cores.outlineVariant),
        borderRadius: BorderRadius.circular(TemaApp.raio),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '$valor',
            style: textos.headlineMedium?.copyWith(
              color: cor,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            rotulo,
            style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _LinhaRegisto extends StatelessWidget {
  const _LinhaRegisto({required this.registo});

  final RegistoEnvio registo;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        registo.sucesso ? Icons.check_circle_outline : Icons.error_outline,
        color: registo.sucesso ? CoresApp.sucesso : cores.error,
      ),
      title: Text(registo.telefoneMascarado),
      subtitle: Text(registo.sucesso ? 'Enviada' : registo.falha ?? 'Não saiu'),
      trailing: Text(_hora(registo.hora)),
    );
  }
}
