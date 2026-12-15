import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import 'balance_service.dart';

/// Screen for recording a full or partial debt settlement (C3).
class SettleScreen extends StatefulWidget {
  final String groupId;
  final String fromUid;
  final String toUid;
  final String fromName;
  final String toName;
  final int suggestedAmount;
  final BalanceService? balanceService;

  /// Optional callback used when running in standalone mock preview mode.
  final void Function(int amount, String note)? onSaveMock;

  const SettleScreen({
    super.key,
    required this.groupId,
    required this.fromUid,
    required this.toUid,
    required this.fromName,
    required this.toName,
    required this.suggestedAmount,
    this.balanceService,
    this.onSaveMock,
  });

  @override
  State<SettleScreen> createState() => _SettleScreenState();
}

class _SettleScreenState extends State<SettleScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  final _noteController = TextEditingController();
  late final BalanceService _service;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _service = widget.balanceService ?? BalanceService.instance;
    final initialFormatted =
        NumberFormat.decimalPattern('vi_VN').format(widget.suggestedAmount);
    _amountController = TextEditingController(text: initialFormatted);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int _parseAmount(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = _parseAmount(_amountController.text);
    final note = _noteController.text.trim();

    setState(() => _saving = true);
    try {
      if (widget.onSaveMock != null) {
        widget.onSaveMock!(amount, note);
      } else {
        await _service.addSettlement(
          groupId: widget.groupId,
          fromUid: widget.fromUid,
          toUid: widget.toUid,
          amount: amount,
          note: note,
          fromName: widget.fromName,
          toName: widget.toName,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã ghi nhận thanh toán ${formatVnd(amount)}'),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi khi lưu thanh toán: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ghi nhận thanh toán'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.spaceMd),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.spaceMd),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: colorScheme.errorContainer,
                            child: Text(
                              widget.fromName.isNotEmpty
                                  ? widget.fromName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTheme.spaceSm),
                          Text(
                            widget.fromName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Người trả',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        Icon(
                          Icons.arrow_forward,
                          size: 28,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Đang nợ',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Text(
                          formatVnd(widget.suggestedAmount),
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.oweOf(context),
                                  ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: colorScheme.primaryContainer,
                            child: Text(
                              widget.toName.isNotEmpty
                                  ? widget.toName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTheme.spaceSm),
                          Text(
                            widget.toName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Người nhận',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),

            // Amount field (can be swapped to Huy's shared MoneyInput once merged)
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                _VndInputFormatter(),
              ],
              decoration: const InputDecoration(
                labelText: 'Số tiền thanh toán',
                suffixText: 'đ',
                helperText: 'Có thể sửa nhỏ hơn để thanh toán một phần',
              ),
              validator: (value) {
                final amount = _parseAmount(value ?? '');
                if (amount <= 0) {
                  return 'Số tiền phải lớn hơn 0';
                }
                if (widget.suggestedAmount > 0 &&
                    amount > widget.suggestedAmount) {
                  return 'Không được vượt quá số tiền đang nợ (${formatVnd(widget.suggestedAmount)})';
                }
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spaceMd),

            TextFormField(
              controller: _noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
                hintText: 'Ví dụ: Chuyển khoản Vietcombank / Momo',
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),

            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_saving ? 'Đang lưu...' : 'Xác nhận thanh toán'),
            ),
          ],
        ),
      ),
    );
  }
}

class _VndInputFormatter extends TextInputFormatter {
  final NumberFormat _formatter = NumberFormat.decimalPattern('vi_VN');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }
    final number = int.tryParse(digits);
    if (number == null) return oldValue;
    final formatted = _formatter.format(number);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
