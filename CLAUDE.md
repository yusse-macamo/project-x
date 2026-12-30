# Vila Rota (MotoTáxi Inhambane)

App de mototáxi para a província de Inhambane, com o nome de produto **Vila Rota**
(antes "ROTA"; mudou a 21/11/2026).
Liga passageiros a mototaxistas, com preço por zona ou por distância, sempre
decidido no servidor. Expansão futura: transporte de mercadorias
entre produtores e transportadores.

Duas aplicações partilham esta base de código: **passageiro** e **motoqueiro**.

## Stack

- Flutter 3.x / Dart 3, null safety, Material 3
- Riverpod 2 (`Notifier` / `NotifierProvider`) — sem geração de código
- GoRouter para navegação
- Backend previsto: Supabase (Postgres + PostGIS + Auth + Storage)
- Sem dependências novas sem me perguntares primeiro

## Idioma

- **Todo o código em português**: pastas, ficheiros, classes, variáveis, métodos.
- Ficheiros em `snake_case`, classes em `PascalCase`.
- Prefixos por camada: `Ecra…`, `Controlador…`, `Repositorio…`, `Estado…`.
- Strings visíveis ao utilizador **com acentuação correta**, a tratar por "tu",
  com a linguagem das maquetes da ROTA: "Introduz o código", não "Introduz o
  codigo". Evitar género nas frases sobre o motoqueiro ("Traz o troco", não "Ele
  traz o troco").
- Comentários só onde a intenção não é óbvia. Sem comentários a narrar código.

## Estrutura

```
lib/
  nucleo/           tema, utilitários, constantes — sem dependências de features
  rotas/            rotas_app.dart (GoRouter)
  partilhado/       widgets reutilizáveis pelas duas apps
  funcionalidades/
    <nome>/
      dominio/          entidades puras, sem imports de Flutter
      dados/            repositórios (interface + implementações) e providers
      apresentacao/
        ecras/          um ficheiro por ecrã
        controladores/  Notifier + classe de estado
        widgets/        widgets só desta funcionalidade
```

Uma funcionalidade nunca importa de `apresentacao/` de outra funcionalidade.
Se for preciso partilhar, o widget sobe para `partilhado/`.

## Regras de arquitetura

1. **Navegação conduzida pelo estado.** Nenhum ecrã chama `context.go()` para
   mudar de fase. O controlador publica uma fase e o `redirect` do GoRouter
   traduz a fase numa rota. `context.push()` só para ecrãs empilhados
   (detalhe, definições).

   Aviso: o `redirect` em `rotas/rotas_app.dart` força sempre a rota
   canónica da fase atual, sem exceção para rotas empilhadas — não
   distingue "estou numa rota de nível de fase diferente" de "estou num
   ecrã empilhado por cima da rota certa". Enquanto só existirem as cinco
   rotas de fase da autenticação, isto não tem efeito visível. Assim que
   entrarem ecrãs empilhados (`/cadastro/...` no sprint 2, ou qualquer
   `context.push()`), o `redirect` vai precisar de ignorar rotas que não
   sejam de nível de fase, ou vai devolver o utilizador à rota canónica
   sempre que ele tentar abrir um desses ecrãs.
2. **Repositórios atrás de interfaces.** Cada funcionalidade define
   `abstract interface class Repositorio…`. As implementações simuladas ficam
   no mesmo ficheiro enquanto o Supabase não estiver ligado. Trocar de
   implementação nunca pode obrigar a mexer num ecrã.
3. **Estado imutável.** Classe de estado com campos `final` e `copiarCom(...)`.
   Nunca mutar campos do estado.
4. **Nada de lógica de negócio em widgets.** Cálculo de preço, validação e
   decisões de fluxo vivem no controlador ou no domínio.
5. **Preço e atribuição do motoqueiro serão calculados no servidor.** O cliente
   nunca decide o valor final — só o apresenta.
6. **Uma só app, passageiro e motorista escolhidos dentro dela.** Depois do
   código, `FaseAutenticacao.escolherTipo` leva a `/tipo`
   (`EcraEscolherTipo`): "Sou passageiro" ou "Sou motorista". A escolha fica
   em `Utilizador.tipo` (`null` = ainda não escolheu), guardada por
   `RepositorioAutenticacao.guardarTipo` (no Supabase, `perfis.papel`:
   `passageiro`/`motorista`). Muda-se pelo menu com
   `mudarTipoComConfirmacao` (menu ☰ do passageiro; separador Perfil e ecrã
   de aprovação do motorista). O `redirect` decide sempre pelo `tipo` do
   `Utilizador` autenticado. Um só ponto de entrada, `lib/main.dart`; no
   Android há um único flavor, `passageiro` (id `mz.rota.passageiro`, nome
   "ROTA"), mantido para não mudar o id já instalado:

   ```
   flutter run --flavor passageiro --dart-define-from-file=env/dev.json
   ```

   Ordem das fases: código → escolher tipo → nome (se faltar) → mapa ou
   cadastro do motorista.

## Regras de UI

- Cores **apenas** de `CoresApp` ou de `Theme.of(context).colorScheme`.
  Nunca `Color(0xFF…)` fora de `nucleo/tema/cores_app.dart`.
- Reutilizar `BotaoPrincipal`, `BotaoSecundario`, `CampoTexto`, `EstadoVazio`,
  `IndicadorCarregamento` antes de criar widgets novos.
- Margem lateral de ecrã: 24. Espaço entre blocos: 32. Entre elementos
  relacionados: 8 ou 12.
- Raio de canto: 12 para controlos (`TemaApp.raioPequeno`), 16 para cartões
  (`TemaApp.raio`).
- Todos os ecrãs funcionam em tema claro e escuro. Verificar sempre os dois.
- Todo o ecrã que carrega dados tem três estados visíveis: a carregar, erro
  (com forma de repetir) e vazio.
- Erros dizem o que aconteceu e o que fazer. Sem "Erro:" à frente, sem pedidos
  de desculpa, sem texto de exceção cru.
- Rótulos de botões são verbos: "Continuar", "Enviar documentos", "Aceitar".

## Fluxo de trabalho

- Antes de escrever, apresenta o plano: ficheiros a criar, a alterar, e porquê.
  Espera pela minha confirmação.
- Um ecrã de cada vez. Não avances para o seguinte sem eu confirmar.
- No fim de cada ecrã corre `flutter analyze` e resolve tudo o que aparecer.
- Nunca alteres `pubspec.yaml` sem me dizeres antes.
- Não escrevas testes a menos que eu peça.
- Se uma especificação estiver ambígua, pergunta em vez de assumir.

## Estado atual

Sprint 1 concluído (docs/especificacao-sprint1.md): tema, rotas, widgets
partilhados e ciclo de autenticação por telemóvel (splash, número, código,
completar perfil, início) a funcionar sem backend. Todos os critérios de
aceitação verificados — análise estática (`flutter analyze` limpo, sem
`Color(0xFF…)` fora de `cores_app.dart`, strings acentuadas) e teste manual
no emulador (fluxo completo, código errado, logout, retroceder, tema claro
e escuro). O repositório de autenticação está simulado — código de
verificação `123456`.

Durante os testes manuais foi corrigido um bug no `CampoCodigo`: partilhar
o mesmo `FocusNode` entre um `KeyboardListener` e o `TextField` de cada
caixa causava colisão de `GlobalKey<EditableTextState>` interna do Flutter.
Substituído por um único `TextField` invisível sobreposto a seis caixas
visuais — ver `funcionalidades/autenticacao/apresentacao/widgets/campo_codigo.dart`.

Sprint 2 (cadastro do motoqueiro, docs/especificacao-telas.md) em curso.
Feitos: domínio, repositório, controlador, e a Tela 1
(`EcraCadastroPassoDados`). Ainda sem rotas de cadastro ligadas — o ecrã
existe mas não está alcançável por navegação normal (ver nota no
`CLAUDE.md` sobre isso ser tratado de propósito mais tarde, todo de uma
vez, por causa do aviso sobre ecrãs empilhados na regra 1).

Nesta tela nasceram utilitários novos, reutilizáveis pelas telas
seguintes: `nucleo/constantes/distritos_inhambane.dart`,
`nucleo/utilitarios/formatadores.dart` (capitalização, maiúsculas), e
`CampoTexto` (partilhado/) passou a validar ao perder o foco em vez de
nunca validar. `IndicadorPasso` e `CampoSelecao` (folha inferior) ficam em
`cadastro_motoqueiro/apresentacao/widgets/`, para as Telas 2 e 3
reutilizarem.

Tela 2 (`EcraCadastroPassoMota`) feita. O "retroceder sem perder dados"
ficou resolvido com `ControladorCadastro.voltarPara(FaseCadastro)` — força
a fase para trás sem `Navigator.pop()`, o mesmo padrão do
`voltarAoNumero()` da autenticação. Isto resolve de vez o aviso da regra 1
sobre ecrãs empilhados *para o fluxo de cadastro*: os 3 passos são todos
rotas de fase (nunca empilhadas), e recuar é sempre uma mudança de fase
explícita, nunca navegação de pilha. O aviso na regra 1 mantém-se válido
para outros ecrãs empilhados futuros (detalhe, definições).

