import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/controladores/controlador_inicio.dart';
import 'package:project_x/partilhado/widgets/icones_servico.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/widgets/seletor_cidade.dart';
import 'package:project_x/funcionalidades/inicio/dados/repositorio_servicos.dart';
import 'package:project_x/funcionalidades/inicio/dominio/servico.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/fundo_vilankulos.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';

class AbaServicos extends ConsumerStatefulWidget {
  const AbaServicos({required this.aoAbrirEu, super.key});

  final VoidCallback aoAbrirEu;

  @override
  ConsumerState<AbaServicos> createState() => _AbaServicosState();
}

class _AbaServicosState extends ConsumerState<AbaServicos> {
  late final TextEditingController _pesquisa = TextEditingController(
    text: ref.read(controladorInicioProvider).pesquisa,
  );

  @override
  void dispose() {
    _pesquisa.dispose();
    super.dispose();
  }

  void _limparPesquisa() {
    _pesquisa.clear();
    ref.read(controladorInicioProvider.notifier).pesquisar('');
  }

  void _abrir(ServicoNaCidade entrada) {
    FocusScope.of(context).unfocus();
    final bool abriu = ref
        .read(controladorInicioProvider.notifier)
        .abrirServico(entrada);
    if (!abriu) {
      _mostrarEmBreve(entrada.servico);
    }
  }

