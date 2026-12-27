import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// [MoneyInput] là widget nhập số tiền dùng chung với định dạng VND tự động,
/// hỗ trợ bàn phím số, chọn nhanh mệnh giá phổ biến và kiểm tra hợp lệ.
class MoneyInput extends StatefulWidget {
  final int initialValue;
  final ValueChanged<int> onChanged;
  final String label;
  final String? errorText;
  final bool enabled;
  final bool showQuickChips;

  const MoneyInput({
    super.key,
    this.initialValue = 0,
    required this.onChanged,
    this.label = 'Số tiền',
    this.errorText,
    this.enabled = true,
    this.showQuickChips = true,
  });

  @override
  State<MoneyInput> createState() => _MoneyInputState();
}

class _MoneyInputState extends State<MoneyInput> {
  late TextEditingController _controller;
  final _formatter = NumberFormat('#,###', 'vi_VN');

  @override
  void initState() {
    super.initState();
    final text = widget.initialValue > 0
        ? _formatter.format(widget.initialValue).replaceAll(',', '.')
        : '';
    _controller = TextEditingController(text: text);
  }

  @override
  void didUpdateWidget(covariant MoneyInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      final currentAmount = _parseAmount(_controller.text);
      if (currentAmount != widget.initialValue) {
        final newText = widget.initialValue > 0
            ? _formatter.format(widget.initialValue).replaceAll(',', '.')
            : '';
        _controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: newText.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _parseAmount(String text) {
    final cleanText = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanText.isEmpty) return 0;
    return int.tryParse(cleanText) ?? 0;
  }

  void _onTextChanged(String text) {
    final amount = _parseAmount(text);
    if (amount > 0) {
      final formatted = _formatter.format(amount).replaceAll(',', '.');
      if (_controller.text != formatted) {
        _controller.value = TextEditingValue(
          text: formatted,
          selection: TextSelection.collapsed(offset: formatted.length),
        );
      }
    } else {
      if (_controller.text.isNotEmpty) {
        _controller.value = const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: 0),
        );
      }
    }
    widget.onChanged(amount);
  }

  void _addQuickAmount(int valueToAdd) {
    final current = _parseAmount(_controller.text);
    final newAmount = current + valueToAdd;
    _onTextChanged(newAmount.toString());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: _controller,
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: _onTextChanged,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.indigo,
          ),
          decoration: InputDecoration(
            hintText: '0',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 20),
            prefixIcon: const Icon(Icons.payments_outlined, color: Colors.indigo),
            suffixText: 'đ',
            suffixStyle: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
            ),
            errorText: widget.errorText,
            filled: true,
            fillColor: widget.enabled ? Colors.indigo.shade50.withAlpha(80) : Colors.grey.shade200,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.indigo.shade200, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.indigo, width: 2),
            ),
          ),
        ),
        if (widget.showQuickChips && widget.enabled) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildQuickChip('+10k', 10000),
                const SizedBox(width: 6),
                _buildQuickChip('+50k', 50000),
                const SizedBox(width: 6),
                _buildQuickChip('+100k', 100000),
                const SizedBox(width: 6),
                _buildQuickChip('+500k', 500000),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('Xóa'),
                  labelStyle: const TextStyle(fontSize: 12, color: Colors.red),
                  onPressed: () => _onTextChanged('0'),
                  backgroundColor: Colors.red.shade50,
                  side: BorderSide.none,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickChip(String label, int value) {
    return ActionChip(
      label: Text(label),
      labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.indigo),
      backgroundColor: Colors.indigo.shade50,
      side: BorderSide(color: Colors.indigo.shade100),
      onPressed: () => _addQuickAmount(value),
    );
  }
}
