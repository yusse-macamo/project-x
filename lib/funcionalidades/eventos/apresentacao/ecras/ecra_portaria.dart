import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Os eventos em que esta conta pode validar bilhetes (porteiro ou admin).
class EcraPortaria extends ConsumerWidget {
  const EcraPortaria({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Evento>> eventos = ref.watch(
      eventosParaValidarProvider,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Validar bilhetes')),
      body: eventos.when(
        loading: () =>
            const IndicadorCarregamento(mensagem: 'A carregar os eventos'),
        error: (Object erro, StackTrace _) => Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível carregar os eventos',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () => ref.invalidate(eventosParaValidarProvider),
          ),
        ),
        data: (List<Evento> lista) => lista.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: EstadoVazio(
                  icone: Icons.door_front_door_outlined,
                  titulo: 'Sem eventos para validar',
                  descricao:
                      'Quando um administrador te puser como porteiro de um '
                      'evento, ele aparece aqui.',
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                itemCount: lista.length,
                separatorBuilder: (BuildContext _, int _) =>
                    const SizedBox(height: 8),
                itemBuilder: (BuildContext context, int i) => Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.qr_code_scanner_rounded),
                    title: Text(lista[i].titulo),
                    subtitle: Text(
                      '${formatarDataEvento(lista[i].inicio)} · '
                      '${lista[i].localNome}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push(
                      Rotas.validarEvento(lista[i].id),
                      extra: lista[i].titulo,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
