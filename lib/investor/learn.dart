import 'package:flutter/material.dart';

import '../design/plate.dart';
import '../design/tokens.dart';

/// Um tema de "Aprender a investir".
class LearnTopic {
  const LearnTopic(this.icon, this.title, this.paragraphs);
  final IconData icon;
  final String title;
  final List<String> paragraphs;
}

/// Conteúdo educativo, geral e neutro: explica produtos e cuidados, sem
/// recomendar nenhum. Confirmar sempre condições com a entidade autorizada.
const learnTopics = [
  LearnTopic(Icons.flag_outlined, 'Antes de investir', [
    'Primeiro, um fundo de emergência: o equivalente a 3 a 6 meses de despesas, guardado num sítio seguro e fácil de levantar.',
    'Depois, pague as dívidas mais caras. Raramente um investimento rende mais do que o juro de um crédito ao consumo ou de um cartão.',
    'Invista só dinheiro de que não vai precisar durante o prazo da aplicação, e defina para quê (reforma, casa, estudos dos filhos).',
  ]),
  LearnTopic(Icons.balance_outlined, 'Risco e rendimento', [
    'Quanto maior o rendimento possível, maior o risco de perder parte do dinheiro. Não existe rendimento alto e garantido ao mesmo tempo.',
    'Diversificar (ter várias aplicações diferentes) reduz o impacto de uma correr mal.',
    'Conte com a inflação: se o dinheiro rende menos do que os preços sobem, perde poder de compra mesmo sem perder kwanzas.',
  ]),
  LearnTopic(Icons.savings_outlined, 'Depósito a prazo', [
    'Empresta dinheiro ao banco por um prazo fixo (ex.: 3, 6 ou 12 meses) e recebe um juro combinado à partida.',
    'É das aplicações mais simples e de menor risco. Levantar antes do prazo costuma fazer perder parte ou a totalidade dos juros.',
    'Os juros pagam imposto. Compare sempre a taxa líquida (depois do imposto) entre bancos.',
  ]),
  LearnTopic(Icons.account_balance_outlined, 'Bilhetes do Tesouro (BT)', [
    'Títulos de curto prazo (até um ano) emitidos pelo Estado para se financiar.',
    'Normalmente compram-se abaixo do valor nominal e, no vencimento, recebe-se o valor nominal: a diferença é o rendimento.',
    'Compram-se através de um banco ou de uma sociedade corretora autorizada.',
  ]),
  LearnTopic(Icons.receipt_long_outlined, 'Obrigações do Tesouro (OT)', [
    'Títulos de médio e longo prazo (vários anos) emitidos pelo Estado. Pagam juros periódicos (cupões) e devolvem o capital no fim.',
    'Podem ser vendidas antes do vencimento no mercado secundário (BODIVA), mas o preço nesse momento pode ser maior ou menor.',
    'Existem em kwanzas e algumas indexadas à taxa de câmbio. Leia as condições de cada emissão.',
  ]),
  LearnTopic(Icons.show_chart_rounded, 'Ações', [
    'Uma ação é uma pequena parte de uma empresa. Ganha-se com a subida do preço e com dividendos (parte dos lucros distribuída).',
    'O preço pode descer muito, e os dividendos não são garantidos. É uma aplicação para prazos longos e com risco maior.',
    'Em Angola, as ações de empresas cotadas são negociadas na BODIVA, através de um intermediário autorizado.',
  ]),
  LearnTopic(Icons.description_outlined, 'Obrigações de empresas', [
    'Funcionam como as OT, mas quem pede o dinheiro é uma empresa. Costumam pagar juros mais altos, porque o risco de a empresa não pagar também é maior.',
  ]),
  LearnTopic(Icons.pie_chart_outline_rounded, 'Fundos de investimento', [
    'Juntam o dinheiro de muitas pessoas, gerido por uma sociedade gestora profissional, que o aplica em vários títulos.',
    'Têm comissões de gestão e, por vezes, de entrada e de saída. Leia o documento informativo antes de subscrever.',
    'Confirme que a sociedade gestora e o fundo estão registados na CMC.',
  ]),
  LearnTopic(Icons.apartment_outlined, 'BODIVA e CMC', [
    'A BODIVA (Bolsa de Dívida e Valores de Angola) é onde se negoceiam títulos do Tesouro, obrigações e ações.',
    'A CMC (Comissão do Mercado de Capitais) supervisiona o mercado e autoriza bancos, corretoras e gestoras.',
    'Para investir, abre-se uma conta de valores mobiliários num banco ou numa sociedade corretora autorizada pela CMC.',
  ]),
  LearnTopic(Icons.gpp_maybe_outlined, 'Sinais de burla', [
    'Promessas de ganhos altos e garantidos, sobretudo em pouco tempo.',
    'Ganhar por trazer novas pessoas (esquema em pirâmide) ou pressão para decidir já.',
    'Pedidos para transferir para contas pessoais, ou "investimentos" em criptomoedas e câmbio sem entidade autorizada.',
    'Na dúvida, não invista e confirme na lista de entidades autorizadas da CMC.',
  ]),
];

class LearnView extends StatelessWidget {
  const LearnView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<FtColors>()!;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ListView(
      padding: const EdgeInsets.fromLTRB(FtSpace.lg, FtSpace.md, FtSpace.lg, FtSpace.xl),
      children: [
        TextPlate(
          padding: const EdgeInsets.all(FtSpace.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.school_outlined, color: colors.aiAccent),
            const SizedBox(width: FtSpace.sm),
            Expanded(
              child: Text(
                'Informação educativa e geral. O FINTRACK não recomenda investimentos: antes de decidir, '
                'fale com um banco ou corretora autorizados pela CMC.',
                style: muted,
              ),
            ),
          ]),
        ),
        const SizedBox(height: FtSpace.sm),
        for (final topic in learnTopics)
          TextPlate(
            margin: const EdgeInsets.only(bottom: FtSpace.sm),
            child: ExpansionTile(
              shape: const Border(),
              leading: Icon(topic.icon, color: colors.aiAccent),
              title: Text(topic.title, style: theme.textTheme.titleSmall),
              childrenPadding: const EdgeInsets.fromLTRB(FtSpace.md, 0, FtSpace.md, FtSpace.md),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final p in topic.paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: FtSpace.sm),
                    child: Text(p, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
