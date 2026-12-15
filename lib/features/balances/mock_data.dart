import '../../models/activity.dart';
import '../../models/app_user.dart';
import '../../models/expense.dart';
import '../../models/settlement.dart';

/// Built-in sample data (10 expenses, 4 members) for developing and testing
/// Module C screens independently before Module A and Module B are merged.
class ModuleCMockData {
  ModuleCMockData._();

  static const String currentUid = 'u_vanh';

  static final Map<String, AppUser> members = {
    'u_hoang': const AppUser(
      uid: 'u_hoang',
      displayName: 'Hoang',
      email: 'hoang@example.com',
    ),
    'u_huy': const AppUser(
      uid: 'u_huy',
      displayName: 'Huy',
      email: 'huy@example.com',
    ),
    'u_vanh': const AppUser(
      uid: 'u_vanh',
      displayName: 'V. Anh',
      email: 'vanh@example.com',
    ),
    'u_minh': const AppUser(
      uid: 'u_minh',
      displayName: 'Minh',
      email: 'minh@example.com',
    ),
  };

  static List<Expense> createSampleExpenses() {
    final now = DateTime.now();
    return [
      Expense(
        id: 'e1',
        title: 'Ăn trưa bún chả',
        amount: 320000,
        paidBy: 'u_hoang',
        splitType: 'equal',
        shares: const {
          'u_hoang': 80000,
          'u_huy': 80000,
          'u_vanh': 80000,
          'u_minh': 80000,
        },
        category: 'Ăn uống',
        date: now.subtract(const Duration(days: 1)),
        createdBy: 'u_hoang',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      Expense(
        id: 'e2',
        title: 'Grab đi Đà Lạt',
        amount: 450000,
        paidBy: 'u_huy',
        splitType: 'equal',
        shares: const {
          'u_hoang': 150000,
          'u_huy': 150000,
          'u_vanh': 150000,
        },
        category: 'Di chuyển',
        date: now.subtract(const Duration(days: 3)),
        createdBy: 'u_huy',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Expense(
        id: 'e3',
        title: 'Tiền phòng homestay',
        amount: 1600000,
        paidBy: 'u_vanh',
        splitType: 'equal',
        shares: const {
          'u_hoang': 400000,
          'u_huy': 400000,
          'u_vanh': 400000,
          'u_minh': 400000,
        },
        category: 'Nhà ở',
        date: now.subtract(const Duration(days: 5)),
        createdBy: 'u_vanh',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Expense(
        id: 'e4',
        title: 'Mua đồ siêu thị',
        amount: 260000,
        paidBy: 'u_minh',
        splitType: 'equal',
        shares: const {
          'u_hoang': 65000,
          'u_huy': 65000,
          'u_vanh': 65000,
          'u_minh': 65000,
        },
        category: 'Mua sắm',
        date: now.subtract(const Duration(days: 8)),
        createdBy: 'u_minh',
        createdAt: now.subtract(const Duration(days: 8)),
      ),
      Expense(
        id: 'e5',
        title: 'Vé xem phim',
        amount: 400000,
        paidBy: 'u_hoang',
        splitType: 'equal',
        shares: const {
          'u_hoang': 100000,
          'u_huy': 100000,
          'u_vanh': 100000,
          'u_minh': 100000,
        },
        category: 'Giải trí',
        date: now.subtract(const Duration(days: 12)),
        createdBy: 'u_hoang',
        createdAt: now.subtract(const Duration(days: 12)),
      ),
      Expense(
        id: 'e6',
        title: 'Lẩu nướng tối thứ 7',
        amount: 840000,
        paidBy: 'u_huy',
        splitType: 'equal',
        shares: const {
          'u_hoang': 210000,
          'u_huy': 210000,
          'u_vanh': 210000,
          'u_minh': 210000,
        },
        category: 'Ăn uống',
        date: now.subtract(const Duration(days: 20)),
        createdBy: 'u_huy',
        createdAt: now.subtract(const Duration(days: 20)),
      ),
      Expense(
        id: 'e7',
        title: 'Xăng xe máy',
        amount: 120000,
        paidBy: 'u_vanh',
        splitType: 'equal',
        shares: const {
          'u_vanh': 60000,
          'u_minh': 60000,
        },
        category: 'Di chuyển',
        date: now.subtract(const Duration(days: 35)),
        createdBy: 'u_vanh',
        createdAt: now.subtract(const Duration(days: 35)),
      ),
      Expense(
        id: 'e8',
        title: 'Tiền điện nước tháng trước',
        amount: 600000,
        paidBy: 'u_hoang',
        splitType: 'equal',
        shares: const {
          'u_hoang': 150000,
          'u_huy': 150000,
          'u_vanh': 150000,
          'u_minh': 150000,
        },
        category: 'Nhà ở',
        date: now.subtract(const Duration(days: 45)),
        createdBy: 'u_hoang',
        createdAt: now.subtract(const Duration(days: 45)),
      ),
      Expense(
        id: 'e9',
        title: 'Cà phê làm bài nhóm',
        amount: 180000,
        paidBy: 'u_huy',
        splitType: 'equal',
        shares: const {
          'u_hoang': 60000,
          'u_huy': 60000,
          'u_vanh': 60000,
        },
        category: 'Ăn uống',
        date: now.subtract(const Duration(days: 65)),
        createdBy: 'u_huy',
        createdAt: now.subtract(const Duration(days: 65)),
      ),
      Expense(
        id: 'e10',
        title: 'In tài liệu & đồ dùng',
        amount: 100000,
        paidBy: 'u_minh',
        splitType: 'equal',
        shares: const {
          'u_hoang': 25000,
          'u_huy': 25000,
          'u_vanh': 25000,
          'u_minh': 25000,
        },
        category: 'Khác',
        date: now.subtract(const Duration(days: 100)),
        createdBy: 'u_minh',
        createdAt: now.subtract(const Duration(days: 100)),
      ),
    ];
  }

  static List<Settlement> createSampleSettlements() {
    final now = DateTime.now();
    return [
      Settlement(
        id: 's1',
        fromUid: 'u_minh',
        toUid: 'u_vanh',
        amount: 200000,
        note: 'Chuyển khoản Momo',
        createdBy: 'u_vanh',
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
    ];
  }

  static List<Activity> createSampleActivities() {
    final now = DateTime.now();
    return [
      Activity(
        id: 'a1',
        type: 'settlement_add',
        actorUid: 'u_vanh',
        text: 'Minh đã thanh toán 200.000 đ cho V. Anh',
        refId: 's1',
        createdAt: now.subtract(const Duration(minutes: 15)),
      ),
      Activity(
        id: 'a2',
        type: 'expense_add',
        actorUid: 'u_hoang',
        text: 'Hoang đã thêm Ăn trưa bún chả 320.000 đ',
        refId: 'e1',
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      Activity(
        id: 'a3',
        type: 'expense_add',
        actorUid: 'u_huy',
        text: 'Huy đã thêm Grab đi Đà Lạt 450.000 đ',
        refId: 'e2',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Activity(
        id: 'a4',
        type: 'expense_add',
        actorUid: 'u_vanh',
        text: 'V. Anh đã thêm Tiền phòng homestay 1.600.000 đ',
        refId: 'e3',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
    ];
  }
}
