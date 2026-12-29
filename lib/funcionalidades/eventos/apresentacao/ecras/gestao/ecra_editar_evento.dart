import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/cadastro_motoqueiro/dados/selector_imagem.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/regras_evento.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/cartaz_evento.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Criar (sem [eventoId]) ou editar um evento, em nome do organizador.
class EcraEditarEvento extends ConsumerWidget {
  const EcraEditarEvento({this.eventoId, super.key});

  final String? eventoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? id = eventoId;
    if (id == null) {
      return const _Formulario(original: null);
    }
    return ref
        .watch(eventoProvider(id))
        .when(
          loading: () =>
              Scaffold(appBar: AppBar(), body: const IndicadorCarregamento()),
          error: (Object erro, StackTrace _) => Scaffold(
            appBar: AppBar(),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: EstadoVazio(
                icone: Icons.cloud_off_rounded,
                titulo: 'Não foi possível abrir o evento',
                descricao: '$erro',
                textoAcao: 'Tentar de novo',
                aoTocarAcao: () => ref.invalidate(eventoProvider(id)),
              ),
            ),
          ),
          data: (Evento e) => _Formulario(original: e),
        );
  }
}

class _LinhaTipo {
  _LinhaTipo(TipoBilhete? tipo)
    : id = tipo?.id ?? '',
      nome = TextEditingController(text: tipo?.nome ?? 'Normal'),
      preco = TextEditingController(
        text: tipo == null ? '' : tipo.precoMt.toStringAsFixed(0),
      ),
      lotacao = TextEditingController(text: tipo?.lotacao?.toString() ?? '');

  final String id;
  final TextEditingController nome;
  final TextEditingController preco;
  final TextEditingController lotacao;

  void dispose() {
    nome.dispose();
    preco.dispose();
    lotacao.dispose();
  }
}

class _Formulario extends ConsumerStatefulWidget {
  const _Formulario({required this.original});

  final Evento? original;

