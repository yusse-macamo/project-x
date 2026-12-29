import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controladores_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Lotes de bilhetes em papel: o organizador vende-os à mão e a comissão de
/// cada um que entrar é descontada no relatório.
class EcraBilhetesPapel extends ConsumerStatefulWidget {
  const EcraBilhetesPapel({required this.eventoId, super.key});

  final String eventoId;

  @override
  ConsumerState<EcraBilhetesPapel> createState() => _EcraBilhetesPapelState();
}

class _EcraBilhetesPapelState extends ConsumerState<EcraBilhetesPapel> {
  TipoBilhete? _tipo;
  int _quantidade = 50;
  bool _aGerar = false;

  Future<void> _gerar(TipoBilhete tipo) async {
    setState(() => _aGerar = true);
    try {
      final String lote = await ref
          .read(controladorGestaoEventosProvider.notifier)
          .gerarLote(
            eventoId: widget.eventoId,
            tipo: tipo,
            quantidade: _quantidade,
          );
      if (mounted) {
        setState(() => _aGerar = false);
        context.push(Rotas.adminEventoLote(widget.eventoId, lote));
      }
    } on ExcecaoEventos catch (e) {
      if (mounted) {
        setState(() => _aGerar = false);
        mostrarAviso(context, e.mensagem);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<Evento> evento = ref.watch(
      eventoProvider(widget.eventoId),
    );
    final AsyncValue<List<LotePapel>> lotes = ref.watch(
      lotesPapelProvider(widget.eventoId),
    );
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    final List<TipoBilhete> tipos =
        evento.valueOrNull?.tipos ?? const <TipoBilhete>[];
    final TipoBilhete? tipo = tipos.contains(_tipo) ? _tipo : tipos.firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Bilhetes em papel')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: <Widget>[
          Text(
            'Cada bilhete tem um QR e um código únicos, validados à porta como '
            'os da app. Os lugares saem da lotação logo ao gerar.',
            style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (evento.isLoading)
            const LinearProgressIndicator()
          else if (tipos.isEmpty)
            const Text('Este evento ainda não tem tipos de bilhete.')
          else ...<Widget>[
            DropdownButtonFormField<TipoBilhete>(
              initialValue: tipo,
              decoration: const InputDecoration(labelText: 'Tipo de bilhete'),
              items: <DropdownMenuItem<TipoBilhete>>[
                for (final TipoBilhete t in tipos)
                  DropdownMenuItem<TipoBilhete>(
                    value: t,
                    child: Text(
                      '${t.nome} · ${t.gratis ? 'grátis' : formatarMt(t.precoMt)}',
                    ),
                  ),
              ],
              onChanged: (TipoBilhete? t) => setState(() => _tipo = t),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(child: Text('Quantidade', style: textos.titleSmall)),
                for (final int n in <int>[10, 50, 100, 200])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text('$n'),
                      selected: _quantidade == n,
                      onSelected: (_) => setState(() => _quantidade = n),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            BotaoPrincipal(
              texto: 'Gerar $_quantidade bilhetes',
              icone: Icons.qr_code_2_rounded,
              aCarregar: _aGerar,
              aoPremir: tipo == null ? null : () => _gerar(tipo),
            ),
          ],
          const SizedBox(height: 32),
          Text('Lotes gerados', style: textos.titleMedium),
          const SizedBox(height: 8),
          ...lotes.when(
            loading: () => <Widget>[const LinearProgressIndicator()],
            error: (Object erro, StackTrace _) => <Widget>[
              EstadoVazio(
                icone: Icons.cloud_off_rounded,
                titulo: 'Não foi possível carregar os lotes',
                descricao: '$erro',
                textoAcao: 'Tentar de novo',
                aoTocarAcao: () =>
                    ref.invalidate(lotesPapelProvider(widget.eventoId)),
              ),
            ],
            data: (List<LotePapel> lista) => lista.isEmpty
                ? <Widget>[
                    Text(
                      'Ainda nenhum.',
                      style: textos.bodyMedium?.copyWith(
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ]
                : <Widget>[
                    for (final LotePapel l in lista)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.print_outlined),
                          title: Text('${l.quantidade} × ${l.tipoNome}'),
                          subtitle: Text(
                            'Gerado a ${formatarData(l.criadoEm)} às '
                            '${formatarHora(l.criadoEm)}',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push(
                            Rotas.adminEventoLote(widget.eventoId, l.id),
                          ),
                        ),
                      ),
                  ],
          ),
        ],
      ),
    );
  }
}
