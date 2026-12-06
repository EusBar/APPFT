import 'currency.dart';
import 'money.dart';
import 'names.dart';

/// Tipo de aplicação financeira. O código é o que fica guardado; nunca muda.
enum InvestmentType {
  treasuryBond('ot'),
  treasuryBill('bt'),
  deposit('deposit'),
  stock('stock'),
  fund('fund'),
  bond('bond'),
  other('other');

  const InvestmentType(this.code);
  final String code;

  static InvestmentType fromCode(String code) =>
      values.firstWhere((t) => t.code == code, orElse: () => InvestmentType.other);

  /// Rende juros a uma taxa conhecida (o valor estima-se pela taxa).
  bool get earnsInterest =>
      this == treasuryBond || this == treasuryBill || this == deposit || this == bond;
}

/// Uma aplicação registada pelo utilizador (o FINTRACK não compra nem vende:
/// só acompanha o que a pessoa já tem).
class Investment {
  Investment({
    required this.id,
    required this.type,
    required String name,
    String? institution,
    required this.amount,
    this.currentValue,
    this.annualRateBp,
    required DateTime startDate,
    DateTime? maturityDate,
    String note = '',
    this.archived = false,
    required this.createdAt,
  })  : name = NameRules.clean(name, max: 60) ?? (throw ArgumentError.value(name, 'name', 'Nome inválido')),
        institution = institution == null ? null : NameRules.clean(institution, max: 60),
        note = note.trim(),
        startDate = DateTime(startDate.year, startDate.month, startDate.day),
        maturityDate = maturityDate == null ? null : DateTime(maturityDate.year, maturityDate.month, maturityDate.day) {
    if (amount.minor <= 0) throw ArgumentError.value(amount, 'amount', 'O valor investido tem de ser positivo');
    if (currentValue != null && (currentValue!.currency != amount.currency || currentValue!.minor < 0)) {
      throw ArgumentError.value(currentValue, 'currentValue', 'Valor atual inválido');
    }
    if (annualRateBp != null && (annualRateBp! < 0 || annualRateBp! > 100000)) {
      throw ArgumentError.value(annualRateBp, 'annualRateBp', 'Taxa inválida');
    }
    if (this.maturityDate != null && !this.maturityDate!.isAfter(this.startDate)) {
      throw ArgumentError.value(maturityDate, 'maturityDate', 'O vencimento tem de ser depois do início');
    }
    if (this.note.length > 500) throw ArgumentError.value(note, 'note', 'Observação longa demais');
  }

  final String id;
  final InvestmentType type;
  final String name;
  final String? institution;

  /// Quanto foi aplicado.
  final Money amount;

  /// Valor atual indicado pela pessoa (ex.: extrato da corretora). Quando
  /// existe, vale mais do que a estimativa pela taxa.
  final Money? currentValue;

  /// Taxa anual bruta em pontos base (1650 = 16,50%).
  final int? annualRateBp;
  final DateTime startDate;
  final DateTime? maturityDate;
  final String note;
  final bool archived;
  final DateTime createdAt;

  Currency get currency => amount.currency;

  Investment copyWith({
    String? name,
    String? institution,
    Money? amount,
    Money? currentValue,
    bool clearCurrentValue = false,
    int? annualRateBp,
    bool clearRate = false,
    DateTime? startDate,
    DateTime? maturityDate,
    bool clearMaturity = false,
    String? note,
    bool? archived,
  }) =>
      Investment(
        id: id,
        type: type,
        name: name ?? this.name,
        institution: institution ?? this.institution,
        amount: amount ?? this.amount,
        currentValue: clearCurrentValue ? null : currentValue ?? this.currentValue,
        annualRateBp: clearRate ? null : annualRateBp ?? this.annualRateBp,
        startDate: startDate ?? this.startDate,
        maturityDate: clearMaturity ? null : maturityDate ?? this.maturityDate,
        note: note ?? this.note,
        archived: archived ?? this.archived,
        createdAt: createdAt,
      );
}

/// Situação de uma aplicação num dia.
class InvestmentStatus {
  const InvestmentStatus({
    required this.investment,
    required this.value,
    required this.estimated,
    required this.daysToMaturity,
    this.interestAtMaturity,
  });

