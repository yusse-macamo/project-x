import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

class EcraAdminEventos extends ConsumerWidget {
  const EcraAdminEventos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Evento>> eventos = ref.watch(todosEventosProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Eventos'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Pagamentos por confirmar',
            icon: const Icon(Icons.payments_outlined),
            onPressed: () => context.push(Rotas.adminPagamentos),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Rotas.adminEventoNovo),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Criar evento'),
      ),
      body: eventos.when(
        skipLoadingOnRefresh: true,
        loading: () =>
            const IndicadorCarregamento(mensagem: 'A carregar os eventos'),
        error: (Object erro, StackTrace _) => Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível carregar os eventos',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () => ref.invalidate(todosEventosProvider),
          ),
        ),
        data: (List<Evento> lista) => lista.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: EstadoVazio(
                  icone: Icons.celebration_outlined,
                  titulo: 'Ainda não há eventos',
                  descricao:
                      'Cria o primeiro evento em nome de um organizador. Fica '
                      'em rascunho até o publicares.',
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(todosEventosProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
                  itemCount: lista.length,
                  separatorBuilder: (BuildContext _, int _) =>
                      const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int i) {
                    final Evento e = lista[i];
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        title: Text(e.titulo),
                        subtitle: Text(
                          '${e.cidade.nome} · ${formatarDataEvento(e.inicio)}'
                          '\n${e.organizadorNome}',
                        ),
                        isThreeLine: true,
                        trailing: EtiquetaEstadoEvento(evento: e),
                        onTap: () => context.push(Rotas.adminEvento(e.id)),
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}

class EtiquetaEstadoEvento extends StatelessWidget {
  const EtiquetaEstadoEvento({required this.evento, super.key});

  final Evento evento;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    final bool terminou = evento.terminou(DateTime.now());
    final (String texto, Color cor) = switch (evento.estado) {
      EstadoEvento.publicado when terminou => ('Terminou', cores.outline),
      EstadoEvento.publicado => ('Publicado', CoresApp.sucesso),
      EstadoEvento.rascunho => ('Rascunho', CoresApp.aviso),
      EstadoEvento.cancelado => ('Cancelado', cores.error),
    };
    return Text(
      texto,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(color: cor, fontWeight: FontWeight.w800),
    );
  }
}
