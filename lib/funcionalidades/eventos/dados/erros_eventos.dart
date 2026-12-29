import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

/// Chaves levantadas pelas funções de
/// `supabase/migrations/20261228000010_eventos.sql`.
const Map<String, String> _errosEventos = <String, String>{
  'esgotado':
      'Já não há bilhetes suficientes deste tipo. Escolhe outro ou '
      'menos bilhetes.',
  'evento_indisponivel': 'Este evento já não está à venda.',
  'quantidade_invalida': 'Escolhe entre 1 e 10 bilhetes.',
  'nomes_invalidos':
      'Escreve o nome de cada pessoa (pelo menos 2 letras, um por bilhete).',
  'metodo_invalido': 'Escolhe M-Pesa ou e-Mola.',
  'bilhete_inexistente':
      'Este tipo de bilhete já não existe. Atualiza a '
      'página.',
  'demasiadas_encomendas':
      'Tens 3 compras à espera de pagamento. Paga ou '
      'cancela uma antes de fazer outra.',
  'encomenda_inexistente':
      'Não encontrámos esta compra. Atualiza e tenta '
      'de novo.',
  'telefone_invalido': 'Escreve o número com que pagaste, com 9 dígitos.',
  'transicao_invalida':
      'Esta compra já mudou de estado. Atualiza e tenta '
      'de novo.',
  'motivo_em_falta': 'Escreve o motivo para o cliente saber o que fazer.',
  'conta_inexistente':
      'Não existe nenhuma conta com esse email. A pessoa '
      'tem de criar conta primeiro.',
  'lote_inexistente': 'Esse lote não existe. Acrescenta-o em "Editar evento".',
  'evento_inexistente': 'Este evento já não existe. Atualiza a lista.',
  'sem_permissao': 'Não tens permissão para fazer isto.',
  'sem_sessao': 'A tua sessão terminou. Entra de novo.',
};

ExcecaoEventos excecaoEventos(Object erro, {required String porOmissao}) {
  if (erro is ExcecaoEventos) {
    return erro;
  }
  if (erro is PostgrestException) {
    final String? propria = _errosEventos[erro.message];
    if (propria != null) {
      return ExcecaoEventos(propria);
    }
    if (erro.code == '23503') {
      return const ExcecaoEventos(
        'Este tipo de bilhete já tem vendas e não pode ser apagado. Deixa-o '
        'ficar ou muda só o nome.',
      );
    }
  }
  return ExcecaoEventos(
    traduzirErroSupabase(erro, porOmissao: porOmissao),
    semLigacao: ehErroDeLigacao(erro),
  );
}
