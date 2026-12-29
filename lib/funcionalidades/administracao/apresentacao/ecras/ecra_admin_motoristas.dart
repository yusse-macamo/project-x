import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/administracao/apresentacao/controladores/controladores_administracao.dart';
import 'package:project_x/funcionalidades/administracao/dominio/administracao.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/dialogo_confirmacao.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

class EcraAdminMotoristas extends ConsumerWidget {
  const EcraAdminMotoristas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CadastroPendente>> pendentes = ref.watch(
      controladorCadastrosPendentesProvider,
    );
    final ControladorCadastrosPendentes controlador = ref.read(
      controladorCadastrosPendentesProvider.notifier,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Motoristas')),
      body: SafeArea(
        top: false,
        child: pendentes.when(
          skipLoadingOnRefresh: false,
          loading: () =>
              const IndicadorCarregamento(mensagem: 'A carregar os cadastros'),
          error: (Object erro, StackTrace _) => Padding(
            padding: const EdgeInsets.all(24),
            child: EstadoVazio(
              icone: Icons.cloud_off_rounded,
              titulo: 'Não foi possível carregar os cadastros',
              descricao: '$erro',
              textoAcao: 'Tentar de novo',
              aoTocarAcao: controlador.recarregar,
            ),
          ),
          data: (List<CadastroPendente> lista) {
            if (lista.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: EstadoVazio(
                  icone: Icons.verified_rounded,
                  titulo: 'Nenhum cadastro à espera',
                  descricao:
                      'Quando um motorista enviar o cadastro, aparece aqui '
                      'para aprovares ou rejeitares.',
                  textoAcao: 'Atualizar',
                  aoTocarAcao: controlador.recarregar,
                ),
              );
            }
            return RefreshIndicator(
              onRefresh: controlador.recarregar,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                itemCount: lista.length + 1,
                separatorBuilder: (BuildContext context, int i) =>
                    const SizedBox(height: 12),
                itemBuilder: (BuildContext context, int i) {
                  if (i == 0) {
                    return Text(
                      '${lista.length} à espera de decisão',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    );
                  }
                  final CadastroPendente cadastro = lista[i - 1];
                  return Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        child: Text(cadastro.nome.characters.first),
                      ),
                      title: Text(cadastro.nome),
                      subtitle: Text(
                        '${cadastro.nomeVeiculo} · '
                        '${cadastro.matricula ?? 'sem placa'}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _abrirDetalhe(context, cadastro),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  void _abrirDetalhe(BuildContext context, CadastroPendente cadastro) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext context) => _DetalheCadastro(cadastro: cadastro),
    );
  }
}

class _DetalheCadastro extends ConsumerStatefulWidget {
  const _DetalheCadastro({required this.cadastro});

  final CadastroPendente cadastro;

  @override
  ConsumerState<_DetalheCadastro> createState() => _DetalheCadastroState();
}

class _DetalheCadastroState extends ConsumerState<_DetalheCadastro> {
  bool _aProcessar = false;

  Future<void> _decidir({required bool aprovar}) async {
    String? motivo;
    if (aprovar) {
      final bool confirmado = await mostrarDialogoConfirmacao(
        context,
        titulo: 'Aprovar ${widget.cadastro.nome}?',
        mensagem:
            'Fica logo a poder receber pedidos de viagem como '
            '${widget.cadastro.nomeVeiculo.toLowerCase()}.',
        rotuloConfirmar: 'Aprovar',
      );
      if (!confirmado) {
        return;
      }
    } else {
      motivo = await showDialog<String>(
        context: context,
        builder: (BuildContext context) => const _DialogoMotivo(),
      );
      if (motivo == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    setState(() => _aProcessar = true);
    final String? erro = await ref
        .read(controladorCadastrosPendentesProvider.notifier)
        .decidir(id: widget.cadastro.id, aprovar: aprovar, motivo: motivo);
    if (!mounted) {
      return;
    }
    setState(() => _aProcessar = false);
    if (erro != null) {
      mostrarAviso(context, erro);
      return;
    }
    // O aviso fica no ecrã da lista: o contexto da folha deixa de existir.
    final ScaffoldMessengerState avisos = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    avisos.showSnackBar(
      SnackBar(
        content: Text(
          aprovar
              ? '${widget.cadastro.nome} foi aprovado.'
              : 'Cadastro rejeitado. O motorista vai ver o motivo.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CadastroPendente c = widget.cadastro;
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final DateTime? quando = c.submetidoEm;

    Widget linha(String rotulo, String? valor) {
      if (valor == null || valor.isEmpty) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 110,
              child: Text(
                rotulo,
                style: textos.bodyMedium?.copyWith(
                  color: cores.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(child: Text(valor, style: textos.bodyMedium)),
          ],
        ),
      );
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (BuildContext context, ScrollController rolagem) {
        return ListView(
          controller: rolagem,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: <Widget>[
            Text(c.nome, style: textos.headlineSmall),
            const SizedBox(height: 4),
            Text(
              c.nomeVeiculo,
              style: textos.titleMedium?.copyWith(color: cores.primary),
            ),
            const SizedBox(height: 24),
            linha('Email', c.email),
            linha(
              'Telemóvel',
              c.telefone == null || c.telefone!.isEmpty
                  ? null
                  : Validadores.formatarTelefone(c.telefone!),
            ),
            linha('Placa', c.matricula),
            linha('Cor', c.cor),
            linha('Marca', c.marca),
            linha('Modelo', c.modelo),
            linha(
              'Enviado em',
              quando == null
                  ? null
                  : '${quando.day.toString().padLeft(2, '0')}/'
                        '${quando.month.toString().padLeft(2, '0')}/'
                        '${quando.year} às '
                        '${quando.hour.toString().padLeft(2, '0')}:'
                        '${quando.minute.toString().padLeft(2, '0')}',
            ),
            const SizedBox(height: 24),
            Text(
              'Fotografias',
              style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            for (final MapEntry<String, String?> foto in c.fotos.entries) ...[
              _Fotografia(
                titulo: CadastroPendente.nomeDocumento(foto.key),
                url: foto.value,
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 24),
            BotaoPrincipal(
              texto: 'Aprovar',
              icone: Icons.check_rounded,
              aCarregar: _aProcessar,
              aoPremir: () => _decidir(aprovar: true),
            ),
            const SizedBox(height: 12),
            BotaoSecundario(
              texto: 'Rejeitar',
              icone: Icons.close_rounded,
              aoPremir: _aProcessar ? null : () => _decidir(aprovar: false),
            ),
          ],
        );
      },
    );
  }
}

class _Fotografia extends StatelessWidget {
  const _Fotografia({required this.titulo, required this.url});

  final String titulo;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    final TextTheme textos = Theme.of(context).textTheme;
    final String? endereco = url;

    Widget semImagem(String texto) => ColoredBox(
      color: cores.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.image_outlined, color: cores.onSurfaceVariant),
            const SizedBox(height: 4),
            Text(
              texto,
              style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(titulo, style: textos.labelLarge),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: endereco == null
                ? semImagem('Sem fotografia no modo de teste')
                : Image.network(
                    endereco,
                    fit: BoxFit.cover,
                    loadingBuilder:
                        (
                          BuildContext context,
                          Widget filho,
                          ImageChunkEvent? progresso,
                        ) => progresso == null
                        ? filho
                        : const Center(child: CircularProgressIndicator()),
                    errorBuilder:
                        (BuildContext context, Object erro, StackTrace? _) =>
                            semImagem(
                              'Não foi possível abrir. Fecha e abre de novo.',
                            ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _DialogoMotivo extends StatefulWidget {
  const _DialogoMotivo();

  @override
  State<_DialogoMotivo> createState() => _DialogoMotivoState();
}

class _DialogoMotivoState extends State<_DialogoMotivo> {
  final TextEditingController _motivo = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  void _rejeitar() {
    if (_motivo.text.trim().isEmpty) {
      setState(
        () => _erro = 'Escreve o motivo para o motorista saber o que corrigir.',
      );
      return;
    }
    Navigator.of(context).pop(_motivo.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rejeitar cadastro'),
      content: TextField(
        controller: _motivo,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: 'Ex.: a fotografia da placa está desfocada.',
          errorText: _erro,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _rejeitar,
          child: const Text('Rejeitar'),
        ),
      ],
    );
  }
}
