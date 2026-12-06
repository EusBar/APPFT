import 'package:fintrack_core/fintrack_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/labels.dart';
import '../design/plate.dart';
import '../design/tokens.dart';
import '../finance/finance_data.dart';
import '../premium/paywall_screen.dart';
import '../premium/premium.dart';
import '../security/session.dart';
import 'investment_form_screen.dart';
import 'learn.dart';

/// Nome de cada tipo de aplicação.
String investmentTypeLabel(InvestmentType t) => switch (t) {
      InvestmentType.treasuryBond => 'Obrigação do Tesouro (OT)',
      InvestmentType.treasuryBill => 'Bilhete do Tesouro (BT)',
      InvestmentType.deposit => 'Depósito a prazo',
      InvestmentType.stock => 'Ações',
      InvestmentType.fund => 'Fundo de investimento',
      InvestmentType.bond => 'Obrigação de empresa',
      InvestmentType.other => 'Outra aplicação',
    };

IconData investmentTypeIcon(InvestmentType t) => switch (t) {
      InvestmentType.treasuryBond || InvestmentType.treasuryBill => Icons.account_balance_outlined,
      InvestmentType.deposit => Icons.savings_outlined,
      InvestmentType.stock => Icons.show_chart_rounded,
      InvestmentType.fund => Icons.pie_chart_outline_rounded,
      InvestmentType.bond => Icons.receipt_long_outlined,
      InvestmentType.other => Icons.work_outline,
    };

/// Taxa em pontos base como texto ("16,50%").
String rateText(int bp) => '${(bp / 100).toStringAsFixed(2).replaceAll('.', ',')}%';

/// Área Investidor: acompanhar as próprias aplicações, aprender e simular.
/// Informa e acompanha; nunca recomenda produtos (não é consultoria).
class InvestorScreen extends ConsumerWidget {
  const InvestorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Investidor'),
          bottom: const TabBar(tabs: [
            Tab(text: 'As minhas'),
            Tab(text: 'Aprender'),
            Tab(text: 'Simular'),
          ]),
        ),
        body: const TabBarView(children: [
          _MyInvestments(),
          LearnView(),
          _Simulators(),
        ]),
      ),
    );
  }
}

class _MyInvestments extends ConsumerWidget {
  const _MyInvestments();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.extension<FtColors>()!;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final discreet = ref.watch(sessionProvider.select((s) => s.discreet));
    final finance = ref.watch(financeProvider);
    final today = DateTime.now();
    String money(Money m) => amountText(m, discreet: discreet);

