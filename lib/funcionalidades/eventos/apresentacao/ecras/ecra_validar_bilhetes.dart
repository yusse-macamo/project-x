import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_portaria.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/portaria.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';

/// A porta, em dois passos: ler o QR (câmara ou código escrito) mostra
/// quantos bilhetes e os nomes, e o QR continua ativo. Quando o organizador
/// entrega os bilhetes físicos, marca "Entregue" e o QR fecha; ler depois
/// mostra "Já entregue".
class EcraValidarBilhetes extends ConsumerStatefulWidget {
  const EcraValidarBilhetes({required this.eventoId, this.titulo, super.key});

  final String eventoId;
  final String? titulo;

  @override
  ConsumerState<EcraValidarBilhetes> createState() =>
      _EcraValidarBilhetesState();
}

class _EcraValidarBilhetesState extends ConsumerState<EcraValidarBilhetes> {
  final TextEditingController _codigo = TextEditingController();
  MobileScannerController? _camara;

  /// O mesmo QR fica à frente da câmara durante segundos: lê-se uma vez.
  String? _ultimoLido;
  DateTime _ultimoLidoEm = DateTime(2000);

  @override
  void dispose() {
    _codigo.dispose();
    _camara?.dispose();
    super.dispose();
  }

  void _alternarCamara() {
    final MobileScannerController? atual = _camara;
    setState(() {
      _camara = atual == null
          ? MobileScannerController(
              formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
            )
          : null;
    });
    atual?.dispose();
  }

  ControladorPortaria get _controlador =>
      ref.read(controladorPortariaProvider(widget.eventoId).notifier);

  EstadoPortaria get _estado =>
      ref.read(controladorPortariaProvider(widget.eventoId));

  /// Há um grupo no ecrã à espera de decisão: a câmara não lê outro.
  bool get _aDecidir => _estado.ultima?.resultado.podeEncerrar ?? false;

  Future<void> _consultarEscrito() async {
    FocusScope.of(context).unfocus();
    await _controlador.consultar(_codigo.text);
    final Validacao? ultima = _estado.ultima;
    if (ultima != null &&
        ultima.codigo == normalizarCodigoBilhete(_codigo.text)) {
      _codigo.clear();
    }
  }

  void _lido(BarcodeCapture captura) {
    final String? valor = captura.barcodes.firstOrNull?.rawValue;
    if (valor == null || _aDecidir || _estado.ocupado) {
      return;
    }
    final String codigo = normalizarCodigoBilhete(valor);
    final DateTime agora = DateTime.now();
    if (codigo == _ultimoLido &&
        agora.difference(_ultimoLidoEm) < const Duration(seconds: 4)) {
      return;
    }
    _ultimoLido = codigo;
    _ultimoLidoEm = agora;
    HapticFeedback.mediumImpact();
    _controlador.consultar(codigo);
  }

  Future<void> _encerrar(Validacao v) async {
    final bool confirmado = await mostrarDialogoConfirmacao(
      context,
      titulo: v.papel
          ? 'Validar este bilhete?'
          : v.quantidade == 1
          ? 'Entregar 1 bilhete?'
          : 'Entregar ${v.quantidade} bilhetes?',
      mensagem: v.papel
          ? 'O bilhete fica validado e não volta a servir.'
          : 'Entrega os bilhetes físicos a quem mostrou o QR. Depois disto o '
                'QR fica como entregue e não volta a servir, mesmo que o '
                'grupo venha incompleto.',
      rotuloConfirmar: v.papel ? 'Validar' : 'Marcar como entregue',
    );
    if (!confirmado) {
      return;
    }
    await _controlador.encerrar();
    _ultimoLidoEm = DateTime.now();
    HapticFeedback.heavyImpact();
  }

  void _proximo() {
    _controlador.proximo();
    _ultimoLido = null;
  }

