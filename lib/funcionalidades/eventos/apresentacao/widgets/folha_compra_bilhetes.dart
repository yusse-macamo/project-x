import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/regras_compra.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/rotas/rotas_app.dart';

const int _maximo = 10;

/// Escolher o tipo, quantos bilhetes, o nome de cada pessoa e como pagar.
/// O desconto de grupo aparece à medida que a quantidade muda.
class FolhaCompraBilhetes extends ConsumerStatefulWidget {
  const FolhaCompraBilhetes({
    required this.evento,
    this.nomeComprador,
    super.key,
  });

  final Evento evento;

  /// Preenche o primeiro nome.
  final String? nomeComprador;

  @override
  ConsumerState<FolhaCompraBilhetes> createState() =>
      _FolhaCompraBilhetesState();
}

class _FolhaCompraBilhetesState extends ConsumerState<FolhaCompraBilhetes> {
  final GlobalKey<FormState> _formulario = GlobalKey<FormState>();
  late TipoBilhete _tipo = widget.evento.tipos.first;
  MetodoPagamento? _metodo;
  late final TextEditingController _quantidade = TextEditingController(
    text: '1',
  );
  late final List<TextEditingController> _nomes = <TextEditingController>[
    TextEditingController(text: widget.nomeComprador ?? ''),
  ];

  int get _n => _nomes.length;

  @override
  void dispose() {
    _quantidade.dispose();
    for (final TextEditingController c in _nomes) {
      c.dispose();
    }
    super.dispose();
  }

  void _mudarQuantidade(int nova, {bool deTeclado = false}) {
    final int valor = nova.clamp(1, _maximo);
    setState(() {
      while (_nomes.length < valor) {
        _nomes.add(TextEditingController());
      }
      while (_nomes.length > valor) {
        _nomes.removeLast().dispose();
      }
    });
    final String texto = '$valor';
    if (!deTeclado || _quantidade.text != texto) {
      _quantidade.value = TextEditingValue(
        text: texto,
        selection: TextSelection.collapsed(offset: texto.length),
      );
    }
  }

