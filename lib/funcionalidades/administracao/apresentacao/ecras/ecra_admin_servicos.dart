import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/inicio/dados/repositorio_servicos.dart';
import 'package:project_x/funcionalidades/inicio/dominio/servico.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/icones_servico.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

/// Que serviços aparecem em cada cidade e quais já abrem. As alterações
/// aparecem logo na grelha do Início de toda a gente.
class EcraAdminServicos extends ConsumerStatefulWidget {
  const EcraAdminServicos({super.key});

  @override
  ConsumerState<EcraAdminServicos> createState() => _EcraAdminServicosState();
}

class _EcraAdminServicosState extends ConsumerState<EcraAdminServicos> {
  Cidade _cidade = Cidade.vilankulos;

  Future<void> _alterar(ServicoNaCidade novo) async {
    final String? erro = await ref
        .read(catalogoServicosProvider.notifier)
        .alterar(novo);
    if (erro != null && mounted) {
      mostrarAviso(context, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<ServicoNaCidade>> catalogo = ref.watch(
      catalogoServicosProvider,
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Serviços por cidade')),
      body: SafeArea(
        top: false,
        child: catalogo.when(
          skipLoadingOnRefresh: false,
          loading: () =>
              const IndicadorCarregamento(mensagem: 'A carregar os serviços'),
          error: (Object erro, StackTrace _) => Padding(
            padding: const EdgeInsets.all(24),
            child: EstadoVazio(
              icone: Icons.cloud_off_rounded,
              titulo: 'Não foi possível carregar os serviços',
              descricao: '$erro',
              textoAcao: 'Tentar de novo',
              aoTocarAcao: ref
                  .read(catalogoServicosProvider.notifier)
                  .recarregar,
            ),
          ),
          data: (List<ServicoNaCidade> todos) {
            final List<ServicoNaCidade> daCidade = ServicoNaCidade.daCidade(
              todos,
              _cidade,
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: <Widget>[
                SegmentedButton<Cidade>(
                  segments: <ButtonSegment<Cidade>>[
                    for (final Cidade cidade in Cidade.values)
                      ButtonSegment<Cidade>(
                        value: cidade,
                        label: Text(cidade.nome),
                      ),
                  ],
                  selected: <Cidade>{_cidade},
                  showSelectedIcon: false,
                  onSelectionChanged: (Set<Cidade> escolha) =>
                      setState(() => _cidade = escolha.first),
                ),
                const SizedBox(height: 12),
                Text(
                  '"Mostrar" põe o serviço na grelha de ${_cidade.nome}. '
                  '"Aberto" deixa as pessoas usá-lo; fechado aparece como '
                  '"Em breve". Só se abre um serviço que já tenha ecrãs.',
                  style: textos.bodySmall?.copyWith(
                    color: cores.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                for (final ServicoNaCidade entrada in daCidade) ...<Widget>[
                  _CartaoServicoAdmin(entrada: entrada, aoAlterar: _alterar),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CartaoServicoAdmin extends StatelessWidget {
  const _CartaoServicoAdmin({required this.entrada, required this.aoAlterar});

  final ServicoNaCidade entrada;
  final ValueChanged<ServicoNaCidade> aoAlterar;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final Servico servico = entrada.servico;
    final String estado = !entrada.visivel
        ? 'Escondido em ${entrada.cidade.nome}'
        : entrada.abre
        ? 'Visível e aberto'
        : 'Visível como "Em breve"';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: CoresApp.marinho,
                    borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
                    border: Border.all(
                      color: CoresApp.destaque.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Icon(
                    servico.icone,
                    size: 20,
                    color: CoresApp.destaque,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        servico.nome,
                        style: textos.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        estado,
                        style: textos.bodySmall?.copyWith(
                          color: cores.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: const EdgeInsets.only(left: 52),
              dense: true,
              title: const Text('Mostrar'),
              value: entrada.visivel,
              onChanged: (bool valor) =>
                  aoAlterar(entrada.copiarCom(visivel: valor)),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.only(left: 52),
              dense: true,
              title: const Text('Aberto'),
              subtitle: servico.temEcras
                  ? null
                  : const Text('Ainda sem ecrãs: fica "Em breve"'),
              value: entrada.disponivel && servico.temEcras,
              onChanged: servico.temEcras && entrada.visivel
                  ? (bool valor) =>
                        aoAlterar(entrada.copiarCom(disponivel: valor))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