`CampoTexto` (partilhado/) ganhou `aoPerderFoco` e `estilo` (usados pela
matrícula: normalização ao sair do campo, espaçamento monoespaçado).
Assunções por falta de especificação exata, a confirmar: formato da
matrícula `AAA 000 XX` (3 letras, 3 dígitos, 2 letras) em
`Validadores.validarMatricula`; lista de cores em
`nucleo/constantes/cores_veiculo.dart`.

Tela 3 (`EcraCadastroPassoDocumentos`) feita — a mais complexa do sprint.
Nasceu `dados/selector_imagem.dart` (`SelectorImagem` + implementação
simulada, 500 ms, caminho falso). Este ecrã não usa `ref.listen`: cada ação
(`enviarDocumento`, `submeterParaAprovacao`) é chamada com `await`
diretamente no `onTap`/diálogo, e o resultado é lido logo a seguir via
`ref.read` — mais direto do que o padrão de `ref.listen` + `SnackBar`
usado nas Telas 1 e 2, porque aqui o erro tem de ir para o cartão certo
(por documento), não para um `SnackBar` genérico. Sem miniatura real (os
caminhos são falsos) — mostra só um ícone de imagem genérico quando
"enviado". Sem botão de retroceder — a spec desta tela não o pede.

Tela 4 (`EcraAguardaAprovacao`) feita — três estados no mesmo widget,
escolhidos com `switch (estado.fase)`. Consulta o repositório a cada 15s
só enquanto `pendente` (o temporizador cancela-se sozinho assim que a fase
muda). Duas coisas por ligar a sério mais tarde, ambas com `SnackBar`
placeholder por agora: "Falar com o suporte" (sem canal de contacto
definido em lado nenhum da spec) e "Começar a trabalhar" (a Tela 5 /
`/motoqueiro` ainda não existem). "Corrigir dados" usa uma heurística por
palavras-chave no `motivoRejeicao` para escolher o passo (mota/documentos/
dados por omissão) — não há forma de testar isto a sério porque o
repositório simulado nunca produz `rejeitado`.

Tela 5 (`EcraPainelMotoqueiro`, esqueleto) feita: interruptor
online/offline (estado local, sem persistir), dois cartões de métrica com
valores fixos, cartão de subscrição semanal, `NavigationBar` de 4 abas
(rótulos inventados — Início/Corridas/Ganhos/Perfil — a spec não os dá).
As outras 3 abas não têm ecrã próprio ainda; mudar de aba só realça o
ícone, o corpo não muda. Sem Riverpod nesta tela — é só esqueleto visual,
sem dados reais.

Sprint 2 fechado: rotas de cadastro acrescentadas a `Rotas` e o `redirect`
em `rotas_app.dart` passou a combinar fase de autenticação + fase de
cadastro, exatamente pela tabela pedida. `_NotificadorFaseAutenticacao`
foi renomeado para `_NotificadorNavegacao` e agora ouve os dois
controladores (autenticação e cadastro).

Duas coisas importantes por trás disto:

1. **`FaseCadastro.inicial` → `/cadastro/dados`.** Um motoqueiro
   autenticado sem cadastro ainda carregado (`EstadoCadastro` no valor
   inicial) é enviado para a Tela 1, cujo `initState` já chama
   `verificarCadastro()` sozinho — o mesmo truque do `EcraSplash` na
   autenticação, sem precisar de um ecrã de arranque dedicado para o
   cadastro.
2. **`aprovacaoConfirmada` em `EstadoCadastro`.** Sem isto, o redirect
   forçaria `/motoqueiro` no instante em que a fase passasse a `aprovado`
   (a sondagem de 15s na Tela 4 apanharia isso), e o motoqueiro nunca
   chegaria a ver o ecrã "Está aprovado" — o botão "Começar a trabalhar"
   fica-lhe a ligar. Agora `aprovado` só resolve para `/motoqueiro` depois
   de `ControladorCadastro.confirmarAprovacao()` correr (chamado pelo
   botão). Fica a `false` de novo sempre que `submeterParaAprovacao` for
   chamado outra vez. Isto liga finalmente o botão da Tela 4 a sério — já
   não é placeholder.

**Resolvido:** o tipo de utilizador já não é fixo. `lib/nucleo/tipo_aplicacao.dart`
(`TipoAplicacao`, `tipoAplicacaoProvider`), `lib/arranque.dart`
(`arrancarApp`), `lib/main_passageiro.dart` e `lib/main_motoqueiro.dart` são
os dois pontos de entrada (ver regra 6 de "Regras de arquitetura").
`RepositorioAutenticacaoSimulado` lê `tipoAplicacaoProvider` uma vez, no
arranque, e cria o `Utilizador` com o `TipoUtilizador` correspondente. O
`redirect` continua a decidir só pelo `tipo` do `Utilizador` autenticado —
`tipoAplicacaoProvider` não é lido em `rotas_app.dart`. Agora dá para
testar o fluxo de cadastro a sério: `flutter run -t lib/main_motoqueiro.dart`.

Antes do sprint 3a, a paleta mudou de âmbar para um tema de praia de
Vilankulos: `CoresApp.primaria`/`primariaEscura`/`primariaClara`/
`onPrimaria` (turquesa do mar, substitui `ambar*`) e
`destaque`/`destaqueEscura`/`destaqueClara`/`onDestaque` (coral do
pôr-do-sol, nova segunda cor — antes era só um tom do âmbar). Neutros
também mudaram: fundo claro para tom de areia, fundo escuro para "noite de
oceano". `onPrimary` do tema passou de texto escuro para branco, porque o
turquesa é mais escuro que o âmbar antigo. Sem ficheiros de imagem nem
dependências novas — só constantes em `cores_app.dart` e o `ColorScheme`
em `tema_app.dart`.

Sprint 3a (localização e mapa, docs/especificacao-sprint3a.md) fechado.
Secções 1 e 2: `pubspec.yaml` com `flutter_map`, `latlong2`, `geolocator`,
`http`; permissões de localização e internet no `AndroidManifest.xml`;
`minSdkVersion` já cumpria o mínimo de 21 sem alterações
(`flutter.minSdkVersion` = 24 nesta versão do Flutter). Domínio em
`funcionalidades/localizacao/dominio/`: `Coordenada` (Haversine em
`dart:math`, sem Flutter), `Local`/`TipoLocal`, `ExcecaoLocalizacao`/
`ExcecaoPesquisa`. Falta configurar o `Info.plist` do iOS (a spec só cobre
Android) — sinalizado, não feito, à espera de instrução.

Secções 3 a 6: `EstadoPermissaoLocalizacao` (dominio), os dois
repositórios (`RepositorioLocalizacao` com implementação real via
`geolocator` e uma simulada; `RepositorioLugares` com implementação real
via Nominatim, com limite de 1 pedido/segundo aplicado no próprio
repositório, e uma simulada com uma dúzia de locais reais de
Inhambane/Maxixe/Vilankulos) e `ControladorMapa`/`EstadoMapa`. O debounce
de 600ms da pesquisa não fica no repositório — fica num controlador
próprio (`ControladorPesquisaDestino`, feito com a Tela 9), com um
contador de geração para descartar respostas atrasadas de pedidos já
cancelados.

Telas 7 a 10 feitas. Duas coisas nasceram na Tela 7, fora da lista de
métodos original da spec, por necessidade concreta ao construir o ecrã:
`EstadoMapa.podeContinuarSemPosicao` (mesmo padrão do `aprovacaoConfirmada`
do cadastro — sem isto o redirect nunca saberia que o utilizador escolheu
avançar sem GPS) e `ControladorMapa.abrirDefinicoesApp()`/
`abrirDefinicoesLocalizacao()` (o ecrã nunca toca no repositório
diretamente). O ecrã observa o ciclo de vida da app (`WidgetsBindingObserver`)
para voltar a verificar a permissão quando a app regressa do ecrã de
definições do sistema, porque o `Future` do `geolocator` ao abrir essas
definições resolve assim que a alavanca dispara, não quando o utilizador
volta. A Tela 10 (`EcraAjustarPonto`) não tem controlador próprio — só
`setState` local, porque não há decisão de negócio, só uma chamada ao
repositório e mostrar o resultado (mesmo espírito do padrão sem
`ref.listen` da Tela 3 do cadastro). O menu da Tela 8 e os atalhos
"Casa"/"Trabalho" ficam como placeholder (`SnackBar` "Em breve") — não há
ainda repositório de favoritos nem drawer nesta app.

Secção 11 fechada: `/permissao-localizacao`, `/pesquisa-destino` e
`/ajustar-ponto` acrescentadas a `Rotas`, com `rotasEmpilhadas` a marcar as
duas últimas como empilhadas — o `redirect` devolve `null` de imediato para
elas, sem forçar a rota canónica. Um passageiro autenticado só chega a
`/inicio` se `EstadoMapa.permissao` for `concedida` ou
`podeContinuarSemPosicao` for `true`; caso contrário fica em
`/permissao-localizacao`. Esta gate é só do passageiro — o motoqueiro não é
afetado. `_NotificadorNavegacao` passa a ouvir também `controladorMapaProvider`
(pelos campos `permissao` e `podeContinuarSemPosicao`, mesmo padrão do
`fase`+`aprovacaoConfirmada` do cadastro). O campo "Para onde vai?" no mapa
e a linha "Escolher no mapa" na pesquisa já navegam a sério
(`context.push`) e devolvem o `Local` escolhido pela cadeia de ecrãs
empilhados.

