import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/administracao/dominio/seccao_administracao.dart';
import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/partilhado/widgets/marca_all_with_us.dart';
import 'package:project_x/rotas/rotas_app.dart';

/// Painel do administrador. Só se chega aqui com papel de administração (o
/// `redirect` devolve os outros à app); cada ação volta a ser verificada no
/// servidor.
class EcraAdministracao extends ConsumerWidget {
  const EcraAdministracao({super.key});

  void _abrir(BuildContext context, SeccaoAdministracao seccao) {
    final String? rota = switch (seccao) {
      SeccaoAdministracao.servicos => Rotas.adminServicos,
      SeccaoAdministracao.motoristas => Rotas.adminMotoristas,
      SeccaoAdministracao.administradores => Rotas.adminAdministradores,
      SeccaoAdministracao.pagamentos => Rotas.adminPagamentos,
      SeccaoAdministracao.eventos => Rotas.adminEventos,
      _ => null,
    };
    if (rota != null) {
      context.push(rota);
      return;
    }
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
                _IconeSeccao(seccao: seccao, tamanho: 56),
                const SizedBox(height: 16),
                Text(seccao.nome, style: textos.titleLarge),
                const SizedBox(height: 8),
                Text(
                  seccao.ehGestao
                      ? 'Esta secção está a ser preparada e chega no próximo '
                            'passo.'
                      : 'Fica disponível quando o serviço ${seccao.nome} '
                            'estiver pronto. Aí vais poder adicionar e editar '
                            'tudo aqui.',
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
  Widget build(BuildContext context, WidgetRef ref) {
    final Utilizador? utilizador = ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao e) => e.utilizador,
      ),
    );
    final bool master = utilizador?.ehMaster ?? false;
    final List<SeccaoAdministracao> seccoes = SeccaoAdministracao.visiveisPara(
      master: master,
    );
    final TextTheme textos = Theme.of(context).textTheme;

    Widget grupo(String titulo, Iterable<SeccaoAdministracao> lista) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            titulo,
            style: textos.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (final SeccaoAdministracao seccao in lista) ...<Widget>[
                  if (seccao != lista.first)
                    Divider(
                      height: 1,
                      indent: 72,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  _LinhaSeccao(
                    seccao: seccao,
                    aoTocar: () => _abrir(context, seccao),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Administração')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: <Widget>[
            _CartaoPapel(utilizador: utilizador),
            const SizedBox(height: 32),
            grupo('Plataforma', seccoes.where((s) => s.ehGestao)),
            const SizedBox(height: 32),
            grupo('Conteúdo dos serviços', seccoes.where((s) => !s.ehGestao)),
          ],
        ),
      ),
    );
  }
}

class _CartaoPapel extends StatelessWidget {
  const _CartaoPapel({required this.utilizador});

  final Utilizador? utilizador;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final bool master = utilizador?.ehMaster ?? false;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CoresApp.marinho,
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(color: CoresApp.destaque.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          const EmblemaAllWithUs(tamanho: 40),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  utilizador?.nome ?? 'Administrador',
                  overflow: TextOverflow.ellipsis,
                  style: textos.titleMedium?.copyWith(
                    color: CoresApp.branco,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  master
                      ? 'Master: controlas tudo, incluindo quem administra.'
                      : 'Administrador: geres os conteúdos da plataforma.',
                  style: textos.bodySmall?.copyWith(
                    color: CoresApp.branco.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: gradienteDourado,
              borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
            ),
            child: Text(
              master ? 'MASTER' : 'ADMIN',
              style: const TextStyle(
                color: CoresApp.marinho,
                fontWeight: FontWeight.w900,
                fontSize: 11,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinhaSeccao extends StatelessWidget {
  const _LinhaSeccao({required this.seccao, required this.aoTocar});

  final SeccaoAdministracao seccao;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _IconeSeccao(seccao: seccao),
      title: Text(seccao.nome),
      subtitle: Text(seccao.descricao),
      trailing: seccao.pronta
          ? Icon(Icons.chevron_right_rounded, color: cores.onSurfaceVariant)
          : Text(
              'Em breve',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: cores.onSurfaceVariant),
            ),
      onTap: aoTocar,
    );
  }
}

class _IconeSeccao extends StatelessWidget {
  const _IconeSeccao({required this.seccao, this.tamanho = 40});

  final SeccaoAdministracao seccao;
  final double tamanho;

  IconData get _icone => switch (seccao) {
    SeccaoAdministracao.servicos => Icons.apps_rounded,
    SeccaoAdministracao.motoristas => Icons.badge_rounded,
    SeccaoAdministracao.administradores => Icons.admin_panel_settings_rounded,
    SeccaoAdministracao.pagamentos => Icons.payments_rounded,
    SeccaoAdministracao.eventos => Icons.celebration_rounded,
    SeccaoAdministracao.farmacias => Icons.local_pharmacy_rounded,
    SeccaoAdministracao.comida => Icons.restaurant_rounded,
    SeccaoAdministracao.profissionais => Icons.handyman_rounded,
    SeccaoAdministracao.riquezaNossaTerra => Icons.shopping_basket_rounded,
    SeccaoAdministracao.xitique => Icons.savings_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamanho,
      height: tamanho,
      decoration: BoxDecoration(
        color: CoresApp.marinho,
        borderRadius: BorderRadius.circular(TemaApp.raioPequeno),
        border: Border.all(color: CoresApp.destaque.withValues(alpha: 0.35)),
      ),
      child: Icon(_icone, size: tamanho * 0.5, color: CoresApp.destaque),
    );
  }
}
