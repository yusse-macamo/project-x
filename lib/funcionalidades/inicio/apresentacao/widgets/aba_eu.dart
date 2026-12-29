import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';
import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/controladores/controlador_inicio.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/widgets/aba_perfil.dart';
import 'package:project_x/funcionalidades/inicio/apresentacao/widgets/seletor_cidade.dart';
import 'package:project_x/nucleo/tema/cores_app.dart';
import 'package:project_x/nucleo/tema/tema_app.dart';
import 'package:project_x/partilhado/widgets/botao_principal.dart';
import 'package:project_x/rotas/rotas_app.dart';

class AbaEu extends ConsumerWidget {
  const AbaEu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EstadoAutenticacao autenticacao = ref.watch(
      controladorAutenticacaoProvider,
    );
    final Utilizador? utilizador = autenticacao.utilizador;
    final String cidade = ref.watch(
      controladorInicioProvider.select((EstadoInicio e) => e.cidade.nome),
    );
    final TextTheme textos = Theme.of(context).textTheme;
    // Porteiros (e admins) veem a entrada para validar bilhetes.
    final bool validaBilhetes =
        (utilizador?.ehAdministrador ?? false) ||
        (ref.watch(eventosParaValidarProvider).valueOrNull?.isNotEmpty ??
            false);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: <Widget>[
          Text('Eu', style: textos.headlineSmall),
          const SizedBox(height: 16),
          _CartaoConta(utilizador: utilizador),
          const SizedBox(height: 32),
          if (utilizador?.ehAdministrador ?? false) ...<Widget>[
            _Grupo(
              entradas: <_Entrada>[
                _Entrada(
                  icone: Icons.admin_panel_settings_outlined,
                  titulo: 'Administração',
                  subtitulo: utilizador!.ehMaster
                      ? 'Admin master'
                      : 'Administrador',
                  aoTocar: () => context.push(Rotas.administracao),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          _Grupo(
            entradas: <_Entrada>[
              _Entrada(
                icone: Icons.location_on_outlined,
                titulo: 'Cidade',
                subtitulo: cidade,
                aoTocar: () => mostrarSeletorCidade(context, ref),
              ),
              _Entrada(
                icone: Icons.confirmation_number_outlined,
                titulo: 'Os meus bilhetes',
                aoTocar: () => context.push(Rotas.meusBilhetes),
              ),
              if (validaBilhetes)
                _Entrada(
                  icone: Icons.qr_code_scanner_rounded,
                  titulo: 'Validar bilhetes',
                  subtitulo: 'Para porteiros de eventos',
                  aoTocar: () => context.push(Rotas.portaria),
                ),
              _Entrada(
                icone: Icons.route_outlined,
                titulo: 'As tuas viagens',
                aoTocar: () => context.push(Rotas.viagens),
              ),
              _Entrada(
                icone: Icons.bookmark_border_rounded,
                titulo: 'As tuas paragens',
                aoTocar: () => context.push(Rotas.paragens),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Grupo(
            entradas: <_Entrada>[
              _Entrada(
                icone: Icons.photo_library_outlined,
                titulo: 'Créditos das imagens',
                aoTocar: () => context.push(Rotas.creditosImagens),
              ),
            ],
          ),
          const SizedBox(height: 32),
          BotaoSecundario(
            texto: 'Terminar sessão',
            icone: Icons.logout_rounded,
            aCarregar: autenticacao.aProcessar,
            aoPremir: () => terminarSessaoComConfirmacao(context, ref),
          ),
        ],
      ),
    );
  }
}

class _CartaoConta extends StatelessWidget {
  const _CartaoConta({required this.utilizador});

  final Utilizador? utilizador;

  @override
  Widget build(BuildContext context) {
    final TextTheme textos = Theme.of(context).textTheme;
    final String nome = utilizador?.nome ?? 'Sem nome';
    final String inicial = nome.isEmpty
        ? '?'
        : nome.characters.first.toUpperCase();
    final String? email = utilizador?.email;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CoresApp.marinho,
        borderRadius: BorderRadius.circular(TemaApp.raio),
        border: Border.all(color: CoresApp.destaque.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: CoresApp.destaque,
            child: Text(
              inicial,
              style: const TextStyle(
                color: CoresApp.marinho,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  nome,
                  overflow: TextOverflow.ellipsis,
                  style: textos.titleMedium?.copyWith(
                    color: CoresApp.branco,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (email != null && email.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    email,
                    overflow: TextOverflow.ellipsis,
                    style: textos.bodyMedium?.copyWith(
                      color: CoresApp.branco.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Entrada {
  const _Entrada({
    required this.icone,
    required this.titulo,
    required this.aoTocar,
    this.subtitulo,
  });

  final IconData icone;
  final String titulo;
  final String? subtitulo;
  final VoidCallback aoTocar;
}

/// Lista agrupada num só cartão, como nas definições do WeChat.
class _Grupo extends StatelessWidget {
  const _Grupo({required this.entradas});

  final List<_Entrada> entradas;

  @override
  Widget build(BuildContext context) {
    final ColorScheme cores = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < entradas.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, indent: 56, color: cores.outline),
            ListTile(
              leading: Icon(entradas[i].icone, color: cores.primary),
              title: Text(entradas[i].titulo),
              subtitle: entradas[i].subtitulo == null
                  ? null
                  : Text(entradas[i].subtitulo!),
              trailing: Icon(
                Icons.chevron_right_rounded,
                color: cores.onSurfaceVariant,
              ),
              onTap: entradas[i].aoTocar,
            ),
          ],
        ],
      ),
    );
  }
}
