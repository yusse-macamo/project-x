import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

class EcraMeusBilhetes extends ConsumerWidget {
  const EcraMeusBilhetes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<MeusBilhetes> meus = ref.watch(
      controladorMeusBilhetesProvider,
    );
    final ControladorMeusBilhetes controlador = ref.read(
      controladorMeusBilhetesProvider.notifier,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Os meus bilhetes')),
      body: meus.when(
        skipLoadingOnRefresh: true,
        loading: () =>
            const IndicadorCarregamento(mensagem: 'A carregar os bilhetes'),
        error: (Object erro, StackTrace _) => Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível carregar os bilhetes',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: controlador.recarregar,
          ),
        ),
        data: (MeusBilhetes m) {
          if (m.vazio) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: EstadoVazio(
                icone: Icons.confirmation_number_outlined,
                titulo: 'Ainda não tens bilhetes',
                descricao:
                    'Quando comprares um bilhete em Eventos, fica guardado '
                    'aqui, pronto a mostrar à porta.',
              ),
            );
          }
          final DateTime agora = DateTime.now();
          final List<Bilhete> porVir = m.bilhetesPorVir(agora);
          final List<Bilhete> passados = m.bilhetesPassados(agora);
          return RefreshIndicator(
            onRefresh: () =>
                ref.refresh(controladorMeusBilhetesProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: <Widget>[
                if (m.comprasEmCurso.isNotEmpty) ...<Widget>[
                  const _Titulo('Compras por concluir'),
                  for (final EncomendaBilhetes e in m.comprasEmCurso)
                    _LinhaCompra(encomenda: e),
                  const SizedBox(height: 24),
                ],
                if (porVir.isNotEmpty) ...<Widget>[
                  const _Titulo('Próximos'),
                  for (final Bilhete b in porVir) _LinhaBilhete(bilhete: b),
                  const SizedBox(height: 24),
                ],
                if (m.comprasRecusadas.isNotEmpty) ...<Widget>[
                  const _Titulo('Pagamentos não confirmados'),
                  for (final EncomendaBilhetes e in m.comprasRecusadas)
                    _LinhaCompra(encomenda: e),
                  const SizedBox(height: 24),
                ],
                if (passados.isNotEmpty) ...<Widget>[
                  const _Titulo('Já passaram'),
                  for (final Bilhete b in passados)
                    _LinhaBilhete(bilhete: b, passado: true),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _LinhaCompra extends StatelessWidget {
  const _LinhaCompra({required this.encomenda});

  final EncomendaBilhetes encomenda;

  @override
  Widget build(BuildContext context) {
    final EncomendaBilhetes e = encomenda;
    final bool recusada = e.estado == EstadoEncomenda.rejeitada;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          recusada ? Icons.error_outline_rounded : Icons.hourglass_top_rounded,
          color: recusada ? CoresApp.erro : CoresApp.aviso,
        ),
        title: Text(e.eventoTitulo ?? 'Evento'),
        subtitle: Text(
          '${e.quantidade} × ${e.tipoNome ?? 'Bilhete'} · ${e.estado.nome}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(Rotas.compra(e.id)),
      ),
    );
  }
}

class _LinhaBilhete extends StatelessWidget {
  const _LinhaBilhete({required this.bilhete, this.passado = false});

  final Bilhete bilhete;
  final bool passado;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    final Bilhete b = bilhete;
    final String pessoas = b.quantidade == 1
        ? b.tipoNome
        : '${b.quantidade} × ${b.tipoNome}';
    final String estado = b.encerrado ? '$pessoas · entregue' : pessoas;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: passado || b.encerrado
              ? cores.surfaceContainerHighest
              : CoresApp.destaque,
          foregroundColor: CoresApp.marinho,
          child: const Icon(Icons.qr_code_2_rounded),
        ),
        title: Text(b.eventoTitulo),
        subtitle: Text('${formatarDataEvento(b.eventoInicio)}\n$estado'),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push(Rotas.bilhete(b.id)),
      ),
    );
  }
}
