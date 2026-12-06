import 'package:fintrack_core/fintrack_core.dart';
import 'package:test/test.dart';

void main() {
  const aoa = Currency.aoa;
  Investment ot({Money? current, int? rate = 1650, DateTime? maturity}) => Investment(
        id: 'i',
        type: InvestmentType.treasuryBond,
        name: 'OT 2028',
        institution: 'BAI',
        amount: const Money(100000000, aoa), // 1 000 000 Kz
        currentValue: current,
        annualRateBp: rate,
        startDate: DateTime(2026, 1, 1),
        maturityDate: maturity ?? DateTime(2027, 1, 1),
        createdAt: DateTime(2026, 1, 1),
      );

  test('estimativa por juros simples brutos até hoje', () {
    final s = InvestmentEngine.status(ot(), today: DateTime(2026, 7, 2)); // 182 dias
    expect(s.estimated, isTrue);
    // 1 000 000 x 16,5% x 182/365 = 82 273,97
    expect(s.value, const Money(108227397, aoa));
    expect(s.gain, const Money(8227397, aoa));
    expect(s.interestAtMaturity, const Money(16500000, aoa));
    expect(s.daysToMaturity, 183);
  });

  test('depois do vencimento a estimativa para; valor indicado manda', () {
    final s = InvestmentEngine.status(ot(), today: DateTime(2027, 3, 1));
    expect(s.value, const Money(116500000, aoa));
    expect(s.matured, isTrue);
    final manual = InvestmentEngine.status(ot(current: const Money(105000000, aoa)), today: DateTime(2026, 7, 2));
    expect(manual.estimated, isFalse);
    expect(manual.value, const Money(105000000, aoa));
  });

  test('sem taxa (ex.: ações) o valor é o aplicado ou o indicado', () {
    final s = Investment(
      id: 's',
      type: InvestmentType.stock,
      name: 'Ações BAI',
      amount: const Money(5000000, aoa),
      startDate: DateTime(2026, 3, 1),
      createdAt: DateTime(2026, 3, 1),
    );
    expect(InvestmentEngine.status(s, today: DateTime(2026, 12, 1)).value, const Money(5000000, aoa));
  });

  test('validações', () {
    expect(() => ot(maturity: DateTime(2025, 1, 1)), throwsArgumentError);
    expect(() => ot(rate: -1), throwsArgumentError);
    expect(() => ot(current: const Money(1, Currency.usd)), throwsArgumentError);
  });

  test('totais por moeda ignoram arquivadas', () {
    final t = InvestmentEngine.totals([ot(), ot().copyWith(archived: true)], today: DateTime(2026, 1, 1));
    expect(t[aoa]!.$1, const Money(100000000, aoa));
  });

  test('simulador de juros compostos', () {
    final pts = InvestmentSimulator.compound(initial: 0, monthly: 1000000, annualRateBp: 1200, years: 1);
    expect(pts.last.contributed, 12000000);
    // 12 entregas de 10 000 a 1%/mês: 126 825,03
    expect(pts.last.value, closeTo(12682503, 2));
    final r = InvestmentSimulator.simple(amount: 100000000, annualRateBp: 1000, days: 365, taxBp: 1000);
    expect(r.gross, 10000000);
    expect(r.tax, 1000000);
    expect(r.net, 9000000);
  });
}