Duas coisas por pedido explícito, fora da spec original: o ecrã de splash
(`EcraSplash`) mostra agora o wordmark **"VilaMova"** sobre uma estrada
costeira ao entardecer desenhada em `CustomPaint` (sem imagem, só cores do
`CoresApp`) — isto é só o ecrã de abertura; o nome do produto continua
"MotoTáxi Inhambane" em todo o resto. E o centro por omissão do mapa (sem
posição real) e a coordenada da posição simulada
(`RepositorioLocalizacaoSimulado`) passaram de Inhambane-cidade para
Vilankulos (-21.9833, 35.3167), em `EcraMapaInicio`, `EcraAjustarPonto` e
no repositório simulado.

Terceira coisa fora da spec, por pedido explícito: seletor de tipo de
veículo com preço estimado, no mapa. `TipoVeiculo` (domínio puro, em
`funcionalidades/inicio/dominio/`) tem 4 valores — camioneta ("Cargas"),
txopela ("Viagem"), mota ("Viagem mais rápida") e carro ("Viagem mais
confortável") — cada um com ícone Material (sem imagens nem dependências
novas). `RepositorioPrecos` (interface + `RepositorioPrecosSimulado`, em
`funcionalidades/inicio/dados/`) estima o preço por tipo a partir da
distância (Haversine) entre a posição atual e o destino, com tarifa base +
por km e um mínimo de 0,5 km faturados. Isto respeita a regra 5 do
`CLAUDE.md`: o preço mostrado é sempre uma estimativa de um repositório
simulado, nunca calculado à mão no ecrã — quando o Supabase estiver
ligado, troca-se só a implementação. `ControladorMapa.escolherDestino()`
passou a assíncrono para pedir a estimativa assim que o destino é
escolhido, com um controlo simples de resposta desatualizada (compara o
destino antes e depois do `await`). O botão "Pedir viagem" já mostra o
preço do veículo selecionado e o spinner de carregamento do
`BotaoPrincipal` enquanto a estimativa não chega — mas continua sem criar
uma corrida a sério, porque isso é o ciclo completo do sprint 3b.

Backend Supabase, passo 1 (migrações) feito, ainda sem projeto criado nem
`supabase_flutter` no `pubspec.yaml`. Três migrações em `supabase/migrations/`:
`esquema` (tabelas), `funcoes` (RPCs e gatilhos) e `seguranca` (RLS, grants,
storage, realtime). Decisões que importam para o código Dart:

- `perfis` **não tem tipo**. Um telefone = um utilizador do Supabase Auth, e a
  mesma pessoa pode usar as duas apps. Ser motoqueiro = ter linha em
  `motoqueiros`. O `Utilizador.tipo` continua a vir do ponto de entrada
  (`tipoAplicacaoProvider`), como no repositório simulado.
- O histórico é a tabela `corridas` (filtrada por `passageiro_id` ou
  `motoqueiro_id`), mais `eventos_corrida` (auditoria, preenchida por
  gatilho) e `avaliacoes`.
- A app nunca escreve em `corridas`, `posicoes_motoqueiro` nem no estado de
  verificação do motoqueiro — só através de RPCs (`pedir_corrida`,
  `aceitar_corrida`, `submeter_cadastro`, …). O preço é calculado no
  servidor a partir da tabela `tarifas` (mesmos valores que
  `RepositorioPrecosSimulado`).
- `estimar_precos` recebe **coordenadas**, não distância — o servidor
  calcula a distância. A interface `RepositorioPrecos` terá de mudar quando
  for ligada.
- Erros de negócio vêm como exceção com mensagem-chave estável
  (`corrida_ativa_existente`, `documentos_em_falta`, `transicao_invalida`,
  …), para a app traduzir para português.
- A aprovação de motoqueiros é feita fora da app (painel do Supabase /
  `service_role`).

Validado num Postgres 16 + PostGIS local com imitações de `auth`/`storage`:
RLS (um terceiro utilizador não vê nada), ciclo completo de uma corrida,
cadastro e avaliações.

Backend Supabase, passos 3 a 5 (ligação na app) feitos. `pubspec.yaml`
ganhou `supabase_flutter` e `image_picker`. Credenciais por
`--dart-define-from-file=env/dev.json` (`SUPABASE_URL`,
`SUPABASE_PUBLISHABLE_KEY`; modelo em `env/dev.exemplo.json`, os reais
ignorados pelo git) — `nucleo/configuracao/configuracao_supabase.dart`.
**Sem as chaves, tudo continua simulado** (código `123456`): cada provider de
repositório, e o `selectorImagemProvider`, escolhem a implementação por
`ConfiguracaoSupabase.configurado`. `arrancarApp` só chama
`Supabase.initialize` quando configurado.

- `nucleo/supabase/cliente_supabase.dart`: `clienteSupabaseProvider`,
  conversão de telefone local ↔ E.164 e `traduzirErroSupabase()` (chaves de
  negócio, BI/matrícula duplicados, códigos de Auth, Storage, rede). Os
  repositórios reais apanham tudo e relançam como a exceção de domínio
  (`ExcecaoAutenticacao`, `ExcecaoCadastro`, `ExcecaoPrecos`), por isso os
  controladores não mudaram.
- `RepositorioAutenticacaoSupabase`: OTP por SMS, nome em `perfis`.
- `RepositorioCadastroSupabase`: `motoqueiros` (insert/update separados —
  `id` não tem grant de UPDATE, por isso não há upsert), documentos no bucket
  `documentos` em `<uid>/<tipo>` + linha em `documentos`, submissão pela RPC.
  O parâmetro `telefone` de `cadastroAtual` é ignorado (o servidor usa
  `auth.uid()`).
- `RepositorioPrecos.estimarPrecos` recebe agora `origem`/`destino`
  (`Coordenada`); `ControladorMapa` mostra a falha em `EstadoMapa.erro`.
- `SelectorImagemDispositivo` (`image_picker`, máx. 2048 px, JPEG 85).

`Info.plist` do iOS já tem `NSCameraUsageDescription` e
`NSPhotoLibraryUsageDescription` e `NSLocationWhenInUseUsageDescription`
(só "durante o uso" — não há localização em segundo plano).

Recusa de acesso à câmara/galeria tratada na Tela 3: `SelectorImagemDispositivo`
converte os `PlatformException` do `image_picker` em `ExcecaoSelectorImagem`
(`dominio/excecao_selector_imagem.dart`, com `MotivoFalhaImagem`). Sem acesso
→ diálogo com "Cancelar", a outra origem ("Escolher da galeria"/"Tirar
fotografia") e "Abrir definições" (`SelectorImagem.abrirDefinicoesApp()`,
via `Geolocator.openAppSettings()` — sem dependência nova). Sem câmara ou
erro desconhecido → `SnackBar`. No Android a recusa quase não acontece (o
manifesto não declara `CAMERA`); no iOS é o caso normal depois de recusar
uma vez.

Navegação para trás e terminar sessão (pedido explícito, fora de spec):

- Todos os ecrãs de fase com recuo têm seta **e** `PopScope(canPop: false)`
  a chamar o mesmo método do controlador — sem isto o voltar do sistema
  Android fechava a app, porque cada fase substitui a rota anterior.
  Código → número (`voltarAoNumero`); completar perfil → confirmação +
  `terminarSessao`; cadastro dados → `ControladorCadastro.voltarDoPrimeiroPasso()`
  (volta ao ecrã de rejeitado se veio corrigir; senão confirmação +
  terminar sessão); mota → dados; documentos → mota (bloqueado durante
  envios). Mapa e painel do motoqueiro são raiz: o voltar sai da app (no
  painel, primeiro regressa ao separador Início).
- Terminar sessão: menu lateral do mapa (`_MenuLateral`, substitui o
  placeholder do botão ☰), separador Perfil do painel do motoqueiro, e
  ícone no AppBar do ecrã de aguardar aprovação (pendente e rejeitado).
  Diálogo partilhado em `partilhado/widgets/dialogo_confirmacao.dart`.
- `ControladorCadastro` e `ControladorMapa` observam o id do utilizador
  autenticado no `build()` — mudar de sessão repõe o estado inicial, para
  ninguém herdar cadastro/destino de outra pessoa no mesmo telemóvel.
- `RepositorioAutenticacao.codigoDeTeste` (`'123456'` no simulado, `null`
  no Supabase): o ecrã do código mostra uma faixa "Modo de teste" só
  quando não há SMS real. Os separadores Corridas/Ganhos do motoqueiro
  mostram `EstadoVazio` em vez do corpo do Início.

Interfaces ROTA (11 maquetes, pedido explícito, fora de spec). O nome passa a
ROTA em toda a app, incluindo o splash (substitui "VilaMova") e o nome em
Android/iOS. Paleta: azul-marinho, amarelo, verde-azulado, terracota e creme
(substitui turquesa/coral). Funcionalidades novas: `capulana/`, `corrida/`,
`paragens/`, `voz/`, mais `inicio/dominio/praca.dart`.