  final Investment investment;

  /// Valor atual (indicado pela pessoa) ou estimado pela taxa.
  final Money value;

  /// `true` quando [value] é uma estimativa (juros simples brutos).
  final bool estimated;

  /// Dias até ao vencimento (negativo depois de vencer); `null` sem prazo.
  final int? daysToMaturity;

  /// Juros brutos previstos até ao vencimento (só com taxa e prazo).
  final Money? interestAtMaturity;

  Money get gain => value - investment.amount;
  bool get matured => daysToMaturity != null && daysToMaturity! <= 0;
}

class InvestmentEngine {
  /// Juros simples brutos de [principal] à taxa [rateBp] durante [days].
  static int simpleInterest(int principal, int rateBp, int days) =>
      (principal * rateBp * days + 10000 * 365 ~/ 2) ~/ (10000 * 365);

  static InvestmentStatus status(Investment i, {required DateTime today}) {
    final t = DateTime(today.year, today.month, today.day);
    final maturity = i.maturityDate;
    final days = maturity?.difference(t).inDays;
    final rate = i.annualRateBp;
    Money? atMaturity;
    if (rate != null && maturity != null) {
      atMaturity = Money(simpleInterest(i.amount.minor, rate, maturity.difference(i.startDate).inDays), i.currency);
    }
    if (i.currentValue != null) {
      return InvestmentStatus(
        investment: i,
        value: i.currentValue!,
        estimated: false,
        daysToMaturity: days,
        interestAtMaturity: atMaturity,
      );
    }
    if (rate != null && !t.isBefore(i.startDate)) {
      final until = maturity != null && t.isAfter(maturity) ? maturity : t;
      final elapsed = until.difference(i.startDate).inDays;
      return InvestmentStatus(
        investment: i,
        value: Money(i.amount.minor + simpleInterest(i.amount.minor, rate, elapsed), i.currency),
        estimated: true,
        daysToMaturity: days,
        interestAtMaturity: atMaturity,
      );
    }
    return InvestmentStatus(
      investment: i,
      value: i.amount,
      estimated: false,
      daysToMaturity: days,
      interestAtMaturity: atMaturity,
    );
  }

  /// Totais por moeda: aplicado e valor atual (só aplicações ativas).
  static Map<Currency, (Money invested, Money value)> totals(Iterable<Investment> list, {required DateTime today}) {
    final out = <Currency, (Money, Money)>{};
    for (final i in list) {
      if (i.archived) continue;
      final s = status(i, today: today);
      final cur = out[i.currency] ?? (Money.zero(i.currency), Money.zero(i.currency));
      out[i.currency] = (cur.$1 + i.amount, cur.$2 + s.value);
    }
    return out;
  }
}

/// Um ponto da simulação de juros compostos.
class SimulationPoint {
  const SimulationPoint(this.year, this.contributed, this.value);
  final int year;
  final int contributed;
  final int value;
  int get interest => value - contributed;
}

/// Simuladores educativos (estimativas, sem impostos nem inflação salvo
/// indicação). Valores em unidades mínimas.
class InvestmentSimulator {
  /// Capital inicial + entrega mensal, com capitalização mensal.
  static List<SimulationPoint> compound({
    required int initial,
    required int monthly,
    required int annualRateBp,
    required int years,
  }) {
    final monthlyRate = annualRateBp / 10000 / 12;
    var value = initial.toDouble();
    var contributed = initial;
    final out = <SimulationPoint>[SimulationPoint(0, initial, initial)];
    for (var m = 1; m <= years * 12; m++) {
      value = value * (1 + monthlyRate) + monthly;
      contributed += monthly;
      if (m % 12 == 0) out.add(SimulationPoint(m ~/ 12, contributed, value.round()));
    }
    return out;
  }

  /// Juros simples de uma aplicação com imposto sobre os juros.
  static ({int gross, int tax, int net}) simple({
    required int amount,
    required int annualRateBp,
    required int days,
    int taxBp = 0,
  }) {
    final gross = InvestmentEngine.simpleInterest(amount, annualRateBp, days);
    final tax = (gross * taxBp + 5000) ~/ 10000;
    return (gross: gross, tax: tax, net: gross - tax);
  }
}