  @override
  Widget build(BuildContext context) {
    final EstadoPortaria estado = ref.watch(
      controladorPortariaProvider(widget.eventoId),
    );
    ref.listen<String?>(
      controladorPortariaProvider(
        widget.eventoId,
      ).select((EstadoPortaria e) => e.aviso),
      (String? _, String? aviso) {
        if (aviso != null) {
          mostrarAviso(context, aviso);
          _controlador.limparAviso();
        }
      },
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final Validacao? ultima = estado.ultima;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titulo ?? 'Validar bilhetes'),
        actions: <Widget>[
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '${estado.entradasNestaSessao} entregues',
                style: textos.labelLarge,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: <Widget>[
          _Resultado(validacao: ultima, aConsultar: estado.aConsultar),
          if (ultima != null) ...<Widget>[
            const SizedBox(height: 12),
            if (ultima.resultado.podeEncerrar)
              BotaoPrincipal(
                texto: ultima.papel
                    ? 'Validar bilhete'
                    : ultima.quantidade == 1
                    ? 'Marcar como entregue'
                    : 'Marcar como entregues (${ultima.quantidade})',
                icone: Icons.task_alt_rounded,
                aCarregar: estado.aEncerrar,
                aoPremir: () => _encerrar(ultima),
              ),
            const SizedBox(height: 8),
            BotaoSecundario(
              texto: ultima.resultado.podeEncerrar
                  ? 'Deixar o QR ativo'
                  : 'Ler o próximo',
              aoPremir: estado.aEncerrar ? null : _proximo,
            ),
          ],
          const SizedBox(height: 24),
          if (_camara case final MobileScannerController camara)
            ClipRRect(
              borderRadius: BorderRadius.circular(TemaApp.raio),
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    MobileScanner(
                      controller: camara,
                      onDetect: _lido,
                      errorBuilder:
                          (BuildContext context, MobileScannerException erro) =>
                              _ErroCamara(erro: erro),
                    ),
                    if (ultima?.resultado.podeEncerrar ?? false)
                      ColoredBox(
                        color: CoresApp.marinho.withValues(alpha: 0.75),
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Decide primeiro: marcar como entregue ou '
                              'deixar o QR ativo.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: CoresApp.branco),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          BotaoSecundario(
            texto: _camara != null
                ? 'Desligar a câmara'
                : 'Ler QR com a câmara',
            icone: _camara != null
                ? Icons.videocam_off_outlined
                : Icons.qr_code_scanner_rounded,
            aoPremir: _alternarCamara,
          ),
          const SizedBox(height: 32),
          Text('Ou escreve o código', style: textos.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _codigo,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _consultarEscrito(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 20,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: const InputDecoration(hintText: 'VLK-7K4Q-92X'),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                tooltip: 'Ler código',
                onPressed: estado.ocupado ? null : _consultarEscrito,
                icon: const Icon(Icons.search_rounded),
              ),
            ],
          ),
          const SizedBox(height: 32),
          _SemRede(eventoId: widget.eventoId, estado: estado),
          const SizedBox(height: 16),
          Text(
            'Ler o QR não muda nada: confirma os nomes, entrega os bilhetes '
            'físicos e carrega em "Marcar como entregue". Se ainda não for '
            'para entregar, carrega em "Deixar o QR ativo". Se aparecer "Já '
            'entregue", os bilhetes já saíram: pede um documento e confirma '
            'a hora.',
            style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({required this.validacao, required this.aConsultar});

  final Validacao? validacao;
  final bool aConsultar;

  @override
  Widget build(BuildContext context) {
    final Validacao? v = validacao;
    final ColorScheme cores = Theme.of(context).colorScheme;
    if (aConsultar || v == null) {
      return Container(
        height: 160,
        padding: const EdgeInsets.all(24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cores.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(TemaApp.raio),
        ),
        child: aConsultar
            ? const CircularProgressIndicator()
            : Text(
                'Lê um QR ou escreve um código para ver os bilhetes e os '
                'nomes.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
      );
    }
    final DateTime? em = v.encerradoEm;
    final String quando = em == null
        ? ''
        : '${formatarHora(em)} de ${formatarData(em)}';
    final String quem = <String>[
      if (quando.isNotEmpty) 'às $quando',
      if (v.encerradoPor != null) 'por ${v.encerradoPor}',
    ].join(' ');
    final String pessoas = v.quantidade == 1
        ? '1 BILHETE'
        : '${v.quantidade} BILHETES';
    final (
      Color fundo,
      IconData icone,
      String titulo,
      String detalhe,
    ) = switch (v.resultado) {
      ResultadoValidacao.porEntrar => (
        CoresApp.marinho,
        Icons.confirmation_number_rounded,
        pessoas,
        v.papel
            ? 'Bilhete em papel por validar.'
            : 'Por entregar. Confirma os nomes e entrega os bilhetes.',
      ),
      ResultadoValidacao.encerradoAgora => (
        CoresApp.sucesso,
        Icons.check_circle_rounded,
        v.papel ? 'VALIDADO' : 'ENTREGUE',
        v.papel
            ? 'Pode entrar.'
            : v.quantidade == 1
            ? 'Bilhete entregue. O QR já não serve.'
            : 'Os ${v.quantidade} bilhetes foram entregues. O QR já não serve.',
      ),
      ResultadoValidacao.encerrado => (
        CoresApp.erro,
        Icons.block_rounded,
        v.papel ? 'JÁ VALIDADO' : 'JÁ ENTREGUE',
        quem.isEmpty
            ? 'Os bilhetes já foram entregues. Não entregues outra vez.'
            : '${v.papel ? 'Validado' : 'Entregue'} $quem. Não entregues '
                  'outra vez.',
      ),
      ResultadoValidacao.porPagar => (
        CoresApp.aviso,
        Icons.hourglass_top_rounded,
        'PAGAMENTO POR CONFIRMAR',
        'Esta compra ainda não foi paga. Não deixes entrar.',
      ),
      ResultadoValidacao.inexistente => (
        CoresApp.erro,
        Icons.help_outline_rounded,
        'CÓDIGO NÃO EXISTE',
        'Confirma as letras e tenta de novo.',
      ),
      ResultadoValidacao.anulado => (
        CoresApp.erro,
        Icons.cancel_outlined,
        'BILHETE ANULADO',
        'Este bilhete foi anulado.',
      ),
      ResultadoValidacao.outroEvento => (
        CoresApp.aviso,
        Icons.swap_horiz_rounded,
        'OUTRO EVENTO',
        'Este QR é de outro evento.',
      ),
    };
    final bool mostrarNomes =
        v.nomes.isNotEmpty &&
        v.resultado != ResultadoValidacao.outroEvento &&
        v.resultado != ResultadoValidacao.inexistente;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: fundo,
          borderRadius: BorderRadius.circular(TemaApp.raio),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Icon(icone, color: CoresApp.branco, size: 48),
            const SizedBox(height: 8),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: CoresApp.branco,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (v.tipoNome != null)
              Text(
                v.papel ? '${v.tipoNome} · papel' : v.tipoNome!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: CoresApp.destaque,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              detalhe,
              textAlign: TextAlign.center,
              style: const TextStyle(color: CoresApp.branco, fontSize: 16),
            ),
            if (mostrarNomes) ...<Widget>[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CoresApp.branco,
                  borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < v.nomes.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '${i + 1}. ${v.nomes[i]}',
                          style: const TextStyle(
                            color: CoresApp.marinho,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (v.comprador != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Comprado por ${v.comprador}',
                          style: const TextStyle(
                            color: CoresApp.textoSecundarioClaro,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              formatarCodigoBilhete(v.codigo) +
                  (v.semRede ? ' · sem rede' : ''),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: CoresApp.branco,
                fontFamily: 'monospace',
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SemRede extends ConsumerWidget {
  const _SemRede({required this.eventoId, required this.estado});

  final String eventoId;
  final EstadoPortaria estado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final ControladorPortaria controlador = ref.read(
      controladorPortariaProvider(eventoId).notifier,
    );
    final DateTime? descarregada = estado.listaDescarregadaEm;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Sem rede na porta?', style: textos.titleSmall),
            const SizedBox(height: 4),
            Text(
              descarregada == null
                  ? 'Descarrega a lista enquanto há rede. Se a ligação '
                        'falhar, a validação continua com a lista e as '
                        'entradas seguem para o servidor depois.'
                  : 'Lista de ${estado.listaSemRede?.length ?? 0} códigos, '
                        'descarregada às ${formatarHora(descarregada)}. Só '
                        'conhece as entradas desta porta.',
              style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            BotaoSecundario(
              texto: descarregada == null
                  ? 'Descarregar lista'
                  : 'Descarregar de novo',
              icone: Icons.download_rounded,
              aCarregar: estado.aDescarregar,
              aoPremir: controlador.descarregarLista,
            ),
            if (estado.porEnviar.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              BotaoPrincipal(
                texto: 'Enviar ${estado.porEnviar.length} entradas',
                icone: Icons.cloud_upload_outlined,
                aoPremir: controlador.enviarEntradasSemRede,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErroCamara extends StatelessWidget {
  const _ErroCamara({required this.erro});

  final MobileScannerException erro;

  @override
  Widget build(BuildContext context) {
    final String texto = switch (erro.errorCode) {
      MobileScannerErrorCode.permissionDenied =>
        'Sem acesso à câmara. Dá permissão nas definições do telemóvel, ou '
            'escreve o código em baixo.',
      MobileScannerErrorCode.unsupported =>
        'Este aparelho não consegue ler QR aqui. Escreve o código em baixo.',
      _ => 'Não foi possível ligar a câmara. Escreve o código em baixo.',
    };
    return ColoredBox(
      color: CoresApp.marinho,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(color: CoresApp.branco),
          ),
        ),
      ),
    );
  }
}
