import 'package:fintrack_core/fintrack_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store.dart';
import '../design/tokens.dart';
import '../finance/finance_data.dart';
import '../security/session.dart';
import 'investor_screen.dart';

/// Registar ou editar uma aplicação.
class InvestmentFormScreen extends ConsumerStatefulWidget {
  const InvestmentFormScreen({super.key, this.editing});

  final Investment? editing;

  @override
  ConsumerState<InvestmentFormScreen> createState() => _InvestmentFormScreenState();
}

class _InvestmentFormScreenState extends ConsumerState<InvestmentFormScreen> {
  late InvestmentType _type;
  late Currency _currency;
  final _name = TextEditingController();
  final _institution = TextEditingController();
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _current = TextEditingController();
  final _note = TextEditingController();
  late DateTime _start;
  DateTime? _maturity;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _type = e?.type ?? InvestmentType.deposit;
    _currency = e?.currency ?? ref.read(sessionProvider).profile?.mainCurrency ?? Currency.aoa;
    _name.text = e?.name ?? '';
    _institution.text = e?.institution ?? '';
    _amount.text = e == null ? '' : e.amount.format(withSymbol: false);
    _rate.text = e?.annualRateBp == null ? '' : (e!.annualRateBp! / 100).toString().replaceAll('.', ',');
    _current.text = e?.currentValue == null ? '' : e!.currentValue!.format(withSymbol: false);
    _note.text = e?.note ?? '';
    final now = DateTime.now();
    _start = e?.startDate ?? DateTime(now.year, now.month, now.day);
    _maturity = e?.maturityDate;
  }

  @override
  void dispose() {
    for (final c in [_name, _institution, _amount, _rate, _current, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(1990),
        lastDate: DateTime(2100),
      );

  Future<void> _save() async {
    setState(() => _error = null);
    Money amount;
    try {
      amount = Money.parse(_amount.text, _currency);
    } catch (_) {
      setState(() => _error = 'Indique o valor aplicado.');
      return;
    }
    Money? current;
    if (_current.text.trim().isNotEmpty) {
      try {
        current = Money.parse(_current.text, _currency);
      } catch (_) {
        setState(() => _error = 'Valor atual inválido.');
        return;
      }
    }
    int? rate;
    if (_rate.text.trim().isNotEmpty) {
      final v = double.tryParse(_rate.text.trim().replaceAll(',', '.').replaceAll('%', ''));
      if (v == null || v < 0 || v > 1000) {
        setState(() => _error = 'Taxa inválida (ex.: 16,5).');
        return;
      }
      rate = (v * 100).round();
    }
    final Investment inv;
    try {
      inv = Investment(
        id: widget.editing?.id ?? newId(),
        type: _type,
        name: _name.text,
        institution: _institution.text.trim().isEmpty ? null : _institution.text,
        amount: amount,
        currentValue: current,
        annualRateBp: rate,
        startDate: _start,
        maturityDate: _maturity,
        note: _note.text,
        archived: widget.editing?.archived ?? false,
        createdAt: widget.editing?.createdAt ?? DateTime.now(),
      );
    } on ArgumentError catch (e) {
      setState(() => _error = e.message?.toString() ?? 'Dados inválidos.');
      return;
    }
    await _write((store) => store.saveInvestment(inv));
  }

  Future<void> _write(Future<void> Function(LocalStore store) action) async {
    final store = ref.read(sessionProvider.notifier).store;
    if (store == null) return;
    setState(() => _busy = true);
    try {
      await action(store);
      ref.invalidate(financeProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _error = 'Não foi possível gravar.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archive(bool archived) async {
    final e = widget.editing!;
    await _write((store) => store.saveInvestment(e.copyWith(archived: archived)));
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar esta aplicação?'),
        content: const Text('Use "Terminada" para a guardar no histórico. Apagar remove-a de vez.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apagar')),
        ],
      ),
    );
    if (ok == true) await _write((store) => store.deleteInvestment(widget.editing!.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final e = widget.editing;
    final interest = _type.earnsInterest;
    String date(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? 'Nova aplicação' : 'Aplicação'),
        actions: [
          if (e != null)
            IconButton(tooltip: 'Apagar', icon: const Icon(Icons.delete_outline), onPressed: _busy ? null : _delete),
        ],
      ),
      body: ListView(
        key: const Key('inv-form'),
        padding: const EdgeInsets.all(FtSpace.lg),
        children: [
          DropdownButtonFormField<InvestmentType>(
            key: const Key('inv-type'),
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Tipo', border: OutlineInputBorder()),
            items: [
              for (final t in InvestmentType.values)
                DropdownMenuItem(value: t, child: Text(investmentTypeLabel(t))),
            ],
            onChanged: (t) => setState(() => _type = t ?? _type),
          ),
          const SizedBox(height: FtSpace.md),
          TextField(
            key: const Key('inv-name'),
            controller: _name,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nome',
              hintText: switch (_type) {
                InvestmentType.treasuryBond => 'Ex.: OT 2028',
                InvestmentType.treasuryBill => 'Ex.: BT 364 dias',
                InvestmentType.deposit => 'Ex.: Depósito 12 meses',
                InvestmentType.stock => 'Ex.: Ações da empresa X',
                _ => 'Ex.: Fundo de poupança',
              },
              border: const OutlineInputBorder(),
            ),
          ),
          TextField(
            controller: _institution,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Banco ou corretora (opcional)',
              border: OutlineInputBorder(),
            ),
          ),
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                key: const Key('inv-amount'),
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor aplicado', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: FtSpace.sm),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<Currency>(
                initialValue: _currency,
                decoration: const InputDecoration(labelText: 'Moeda', border: OutlineInputBorder()),
                items: [for (final c in Currency.supported) DropdownMenuItem(value: c, child: Text(c.code))],
                onChanged: e != null ? null : (c) => setState(() => _currency = c ?? _currency),
              ),
            ),
          ]),
          const SizedBox(height: FtSpace.md),
          TextField(
            key: const Key('inv-rate'),
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: interest ? 'Taxa de juro anual bruta' : 'Taxa anual (opcional)',
              suffixText: '%',
              helperText: interest ? 'Serve para estimar o valor e os juros até ao vencimento.' : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: FtSpace.md),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.event_outlined),
                label: Text('Início: ${date(_start)}'),
                onPressed: () async {
                  final d = await _pick(_start);
                  if (d != null) setState(() => _start = d);
                },
              ),
            ),
            const SizedBox(width: FtSpace.sm),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('inv-maturity'),
                icon: const Icon(Icons.flag_outlined),
                label: Text(_maturity == null ? 'Vencimento' : 'Vence: ${date(_maturity!)}'),
                onPressed: () async {
                  final d = await _pick(_maturity ?? _start.add(const Duration(days: 365)));
                  if (d != null) setState(() => _maturity = d);
                },
              ),
            ),
          ]),
          if (_maturity != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => setState(() => _maturity = null), child: const Text('Sem vencimento')),
            ),
          const SizedBox(height: FtSpace.sm),
          TextField(
            controller: _current,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Valor atual (opcional)',
              helperText: 'Do extrato do banco ou da corretora. Substitui a estimativa.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: FtSpace.md),
          TextField(
            controller: _note,
            maxLength: 500,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Observação (opcional)', border: OutlineInputBorder()),
          ),
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: FtSpace.sm),
          ],
          FilledButton(
            key: const Key('inv-save'),
            onPressed: _busy ? null : _save,
            child: const Text('Gravar'),
          ),
          if (e != null) ...[
            const SizedBox(height: FtSpace.sm),
            OutlinedButton(
              onPressed: _busy ? null : () => _archive(!e.archived),
              child: Text(e.archived ? 'Reabrir' : 'Marcar como terminada'),
            ),
          ],
          const SizedBox(height: FtSpace.md),
          Text(
            'O FINTRACK só regista o que já investiu: não compra, não vende e não recomenda produtos. '
            'Para refletir a saída do dinheiro da conta, registe também a transferência ou saída.',
            style: muted,
          ),
        ],
      ),
    );
  }
}