  void _mostrarEmBreve(Servico servico) {
    final Cidade cidade = ref.read(controladorInicioProvider).cidade;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext context) {
        final TextTheme textos = Theme.of(context).textTheme;
        final ColorScheme cores = Theme.of(context).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _IconeServico(servico: servico, tamanho: 56),
                const SizedBox(height: 16),
                Text(servico.nome, style: textos.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Em breve. Estamos a preparar este serviço em '
                  '${cidade.nome}. Avisamos-te quando estiver pronto.',
                  textAlign: TextAlign.center,
                  style: textos.bodyLarge?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                BotaoSecundario(
                  texto: 'Fechar',
                  aoPremir: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final EstadoInicio estado = ref.watch(controladorInicioProvider);
    final String? nome = ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao e) => e.utilizador?.primeiroNome,
      ),
    );
    final AsyncValue<List<ServicoNaCidade>> catalogo = ref.watch(
      catalogoServicosProvider,
    );
    final List<ServicoNaCidade> visiveis = ServicoNaCidade.visiveis(
      catalogo.valueOrNull ?? const <ServicoNaCidade>[],
      estado.cidade,
      estado.pesquisa,
    );
    final bool aPesquisar = estado.pesquisa.trim().isNotEmpty;
    final ServicoNaCidade? destaque = aPesquisar || visiveis.isEmpty
        ? null
        : visiveis.first;
    final List<ServicoNaCidade> grelha = destaque == null
        ? visiveis
        : visiveis.skip(1).toList();
    final TextTheme textos = Theme.of(context).textTheme;

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: _Cabecalho(
            cidade: estado.cidade,
            nome: nome,
            pesquisa: _pesquisa,
            aoPesquisar: ref.read(controladorInicioProvider.notifier).pesquisar,
            aoLimpar: _limparPesquisa,
            aoMudarCidade: () => mostrarSeletorCidade(context, ref),
            aoAbrirEu: widget.aoAbrirEu,
          ),
        ),
        if (catalogo.isLoading && !catalogo.hasValue)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(24, 24, 24, 32),
            sliver: SliverToBoxAdapter(child: _EsqueletoServicos()),
          )
        else if (catalogo.hasError && !catalogo.hasValue)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: EstadoVazio(
                icone: Icons.cloud_off_rounded,
                titulo: 'Não foi possível carregar os serviços',
                descricao: '${catalogo.error}',
                textoAcao: 'Tentar de novo',
                aoTocarAcao: ref
                    .read(catalogoServicosProvider.notifier)
                    .recarregar,
              ),
            ),
          )
        else if (visiveis.isEmpty && !aPesquisar)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            sliver: SliverToBoxAdapter(
              child: _NotaMaisServicos(cidade: estado.cidade),
            ),
          )
        else if (visiveis.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: EstadoVazio(
                icone: Icons.search_off_rounded,
                titulo: 'Nenhum serviço encontrado',
                descricao:
                    'Não há nenhum serviço com "${estado.pesquisa.trim()}" em '
                    '${estado.cidade.nome}. Tenta outra palavra.',
                textoAcao: 'Limpar pesquisa',
                aoTocarAcao: _limparPesquisa,
              ),
            ),
          )
        else ...<Widget>[
          if (destaque != null) ...<Widget>[
            _tituloSeccao('Em destaque', textos),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverToBoxAdapter(
                child: _CartaoDestaque(
                  entrada: destaque,
                  aoTocar: () => _abrir(destaque),
                ),
              ),
            ),
          ],
          if (grelha.isNotEmpty) ...<Widget>[
            _tituloSeccao(aPesquisar ? 'Resultados' : 'Serviços', textos),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              sliver: SliverToBoxAdapter(
                child: _PainelServicos(servicos: grelha, aoAbrir: _abrir),
              ),
            ),
          ] else if (!aPesquisar)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              sliver: SliverToBoxAdapter(
                child: _NotaMaisServicos(cidade: estado.cidade),
              ),
            )
          else
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ],
    );
  }

  Widget _tituloSeccao(String titulo, TextTheme textos) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      sliver: SliverToBoxAdapter(
        child: Text(
          titulo,
          style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({
    required this.cidade,
    required this.nome,
    required this.pesquisa,
    required this.aoPesquisar,
    required this.aoLimpar,
    required this.aoMudarCidade,
    required this.aoAbrirEu,
  });

  final Cidade cidade;
  final String? nome;
  final TextEditingController pesquisa;
  final ValueChanged<String> aoPesquisar;
  final VoidCallback aoLimpar;
  final VoidCallback aoMudarCidade;
  final VoidCallback aoAbrirEu;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final String? primeiroNome = nome;
    final String inicial = primeiroNome == null || primeiroNome.isEmpty
        ? '?'
        : primeiroNome.characters.first.toUpperCase();

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: cidade == Cidade.vilankulos
                ? const FundoVilankulos()
                : const ColoredBox(color: CoresApp.marinho),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    CoresApp.marinho.withValues(alpha: 0.96),
                    CoresApp.marinho.withValues(alpha: 0.55),
                    CoresApp.marinho.withValues(alpha: 0.92),
                  ],
                  stops: const <double>[0, 0.55, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const EmblemaAllWithUs(tamanho: 32),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'All with us',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: CoresApp.branco,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      _BotaoCidade(cidade: cidade, aoTocar: aoMudarCidade),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Abrir o teu perfil',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: aoAbrirEu,
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: CoresApp.destaque,
                            child: Text(
                              inicial,
                              style: const TextStyle(
                                color: CoresApp.marinho,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  if (primeiroNome != null && primeiroNome.isNotEmpty)
                    Text(
                      'Olá, $primeiroNome',
                      style: textos.titleMedium?.copyWith(
                        color: CoresApp.destaque,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Descobre ${cidade.nome}',
                    style: textos.headlineSmall?.copyWith(
                      color: CoresApp.branco,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tudo o que precisas, num só lugar.',
                    style: textos.bodyMedium?.copyWith(
                      color: CoresApp.branco.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _CampoPesquisa(
                    controlador: pesquisa,
                    aoMudar: aoPesquisar,
                    aoLimpar: aoLimpar,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BotaoCidade extends StatelessWidget {
  const _BotaoCidade({required this.cidade, required this.aoTocar});

  final Cidade cidade;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CoresApp.branco.withValues(alpha: 0.12),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.location_on_rounded,
                size: 16,
                color: CoresApp.destaque,
              ),
              const SizedBox(width: 4),
              Text(
                cidade.nome,
                style: const TextStyle(
                  color: CoresApp.branco,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: CoresApp.branco,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CampoPesquisa extends StatelessWidget {
  const _CampoPesquisa({
    required this.controlador,
    required this.aoMudar,
    required this.aoLimpar,
  });

  final TextEditingController controlador;
  final ValueChanged<String> aoMudar;
  final VoidCallback aoLimpar;

  @override
  Widget build(BuildContext context) {
    final OutlineInputBorder borda = OutlineInputBorder(
      borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
      borderSide: BorderSide.none,
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controlador,
      builder: (BuildContext context, TextEditingValue valor, Widget? _) {
        return TextField(
          controller: controlador,
          onChanged: aoMudar,
          textInputAction: TextInputAction.search,
          style: const TextStyle(color: CoresApp.marinho),
          cursorColor: CoresApp.marinho,
          decoration: InputDecoration(
            hintText: 'O que procuras?',
            hintStyle: const TextStyle(color: CoresApp.textoSecundarioClaro),
            filled: true,
            fillColor: CoresApp.branco,
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: CoresApp.marinho,
            ),
            suffixIcon: valor.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpar pesquisa',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: CoresApp.marinho,
                    ),
                    onPressed: aoLimpar,
                  ),
            border: borda,
            enabledBorder: borda,
            focusedBorder: borda.copyWith(
              borderSide: const BorderSide(color: CoresApp.destaque, width: 2),
            ),
          ),
        );
      },
    );
  }
}

class _IconeServico extends StatelessWidget {
  const _IconeServico({required this.servico, this.tamanho = 48});

  final Servico servico;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: CoresApp.marinho,
        borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
        border: Border.all(color: CoresApp.destaque.withValues(alpha: 0.4)),
      ),
      child: ShaderMask(
        shaderCallback: (Rect area) => gradienteDourado.createShader(area),
        child: Icon(servico.icone, size: tamanho * 0.5, color: CoresApp.branco),
      ),
    );
  }
}

class _CartaoDestaque extends StatelessWidget {
  const _CartaoDestaque({required this.entrada, required this.aoTocar});

  final ServicoNaCidade entrada;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final Servico servico = entrada.servico;
    return Material(
      color: CoresApp.marinho,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TemaApp.raio),
        side: BorderSide(color: CoresApp.destaque.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              _IconeServico(servico: servico, tamanho: 48),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      servico.nome,
                      style: textos.titleMedium?.copyWith(
                        color: CoresApp.branco,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      servico.descricao,
                      style: textos.bodyMedium?.copyWith(
                        color: CoresApp.branco.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: gradienteDourado,
                  borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
                ),
                child: Text(
                  entrada.abre ? 'Abrir' : 'Em breve',
                  style: const TextStyle(
                    color: CoresApp.marinho,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Painel único com os serviços em 4 colunas, como o do WeChat.
class _PainelServicos extends StatelessWidget {
  const _PainelServicos({required this.servicos, required this.aoAbrir});

  final List<ServicoNaCidade> servicos;
  final ValueChanged<ServicoNaCidade> aoAbrir;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
      decoration: BoxDecoration(
        color: cores.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(color: cores.outline),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints limites) {
          final double largura = limites.maxWidth / 4;
          return Wrap(
            runSpacing: 16,
            children: <Widget>[
              for (final ServicoNaCidade entrada in servicos)
                SizedBox(
                  width: largura,
                  child: _ItemServico(
                    entrada: entrada,
                    aoTocar: () => aoAbrir(entrada),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ItemServico extends StatelessWidget {
  const _ItemServico({required this.entrada, required this.aoTocar});

  final ServicoNaCidade entrada;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final Servico servico = entrada.servico;
    return Semantics(
      button: true,
      label: entrada.abre ? servico.nome : '${servico.nome}, em breve',
      excludeSemantics: true,
      child: InkWell(
        onTap: aoTocar,
        borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Column(
            children: <Widget>[
              _IconeServico(servico: servico),
              const SizedBox(height: 8),
              Text(
                servico.nome,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textos.labelMedium?.copyWith(
                  color: cores.onSurface,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              if (!entrada.abre)
                Text(
                  'Em breve',
                  style: textos.labelSmall?.copyWith(
                    color: cores.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotaMaisServicos extends StatelessWidget {
  const _NotaMaisServicos({required this.cidade});

  final Cidade cidade;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(color: cores.outline),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.auto_awesome_rounded, color: cores.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Mais serviços vão chegar a ${cidade.nome}. Avisamos-te '
              'quando estiverem prontos.',
              style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// Blocos cinzentos a pulsar enquanto os serviços carregam, no lugar da
/// grelha (como no WeChat), em vez de um círculo a rodar.
class _EsqueletoServicos extends StatefulWidget {
  const _EsqueletoServicos();

  @override
  State<_EsqueletoServicos> createState() => _EsqueletoServicosState();
}

class _EsqueletoServicosState extends State<_EsqueletoServicos>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animacao = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _animacao.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    Widget bloco(double largura, double altura, double raio) => Container(
      width: largura,
      height: altura,
      decoration: BoxDecoration(
        color: cores.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(raio),
      ),
    );
    return Semantics(
      label: 'A carregar os serviços',
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.45, end: 1).animate(_animacao),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            bloco(120, 16, 6),
            const SizedBox(height: 12),
            bloco(double.infinity, 80, TemaApp.raio),
            const SizedBox(height: 32),
            bloco(90, 16, 6),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[
                for (int i = 0; i < 4; i++)
                  Column(
                    children: <Widget>[
                      bloco(48, 48, TemaApp.raioPequeno),
                      const SizedBox(height: 8),
                      bloco(52, 10, 4),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
