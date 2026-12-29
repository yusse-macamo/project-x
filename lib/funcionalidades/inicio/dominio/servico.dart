import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/correspondencia_texto.dart';

/// Serviços da plataforma. Em que cidades aparecem, e se já abrem, decide-o
/// o administrador (tabela `servicos_cidade`); o código só sabe quais têm
/// ecrãs feitos.
enum Servico {
  taxi(
    codigo: 'taxi',
    nome: 'Táxi',
    descricao: 'Viagens dentro da cidade',
    temEcras: true,
  ),
  comida(codigo: 'comida', nome: 'Comida', descricao: 'Entrega de comida'),
  farmacias(
    codigo: 'farmacias',
    nome: 'Farmácias',
    descricao: 'Medicamentos perto de ti',
  ),
  profissionais(
    codigo: 'profissionais',
    nome: 'Profissionais',
    descricao: 'Encontra quem sabe fazer',
  ),

  /// Produtos alimentares feitos em Moçambique, sem importação.
  riquezaNossaTerra(
    codigo: 'riqueza_nossa_terra',
    nome: 'Riqueza Nossa Terra',
    descricao: 'Produtos alimentares moçambicanos',
  ),
  eventos(
    codigo: 'eventos',
    nome: 'Eventos',
    descricao: 'O que se passa na cidade',
    temEcras: true,
  ),
  xitique(codigo: 'xitique', nome: 'Xitique', descricao: 'Poupança em grupo');

  const Servico({
    required this.codigo,
    required this.nome,
    required this.descricao,
    this.temEcras = false,
  });

  /// Valor guardado no servidor.
  final String codigo;
  final String nome;
  final String descricao;

  /// Só um serviço com ecrãs pode ser aberto; os outros ficam "Em breve",
  /// mesmo que o administrador os marque como abertos.
  final bool temEcras;

  static Servico? deCodigo(Object? codigo) {
    for (final Servico servico in values) {
      if (servico.codigo == codigo) {
        return servico;
      }
    }
    return null;
  }

  bool correspondeA(String termo) {
    final String procura = normalizarTexto(termo);
    if (procura.isEmpty) {
      return true;
    }
    return normalizarTexto(nome).contains(procura) ||
        normalizarTexto(descricao).contains(procura);
  }
}

/// Um serviço numa cidade, como o administrador o configurou.
class ServicoNaCidade {
  const ServicoNaCidade({
    required this.cidade,
    required this.servico,
    required this.visivel,
    required this.disponivel,
    required this.ordem,
  });

  final Cidade cidade;
  final Servico servico;

  /// `false` = não aparece nessa cidade.
  final bool visivel;

  /// `false` = aparece como "Em breve".
  final bool disponivel;
  final int ordem;

  /// O que a pessoa vê: aberto só se o admin o abriu e se já há ecrãs.
  bool get abre => visivel && disponivel && servico.temEcras;

  ServicoNaCidade copiarCom({bool? visivel, bool? disponivel}) {
    return ServicoNaCidade(
      cidade: cidade,
      servico: servico,
      visivel: visivel ?? this.visivel,
      disponivel: disponivel ?? this.disponivel,
      ordem: ordem,
    );
  }

  /// Os mesmos valores da migração 20261227000009: usados no modo simulado e
  /// enquanto a tabela não existir no servidor.
  static final List<ServicoNaCidade> predefinidos = <ServicoNaCidade>[
    for (final Servico servico in Servico.values)
      ServicoNaCidade(
        cidade: Cidade.vilankulos,
        servico: servico,
        visivel: true,
        disponivel: servico.temEcras,
        ordem: servico.index + 1,
      ),
    for (final Servico servico in Servico.values)
      ServicoNaCidade(
        cidade: Cidade.maputo,
        servico: servico,
        visivel: servico == Servico.xitique,
        disponivel: false,
        ordem: servico.index + 1,
      ),
  ];

  static List<ServicoNaCidade> daCidade(
    List<ServicoNaCidade> catalogo,
    Cidade cidade,
  ) {
    return catalogo
        .where((ServicoNaCidade s) => s.cidade == cidade)
        .toList(growable: false)
      ..sort((ServicoNaCidade a, ServicoNaCidade b) => a.ordem - b.ordem);
  }

  /// Os que a pessoa vê na grelha, filtrados pela pesquisa.
  static List<ServicoNaCidade> visiveis(
    List<ServicoNaCidade> catalogo,
    Cidade cidade,
    String pesquisa,
  ) {
    return daCidade(catalogo, cidade)
        .where(
          (ServicoNaCidade s) => s.visivel && s.servico.correspondeA(pesquisa),
        )
        .toList(growable: false);
  }
}
