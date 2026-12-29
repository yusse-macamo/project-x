import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';
import 'package:project_x/partilhado/widgets/qr_bilhete.dart';

/// O bilhete para mostrar à porta: QR grande e o código por extenso, para
/// quando a câmara do porteiro não o conseguir ler.
class EcraBilhete extends ConsumerWidget {
  const EcraBilhete({required this.bilheteId, super.key});

  final String bilheteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<Bilhete> bilhete = ref.watch(bilheteProvider(bilheteId));
    return Scaffold(
      backgroundColor: CoresApp.marinho,
      appBar: AppBar(
        backgroundColor: CoresApp.marinho,
        foregroundColor: CoresApp.branco,
        title: const Text('Bilhete'),
      ),
      body: bilhete.when(
        loading: () => const IndicadorCarregamento(),
        error: (Object erro, StackTrace _) => Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível abrir o bilhete',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () => ref.invalidate(controladorMeusBilhetesProvider),
          ),
        ),
        data: (Bilhete b) => _Bilhete(bilhete: b),
      ),
    );
  }
}

class _Bilhete extends StatelessWidget {
  const _Bilhete({required this.bilhete});

  final Bilhete bilhete;

  @override
  Widget build(BuildContext context) {
    final Bilhete b = bilhete;
    final bool valido = !b.encerrado;
    final DateTime? usadoEm = b.encerradoEm;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: CoresApp.branco,
            borderRadius: BorderRadius.circular(TemaApp.raio),
          ),
          child: Column(
            children: <Widget>[
              Text(
                b.eventoTitulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: CoresApp.marinho,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${formatarDataEvento(b.eventoInicio)}\n${b.localNome}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: CoresApp.textoSecundarioClaro),
              ),
              const SizedBox(height: 24),
              Opacity(
                opacity: valido ? 1 : 0.25,
                child: LayoutBuilder(
                  builder: (BuildContext _, BoxConstraints limites) =>
                      QrBilhete(
                        codigo: b.codigo,
                        tamanho: limites.maxWidth.clamp(160, 260) * 0.88,
                      ),
                ),
              ),
              const SizedBox(height: 16),
              SelectableText(
                b.codigoFormatado,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: CoresApp.marinho,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: valido ? CoresApp.destaque : CoresApp.erroClaro,
                  borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
                ),
                child: Text(
                  valido
                      ? (b.quantidade == 1
                            ? b.tipoNome.toUpperCase()
                            : '${b.quantidade} BILHETES · '
                                  '${b.tipoNome.toUpperCase()}')
                      : usadoEm == null
                      ? 'ENTREGUE'
                      : 'ENTREGUE ÀS ${formatarHora(usadoEm)}',
                  style: TextStyle(
                    color: valido ? CoresApp.marinho : CoresApp.erro,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (b.nomes.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: CoresApp.marinhoClaro,
              borderRadius: BorderRadius.circular(TemaApp.raio),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  b.quantidade == 1 ? 'Quem vai' : '${b.quantidade} pessoas',
                  style: const TextStyle(
                    color: CoresApp.destaque,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (int i = 0; i < b.nomes.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${i + 1}. ${b.nomes[i]}',
                      style: const TextStyle(
                        color: CoresApp.branco,
                        fontSize: 16,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        const Text(
          'Mostra este QR à porta. O organizador vê os nomes, entrega-te os '
          'bilhetes e marca-o como entregue: depois disso o QR já não serve. '
          'Não partilhes fotografias do QR.',
          textAlign: TextAlign.center,
          style: TextStyle(color: CoresApp.textoSecundarioEscuro),
        ),
      ],
    );
  }
}