    return finance.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('Não foi possível ler os dados.')),
      data: (data) {
        final active = [for (final i in data.investments) if (!i.archived) i]
          ..sort((a, b) => (a.maturityDate ?? DateTime(9999)).compareTo(b.maturityDate ?? DateTime(9999)));
        final archived = [for (final i in data.investments) if (i.archived) i];
        final totals = InvestmentEngine.totals(active, today: today);
        return Stack(children: [
          ListView(
            key: const Key('investments-list'),
            padding: const EdgeInsets.fromLTRB(FtSpace.lg, FtSpace.md, FtSpace.lg, 96),
            children: [
              if (active.isEmpty)
                TextPlate(
                  padding: const EdgeInsets.all(FtSpace.lg),
                  child: Column(children: [
                    Icon(Icons.trending_up_rounded, size: 40, color: colors.aiAccent),
                    const SizedBox(height: FtSpace.sm),
                    Text('Registe as suas aplicações', style: theme.textTheme.titleMedium),
                    const SizedBox(height: FtSpace.xs),
                    Text(
                      'OT, BT, depósitos a prazo, ações ou fundos. O FINTRACK acompanha o valor, os juros '
                      'e avisa antes de cada vencimento.',
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ]),
                )
              else
                for (final e in totals.entries)
                  TextPlate(
                    margin: const EdgeInsets.only(bottom: FtSpace.sm),
                    padding: const EdgeInsets.all(FtSpace.md),
                    child: Row(children: [
                      Expanded(child: _Figure('Aplicado', money(e.value.$1), theme.colorScheme.onSurface)),
                      Expanded(child: _Figure('Valor atual', money(e.value.$2), colors.aiAccent)),
                      Expanded(
                        child: _Figure(
                          'Ganho',
                          money(e.value.$2 - e.value.$1),
                          (e.value.$2 - e.value.$1).minor >= 0 ? colors.income : colors.expense,
                        ),
                      ),
                    ]),
                  ),
              const SizedBox(height: FtSpace.sm),
              for (final i in active) _InvestmentTile(status: InvestmentEngine.status(i, today: today), discreet: discreet),
              if (archived.isNotEmpty)
                TextPlate(
                  margin: const EdgeInsets.only(top: FtSpace.sm),
                  child: ExpansionTile(
                    shape: const Border(),
                    title: Text('Terminadas (${archived.length})', style: theme.textTheme.titleSmall),
                    children: [
                      for (final i in archived)
                        _InvestmentTile(status: InvestmentEngine.status(i, today: today), discreet: discreet, plain: true),
                    ],
                  ),
                ),
              const SizedBox(height: FtSpace.md),
              Text(
                'Valores estimados com juros simples brutos (antes de impostos), a partir da taxa que indicou. '
                'Para o valor exato, use o extrato do banco ou da corretora e indique o "valor atual".',
                style: muted,
              ),
            ],
          ),
          Positioned(
            right: FtSpace.lg,
            bottom: FtSpace.lg,
            child: FloatingActionButton.extended(
              key: const Key('add-investment'),
              icon: const Icon(Icons.add),
              label: const Text('Aplicação'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const InvestmentFormScreen()),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

class _InvestmentTile extends StatelessWidget {
  const _InvestmentTile({required this.status, required this.discreet, this.plain = false});

  final InvestmentStatus status;
  final bool discreet;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<FtColors>()!;
    final i = status.investment;
    final gain = status.gain;
    final pct = i.amount.minor == 0 ? 0.0 : gain.minor * 100 / i.amount.minor;
    final days = status.daysToMaturity;
    final due = days == null
        ? null
        : days < 0
            ? 'Venceu a ${shortDate(i.maturityDate!)}'
            : days == 0
                ? 'Vence hoje'
                : days <= 30
                    ? 'Vence em $days ${days == 1 ? 'dia' : 'dias'}'
                    : 'Vence a ${shortDate(i.maturityDate!)} ${i.maturityDate!.year}';
    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: FtSpace.md, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: colors.aiAccent.withValues(alpha: 0.15),
        child: Icon(investmentTypeIcon(i.type), color: colors.aiAccent),
      ),
      title: Text(i.name),
      subtitle: Text([
        investmentTypeLabel(i.type),
        if (i.institution != null) i.institution!,
        if (i.annualRateBp != null) rateText(i.annualRateBp!),
        if (due != null) due,
      ].join(' · ')),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            amountText(status.value, discreet: discreet),
            style: theme.textTheme.titleSmall?.copyWith(fontFeatures: ftAmountFeatures),
          ),
          if (!discreet)
            Text(
              '${gain.minor >= 0 ? '+' : ''}${pct.toStringAsFixed(1).replaceAll('.', ',')}%${status.estimated ? ' (est.)' : ''}',
              style: theme.textTheme.labelSmall?.copyWith(color: gain.minor >= 0 ? colors.income : colors.expense),
            ),
        ],
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => InvestmentFormScreen(editing: i)),
      ),
    );
    if (plain) return tile;
    return TextPlate(margin: const EdgeInsets.only(bottom: FtSpace.sm), child: tile);
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700, fontFeatures: ftAmountFeatures),
        ),
      ),
    ]);
  }
}

// --- Simuladores ---------------------------------------------------------------

class _Simulators extends ConsumerStatefulWidget {
  const _Simulators();

  @override
  ConsumerState<_Simulators> createState() => _SimulatorsState();
}

class _SimulatorsState extends ConsumerState<_Simulators> {
  final _initial = TextEditingController(text: '100 000');
  final _monthly = TextEditingController(text: '20 000');
  final _rate = TextEditingController(text: '12');
  final _years = TextEditingController(text: '5');

  final _amount = TextEditingController(text: '1 000 000');
  final _days = TextEditingController(text: '365');
  final _rateA = TextEditingController(text: '10');
  final _taxA = TextEditingController(text: '10');
  final _rateB = TextEditingController(text: '16,5');
  final _taxB = TextEditingController(text: '5');

  @override
  void dispose() {
    for (final c in [_initial, _monthly, _rate, _years, _amount, _days, _rateA, _taxA, _rateB, _taxB]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _bp(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (v == null || v < 0 || v > 1000) return null;
    return (v * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<FtColors>()!;
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final premium = ref.watch(premiumProvider);
    final cur = ref.watch(sessionProvider.select((s) => s.profile?.mainCurrency)) ?? Currency.aoa;
    if (premium.loaded && !premium.unlocked) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(FtSpace.lg),
          child: FilledButton.icon(
            icon: const Icon(Icons.workspace_premium_rounded),
            label: const Text('Simuladores fazem parte do Premium'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PaywallScreen(feature: PremiumFeature.simulators)),
            ),
          ),
        ),
      );
    }

    Money? m(TextEditingController c) {
      try {
        return Money.parse(c.text, cur);
      } catch (_) {
        return null;
      }
    }