- Navegação: a viagem é toda por fase. Destino escolhido sem corrida →
  `/corrida/escolher`; depois `FaseCorrida` → `/corrida/a-caminho`,
  `/corrida/em-viagem`, `/corrida/avaliar`. No motoqueiro, `FaseMotoqueiro` →
  `/motoqueiro/pedido`, `/motoqueiro/corrida`. Empilhadas: sinal, capulana,
  gravar paragem, pesquisa, ajustar ponto. O `EcraCorridaMotoqueiro` (código de
  subida e terminar) não está nas maquetes: existe para o fluxo não ficar sem
  saída depois de aceitar.
- **Tudo o que é novo está simulado, mesmo com o Supabase configurado**, porque
  o servidor ainda não tem estas colunas: `repositorioCorridaProvider`,
  `repositorioPedidosMotoqueiroProvider`, paragens, praças, capulana (só em
  memória) e voz. Motoqueiro "Abílio", coordenadas dos marcos e tabela por zona
  são dados de exemplo. `modoDeTeste` faz aparecer `FaixaModoTeste` nos ecrãs
  de corrida. Com Supabase, os preços são reais mas só por quilómetro:
  `suportaTabelaPorZona` e `extraCargaMt` escondem a zona e a carga.
- Sem dependências novas, `pubspec.yaml` intacto: capulanas e praia em
  `CustomPaint` (`FundoCapulana`, `_PintorPraia`), veículos com ícones, letra do
  sistema, mapa real com filtro de cor (não o ilustrado das maquetes).
- Incompleto de propósito: **SOS não envia alerta** (o diálogo di-lo, e tem de
  ser ligado antes de uso real); notas de voz só contam o tempo; Ligar e
  WhatsApp copiam para a área de transferência; "Brilho no máximo" só dá uma
  indicação; PT/EN só traduz o ecrã de entrada; `ContactosApp.linhaPedidos` é
  `null` até haver número real.
- Base de dados por alterar: o código de subida não pode ficar em `corridas`,
  porque o motoqueiro tem `select` em todas as colunas da sua corrida.

Verificado com um teste temporário, já apagado: fluxo do passageiro (entrada à
avaliação) e do motoqueiro (pedido a viagem), em 2 tamanhos e nos 2 temas, sem
exceções nem transbordos, mas sem mapa real e sem o tipo de letra real. Durante
isso, `confirmarSubida`/`concluir` deixaram de esperar pelo `cancel()` da
subscrição, porque o `await` prendia o fluxo no teste.

Por fazer/verificar: teste manual contra um projeto real (ainda não feito);
teste manual no telemóvel das interfaces ROTA e das alterações de navegação
(a instalação falhou — ver conversa); textos do cadastro revistos só por
pesquisa de palavras.

Plano para produção (7 fases, aprovado): 1 fundações, 2 cadastro para todos
os veículos, 3 corridas reais com Realtime, 4 ecrãs em falta, 5 segurança e
comunicação, 6 painel de administração, 7 acabamento.

Fase 1 feita (Android): flavors `passageiro`/`motorista` com ids `mz.rota.*`
e nomes por `manifestPlaceholders["nomeApp"]` (o `resValue` está desligado no
AGP atual); namespace e `MainActivity` em `mz.rota`. `TipoAplicacao.sabor`
liga cada ponto de entrada ao seu flavor. `AMBIENTE` (`dev`/`prod`) em
`env/*.json` → `ConfiguracaoAmbiente`; em `prod` a app recusa arrancar sem
Supabase. Assinatura de release por `android/key.properties` (modelo em
`key.properties.exemplo`); sem ele, o release usa a chave de debug. iOS
ainda com um único alvo (`com.example.projectx`): os esquemas por flavor
precisam de um Mac. Ainda simulados mesmo em `prod` até à fase 3: corrida,
pedidos, GPS, lugares, paragens, praças, capulana e voz.

Passa a atualizar esta secção sempre que fechares uma secção da
especificação — não esperes pelo fim do sprint.

Ecrã principal do passageiro simplificado (pedido explícito): mapa em ecrã
inteiro, botão ☰, pílula "Perto de…", botão de recentrar e uma folha em baixo
com "Para onde vais?". Saíram a barra de separadores, o botão "Fala", o bloco
das praças, os chips de paragens, o "Rede fraca? Pede por SMS" e a capulana.
Perfil, viagens e paragens passaram para o menu lateral, como rotas
empilhadas (`/conta/perfil`, `/conta/viagens`, `/conta/paragens`). O
`redirect` só deixa passar rotas empilhadas com sessão iniciada — senão
terminar sessão a partir do Perfil deixava o utilizador nesse ecrã.
`terminarSessaoComConfirmacao` (em `aba_perfil.dart`) é partilhado pelo menu
e pelo Perfil.

Código só por SMS (pedido explícito; o WhatsApp saiu em 21/11/2026, junto com
`CanalCodigo`). "Entrar" no ecrã do número chama `continuarParaCodigo(telefone)`,
que muda de fase **sem enviar**; o `EcraVerificacaoOtp` pede a SMS sozinho ao
abrir (`enviarCodigo()`), e depois da contagem de 60 s mostra "Reenviar
código". No simulado o código é `123456`.

Pedido de viagem num só ecrã (pedido explícito): `EcraEscolherViagem` e a rota
`/corrida/escolher` foram apagados; `FaseCorrida.semCorrida` resolve sempre
para `/inicio`. A folha em baixo do mapa (`inicio/apresentacao/widgets/
folha_pedido_viagem.dart`) mostra "Para onde vais?" e os três veículos; com
destino, mostra a linha do destino (✕ limpa), preços por veículo, forma de
pagamento, "Mais opções" (zona, carga, barco, nota) e "Pedir …". O mapa
desenha a rota e enquadra-a. Com destino, o voltar do sistema limpa o destino.
Sem faixa de capulana no ecrã principal. Nota: `EcraMapaInicio` e a folha
importam `controladorCorridaProvider` de `corrida/apresentacao/` — já
acontecia antes, mas contraria a regra de não importar de `apresentacao/` de
outra funcionalidade; resolver se o controlador mudar de sítio.

Veículos com fotografias reais (pedido explícito): `assets/veiculos/`
(`mota.jpg`, `txopela.jpg`, `taxi.jpg`, 600×400, recortadas de fotos da
Wikimedia Commons sob CC BY-SA 4.0). `pubspec.yaml` ganhou a secção `assets:`
(sem dependências novas). `IlustracaoVeiculo` mostra a foto em 3:2 com cantos
arredondados, e `tamanho` passou a ser a altura (por omissão 48, antes 56 de
ícone). A camioneta continua com ícone. A licença obriga a mostrar os
créditos: `nucleo/constantes/creditos_imagens.dart` + `EcraCreditosImagens`
(`/conta/creditos-imagens`, no menu lateral). Ao trocar ou acrescentar fotos,
atualizar essa lista.

Uma só app (pedido explícito, substitui as duas apps da Fase 1):
`TipoAplicacao`, `tipoAplicacaoProvider`, `main_passageiro.dart`,
`main_motoqueiro.dart` e o flavor `motorista` foram removidos. Escolha de tipo
em `/tipo` (ver regra 6). Migração `20261108000004_papel.sql` acrescenta
`perfis.papel` — aplicada no projeto Supabase (11/11/2026). A instalação antiga
"ROTA Motorista" (`mz.rota.motorista`) fica no telemóvel até ser desinstalada
à mão.

Cadastro do motorista por veículo (pedido explícito). Depois do código,
`/tipo` mostra 4 opções diretas: Passageiro, Mototaxista, Txopelista,
Taxista (as três últimas guardam `TipoUtilizador.motoqueiro` e põem o veículo
em `EstadoCadastro.tipoVeiculo`). Cada tipo tem a sua rota de fase com um só
formulário (`EcraCadastroMotorista(tipo:)`): `/cadastro/mota`,
`/cadastro/txopela`, `/cadastro/taxi`. Todos: nome, email, cor, placa, foto
do motorista, veículo de frente, de trás com a placa; txopela e táxi + carta
de condução; táxi + marca e modelo (`documentosExigidos`, `exigeMarcaModelo`
no domínio). As fotos ficam locais até "Enviar para aprovação", que faz
`ControladorCadastro.enviarParaAprovacao`: guarda dados → veículo → envia
fotos → submete, e pára no primeiro erro. `FaseCadastro` ficou
`inicial/formulario/pendente/rejeitado/aprovado`; `/cadastro`
(`EcraCadastroACarregar`) só aparece a quem volta sem tipo escolhido nesta
sessão. Recuar do formulário volta à escolha
(`ControladorAutenticacao.voltarAEscolherTipo`, e `cancelarEscolhaTipo`
regressa onde estava). No menu do passageiro: "Trabalhar como motorista".
Saíram BI, bairro, distrito, contacto de emergência, livrete, ano de fabrico,
`distritos_inhambane.dart`, `IndicadorPasso` e os 3 ecrãs de passos. Migração
`20261108000005_cadastro_por_veiculo.sql` — validada num Postgres 16 +
PostGIS local e aplicada no Supabase (11/11/2026). A aprovação continua manual (painel do Supabase).

