import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/eventos/apresentacao/controladores/controlador_gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/nucleo/utilitarios/formatadores.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/campo_texto.dart';
import 'package:project_x/partilhado/widgets/elementos_rota.dart';
import 'package:project_x/partilhado/widgets/estado_vazio.dart';
import 'package:project_x/partilhado/widgets/indicador_carregamento.dart';

/// Quanto se vendeu, quanto é da All with us e quanto falta pagar ao
/// organizador.
class EcraRelatorioEvento extends ConsumerWidget {
  const EcraRelatorioEvento({required this.eventoId, super.key});

  final String eventoId;

  Future<void> _registarPagamento(BuildContext context, WidgetRef ref) async {
    final TextEditingController valor = TextEditingController();
    final TextEditingController nota = TextEditingController();
    final bool? registar = await showDialog<bool>(
      context: context,
      builder: (BuildContext contexto) => AlertDialog(
        title: const Text('Pagamento ao organizador'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CampoTexto(
              rotulo: 'Valor (MT)',
              controlador: valor,
              teclado: const TextInputType.numberWithOptions(decimal: true),
              autoFoco: true,
            ),
            const SizedBox(height: 12),
            CampoTexto(
              rotulo: 'Nota (opcional)',
              controlador: nota,
              dica: 'M-Pesa, referência…',
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(contexto).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(contexto).pop(true),
            child: const Text('Registar'),
          ),
        ],
      ),
    );
    final String textoValor = valor.text;
    final String textoNota = nota.text;
    valor.dispose();
    nota.dispose();
    if (registar != true || !context.mounted) {
      return;
    }
    final String? erro = await ref
        .read(controladorGestaoEventosProvider.notifier)
        .registarPagamentoOrganizador(
          eventoId: eventoId,
          valor: textoValor,
          nota: textoNota,
        );
    if (context.mounted) {
      mostrarAviso(context, erro ?? 'Pagamento registado.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<RelatorioEvento> relatorio = ref.watch(
      relatorioEventoProvider(eventoId),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Relatório')),
      body: relatorio.when(
        skipLoadingOnRefresh: true,
        loading: () => const IndicadorCarregamento(),
        error: (Object erro, StackTrace _) => Padding(
          padding: const EdgeInsets.all(24),
          child: EstadoVazio(
            icone: Icons.cloud_off_rounded,
            titulo: 'Não foi possível carregar o relatório',
            descricao: '$erro',
            textoAcao: 'Tentar de novo',
            aoTocarAcao: () =>
                ref.invalidate(relatorioEventoProvider(eventoId)),
          ),
        ),
        data: (RelatorioEvento r) => RefreshIndicator(
          onRefresh: () =>
              ref.refresh(relatorioEventoProvider(eventoId).future),
          child: _Corpo(
            relatorio: r,
            aoRegistar: () => _registarPagamento(context, ref),
          ),
        ),
      ),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo({required this.relatorio, required this.aoRegistar});

  final RelatorioEvento relatorio;
  final VoidCallback aoRegistar;

  @override
  Widget build(BuildContext context) {
    final RelatorioEvento r = relatorio;
    // Só vale a pena dividir quando houve vendas fora do 1.º lote.
    final bool porLote = r.vendasPorLote.any((VendaPorLote v) => v.lote > 1);
    final TextTheme textos = Theme.of(context).textTheme;
    final ColorScheme cores = Theme.of(context).colorScheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: CoresApp.marinho,
            borderRadius: BorderRadius.circular(TemaApp.raio),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Falta pagar ao organizador',
                style: TextStyle(color: CoresApp.textoSecundarioEscuro),
              ),
              Text(
                formatarMt(r.saldoOrganizador),
                style: const TextStyle(
                  color: CoresApp.destaque,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              _Numero('Recebido pela app', formatarMt(r.recebidoApp)),
              _Numero('Comissão All with us', formatarMt(r.comissaoTotal)),
              _Numero('Já pago ao organizador', formatarMt(r.jaPago)),
            ],
          ),
        ),
        if (r.comissaoPapel > 0) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            'Os bilhetes em papel são vendidos pelo organizador, que fica '
            'com o dinheiro: a comissão deles (${formatarMt(r.comissaoPapel)}) '
            'é descontada aqui.',
            style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 12),
        BotaoSecundario(
          texto: 'Registar pagamento ao organizador',
          icone: Icons.add_card_outlined,
          aoPremir: aoRegistar,
        ),
        const SizedBox(height: 32),
        Text('Por tipo de bilhete', style: textos.titleMedium),
        if (porLote) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            'O preço é o do lote à venda agora. As vendas de cada lote '
            'ficam com o preço desse lote.',
            style: textos.bodySmall?.copyWith(color: cores.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 12),
        for (final LinhaRelatorio l in r.linhas)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${l.tipoNome} · ${l.preco == 0 ? 'grátis' : formatarMt(l.preco)}',
                    style: textos.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  _Linha('Vendidos na app', '${l.vendidosApp}'),
                  if (porLote)
                    for (final VendaPorLote v in r.vendasPorLote.where(
                      (VendaPorLote v) => v.tipoNome == l.tipoNome,
                    ))
                      _Linha(
                        '   no ${Evento.nomeLote(v.lote)}',
                        '${v.vendidos} · ${formatarMt(v.recebido)}',
                      ),
                  _Linha('Recebido', formatarMt(l.recebidoApp)),
                  _Linha('Comissão (app)', formatarMt(l.comissaoApp)),
                  _Linha(
                    'Papel (usados / gerados)',
                    '${l.papelUsados} / ${l.papelGerados}',
                  ),
                  _Linha('Entradas à porta', '${l.entradas}'),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text('Pagamentos ao organizador', style: textos.titleMedium),
        const SizedBox(height: 8),
        if (r.pagamentos.isEmpty)
          Text(
            'Ainda nenhum.',
            style: textos.bodyMedium?.copyWith(color: cores.onSurfaceVariant),
          ),
        for (final PagamentoAoOrganizador p in r.pagamentos)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.check_circle_outline_rounded),
            title: Text(formatarMt(p.valor)),
            subtitle: Text(
              '${formatarData(p.em)}${p.nota == null ? '' : ' · ${p.nota}'}',
            ),
          ),
      ],
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              rotulo,
              style: const TextStyle(color: CoresApp.textoSecundarioEscuro),
            ),
          ),
          Text(
            valor,
            style: const TextStyle(
              color: CoresApp.branco,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha(this.rotulo, this.valor);

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(rotulo)),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
