import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/money_input.dart';
import '../../models/app_user.dart';
import '../groups/group_service.dart';
import 'expense_service.dart';

/// Màn hình Thêm hoặc Sửa khoản chi tiêu trong nhóm.
/// Hỗ trợ nhập số tiền, chọn người trả, danh mục, ngày, ghi chú, có hóa đơn
/// và 3 chế độ chia tiền: Chia đều (equal), Nhập số tiền cụ thể (exact), Theo % (percent).
class ExpenseFormScreen extends StatefulWidget {
  final String groupId;
  final String? expenseId;

  const ExpenseFormScreen({
    super.key,
    required this.groupId,
    this.expenseId,
  });

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _noteController = TextEditingController();

  int _amount = 0;
  String _paidByUid = '';
  String _selectedCategory = 'Ăn uống';
  DateTime _selectedDate = DateTime.now();
  bool _hasReceipt = false;
  String _splitType = 'equal'; // 'equal' | 'exact' | 'percent'

  bool _isLoading = false;
  bool _isFetchingInitialData = true;

  List<AppUser> _members = [];
  final Map<String, bool> _selectedMembers = {};
  final Map<String, TextEditingController> _exactControllers = {};
  final Map<String, TextEditingController> _percentControllers = {};

  final List<String> _categories = [
    'Ăn uống',
    'Di chuyển',
    'Mua sắm',
    'Giải trí',
    'Nhà cửa',
    'Hóa đơn',
    'Khác',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    for (final c in _exactControllers.values) {
      c.dispose();
    }
    for (final c in _percentControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final membersMap = await GroupService.instance.members(widget.groupId);
      final membersList = membersMap.values.toList();
      final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';

      setState(() {
        _members = membersList;
        _paidByUid = currentUid.isNotEmpty && membersMap.containsKey(currentUid)
            ? currentUid
            : (membersList.isNotEmpty ? membersList.first.uid : '');

        for (final m in membersList) {
          _selectedMembers[m.uid] = true;
          _exactControllers[m.uid] = TextEditingController();
          _percentControllers[m.uid] = TextEditingController();
        }
      });

      // Nếu là chế độ chỉnh sửa khoản chi đã có
      if (widget.expenseId != null) {
        final expense = await ExpenseService.instance.getExpense(
          widget.groupId,
          widget.expenseId!,
        );
        if (expense != null) {
          _titleController.text = expense.title;
          _noteController.text = expense.note;
          _amount = expense.amount;
          _paidByUid = expense.paidBy;
          _selectedCategory = expense.category;
          _selectedDate = expense.date;
          _hasReceipt = expense.hasReceipt;
          _splitType = expense.splitType;

          for (final m in membersList) {
            final hasShare = expense.shares.containsKey(m.uid);
            _selectedMembers[m.uid] = hasShare;

            if (hasShare && _amount > 0) {
              final shareVal = expense.shares[m.uid] ?? 0;
              _exactControllers[m.uid]?.text = shareVal.toString();
              final pct = (shareVal / _amount) * 100;
              _percentControllers[m.uid]?.text = pct.toStringAsFixed(1);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading expense form data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isFetchingInitialData = false;
        });
      }
    }
  }

  List<String> get _activeMemberUids {
    return _members
        .where((m) => _selectedMembers[m.uid] == true)
        .map((m) => m.uid)
        .toList();
  }

  Map<String, int> _calculateShares() {
    final activeUids = _activeMemberUids;
    if (activeUids.isEmpty || _amount <= 0) return {};

    if (_splitType == 'equal') {
      return ExpenseService.calculateShares(
        totalAmount: _amount,
        splitType: 'equal',
        selectedUids: activeUids,
      );
    } else if (_splitType == 'exact') {
      final exactMap = <String, int>{};
      for (final uid in activeUids) {
        final text = _exactControllers[uid]?.text ?? '0';
        exactMap[uid] = int.tryParse(text) ?? 0;
      }
      return exactMap;
    } else if (_splitType == 'percent') {
      final percentMap = <String, double>{};
      for (final uid in activeUids) {
        final text = _percentControllers[uid]?.text ?? '0';
        percentMap[uid] = double.tryParse(text) ?? 0.0;
      }
      return ExpenseService.calculateShares(
        totalAmount: _amount,
        splitType: 'percent',
        selectedUids: activeUids,
        rawPercentShares: percentMap,
      );
    }

    return {};
  }

  bool _validateShares() {
    final activeUids = _activeMemberUids;
    if (activeUids.isEmpty) {
      _showSnackBar('Vui lòng chọn ít nhất 1 thành viên tham gia chia tiền');
      return false;
    }

    if (_splitType == 'exact') {
      int sumExact = 0;
      for (final uid in activeUids) {
        final val = int.tryParse(_exactControllers[uid]?.text ?? '0') ?? 0;
        sumExact += val;
      }
      if (sumExact != _amount) {
        _showSnackBar(
          'Tổng số tiền chia (${formatVnd(sumExact)}) không khớp với tổng tiền khoản chi (${formatVnd(_amount)})',
        );
        return false;
      }
    } else if (_splitType == 'percent') {
      double sumPct = 0;
      for (final uid in activeUids) {
        final val = double.tryParse(_percentControllers[uid]?.text ?? '0') ?? 0;
        sumPct += val;
      }
      if ((sumPct - 100).abs() > 0.1) {
        _showSnackBar(
          'Tổng phần trăm (${sumPct.toStringAsFixed(1)}%) phải đúng bằng 100%',
        );
        return false;
      }
    }
    return true;
  }

  void _showSnackBar(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _saveExpense() async {
    if (!_formKey.currentState!.validate()) return;
    if (_amount <= 0) {
      _showSnackBar('Vui lòng nhập số tiền chi tiêu lớn hơn 0');
      return;
    }
    if (!_validateShares()) return;

    setState(() => _isLoading = true);

    try {
      final shares = _calculateShares();
      final payerObj = _members.firstWhere(
        (m) => m.uid == _paidByUid,
        orElse: () => AppUser(
          uid: _paidByUid,
          displayName: 'Thành viên',
          email: '',
        ),
      );

      if (widget.expenseId == null) {
        await ExpenseService.instance.addExpense(
          groupId: widget.groupId,
          title: _titleController.text,
          amount: _amount,
          paidBy: _paidByUid,
          paidByName: payerObj.displayName,
          splitType: _splitType,
          shares: shares,
          category: _selectedCategory,
          date: _selectedDate,
          note: _noteController.text,
          hasReceipt: _hasReceipt,
        );
      } else {
        await ExpenseService.instance.updateExpense(
          groupId: widget.groupId,
          expenseId: widget.expenseId!,
          title: _titleController.text,
          amount: _amount,
          paidBy: _paidByUid,
          splitType: _splitType,
          shares: shares,
          category: _selectedCategory,
          date: _selectedDate,
          note: _noteController.text,
          hasReceipt: _hasReceipt,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.expenseId == null
                  ? 'Đã thêm khoản chi thành công!'
                  : 'Đã cập nhật khoản chi!',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Lỗi khi lưu khoản chi: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.expenseId == null ? 'Thêm khoản chi' : 'Sửa khoản chi',
        ),
      ),
      body: _isFetchingInitialData
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.spaceLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tên khoản chi
                    CustomTextField(
                      controller: _titleController,
                      label: 'Tên khoản chi *',
                      hintText: 'Ví dụ: Ăn trưa, Tiền phòng, Xăng xe...',
                      prefixIcon: Icons.create_outlined,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Vui lòng nhập tên khoản chi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppTheme.spaceLg),

                    // Nhập số tiền (MoneyInput)
                    MoneyInput(
                      initialValue: _amount,
                      onChanged: (val) => setState(() => _amount = val),
                    ),
                    const SizedBox(height: AppTheme.spaceLg),

                    // Người trả tiền
                    const Text(
                      'Người trả tiền',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _paidByUid.isNotEmpty ? _paidByUid : null,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: _members.map((m) {
                        return DropdownMenuItem<String>(
                          value: m.uid,
                          child: Text(m.displayName),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _paidByUid = val);
                      },
                    ),
                    const SizedBox(height: AppTheme.spaceLg),

                    // Danh mục & Ngày
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Danh mục',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                value: _selectedCategory,
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: Colors.grey.shade100,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                items: _categories.map((c) {
                                  return DropdownMenuItem<String>(
                                    value: c,
                                    child: Text(c, style: const TextStyle(fontSize: 14)),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedCategory = val);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppTheme.spaceMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Ngày chi',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: _pickDate,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        DateFormat('dd/MM/yyyy')
                                            .format(_selectedDate),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const Icon(
                                        Icons.calendar_today,
                                        size: 18,
                                        color: Colors.indigo,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.spaceLg),

                    // Có hóa đơn & Ghi chú
                    SwitchListTile(
                      title: const Text(
                        'Có hóa đơn / Chứng từ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: _hasReceipt,
                      activeColor: Colors.indigo,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) => setState(() => _hasReceipt = val),
                    ),
                    const SizedBox(height: AppTheme.spaceMd),

                    CustomTextField(
                      controller: _noteController,
                      label: 'Ghi chú thêm',
                      hintText: 'Thêm thông tin chi tiết nếu có...',
                      maxLines: 2,
                    ),
                    const Divider(height: 36),

                    // Chia tiền (Split Mechanism)
                    const Text(
                      'Cách chia tiền',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Tab Segmented Split Type
                    Row(
                      children: [
                        _buildSplitTypeOption('equal', 'Chia đều', Icons.balance),
                        const SizedBox(width: 8),
                        _buildSplitTypeOption('exact', 'Số tiền', Icons.pin),
                        const SizedBox(width: 8),
                        _buildSplitTypeOption('percent', 'Theo %', Icons.percent),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Danh sách thành viên tham gia chia
                    const Text(
                      'Thành viên tham gia:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),

                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _members.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final member = _members[index];
                        final isSelected = _selectedMembers[member.uid] ?? false;

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.indigo.shade50.withAlpha(50)
                                : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.indigo.shade200
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Row(
                            children: [
                              Checkbox(
                                value: isSelected,
                                activeColor: Colors.indigo,
                                onChanged: (val) {
                                  setState(() {
                                    _selectedMembers[member.uid] = val ?? false;
                                  });
                                },
                              ),
                              Expanded(
                                child: Text(
                                  member.displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (isSelected) ...[
                                if (_splitType == 'equal')
                                  Text(
                                    _amount > 0
                                        ? formatVnd(
                                            _calculateShares()[member.uid] ?? 0,
                                          )
                                        : '0 đ',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.indigo,
                                    ),
                                  )
                                else if (_splitType == 'exact')
                                  SizedBox(
                                    width: 120,
                                    height: 40,
                                    child: TextField(
                                      controller: _exactControllers[member.uid],
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        hintText: '0',
                                        suffixText: 'đ',
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 8,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  )
                                else if (_splitType == 'percent')
                                  SizedBox(
                                    width: 90,
                                    height: 40,
                                    child: TextField(
                                      controller:
                                          _percentControllers[member.uid],
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        hintText: '0',
                                        suffixText: '%',
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 8,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppTheme.spaceLg),

                    // Nút Lưu
                    CustomButton(
                      text: widget.expenseId == null
                          ? 'Tạo khoản chi'
                          : 'Cập nhật khoản chi',
                      isLoading: _isLoading,
                      icon: Icons.check,
                      onPressed: _saveExpense,
                    ),
                    const SizedBox(height: AppTheme.spaceLg),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSplitTypeOption(String type, String label, IconData icon) {
    final isSelected = _splitType == type;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _splitType = type),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.indigo : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : Colors.grey.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