    Widget field(TextEditingController c, String label, {String? suffix, Key? key}) => Expanded(
          child: TextField(
            key: key,
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: label, suffixText: suffix, border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
        );

    // Juros compostos.
    final initial = m(_initial), monthly = m(_monthly), rate = _bp(_rate);
    final years = int.tryParse(_years.text.trim());
    final points = initial == null || monthly == null || rate == null || years == null || years < 1 || years > 50
        ? null
        : InvestmentSimulator.compound(initial: initial.minor, monthly: monthly.minor, annualRateBp: rate, years: years);

    // Comparar duas aplicações.
    final amount = m(_amount);
    final days = int.tryParse(_days.text.trim());
    final rA = _bp(_rateA), tA = _bp(_taxA), rB = _bp(_rateB), tB = _bp(_taxB);
    final ok = amount != null && days != null && days > 0 && days <= 36500 && rA != null && tA != null && rB != null && tB != null;
    final a = ok ? InvestmentSimulator.simple(amount: amount.minor, annualRateBp: rA, days: days, taxBp: tA) : null;
    final b = ok ? InvestmentSimulator.simple(amount: amount.minor, annualRateBp: rB, days: days, taxBp: tB) : null;
    final best = a == null || b == null ? null : (a.net >= b.net ? 'A' : 'B');

    return ListView(
      padding: const EdgeInsets.fromLTRB(FtSpace.lg, FtSpace.md, FtSpace.lg, FtSpace.xl),
      children: [
        TextPlate(
          padding: const EdgeInsets.all(FtSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Juros compostos', style: theme.textTheme.titleMedium),
            Text('Quanto pode juntar investindo todos os meses.', style: muted),
            const SizedBox(height: FtSpace.md),
            Row(children: [
              field(_initial, 'Valor inicial', suffix: cur.symbol, key: const Key('sim-initial')),
              const SizedBox(width: FtSpace.sm),
              field(_monthly, 'Por mês', suffix: cur.symbol, key: const Key('sim-monthly')),
            ]),
            const SizedBox(height: FtSpace.sm),
            Row(children: [
              field(_rate, 'Taxa anual', suffix: '%', key: const Key('sim-rate')),
              const SizedBox(width: FtSpace.sm),
              field(_years, 'Anos', key: const Key('sim-years')),
            ]),
            const SizedBox(height: FtSpace.md),
            if (points == null)
              Text('Preencha valores válidos (até 50 anos).', style: muted)
            else ...[
              Text('Ao fim de $years ${years == 1 ? 'ano' : 'anos'}', style: muted),
              Text(
                Money(points.last.value, cur).format(),
                key: const Key('sim-result'),
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: colors.aiAccent),
              ),
              Text(
                'Entregou ${Money(points.last.contributed, cur).format()} · juros ${Money(points.last.interest, cur).format()}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: FtSpace.sm),
              for (final p in points.skip(1))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(children: [
                    SizedBox(width: 48, child: Text('${p.year}.º', style: muted)),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Stack(children: [
                          LinearProgressIndicator(
                            value: p.value / points.last.value,
                            minHeight: 10,
                            color: colors.aiAccent,
                            backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.06),
                          ),
                          LinearProgressIndicator(
                            value: p.contributed / points.last.value,
                            minHeight: 10,
                            color: theme.colorScheme.primary,
                            backgroundColor: Colors.transparent,
                          ),
                        ]),
                      ),
                    ),
                  ]),
                ),
              Text('Verde: o que entregou · violeta: com juros. Estimativa sem impostos nem inflação.', style: muted),
            ],
          ]),
        ),
        const SizedBox(height: FtSpace.md),
        TextPlate(
          padding: const EdgeInsets.all(FtSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Comparar duas aplicações', style: theme.textTheme.titleMedium),
            Text('Ex.: depósito a prazo contra uma OT, com o imposto sobre os juros.', style: muted),
            const SizedBox(height: FtSpace.md),
            Row(children: [
              field(_amount, 'Valor', suffix: cur.symbol),
              const SizedBox(width: FtSpace.sm),
              field(_days, 'Prazo', suffix: 'dias'),
            ]),
            const SizedBox(height: FtSpace.sm),
            Row(children: [
              field(_rateA, 'Taxa A', suffix: '%'),
              const SizedBox(width: FtSpace.sm),
              field(_taxA, 'Imposto A', suffix: '%'),
            ]),
            const SizedBox(height: FtSpace.sm),
            Row(children: [
              field(_rateB, 'Taxa B', suffix: '%'),
              const SizedBox(width: FtSpace.sm),
              field(_taxB, 'Imposto B', suffix: '%'),
            ]),
            const SizedBox(height: FtSpace.md),
            if (!ok)
              Text('Preencha valores válidos.', style: muted)
            else
              Row(children: [
                for (final (label, r) in [('A', a!), ('B', b!)])
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Aplicação $label', style: muted),
                      Text(
                        '+${Money(r.net, cur).format()}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: label == best ? colors.income : null,
                        ),
                      ),
                      Text('Bruto ${Money(r.gross, cur).format()} · imposto ${Money(r.tax, cur).format()}',
                          style: theme.textTheme.labelSmall),
                    ]),
                  ),
              ]),
            const SizedBox(height: FtSpace.sm),
            Text(
              'Confirme as taxas e o imposto aplicável com o banco ou a corretora. Simulação educativa, '
              'não é uma recomendação.',
              style: muted,
            ),
          ]),
        ),
      ],
    );
  }
}
