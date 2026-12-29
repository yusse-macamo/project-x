import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

/// Os pagamentos M-Pesa / e-Mola a confirmar à mão, contra o extrato da
/// conta da All with us, e os números para onde os clientes pagam.
class EcraAdminPagamentos extends ConsumerWidget {
  const EcraAdminPagamentos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<PagamentoPorConfirmar>> pagamentos = ref.watch(
      pagamentosPorConfirmarProvider,
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Pagamentos'),
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: 'Por confirmar'),
              Tab(text: 'Números de pagamento'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            pagamentos.when(
              skipLoadingOnRefresh: true,
              loading: () => const IndicadorCarregamento(),
              error: (Object erro, StackTrace _) => Padding(
                padding: const EdgeInsets.all(24),
                child: EstadoVazio(
                  icone: Icons.cloud_off_rounded,
                  titulo: 'Não foi possível carregar os pagamentos',
                  descricao: '$erro',
                  textoAcao: 'Tentar de novo',
                  aoTocarAcao: () =>
                      ref.invalidate(pagamentosPorConfirmarProvider),
                ),
              ),
              data: (List<PagamentoPorConfirmar> lista) => RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(pagamentosPorConfirmarProvider.future),
                child: lista.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(24),
                        children: const <Widget>[
                          EstadoVazio(
                            icone: Icons.task_alt_rounded,
                            titulo: 'Nada por confirmar',
                            descricao:
                                'Quando um cliente carregar em "Já paguei", '
                                'a compra aparece aqui.',
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                        itemCount: lista.length,
                        separatorBuilder: (BuildContext _, int _) =>
                            const SizedBox(height: 8),
                        itemBuilder: (BuildContext _, int i) =>
                            _CartaoPagamento(pagamento: lista[i]),
                      ),
              ),
            ),
            const _NumerosPagamento(),
          ],
        ),
      ),
    );
  }
}

class _CartaoPagamento extends ConsumerStatefulWidget {
  const _CartaoPagamento({required this.pagamento});

  final PagamentoPorConfirmar pagamento;

  @override
  ConsumerState<_CartaoPagamento> createState() => _CartaoPagamentoState();
}

class _CartaoPagamentoState extends ConsumerState<_CartaoPagamento> {
  bool _aDecidir = false;

