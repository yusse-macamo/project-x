import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/partilhado/widgets/qr_bilhete.dart';

/// Os bilhetes de um lote em cartões brancos, prontos a imprimir a partir
/// do browser (Ctrl+P) e a recortar.
class EcraImprimirLote extends ConsumerWidget {
  const EcraImprimirLote({
    required this.eventoId,
    required this.loteId,
    super.key,
  });

  final String eventoId;
  final String loteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<BilhetePapel>> bilhetes = ref.watch(
      bilhetesDoLoteProvider(loteId),
    );
    final Evento? evento = ref.watch(eventoProvider(eventoId)).valueOrNull;
    return Scaffold(
      backgroundColor: CoresApp.branco,
      appBar: AppBar(
        title: Text('${bilhetes.valueOrNull?.length ?? ''} bilhetes'.trim()),
      ),
      body: bilhetes.when(
        loading: () => const IndicadorCarregamento(),
        error: (Object erro, StackTrace _) => Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível carregar o lote',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () => ref.invalidate(bilhetesDoLoteProvider(loteId)),
          ),
        ),
        data: (List<BilhetePapel> lista) => CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Text(
                  kIsWeb
                      ? 'Para imprimir, carrega em Ctrl+P (ou Cmd+P no Mac). '
                            'Cada código só dá uma entrada.'
                      : 'Para imprimir, abre a app no browser de um '
                            'computador e carrega em Ctrl+P.',
                  style: const TextStyle(color: CoresApp.textoSecundarioClaro),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 260,
                  mainAxisExtent: 330,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: lista.length,
                itemBuilder: (BuildContext _, int i) =>
                    _CartaoPapel(bilhete: lista[i], evento: evento),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartaoPapel extends StatelessWidget {
  const _CartaoPapel({required this.bilhete, required this.evento});

  final BilhetePapel bilhete;
  final Evento? evento;

  @override
  Widget build(BuildContext context) {
    final Evento? e = evento;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CoresApp.branco,
        border: Border.all(color: CoresApp.bordaClaro),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            Text(
              e?.titulo ?? '',
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: CoresApp.marinho,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
            if (e != null)
              Text(
                formatarDataEvento(e.inicio),
                style: const TextStyle(
                  color: CoresApp.textoSecundarioClaro,
                  fontSize: 12,
                ),
              ),
            const Spacer(),
            QrBilhete(codigo: bilhete.codigo, tamanho: 170),
            const Spacer(),
            Text(
              formatarCodigoBilhete(bilhete.codigo),
              style: const TextStyle(
                color: CoresApp.marinho,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w900,
                fontSize: 17,
                letterSpacing: 1.5,
              ),
            ),
            Text(
              '${bilhete.tipoNome.toUpperCase()} · All with us',
              style: const TextStyle(
                color: CoresApp.textoSecundarioClaro,
                fontSize: 11,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