GPS real e paragens (pedido explícito): `repositorioLocalizacaoProvider` passa
a usar `RepositorioLocalizacaoGeolocator` (o simulado fica só como classe). O
ecrã "Gravar paragem" tem a secção "Onde fica?": ao abrir pede a posição
exata ao GPS e põe o pin lá ("A tua localização atual"); arrastar o mapa muda
para "Ponto escolhido no mapa", com o botão "Usar a minha localização atual".
Saiu a faixa de capulana desse ecrã. Preço mínimo: a mota nunca custa menos de
50 MT — `RepositorioPrecosSimulado._precoMinimo` e migração
`20261108000006_preco_minimo.sql` (`tarifas.preco_minimo`, `calcular_preco`
com `greatest`) — aplicada no Supabase (11/11/2026). O login com Supabase está
ligado (`env/dev.json`), com Twilio Verify; enquanto a conta Twilio for trial,
os números de Moçambique não recebem SMS — usar os números de teste do
Supabase. Sessão guardada: quem já entrou não pede código outra vez; o
splash mostra "Tentar de novo" se a verificação falhar sem internet.

Microfone real (pedido explícito; pacotes aprovados pelo utilizador:
`speech_to_text`, `record`, `just_audio`; `RECORD_AUDIO` + `queries`
RecognitionService no Android, `NSMicrophoneUsageDescription` e
`NSSpeechRecognitionUsageDescription` no iOS). Em "Vais onde?" o microfone
**dita o destino** (`ReconhecedorVoz` + `ControladorDitado`, pt_MZ → pt_PT →
pt_BR): a frase passa por `extrairDestino` ("quero ir ao…" sai),
`ControladorPesquisaDestino.pesquisarPorVoz` pesquisa já e, havendo
resultado, o primeiro é escolhido e o ecrã principal mostra veículos e
preços. A pesquisa simulada de lugares passou a ser palavra a palavra, sem
acentos (`correspondencia_texto.dart`), com desempate pela distância. Em
"Gravar paragem" o `PainelVoz` grava a sério (m4a em `Directory.systemTemp`)
e tem "Ouvir"; saiu o aviso "Modo de teste" e o parâmetro `aoUsar`. A nota de
voz do pedido de corrida (`ControladorCorrida.definirNotaVoz`) deixou de ser
preenchida pela pesquisa. As notas de voz ainda não são enviadas para o
Supabase (ficam no telemóvel).

Destino no ecrã principal (pedido explícito): a folha tem uma caixa de texto
real com o microfone dentro; ao escrever ou ditar, a folha mostra
`ListaLugares`/`ResultadosPesquisa` (agora em
`inicio/apresentacao/widgets/lista_destinos.dart`) e "Marcar no mapa"; ao
escolher, mostra veículos e preços. `EcraPesquisaDestino` só continua a ser
usado por `EcraEmViagem`. O ditado procura primeiro nos marcos e paragens
conhecidos (`pesquisarPorVoz(conhecidos:)`), depois na lista de lugares.
"Perto de: …" só aparece com um marco a menos de 3 km. Crédito do mapa sem o
"flutter_map" ("© OpenStreetMap", obrigatório pela licença). O `PainelVoz` da
paragem tem passos claros: gravar → parar → Ouvir / Gravar de novo / Apagar.

Site público (pedido explícito; plano aprovado: página de apresentação em `/`
+ app Flutter web em `/app/`, alojados no Cloudflare Pages, publicados por
GitHub Actions a cada push para `main`, mesmo Supabase que a app). Passo 1
feito — a app compila para web (`flutter build web --base-href /app/`):
`partilhado/widgets/imagem_local.dart` (`ImagemLocal`: `Image.network` no
browser, onde o `image_picker` devolve `blob:`, e `Image.file` no telemóvel)
substitui os `Image.file` do cadastro, da paragem e da capulana; o envio de
fotos usa `XFile(caminho).readAsBytes()` + `uploadBinary`; o `GravadorVoz`
grava Opus em memória no browser e toca por `setUrl`. Ícones e
`web/index.html`/`manifest.json` com o nome e as cores da ROTA (ícones
gerados: "R" amarelo sobre marinho — provisórios até haver logótipo).
Passo 2 feito — `site/` é HTML estático sem dependências (`index.html`,
`privacidade.html`, `404.html`, `estilo.css` com tema claro/escuro,
`robots.txt`, `sitemap.xml`, `_headers`, `_redirects`). Tem cópias das fotos
de `assets/veiculos/` em `site/imagens/veiculos/` (ao trocar fotos, trocar
nos dois sítios e nos créditos do rodapé) e dos ícones de `web/`. Marcadores
substituídos na publicação: `__ENDERECO_SITE__` (endereço público, sem `/`
final) e `__CONTACTO__` (email da política de privacidade). A app usa
endereços com `#`, por isso `/app/` não precisa de reescrita; `_headers`
põe `/app/*` em `no-cache` para cada publicação chegar logo aos browsers.
Passo 3 feito — `.github/workflows/publicar-site.yml`: a cada push para
`main` (ou à mão), compila a app web com `AMBIENTE=prod` e as chaves do
Supabase dos segredos do GitHub, junta `site/` + `build/web` em `dist/app`,
substitui os marcadores e publica com `wrangler pages deploy` (cria o
projeto na primeira vez). Segredos: `CLOUDFLARE_API_TOKEN`,
`CLOUDFLARE_ACCOUNT_ID`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`.
Variáveis: `CONTACTO_EMAIL` (obrigatória), `CLOUDFLARE_PROJETO` (por
omissão `rota`), `ENDERECO_SITE` (por omissão `https://<projeto>.pages.dev`).
A versão do Flutter está fixada no workflow (3.44.6) — atualizar ao mudar a
local. Verificado localmente (junção e `/app/` a abrir servida por HTTP);
ainda não corrido no GitHub. A app web abre ao público já com corridas
simuladas — decisão do utilizador.

Migrações 4, 5 e 6 aplicadas no projeto Supabase em 11/11/2026, coladas
no SQL Editor como um só script com `if not exists`, numa transação (não há
acesso direto à base de dados nem histórico de migrações da CLI). Antes,
validadas num Postgres 16 + PostGIS em Docker com imitações de `auth`/
`storage`: a 000005 tinha `exigidos || 'carta_conducao'` sem `::text`, o
que dava "malformed array literal" e impedia qualquer txopela ou táxi de
submeter o cadastro — corrigido antes de aplicar. Testado: mota submete sem
carta; txopela e táxi dão `documentos_em_falta` sem carta e submetem com
ela; mota numa viagem de 300 m custa 50 MT.

SMS pelo SIM da ROTA (pedido explícito, substitui o Twilio; Firebase posto de
parte porque obrigava a refazer ids e RLS). O Supabase Auth continua a gerar
e validar o código; o hook "Send SMS" (tipo Postgres) chama
`public.gancho_enviar_sms`, que só põe a mensagem em `privado.sms_pendentes`.
Um telemóvel Android com o SIM da ROTA (app "ROTA Gateway") entra
com uma conta de email registada em `privado.gateways_sms` e usa
`gateway_reservar_sms` / `gateway_confirmar_sms`. Códigos com mais de 5 min
expiram, reservas sem resposta há 2 min voltam à fila, 3 falhas desistem, e
o texto (com o código) é apagado assim que a SMS sai. Migração
`20261121000007_gateway_sms.sql` — validada no PGlite (o Docker não
arrancou), ainda **não aplicada** no Supabase.

App "ROTA Gateway": flavor Android `gateway` (`mz.rota.gateway`), ponto de
entrada `lib/main_gateway.dart`, nunca publicada:

```
flutter run --flavor gateway -t lib/main_gateway.dart --dart-define-from-file=env/dev.json
```

`SEND_SMS` e o código nativo só existem em `android/app/src/gateway/` — a
`MainActivity` passou de `src/main` para `src/passageiro` e `src/gateway`.
No gateway: `CanalGateway` (canal `mz.rota/gateway_sms`, contexto da
aplicação: enviar com confirmação do Android, permissões, cartões SIM,
serviço, bateria), `MotorGateway` (motor Flutter em cache, não morre com a
atividade) e `ServicoGateway` (serviço em primeiro plano `specialUse` +
wake lock, `START_STICKY`). Com o serviço ligado o gateway continua com a app
fechada; se o Android matar o processo, o serviço volta e `verificar()`
(chamado no `main`, fora dos widgets) religa sozinho. Dual SIM: a escolha
fica nas `SharedPreferences` nativas (`null` = SIM predefinido para SMS); SIM
escolhido ausente → falha `sim_indisponivel`. Dart em
`funcionalidades/gateway_sms/` (sem GoRouter: dois ecrãs escolhidos por
`FaseGateway`), consulta a fila a cada 3 s. `CampoTexto` ganhou `ocultar`. O
Android pede confirmação ao fim de 30 SMS em 30 min por app — no telemóvel
gateway: `adb shell settings put global sms_outgoing_check_max_count 10000`
(já feito no Redmi 9A de teste).

