import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Uma compra: instruções para pagar, "Já paguei" e a espera pela
/// confirmação, até os bilhetes estarem prontos.
class EcraCompra extends ConsumerWidget {
  const EcraCompra({required this.encomendaId, super.key});

  final String encomendaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<EncomendaBilhetes> encomenda = ref.watch(
      controladorEncomendaProvider(encomendaId),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('A tua compra')),
      body: SafeArea(
        top: false,
        child: encomenda.when(
          skipLoadingOnRefresh: false,
          loading: () =>
              const IndicadorCarregamento(mensagem: 'A abrir a compra'),
          error: (Object erro, StackTrace _) => Padding(
            padding: const EdgeInsets.all(24),
            child: EstadoVazio(
              icone: Icons.cloud_off_rounded,
              titulo: 'Não foi possível abrir a compra',
              descricao: '$erro',
              textoAcao: 'Tentar de novo',
              aoTocarAcao: ref
                  .read(controladorEncomendaProvider(encomendaId).notifier)
                  .recarregar,
            ),
          ),
          data: (EncomendaBilhetes e) => switch (e.estado) {
            EstadoEncomenda.pendente => _PorPagar(encomenda: e),
            EstadoEncomenda.porConfirmar => _Resultado(
              encomenda: e,
              icone: Icons.hourglass_top_rounded,
              cor: CoresApp.aviso,
              titulo: 'Estamos a confirmar o teu pagamento',
              texto:
                  'Normalmente demora poucos minutos. Os bilhetes aparecem '
                  'aqui e em "Os meus bilhetes" assim que o pagamento for '
                  'confirmado. Podes fechar este ecrã.',
              aEsperar: true,
            ),
            EstadoEncomenda.paga => _Resultado(
              encomenda: e,
              icone: Icons.check_circle_rounded,
              cor: CoresApp.sucesso,
              titulo: e.total == 0
                  ? 'Convite confirmado'
                  : 'Pagamento confirmado',
              texto: e.quantidade == 1
                  ? 'O teu bilhete está pronto. Mostra o QR à porta.'
                  : 'Os teus ${e.quantidade} bilhetes estão num só QR. '
                        'Mostra-o à porta e recebes os bilhetes de todos.',
              botao: 'Ver os meus bilhetes',
              aoTocarBotao: () => context.pushReplacement(Rotas.meusBilhetes),
            ),
            EstadoEncomenda.rejeitada => _Resultado(
              encomenda: e,
              icone: Icons.error_outline_rounded,
              cor: CoresApp.erro,
              titulo: 'Não confirmámos o pagamento',
              texto:
                  '${e.motivoRejeicao ?? 'Não encontrámos o pagamento.'} Se '
                  'já enviaste o dinheiro, contacta-nos com a referência '
                  '${e.referencia}.',
            ),
            EstadoEncomenda.cancelada || EstadoEncomenda.expirada => _Resultado(
              encomenda: e,
              icone: Icons.block_rounded,
              cor: Theme.of(context).colorScheme.onSurfaceVariant,
              titulo: 'Compra cancelada',
              texto:
                  'Esta compra já não está ativa. Podes fazer outra no '
                  'evento.',
            ),
          },
        ),
      ),
    );
  }
}

class _PorPagar extends ConsumerStatefulWidget {
  const _PorPagar({required this.encomenda});

  final EncomendaBilhetes encomenda;

  @override
  ConsumerState<_PorPagar> createState() => _PorPagarState();
}