  @override
  ConsumerState<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends ConsumerState<_Formulario> {
  final GlobalKey<FormState> _chave = GlobalKey<FormState>();
  late final Evento? _o = widget.original;
  late final TextEditingController _titulo = TextEditingController(
    text: _o?.titulo,
  );
  late final TextEditingController _descricao = TextEditingController(
    text: _o?.descricao,
  );
  late final TextEditingController _local = TextEditingController(
    text: _o?.localNome,
  );
  late final TextEditingController _organizador = TextEditingController(
    text: _o?.organizadorNome,
  );
  late final TextEditingController _telefone = TextEditingController(
    text: _o?.organizadorTelefone,
  );
  late final TextEditingController _comissao = TextEditingController(
    text: (_o?.comissaoPercentual ?? 8).toStringAsFixed(
      (_o?.comissaoPercentual ?? 8) % 1 == 0 ? 0 : 1,
    ),
  );
  late Cidade _cidade = _o?.cidade ?? Cidade.vilankulos;
  late DateTime _inicio =
      _o?.inicio ??
      DateTime.now()
          .add(const Duration(days: 7))
          .copyWith(hour: 20, minute: 0, second: 0, millisecond: 0);
  late DateTime? _fim = _o?.fim;
  late bool _taxaPeloCliente = _o?.taxaPagaPeloCliente ?? false;
  late final List<_LinhaTipo> _tipos = <_LinhaTipo>[
    if (_o == null || _o.tipos.isEmpty)
      _LinhaTipo(null)
    else
      for (final TipoBilhete t in _o.tipos) _LinhaTipo(t),
  ];
  String? _cartazNovo;
  bool _aGuardar = false;

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _titulo,
      _descricao,
      _local,
      _organizador,
      _telefone,
      _comissao,
    ]) {
      c.dispose();
    }
    for (final _LinhaTipo t in _tipos) {
      t.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _escolherData(DateTime inicial) async {
    final DateTime? dia = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (dia == null || !mounted) {
      return null;
    }
    final TimeOfDay? hora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(inicial),
    );
    if (hora == null) {
      return null;
    }
    return DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
  }

  Future<void> _escolherCartaz() async {
    try {
      final String? caminho = await ref
          .read(selectorImagemProvider)
          .escolherDaGaleria();
      if (caminho != null && mounted) {
        setState(() => _cartazNovo = caminho);
      }
    } on Exception {
      if (mounted) {
        mostrarAviso(
          context,
          'Não foi possível abrir as fotografias. Dá acesso nas definições '
          'e tenta de novo.',
        );
      }
    }
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    if (!(_chave.currentState?.validate() ?? false)) {
      mostrarAviso(
        context,
        'Há campos por corrigir. Vê as mensagens a vermelho.',
      );
      return;
    }
    final String telefone = Validadores.apenasDigitos(_telefone.text);
    final Evento evento = Evento(
      id: _o?.id ?? '',
      cidade: _cidade,
      titulo: _titulo.text.trim(),
      descricao: _descricao.text.trim(),
      localNome: _local.text.trim(),
      inicio: _inicio,
      fim: _fim,
      cartazCaminho: _o?.cartazCaminho,
      cartazUrl: _o?.cartazUrl,
      organizadorNome: _organizador.text.trim(),
      organizadorTelefone: telefone.isEmpty ? null : telefone,
      comissaoPercentual: RegrasEvento.lerValor(_comissao.text) ?? 8,
      taxaPagaPeloCliente: _taxaPeloCliente,
      estado: _o?.estado ?? EstadoEvento.rascunho,
      tipos: <TipoBilhete>[
        for (int i = 0; i < _tipos.length; i++)
          TipoBilhete(
            id: _tipos[i].id,
            nome: _tipos[i].nome.text.trim(),
            precoMt: RegrasEvento.lerValor(_tipos[i].preco.text) ?? 0,
            lotacao: int.tryParse(_tipos[i].lotacao.text.trim()),
            ordem: i,
          ),
      ],
    );
    setState(() => _aGuardar = true);
    try {
      final Evento guardado = await ref
          .read(controladorGestaoEventosProvider.notifier)
          .guardar(evento, cartazLocal: _cartazNovo);
      if (!mounted) {
        return;
      }
      final GoRouter roteador = GoRouter.of(context);
      mostrarAviso(context, 'Evento guardado.');
      if (_o == null) {
        roteador.pushReplacement(Rotas.adminEvento(guardado.id));
      } else {
        roteador.pop();
      }
    } on ExcecaoEventos catch (e) {
      if (mounted) {
        setState(() => _aGuardar = false);
        mostrarAviso(context, e.mensagem);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final DateTime? fim = _fim;
    return Scaffold(
      appBar: AppBar(
        title: Text(_o == null ? 'Criar evento' : 'Editar evento'),
      ),
      body: Form(
        key: _chave,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: <Widget>[
            InkWell(
              borderRadius: BorderRadius.circular(TemaApp.raio),
              onTap: _escolherCartaz,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(TemaApp.raio),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      CartazEvento(endereco: _cartazNovo ?? _o?.cartazUrl),
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: FilledButton.tonalIcon(
                            onPressed: _escolherCartaz,
                            icon: const Icon(Icons.image_outlined),
                            label: Text(
                              _cartazNovo == null && _o?.cartazUrl == null
                                  ? 'Escolher cartaz'
                                  : 'Trocar cartaz',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            CampoTexto(
              rotulo: 'Nome do evento',
              controlador: _titulo,
              validador: RegrasEvento.validarTitulo,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descricao,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<Cidade>(
              segments: <ButtonSegment<Cidade>>[
                for (final Cidade c in Cidade.values)
                  ButtonSegment<Cidade>(value: c, label: Text(c.nome)),
              ],
              selected: <Cidade>{_cidade},
              onSelectionChanged: (Set<Cidade> s) =>
                  setState(() => _cidade = s.first),
            ),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Local',
              controlador: _local,
              dica: 'Bar da Praia, Vilankulos',
              validador: RegrasEvento.validarLocal,
            ),
            const SizedBox(height: 12),
            _CampoData(
              rotulo: 'Início',
              valor: formatarDataEvento(_inicio),
              aoTocar: () async {
                final DateTime? d = await _escolherData(_inicio);
                if (d != null) {
                  setState(() => _inicio = d);
                }
              },
            ),
            const SizedBox(height: 12),
            _CampoData(
              rotulo: 'Fim (opcional)',
              valor: fim == null
                  ? 'Sem fim marcado (6 horas)'
                  : formatarDataEvento(fim),
              aoTocar: () async {
                final DateTime? d = await _escolherData(
                  fim ?? _inicio.add(const Duration(hours: 6)),
                );
                if (d != null) {
                  setState(() => _fim = d);
                }
              },
              aoLimpar: fim == null ? null : () => setState(() => _fim = null),
            ),
            const SizedBox(height: 32),
            Text('Organizador', style: textos.titleMedium),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Nome do organizador',
              controlador: _organizador,
              validador: RegrasEvento.validarOrganizador,
            ),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Telefone (opcional, os clientes veem)',
              controlador: _telefone,
              prefixo: Validadores.indicativo,
              teclado: TextInputType.phone,
              validador: (String? v) => (v ?? '').trim().isEmpty
                  ? null
                  : Validadores.validarTelefone(v),
              formatadores: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
            ),
            const SizedBox(height: 32),
            Text('Comissão da All with us', style: textos.titleMedium),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Percentagem',
              controlador: _comissao,
              sufixo: const Padding(
                padding: EdgeInsets.only(right: 16),
                child: Text('%'),
              ),
              teclado: const TextInputType.numberWithOptions(decimal: true),
              validador: RegrasEvento.validarComissao,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _taxaPeloCliente,
              onChanged: (bool v) => setState(() => _taxaPeloCliente = v),
              title: const Text('O cliente paga a comissão'),
              subtitle: Text(
                _taxaPeloCliente
                    ? 'Soma-se ao preço como "taxa de serviço". O organizador '
                          'recebe o preço inteiro.'
                    : 'O cliente paga só o preço. A comissão sai do que o '
                          'organizador recebe.',
              ),
            ),
            const SizedBox(height: 24),
            Text('Bilhetes', style: textos.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Preço 0 = grátis (convite). Lugares vazio = sem limite.',
              style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final _LinhaTipo t in _tipos)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            CampoTexto(
                              rotulo: 'Tipo',
                              controlador: t.nome,
                              validador: (String? v) => (v ?? '').trim().isEmpty
                                  ? 'Escreve o nome do tipo.'
                                  : null,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: CampoTexto(
                                    rotulo: 'Preço (MT)',
                                    controlador: t.preco,
                                    teclado: TextInputType.number,
                                    validador: RegrasEvento.validarPreco,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: CampoTexto(
                                    rotulo: 'Lugares',
                                    controlador: t.lotacao,
                                    teclado: TextInputType.number,
                                    validador: RegrasEvento.validarLotacao,
                                    formatadores: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tirar este tipo',
                        onPressed: _tipos.length == 1
                            ? null
                            : () => setState(() {
                                _tipos.remove(t);
                                t.dispose();
                              }),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _tipos.add(_LinhaTipo(null)..nome.text = '')),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Acrescentar tipo de bilhete'),
            ),
            const SizedBox(height: 32),
            BotaoPrincipal(
              texto: 'Guardar',
              aCarregar: _aGuardar,
              aoPremir: _guardar,
            ),
            if (_o == null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'Fica em rascunho até carregares em "Publicar".',
                textAlign: TextAlign.center,
                style: textos.bodySmall?.copyWith(
                  color: cores.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CampoData extends StatelessWidget {
  const _CampoData({
    required this.rotulo,
    required this.valor,
    required this.aoTocar,
    this.aoLimpar,
  });

  final String rotulo;
  final String valor;
  final VoidCallback aoTocar;
  final VoidCallback? aoLimpar;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
      onTap: aoTocar,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: rotulo,
          suffixIcon: aoLimpar == null
              ? const Icon(Icons.event_rounded)
              : IconButton(
                  tooltip: 'Tirar o fim',
                  onPressed: aoLimpar,
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
        child: Text(valor),
      ),
    );
  }
}