  Future<void> _decidir({required bool aprovar}) async {
    final PagamentoPorConfirmar p = widget.pagamento;
    String? motivo;
    if (aprovar) {
      final bool confirmado = await mostrarDialogoConfirmacao(
        context,
        titulo: 'Confirmar ${formatarMt(p.total)}?',
        mensagem:
            'Confirma no extrato ${p.metodo.nome} que chegou '
            '${formatarMt(p.total)} com a referência ${p.referencia}. Os '
            'bilhetes são emitidos logo a seguir.',
        rotuloConfirmar: 'Confirmar pagamento',
      );
      if (!confirmado) {
        return;
      }
    } else {
      motivo = await _pedirMotivo();
      if (motivo == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    final ScaffoldMessengerState mensagens = ScaffoldMessenger.of(context);
    setState(() => _aDecidir = true);
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .decidirPagamento(p, aprovar: aprovar, motivo: motivo);
    if (mounted) {
      setState(() => _aDecidir = false);
    }
    mensagens.showSnackBar(
      SnackBar(
        content: Text(
          erro ??
              (aprovar
                  ? 'Pagamento confirmado. Os bilhetes já estão na conta do '
                        'cliente.'
                  : 'Pagamento recusado. O cliente vê o motivo.'),
        ),
      ),
    );
  }

  Future<String?> _pedirMotivo() async {
    final TextEditingController texto = TextEditingController(
      text: 'Não encontrámos o pagamento no extrato.',
    );
    final String? motivo = await showDialog<String>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: const Text('Recusar pagamento'),
        content: CampoTexto(
          rotulo: 'Motivo (o cliente vê)',
          controlador: texto,
          autoFoco: true,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (texto.text.trim().isNotEmpty) {
                Navigator.of(contexto).pop(texto.text.trim());
              }
            },
            child: const Text('Recusar'),
          ),
        ],
      ),
    );
    texto.dispose();
    return motivo;
  }

  @override
  Widget build(BuildContext context) {
    final PagamentoPorConfirmar p = widget.pagamento;
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final bool indicou = p.estado == EstadoEncomenda.porConfirmar;
    final String? telefone = p.telefonePagamento;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${formatarMt(p.total)} · ${p.metodo.nome}',
                    style: textos.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  p.referencia,
                  style: textos.titleSmall?.copyWith(
                    fontFamily: 'monospace',
                    color: cores.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('${p.quantidade} × ${p.tipoNome} · ${p.eventoTitulo}'),
            Text(
              [
                p.compradorNome ?? 'Cliente',
                if (telefone != null)
                  'pagou de ${Validadores.formatarTelefone(telefone)}',
                if (p.comprovativo != null) 'transação ${p.comprovativo}',
              ].join(' · '),
              style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Text(
              indicou
                  ? 'Diz que já pagou.'
                  : 'Ainda não carregou em "Já paguei".',
              style: textos.bodySmall?.copyWith(
                color: indicou ? CoresApp.sucesso : CoresApp.aviso,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: BotaoSecundario(
                    texto: 'Recusar',
                    aoPremir: _aDecidir ? null : () => _decidir(aprovar: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: BotaoPrincipal(
                    texto: 'Confirmar',
                    aCarregar: _aDecidir,
                    aoPremir: () => _decidir(aprovar: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NumerosPagamento extends ConsumerWidget {
  const _NumerosPagamento();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(definicoesPagamentoGestaoProvider)
        .when(
          loading: () => const IndicadorCarregamento(),
          error: (Object erro, StackTrace _) => Padding(
            padding: const EdgeInsets.all(24),
            child: EstadoVazio(
              icone: Icons.cloud_off_rounded,
              titulo: 'Não foi possível carregar os números',
              descricao: '$erro',
              textoAcao: 'Tentar de novo',
              aoTocarAcao: () =>
                  ref.invalidate(definicoesPagamentoGestaoProvider),
            ),
          ),
          data: (DefinicoesPagamento d) => _FormularioNumeros(definicoes: d),
        );
  }
}

class _FormularioNumeros extends ConsumerStatefulWidget {
  const _FormularioNumeros({required this.definicoes});

  final DefinicoesPagamento definicoes;

  @override
  ConsumerState<_FormularioNumeros> createState() => _FormularioNumerosState();
}

class _FormularioNumerosState extends ConsumerState<_FormularioNumeros> {
  late final TextEditingController _mpesa = TextEditingController(
    text: widget.definicoes.mpesaNumero,
  );
  late final TextEditingController _mpesaTitular = TextEditingController(
    text: widget.definicoes.mpesaTitular,
  );
  late final TextEditingController _emola = TextEditingController(
    text: widget.definicoes.emolaNumero,
  );
  late final TextEditingController _emolaTitular = TextEditingController(
    text: widget.definicoes.emolaTitular,
  );
  bool _aGuardar = false;

  @override
  void dispose() {
    _mpesa.dispose();
    _mpesaTitular.dispose();
    _emola.dispose();
    _emolaTitular.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    setState(() => _aGuardar = true);
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .guardarDefinicoes(
          mpesaNumero: _mpesa.text,
          mpesaTitular: _mpesaTitular.text,
          emolaNumero: _emola.text,
          emolaTitular: _emolaTitular.text,
        );
    if (mounted) {
      setState(() => _aGuardar = false);
      mostrarAviso(context, erro ?? 'Números guardados.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final List<TextInputFormatter> soDigitos = <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(9),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      children: <Widget>[
        Text(
          'Os clientes pagam para estes números, com a referência da compra '
          'na mensagem. Deixa um vazio para não aceitar esse método.',
          style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Text('M-Pesa', style: textos.titleMedium),
        const SizedBox(height: 12),
        CampoTexto(
          rotulo: 'Número',
          controlador: _mpesa,
          prefixo: Validadores.indicativo,
          teclado: TextInputType.phone,
          formatadores: soDigitos,
        ),
        const SizedBox(height: 12),
        CampoTexto(
          rotulo: 'Nome do titular (o cliente vê)',
          controlador: _mpesaTitular,
        ),
        const SizedBox(height: 32),
        Text('e-Mola', style: textos.titleMedium),
        const SizedBox(height: 12),
        CampoTexto(
          rotulo: 'Número',
          controlador: _emola,
          prefixo: Validadores.indicativo,
          teclado: TextInputType.phone,
          formatadores: soDigitos,
        ),
        const SizedBox(height: 12),
        CampoTexto(
          rotulo: 'Nome do titular (o cliente vê)',
          controlador: _emolaTitular,
        ),
        const SizedBox(height: 32),
        BotaoPrincipal(
          texto: 'Guardar números',
          aCarregar: _aGuardar,
          aoPremir: _guardar,
        ),
      ],
    );
  }
}