class _PorPagarState extends ConsumerState<_PorPagar> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  final TextEditingController _telefone = TextEditingController();
  final TextEditingController _comprovativo = TextEditingController();
  bool _aEnviar = false;

  @override
  void dispose() {
    _telefone.dispose();
    _comprovativo.dispose();
    super.dispose();
  }

  ControladorEncomenda get _controlador =>
      ref.read(controladorEncomendaProvider(widget.encomenda.id).notifier);

  Future<void> _jaPaguei() async {
    FocusScope.of(context).unfocus();
    if (!(_formulario.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _aEnviar = true);
    final String? erro = await _controlador.indicarPagamento(
      telefone: _telefone.text,
      comprovativo: _comprovativo.text,
    );
    if (!mounted) {
      return;
    }
    setState(() => _aEnviar = false);
    if (erro != null) {
      mostrarAviso(context, erro);
    }
  }

  Future<void> _cancelar() async {
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: 'Cancelar a compra?',
      mensagem:
          'Os lugares deixam de estar guardados. Se já enviaste o dinheiro, '
          'não canceles: carrega em "Já paguei".',
      rotuloConfirmar: 'Cancelar compra',
      rotuloCancelar: 'Voltar',
    );
    if (!confirmado || !mounted) {
      return;
    }
    final String? erro = await _controlador.cancelar();
    if (erro != null && mounted) {
      mostrarAviso(context, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EncomendaBilhetes e = widget.encomenda;
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final AsyncValue<DefinicoesPagamento> definicoes = ref.watch(
      definicoesPagamentoProvider,
    );
    final String? numero = definicoes.valueOrNull?.numeroPara(e.metodo);
    final String? titular = definicoes.valueOrNull?.titularPara(e.metodo);
    final bool prazoTerminado = e.prazoTerminado(DateTime.now());

    return Form(
      key: _formulario,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: <Widget>[
          _ResumoCompra(encomenda: e),
          const SizedBox(height: 24),
          Text(
            'Paga por ${e.metodo.nome}',
            style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CoresApp.marinho,
              borderRadius: BorderRadius.circular(TemaApp.raio),
            ),
            child: definicoes.isLoading
                ? const LinearProgressIndicator()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _DadoCopiavel(
                        rotulo: 'Valor',
                        valor: formatarMt(e.total),
                      ),
                      _DadoCopiavel(
                        rotulo: 'Para o número',
                        valor: numero == null
                            ? 'Por configurar'
                            : Validadores.formatarTelefone(numero),
                        copiar: numero,
                        detalhe: titular,
                      ),
                      _DadoCopiavel(
                        rotulo: 'Referência (escreve-a na mensagem)',
                        valor: e.referencia,
                        copiar: e.referencia,
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            prazoTerminado
                ? 'O prazo para guardar os lugares terminou. Se já pagaste, '
                      'carrega em "Já paguei": se ainda houver lugares, a compra '
                      'segue.'
                : 'Guardamos os teus lugares até às ${formatarHora(e.expiraEm)}.',
            style: textos.bodySmall?.copyWith(
              color: prazoTerminado ? cores.error : cores.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            'Depois de pagar',
            style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          CampoTexto(
            rotulo: 'Número de onde pagaste',
            controlador: _telefone,
            dica: '84 123 4567',
            prefixo: Validadores.indicativo,
            teclado: TextInputType.phone,
            validador: Validadores.validarTelefone,
            formatadores: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(9),
            ],
          ),
          const SizedBox(height: 12),
          CampoTexto(
            rotulo: 'Código da transação (opcional)',
            controlador: _comprovativo,
            dica: 'Vem na SMS de confirmação',
          ),
          const SizedBox(height: 32),
          BotaoPrincipal(
            texto: 'Já paguei',
            aCarregar: _aEnviar,
            aoPremir: numero == null ? null : _jaPaguei,
          ),
          const SizedBox(height: 12),
          BotaoSecundario(
            texto: 'Cancelar compra',
            aoPremir: _aEnviar ? null : _cancelar,
          ),
        ],
      ),
    );
  }
}

class _DadoCopiavel extends StatelessWidget {
  const _DadoCopiavel({
    required this.rotulo,
    required this.valor,
    this.copiar,
    this.detalhe,
  });

  final String rotulo;
  final String valor;
  final String? copiar;
  final String? detalhe;

  @override
  Widget build(BuildContext context) {
    final String? texto = copiar;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  rotulo,
                  style: const TextStyle(
                    color: CoresApp.textoSecundarioEscuro,
                    fontSize: 12,
                  ),
                ),
                Text(
                  valor,
                  style: const TextStyle(
                    color: CoresApp.destaque,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                if (detalhe != null)
                  Text(
                    detalhe!,
                    style: const TextStyle(
                      color: CoresApp.branco,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          if (texto != null)
            IconButton(
              tooltip: 'Copiar',
              color: CoresApp.branco,
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copiarEAvisar(context, texto, 'Copiado.'),
            ),
        ],
      ),
    );
  }
}

class _ResumoCompra extends StatelessWidget {
  const _ResumoCompra({required this.encomenda});

  final EncomendaBilhetes encomenda;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final EncomendaBilhetes e = encomenda;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(e.eventoTitulo ?? 'Evento', style: textos.titleLarge),
        const SizedBox(height: 4),
        Text(
          '${e.quantidade} × ${e.tipoNome ?? 'Bilhete'} · '
          '${e.total == 0 ? 'Grátis' : formatarMt(e.total)}'
          '${e.taxaUnitaria > 0 ? ' (com taxa de serviço)' : ''}',
          style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
        ),
        if (e.descontoPercentual > 0)
          Text(
            'Com ${e.descontoPercentual.toStringAsFixed(0)}% de desconto de '
            'grupo',
            style: textos.bodyMedium?.copyWith(
              color: CoresApp.sucesso,
              fontWeight: FontWeight.w700,
            ),
          ),
        if (e.nomes.isNotEmpty)
          Text(
            e.nomes.join(', '),
            style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        Text(
          'Referência ${e.referencia}',
          style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({
    required this.encomenda,
    required this.icone,
    required this.cor,
    required this.titulo,
    required this.texto,
    this.botao,
    this.aoTocarBotao,
    this.aEsperar = false,
  });

  final EncomendaBilhetes encomenda;
  final IconData icone;
  final Color cor;
  final String titulo;
  final String texto;
  final String? botao;
  final VoidCallback? aoTocarBotao;
  final bool aEsperar;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
      children: <Widget>[
        Icon(icone, size: 72, color: cor),
        const SizedBox(height: 16),
        Text(titulo, textAlign: TextAlign.center, style: textos.headlineSmall),
        const SizedBox(height: 8),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: textos.bodyLarge?.copyWith(color: cores.onSurfaceVariant),
        ),
        if (aEsperar) ...<Widget>[
          const SizedBox(height: 24),
          const LinearProgressIndicator(),
        ],
        const SizedBox(height: 32),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: _ResumoCompra(encomenda: encomenda),
          ),
        ),
        if (botao != null) ...<Widget>[
          const SizedBox(height: 32),
          BotaoPrincipal(texto: botao!, aoPremir: aoTocarBotao),
        ],
      ],
    );
  }
}