  Future<void> _comprar(MetodoPagamento metodo) async {
    FocusScope.of(context).unfocus();
    if (!(_formulario.currentState?.validate() ?? false)) {
      mostrarAviso(context, 'Falta o nome de alguém. Vê os campos a vermelho.');
      return;
    }
    final EncomendaBilhetes? encomenda = await ref
        .read(controladorCompraBilhetesProvider.notifier)
        .comprar(
          tipo: _tipo,
          quantidade: _n,
          metodo: metodo,
          nomes: <String>[for (final TextEditingController c in _nomes) c.text],
        );
    if (!mounted) {
      return;
    }
    if (encomenda == null) {
      final String? erro = ref.read(controladorCompraBilhetesProvider).erro;
      if (erro != null) {
        mostrarAviso(context, erro);
      }
      return;
    }
    final GoRouter roteador = GoRouter.of(context);
    Navigator.of(context).pop();
    roteador.push(Rotas.compra(encomenda.id));
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final Evento evento = widget.evento;
    final bool aProcessar = ref.watch(
      controladorCompraBilhetesProvider.select(
        (EstadoCompra e) => e.aProcessar,
      ),
    );
    final AsyncValue<DefinicoesPagamento> definicoes = ref.watch(
      definicoesPagamentoProvider,
    );
    final List<MetodoPagamento> metodos =
        definicoes.valueOrNull?.metodosDisponiveis ?? const <MetodoPagamento>[];
    final MetodoPagamento? metodo = _tipo.gratis
        ? MetodoPagamento.mpesa
        : (_metodo != null && metodos.contains(_metodo))
        ? _metodo
        : metodos.firstOrNull;
    final double total = evento.totalEstimado(_tipo, _n);
    final double poupanca = evento.poupancaEstimada(_tipo, _n);
    final int faltam = Evento.minimoDescontoGrupo - _n;

    return Form(
      key: _formulario,
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: <Widget>[
          Text('Comprar bilhetes', style: textos.titleLarge),
          const SizedBox(height: 16),
          RadioGroup<TipoBilhete>(
            groupValue: _tipo,
            onChanged: (TipoBilhete? t) {
              if (t != null) {
                setState(() => _tipo = t);
              }
            },
            child: Column(
              children: <Widget>[
                for (final TipoBilhete tipo in evento.tipos)
                  RadioListTile<TipoBilhete>(
                    value: tipo,
                    contentPadding: EdgeInsets.zero,
                    title: Text(tipo.nome),
                    secondary: Text(
                      tipo.gratis ? 'Grátis' : formatarMt(tipo.precoMt),
                      style: textos.titleSmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text('Número de bilhetes', style: textos.titleSmall),
              ),
              IconButton.outlined(
                tooltip: 'Menos um',
                onPressed: _n > 1 ? () => _mudarQuantidade(_n - 1) : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              SizedBox(
                width: 64,
                child: TextField(
                  controller: _quantidade,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: textos.titleLarge,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                  onChanged: (String texto) {
                    final int? valor = int.tryParse(texto);
                    if (valor != null && valor > 0) {
                      _mudarQuantidade(valor, deTeclado: true);
                    }
                  },
                ),
              ),
              IconButton.outlined(
                tooltip: 'Mais um',
                onPressed: _n < _maximo ? () => _mudarQuantidade(_n + 1) : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          if (!_tipo.gratis) ...<Widget>[
            const SizedBox(height: 12),
            _AvisoDesconto(faltam: faltam, poupanca: poupanca),
          ],
          const SizedBox(height: 24),
          Text(
            _n == 1 ? 'Quem vai?' : 'Quem vai? ($_n pessoas)',
            style: textos.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Os nomes aparecem ao porteiro quando ler o QR.',
            style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < _n; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextFormField(
                key: ObjectKey(_nomes[i]),
                controller: _nomes[i],
                textCapitalization: TextCapitalization.words,
                textInputAction: i == _n - 1
                    ? TextInputAction.done
                    : TextInputAction.next,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: RegrasCompra.validarNome,
                decoration: InputDecoration(
                  labelText: i == 0 ? 'Nome (bilhete 1)' : 'Bilhete ${i + 1}',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
              ),
            ),
          if (!_tipo.gratis) ...<Widget>[
            const SizedBox(height: 16),
            Text('Como vais pagar?', style: textos.titleSmall),
            const SizedBox(height: 8),
            if (definicoes.isLoading)
              const LinearProgressIndicator()
            else if (metodos.isEmpty)
              Text(
                'As compras ainda não estão abertas: falta configurar os '
                'números de pagamento. Tenta mais tarde.',
                style: textos.bodyMedium?.copyWith(color: cores.error),
              )
            else
              SegmentedButton<MetodoPagamento>(
                segments: <ButtonSegment<MetodoPagamento>>[
                  for (final MetodoPagamento m in metodos)
                    ButtonSegment<MetodoPagamento>(
                      value: m,
                      label: Text(m.nome),
                    ),
                ],
                selected: <MetodoPagamento>{?metodo},
                showSelectedIcon: false,
                onSelectionChanged: (Set<MetodoPagamento> s) =>
                    setState(() => _metodo = s.first),
              ),
          ],
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cores.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
            ),
            child: Column(
              children: <Widget>[
                if (poupanca > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Desconto de grupo '
                            '(${Evento.percentagemDescontoGrupo.toStringAsFixed(0)}%)',
                          ),
                        ),
                        Text(
                          '−${formatarMt(poupanca)}',
                          style: textos.bodyLarge?.copyWith(
                            color: CoresApp.sucesso,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: <Widget>[
                    Expanded(child: Text('Total', style: textos.titleMedium)),
                    Text(
                      total == 0 ? 'Grátis' : formatarMt(total),
                      style: textos.titleLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          BotaoPrincipal(
            texto: _tipo.gratis ? 'Pedir convite' : 'Continuar para pagar',
            aCarregar: aProcessar,
            aoPremir: metodo == null ? null : () => _comprar(metodo),
          ),
        ],
      ),
    );
  }
}

class _AvisoDesconto extends StatelessWidget {
  const _AvisoDesconto({required this.faltam, required this.poupanca});

  final int faltam;
  final double poupanca;

  @override
  Widget build(BuildContext context) {
    final bool comDesconto = poupanca > 0;
    final String percentagem = Evento.percentagemDescontoGrupo.toStringAsFixed(
      0,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: comDesconto ? CoresApp.sucessoClaro : CoresApp.destaqueClara,
        borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            comDesconto ? Icons.celebration_rounded : Icons.groups_rounded,
            color: comDesconto ? CoresApp.sucesso : CoresApp.destaqueEscura,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              comDesconto
                  ? 'Desconto de grupo: poupas ${formatarMt(poupanca)}.'
                  : faltam == 1
                  ? 'Mais 1 bilhete e ganhas $percentagem% de desconto em todos.'
                  : 'Leva ${Evento.minimoDescontoGrupo} ou mais e ganha '
                        '$percentagem% de desconto.',
              style: const TextStyle(
                color: CoresApp.marinho,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