Nome **Vila Rota** (pedido explícito, 21/11/2026; antes "ROTA"): Android
(`nomeApp`), iOS (`CFBundleDisplayName`), web, site, `LogoRota` e textos. Os
ids (`mz.rota.*`), o package Dart (`project_x`) e os nomes de classes
(`LogoRota`, `elementos_rota.dart`) ficam iguais. A SMS do código passa a
"Vila Rota: o teu código é …" (na migração 000008, abaixo). O
`EcraSplash` mostra só "Vila Rota" e "VILANKULOS · INHAMBANE" sobre
`FundoVilankulos` (`CustomPaint`: pôr do sol, Bazaruto, dhow, praia) — sem
capulana. Fases seguintes, por esta ordem (decisão do utilizador): táxi real
→ segurança → estética → leveza; a voz fica.

Fases D, E, B e C (21/11/2026, pedido explícito: "faz tudo").

**D — corridas reais.** Migração `20261121000008_corridas_reais.sql`
(validada no PGlite 0.5 + PostGIS com todas as anteriores; **por aplicar** no
Supabase — a app compilada com `env/dev.json` já a usa). Código de subida em
`privado.codigos_subida` (o motoqueiro não o lê; 5 tentativas; código errado
devolve `null` para a tentativa contar), pagamento em `corridas`, RPCs
`estado_corrida` (estado + posição, consultada a cada 3 s — sem Realtime),
`motoqueiro_da_corrida`/`passageiro_da_corrida`, `corrida_ativa` (retomar com
a app fechada a meio), `minhas_viagens`, `resumo_motoqueiro_hoje`,
`registar_sos` (`public.alertas_sos`, só visível no painel),
`corridas_disponiveis` com nome/avaliação do passageiro (só pedidos < 10 min
e motoristas com posição < 2 min), `pedir_corrida` cancela os próprios
pedidos > 10 min. `repositorioCorridaProvider` e
`repositorioPedidosMotoqueiroProvider` passam a Supabase quando configurado.
Passageiro: `FaseCorrida.aProcurar` → `/corrida/a-procurar`
(`EcraAProcurarMotorista`, desiste aos 5 min); daí em diante as fases mudam
só pelo que o servidor diz (`SituacaoCorrida`) — saíram "Já subi" e
"Cheguei". Motorista: ciclo de 4 s (posição de 8 em 8 s, pedidos ou
confirmação de que o passageiro não cancelou), recusados não voltam,
cancelar antes de iniciar, ligar ao passageiro. Paragens no percurso só na
app. Gorjeta não vai para o servidor. Separadores Corridas/Ganhos do
motorista continuam vazios (só o Início tem números reais).

**E — segurança.** Telefone do outro só durante a corrida (política de
`perfis` e RPCs); limites: 10 pedidos/hora por passageiro, 5 SMS/hora por
número, 300 SMS/hora no total; com o gateway sem sinal há mais de 1 min o
hook responde logo com erro (mensagens com prefixo `[vila_rota] `, traduzidas
em `cliente_supabase.dart`). SOS real: regista o alerta e liga para
Polícia 119 / Ambulância 117 / Bombeiros 198. Ligar e partilhar a sério pelo
canal `mz.rota/telefone` (`nucleo/plataforma/acoes_telefone.dart`;
`MainActivity` do flavor passageiro e `AppDelegate.swift` — **o Swift não foi
compilado**, falta testar num Mac); sem suporte, copia.
`android:allowBackup="false"`. Política de privacidade atualizada.

**B — leveza.** Release por arquitetura: passageiro 16,6 MB (armeabi-v7a) /
19,2 MB (arm64), gateway 16,2 MB (antes ~170 MB em debug).
`cupertino_icons` saiu do `pubspec.yaml` (não era usado). Gradle limitado a
2,5 GB (+1 GB Kotlin): com 8 GB o PC de 8 GB de RAM rebentava.

```
flutter build apk --release --flavor passageiro --split-per-abi --obfuscate --split-debug-info=build/simbolos --dart-define-from-file=env/prod.json
flutter build appbundle --release --flavor passageiro --obfuscate --split-debug-info=build/simbolos --dart-define-from-file=env/prod.json
```

**C — estética (parcial).** Entrada com a mesma paisagem do splash e sem a
faixa de capulana; "Sem dados?" só com número real; painel do motorista sem
números inventados (ganhos e corridas de hoje reais, sem o cartão falso da
subscrição). Revisto por imagens geradas (splash, entrada, código, tipo, nos
dois temas); os ecrãs com mapa não foram revistos assim.

Por fazer antes do lançamento: aplicar a migração 000008; `env/prod.json` e
`android/key.properties` (não existem); número de teste para os revisores das
lojas; teste manual de uma viagem real com dois telemóveis.

## Mudança de foco: All with us (26/12/2026, pedido explícito)

A app passa a ser a **All with us**, uma super-app de serviços moçambicanos
organizada como o WeChat. Só entram clientes: a escolha passageiro/motorista
sai do registo. Registo por email e senha, com a cidade (Vilankulos ou
Maputo) e um texto "Sobre nós". Serviços por cidade: Maputo só Xitique;
Vilankulos Táxi (o foco atual), Food delivery, Farmácias, Encontrar
profissional, Riqueza da Nossa Terra, Eventos e Xitique. Cores e estilo da
foto de referência (marinho + dourado, marca "Smart TBG" na foto: usam-se só
as cores, nunca o logótipo). Um ecrã de cada vez.

Passo 1 feito: paleta marinho `#0B1E4F` / dourado `#F0B323` em `CoresApp`
(no tema escuro o `primary` é dourado, porque o marinho desaparece no fundo);
`MarcaAllWithUs`/`EmblemaAllWithUs` em `partilhado/widgets/marca_all_with_us.dart`
(sol e ondas em `CustomPaint`); `EcraBoasVindas` (`/boas-vindas`, fase
`semSessao`, sempre marinho nos dois temas). Nova fase `FaseAutenticacao.entrar`
→ `/entrar`. Por agora "Entrar" e "Criar conta" levam os dois ao ecrã antigo
do telemóvel, que ganhou seta e voltar do sistema para as boas-vindas.
Passo 2 feito: `EcraCriarConta` (`/criar-conta`, fase
`FaseAutenticacao.criarConta`): nome, email, senha (mín. 8, com botão de
ver), cidade (`Cidade` em `autenticacao/dominio/cidade.dart`) e cartão
"Sobre nós" sempre marinho. `RepositorioAutenticacao.criarConta` devolve
`null` quando o Supabase exige confirmação do email; aí a fase passa a
`entrar` com `EstadoAutenticacao.emailPorConfirmar`. No Supabase, a cidade e
o nome vão em `user_metadata` (sem migração nova: o gatilho `criar_perfil`
cria a linha em `perfis`); `papel` fica `passageiro`. `_faseDe` deixou de
mandar para `/tipo`: sem tipo, a pessoa é cliente. `Utilizador` ganhou
`email` e `cidade`; `CampoTexto` ganhou `sufixo` e `dicasPreenchimento`.
No painel do Supabase falta ligar o fornecedor Email (e decidir se exige
confirmação).

Passo 3 feito: `EcraEntrar` (`/entrar`, fase `entrar`): email, senha (com
ver), "Esqueceste a senha?" (diálogo → `pedirNovaSenha`, no Supabase
`resetPasswordForEmail`), aviso de email por confirmar e, só no simulado,
faixa "Modo de teste" que preenche `teste@allwithus.co.mz` / `12345678`
(`RepositorioAutenticacao.contaDeTeste`, substitui `codigoDeTeste`). **O
login por telefone saiu de vez**: apagados `EcraLoginTelefone`,
`EcraVerificacaoOtp`, `CampoCodigo`, a fase `aguardaCodigo`, a rota
`/verificacao`, `pedirCodigo`/`confirmarCodigo` e `voltarAoNumero` — o que
está acima sobre código por SMS e `123456` na autenticação já não se aplica
(o `codigoDeTeste` das corridas é outra coisa e continua). A app Gateway
mantém o seu login próprio. Por fazer: o link de "senha nova" do Supabase
cai no Site URL do projeto, e nem a app nem o site têm ainda o ecrã para
definir a senha nova (`updateUser(password)`).

Passo 4 feito: `EcraInicio` (`/inicio`) com três separadores (Início,
Mensagens, Eu; `IndexedStack`, o voltar regressa ao Início antes de sair).
Início = `AbaServicos`: cabeçalho marinho (paisagem só em Vilankulos),
cidade "▾" (`mostrarSeletorCidade`), avatar → Eu, "Descobre <cidade>",
pesquisa sem acentos (`Servico.correspondeA`, usa `normalizarTexto`), um
cartão "Em destaque" (o 1.º serviço da cidade) e grelha 3×. `Servico`
(`inicio/dominio/servico.dart`, `Servico.daCidade`): só `taxi` tem
`disponivel`; os outros abrem uma folha "Em breve". `ControladorInicio`
(`cidade`, `pesquisa`, `servicoAberto`) repõe-se a cada sessão; a mudança de
cidade **não é guardada no servidor** ainda. Navegação do táxi por estado:
`abrirServico(Servico.taxi)` → o `redirect` manda para
`/permissao-localizacao` ou `/taxi` (o mapa, antes em `/inicio`);
`fecharServico()` volta à grelha. Uma corrida a meio passa à frente da
grelha. O mapa perdeu o menu ☰ (`_MenuLateral`): tem seta "Voltar aos
serviços", e Viagens, Paragens, Créditos e Terminar sessão estão no
separador Eu (`AbaEu`). "Trabalhar como motorista" saiu da interface (o
código do motorista continua). Mensagens é só `EstadoVazio`.
`FundoVilankulos` passou para `partilhado/widgets/`. Próximo: os serviços,
um a um.

Táxi sem ecrã de permissão (pedido explícito): o `redirect` leva o táxi
direto para `/taxi`; o mapa chama `pedirPermissao()` ao abrir e fica centrado
em Vilankulos sem localização; o botão de recentrar pede a permissão se
faltar. `/permissao-localizacao` e `EcraPermissaoLocalizacao` ficaram sem
uso. "Riqueza Nossa Terra" = venda de produtos alimentares moçambicanos (sem
importação).

Administração, passo 1 (pedido explícito, 27/12/2026): **um só master**
(índice único `administradores_um_so_master`), que nomeia e retira os outros
administradores; os administradores gerem conteúdos. Migração
`20261227000009_administracao.sql` (aplicada a 27/12/2026, ver passo 2): `administradores`,
`privado.eh_admin()`/`eh_master()` (as tabelas de conteúdo futuras usam
`eh_admin()` nas regras: toda a gente lê, só admins escrevem),
`meu_papel_administracao()`, `nomear_administrador(email)`,
`retirar_administrador(id)`, `listar_administradores()`,
`servicos_cidade` (com os valores atuais; a app ainda não a lê),
`decidir_cadastro(motorista, aprovar, motivo)` e regras para admins verem
perfis, cadastros e documentos. Validada no PGlite (sem PostGIS) sobre uma
imitação de `auth`/`perfis`/`motoqueiros`: 26 testes, incluindo quem não pode
fazer o quê. O master marca-se uma vez com `supabase/definir_admin_master.sql`
(tem o email pessoal, está no `.gitignore`), depois de a conta existir.
Na app: `Utilizador.administracao` (`PapelAdministracao`), lido por RPC; se a
migração faltar, entra-se na mesma sem painel. `RepositorioAutenticacao.
contasDeTeste` (lista) — no simulado há também `admin@allwithus.co.mz` /
`12345678` (master). Separador Eu → "Administração" (só admins) →
`EcraAdministracao` (`/admin`, empilhada; o `redirect` devolve quem não é
admin). Secções em `administracao/dominio/seccao_administracao.dart`: Plataforma
(Serviços por cidade, Motoristas, Administradores — esta só para o master) e
Conteúdo dos serviços (Eventos, Farmácias, Comida, Profissionais, Riqueza Nossa
Terra, Xitique). Todas mostram "Em breve" por agora (`pronta = false`).
Próximo: Serviços por cidade → Motoristas → Administradores; as de conteúdo
chegam com cada serviço.

Administração, passo 2 (pedido explícito, 27/12/2026): as três secções de
gestão funcionam (`SeccaoAdministracao.pronta` = `ehGestao`), como rotas
empilhadas `/admin/servicos`, `/admin/motoristas` e `/admin/administradores`.
O `redirect` devolve qualquer `/admin…` a quem não é admin, e
`/admin/administradores` a quem não é master.

- **Serviços por cidade.** `Servico` tem agora `codigo` (o do servidor) e
  `temEcras` (só o táxi); `ServicoNaCidade` (`visivel`, `disponivel`,
  `ordem`; `abre` = visível + disponível + com ecrãs) com `predefinidos`
  iguais à migração. `RepositorioServicos` (simulado / Supabase, tabela
  `servicos_cidade`; sem a tabela usa os predefinidos) e
  `catalogoServicosProvider` (`ControladorCatalogoServicos`, em
  `inicio/dados/`) são partilhados pelo Início e pelo painel: o que o admin
  muda aparece logo na grelha. O Início ganhou o estado a carregar (blocos a
  pulsar) e o de erro com "Tentar de novo". `icones_servico.dart` passou
  para `partilhado/widgets/`. O admin só consegue abrir um serviço com ecrãs.
- **Motoristas.** Lista dos cadastros `pendente` (RPC `cadastros_pendentes`,
  com os caminhos das fotos) → folha com os dados e as fotografias (URLs
  assinados de 1 h; o Storage passou a deixar admins lerem o bucket
  `documentos`) → Aprovar (confirmação) ou Rejeitar (motivo obrigatório,
  que o motorista vê). No simulado há dois cadastros de exemplo, sem fotos.
- **Administradores.** Lista (RPC `listar_administradores`), "Nomear
  administrador" por email (a pessoa tem de ter conta; no simulado só
  `teste@allwithus.co.mz`) e retirar (o master não sai).

A migração 000009 ganhou a regra do Storage e `cadastros_pendentes()`;
validada outra vez no PGlite (30 testes). **Aplicada** no Supabase em
27/12/2026, junto com o master, colando no SQL Editor
`supabase/aplicar_administracao.sql` (migração + master numa transação; tem
o email pessoal, está no `.gitignore`). O master está confirmado.
Verificado com um teste temporário (já apagado), nos dois temas: esconder
um serviço tira-o da grelha, rejeitar sem motivo é recusado, nomear um
email sem conta dá o aviso certo, nomear e retirar funcionam. Corrigido
nisso: o aviso depois de decidir usava o contexto da folha já fechada. O
diálogo "Terminar sessão?" deixou de falar em código por SMS.

Criar conta e senha nova com o Supabase real (pedido explícito, 27/12/2026).
O projeto tem "Confirm email" ligado e usa o servidor de email incluído no
Supabase, que só entrega aos emails da equipa do projeto (e poucos por hora):
por isso criar conta e pedir senha nova falhavam para outros emails. **Isto
resolve-se no painel** (SMTP próprio em Authentication → Emails, ou desligar
"Confirm email"); a app não o consegue contornar. Na app: `signUp` e
`resetPasswordForEmail` mandam `emailRedirectTo`/`redirectTo` para a própria
app no browser (`origin + path`, serve para `/app/`); no telemóvel fica o
Site URL, porque ainda não há link próprio. Nova fase
`FaseAutenticacao.novaSenha` → `/nova-senha` (`EcraNovaSenha`: senha +
confirmar, "Guardar senha", "Cancelar" termina a sessão), aberta por
`RepositorioAutenticacao.pedidosNovaSenha` (o evento `passwordRecovery` do
Supabase, que se repete a quem subscreve tarde; `_aRecuperarSenha` impede o
`verificarSessao` do arranque de passar à frente) e gravada com
`definirNovaSenha` (`updateUser`). O link tem de ser aberto no mesmo browser
onde se pediu (o Supabase usa PKCE). Erros novos traduzidos:
`email_address_not_authorized`, `same_password` e "Error sending … email".
Nas "Redirect URLs" do Supabase têm de estar `http://localhost:8090/**` e o
endereço público do site.


Eventos (pedido explícito, 28/12/2026: "desenvolva todas as partes").
Modelo de dinheiro: o cliente paga por M-Pesa/e-Mola **para a conta da All
with us** com a referência da compra (`EV-XXXXX`), carrega em "Já paguei"
(número + código da transação, opcional) e um admin confirma contra o
extrato em Administração → Pagamentos; só então os bilhetes são emitidos
(com SMS do código pela fila do gateway, se a migração 000007 existir). A
comissão é por evento (`comissao_percentual`, 0–50, por omissão 8) e ou é
somada ao preço como "taxa de serviço" (`taxa_paga_pelo_cliente`) ou sai do
que o organizador recebe. Os admins criam os eventos em nome dos
organizadores e registam à mão o que já pagaram a cada um; o relatório
mostra o saldo. Compras pendentes guardam os lugares 2 h; no máximo 3
pendentes por pessoa, 1–10 bilhetes por compra; preço 0 = convite, pago
logo.

- Bilhetes: código de 10 caracteres sem letras confusas (`XXX-XXXX-XXX`) +
  QR (`qr_flutter`, sempre marinho sobre branco: `partilhado/widgets/
  qr_bilhete.dart`). "Os meus bilhetes" (`/bilhetes`, `/bilhetes/:id`), também
  no separador Eu e no ícone da lista de eventos.
- Papel: o admin gera lotes por tipo (contam na lotação) e imprime os cartões
  em `/admin/eventos/:id/papel/:lote` (Ctrl+P no browser). O organizador
  vende-os e fica com o dinheiro; a comissão dos que **entraram** é
  descontada no saldo.
- Porta: porteiros nomeados por email por evento (`porteiros_evento`);
  admins validam sempre. `/portaria` → `/portaria/:id`: câmara
  (`mobile_scanner`, o mesmo QR ignorado durante 4 s) ou código escrito.
  "Descarregar lista" permite validar sem rede; as entradas guardadas seguem
  por `registar_entradas_offline`, que devolve os conflitos (bilhete que
  entrou por outra porta). A lista sem rede só conhece esta porta.
- Rotas: `/eventos` é rota de fase (`servicoAberto == Servico.eventos`,
  `Servico.eventos.temEcras = true`); as restantes são empilhadas por
  prefixo (`Rotas.ehEmpilhada`). Painel: secções "Eventos"
  (`/admin/eventos`, criar/editar com cartaz no bucket `cartazes`,
  publicar, cancelar, relatório, papel, porteiros) e "Pagamentos"
  (`/admin/pagamentos`: por confirmar + números M-Pesa/e-Mola).
- Simulado (`DadosEventosSimulados`, um só estado em memória para cliente,
  painel e porta): 3 eventos em Vilankulos + 1 rascunho; qualquer conta
  valida bilhetes (no servidor só porteiros e admins); porteiros só
  `teste@` e `admin@allwithus.co.mz`.
- `pubspec.yaml` ganhou `qr_flutter` e `mobile_scanner`.
- Migração `20261228000010_eventos.sql` (validada no PGlite: 52 testes;
  abre também Eventos em Vilankulos em `servicos_cidade`) — aplicada no
  Supabase a 29/12/2026, colada no SQL Editor. Sem a 000007 (o utilizador
  já não tem o telemóvel gateway) não sai SMS do código: o bilhete fica só
  na app. Os eventos só são visíveis com sessão iniciada.
- Por fazer: reembolsos de eventos cancelados são manuais; pagamento
  automático (API M-Pesa) quando houver contrato.

Bilhetes de grupo (pedido explícito, 29/12/2026). **Um QR por compra**:
`encomendas_bilhetes.codigo_entrada` (dado quando a compra fica paga; as
pagas antes receberam um), com um nome por bilhete (`nomes`, obrigatórios,
2–80 letras; o primeiro vem preenchido com o nome da conta, passado por
`rotas_app.dart`). **Desconto de grupo**: 5% a partir de 5 bilhetes
(`Evento.descontoGrupo`, `desconto_percentual`); a comissão é calculada
sobre o preço já com desconto, por isso o desconto sai da All with us e do
organizador. A folha de compra (`widgets/folha_compra_bilhetes.dart`) tem
número escrito ou −/+, os nomes e a linha do desconto. **Porta em dois
passos**: ler o QR (`consultar_entrada`) só mostra quantos bilhetes, os
nomes e quem comprou, e a câmara pára até o porteiro decidir; "Encerrar
entrada" (`encerrar_entrada`, com confirmação) fecha a compra inteira de uma
vez — grupo incompleto não volta a entrar (decisão do utilizador: as
entradas ficam com quem comprou). Ler depois mostra "Já encerrado", com a
hora e o porteiro. Bilhetes em papel funcionam igual, com 1 entrada. Saíram
`validar_bilhete` e `bilhetes_para_portaria`; a lista sem rede é
`entradas_para_portaria` e `registar_entradas_offline` aceita os códigos de
compra. "Os meus bilhetes" lê `minhas_entradas()` (um cartão por compra).
Na interface, "encerrar" chama-se **"Entregue"** (pedido do utilizador): à
porta o organizador lê o QR, entrega os bilhetes físicos e carrega em
"Marcar como entregue"; "Deixar o QR ativo" não muda nada. O cliente vê
"ENTREGUE ÀS …" e o porteiro "JÁ ENTREGUE". Bilhetes em papel dizem
"Validar"/"JÁ VALIDADO". Os nomes no servidor (`encerrar_entrada`,
`encerrado_em`) ficaram iguais.
Migração `20261229000011_bilhetes_grupo.sql` (validada no PGlite: 30 testes,
e os 52 da 000010 continuam a passar) — **por aplicar** no Supabase.

Site público da All with us (pedido explícito, 29/12/2026). `site/` reescrito
com o nome, a paleta marinho/dourado e o emblema (`site/imagens/emblema.svg`,
o mesmo desenho do `EmblemaAllWithUs`): serviços por cidade, eventos (grupo,
desconto, QR único), como funciona, partilhar (QR, WhatsApp, copiar
endereço), perguntas e privacidade atualizada. Para o Google e a partilha:
título/descrição, Open Graph com `imagens/partilha.png` (1200×630),
JSON-LD `Organization` + `WebSite`, `sitemap.xml` com `qr.html`. Nova
`qr.html` (cartaz imprimível + PNG/SVG). O QR (`qr.svg`, `qr.png`) não está
no repositório: o workflow gera-o na publicação com `segno` (num venv, só no
GitHub Actions) a partir do endereço final. As fotos dos veículos saíram do
site (já não eram usadas), por isso o site deixou de precisar dos créditos
CC BY-SA; a app continua a usá-las e a mostrar os créditos. Projeto
Cloudflare por omissão: `allwithus` → `https://allwithus.pages.dev`.
Ícones novos (sol e ondas sobre marinho) gerados por script para `web/`,
`site/` e `android/.../mipmap-*`; `web/index.html`, `manifest.json`, o nome
Android (`nomeApp`) e o iOS (`CFBundleDisplayName`) passaram a "All with us".
Os ids (`mz.rota.*`) não mudaram. Ainda não publicado: faltam os segredos no
GitHub e o push para `main`.

Lotes de preço nos eventos (pedido explícito, 30/12/2026). O evento tem
1.º, 2.º… lote (até 5, `Evento.numeroLotes`); cada tipo tem um preço por lote
(`TipoBilhete.precosLotes`, vazio = preço único) e o evento inteiro passa de
lote **só à mão**, por um admin (`Evento.loteAtual`; decisão do utilizador).
`TipoBilhete.precoMt` é sempre o preço do lote à venda, por isso compra,
desconto de grupo e comissão não mudaram. Editar evento: secção "Lotes"
("Acrescentar N.º lote" copia os preços do anterior; o lote à venda não se
tira) e um campo de preço por lote em cada tipo. Painel do evento: cartão
"Lotes de preço" → "Mudar de lote" (folha com os preços de cada lote +
confirmação; pode voltar atrás). Cliente: "Desde … · 2.º lote" na lista e
"À venda: 2.º lote." no evento (mais "No próximo lote os preços sobem." se
for o caso). A lotação continua por tipo, para todos os lotes. Compras já
feitas ou por pagar mantêm o preço. Relatório: vendas por lote quando houve
vendas fora do 1.º. Simulado: a Noite de Marrabenta tem 2 lotes.
Migração `20261230000012_lotes.sql` (`eventos.numero_lotes`/`lote_atual`,
`tipos_bilhete.precos_lotes`, `encomendas_bilhetes.lote`,
`lotes_papel.preco_mt` para a comissão do papel não mudar com o lote,
gatilhos que acertam `preco_mt`, RPCs `mudar_lote` e `vendas_por_lote`,
`relatorio_evento` atualizada) — validada no PGlite com a 000009–000011
(21 testes) — **por aplicar**, depois da 000011. Sem ela, os eventos de
preço único continuam a gravar-se (a app só manda os campos dos lotes
quando há lotes) e o relatório aparece sem a divisão por lote.

Registo fiável para muitas pessoas (pedido explícito, 30/12/2026). O que
travava: o servidor de email incluído no Supabase só entrega à equipa do
projeto e poucos por hora — decisão do utilizador: **SMTP próprio com o
Brevo** (configurado no painel: Authentication → Emails → SMTP; depois
subir o limite de emails em Authentication → Rate Limits). Na app:
`signUp` deteta o email já registado (com confirmação ligada o Supabase
devolve um utilizador sem `identities` e não envia nada) e diz para entrar
ou pedir senha nova; entrar sem ter confirmado lança
`ExcecaoEmailPorConfirmar`, que mostra o aviso de confirmar; o aviso tem
"Reenviar email" (`reenviarConfirmacao`, `auth.resend`), com espera de 60 s;
todos os pedidos de autenticação ao Supabase desistem aos 30 s com a
mensagem de ligação; `criarConta`/`entrar` ignoram um segundo toque; nome
com espaços repetidos limpo e máximo de 80 (`Validadores.validarNome`, o
mesmo limite do perfil). "Ainda não tens conta?"/"Já tens conta?" passaram a
`Wrap` (não cabiam com letra grande). Migração
`20261230000013_registo.sql`: o gatilho `criar_perfil` grava logo o nome, a
cidade (coluna nova `perfis.cidade`) e o papel `passageiro` a partir dos
dados do registo, e nunca falha (valores estranhos ficam vazios; em último
caso cria um perfil vazio) — antes, quem confirmava o email ficava sem nome
no perfil; preenche também as contas que já existem. Validada no PGlite
(13 casos, incluindo 100 registos seguidos) — **por aplicar**.

Emails em português (30/12/2026): `supabase/templates/confirmar_conta.html`
("Confirm signup", assunto "Confirma a tua conta na All with us") e
`nova_senha.html` ("Reset password", assunto "Cria uma senha nova na All with
us"), colados à mão no painel (Authentication → Emails → Templates). Testado
de ponta a ponta com uma caixa temporária: o email sai pelo Brevo, a conta
confirma, entra e o perfil fica com nome e cidade. Notas do teste: no Brevo
foi preciso desligar o bloqueio de IPs desconhecidos (Security → Authorized
IPs) e o Username do SMTP é o login `…@smtp-brevo.com`; o Site URL do
projeto tinha `http://localhost:3000` (tem de ser
`https://allwithus.pages.dev/app/`); com remetente Gmail o Brevo reescreve-o
para `…@brevosend.com` (melhor um domínio próprio).
