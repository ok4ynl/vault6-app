import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'category_style.dart';
import 'models.dart';

class AppState {
  AppState({required this.preferences}) {
    _income = preferences.getDouble('income') ?? 0;
    _categories = _loadCategories();
    _recalculateCategories();
    _expenses = _loadExpenses();
    _loadTransfers();
  }

  final SharedPreferences preferences;

  /// Yerel bir değişiklik kaydedildiğinde çağrılır (Firestore'a gönderim için).
  void Function()? onLocalChange;

  late double _income;
  late List<BudgetCategory> _categories;
  late List<Expense> _expenses;
  late Map<String, double> _transferAmounts;
  late Set<String> _transferredCategories;

  double get income => _income;
  List<BudgetCategory> get categories => List.unmodifiable(_categories);
  List<BudgetCategory> get spendableCategories => List.unmodifiable(_categories.where((category) => !category.isLocked));
  List<Expense> get expenses => List.unmodifiable(_expenses);
  double get totalBudget => _categories.fold(0, (sum, category) => sum + category.amount);
  double get spent => _expenses.fold(0, (sum, expense) => sum + expense.amount);
  double get remaining => totalBudget - spent;

  Future<void> setIncome(double value) async {
    _income = value;
    // Gelir değişince eski sabit tutar kilitlerini kaldır, oran hesaplamasına dön.
    for (var i = 0; i < _categories.length; i++) {
      final category = _categories[i];
      if (category.customAmount) {
        _categories[i] = category.withAmount(category.amount);
      }
    }
    _recalculateCategories();
    await preferences.setDouble('income', value);
    await _saveCategories();
    _notifyLocalChange();
  }

  Future<void> updateCategory(int index, String name, double allocation, int color) async {
    _categories[index] = BudgetCategory(name: name, allocation: allocation, color: color, amount: _categories[index].amount, customAmount: _categories[index].customAmount, locked: _categories[index].locked, icon: _categories[index].icon);
    _recalculateCategories();
    await _saveCategories();
    _notifyLocalChange();
  }

  /// Kategori adı/oranını günceller. [amount] verilirse (ve gelir tanımlıysa)
  /// tutar, gelire göre yüzde oranına çevrilir; sabit tutar kilidi uygulanmaz.
  Future<void> updateCategoryDetails(int index, String name, double? allocation, double? amount, int color) async {
    final category = _categories[index];
    var resolvedAllocation = allocation ?? category.allocation;
    if (amount != null && _income > 0) {
      resolvedAllocation = (amount / _income) * 100;
    }
    // Kanonik fonlar sabit oranda kalır (%10/%10/%56/%8/%8/%8).
    resolvedAllocation = kCategoryAllocations[name] ?? resolvedAllocation;
    _categories[index] = BudgetCategory(
      name: name,
      allocation: resolvedAllocation,
      color: color,
      amount: category.amount,
      customAmount: false,
      locked: category.locked,
      icon: category.icon,
    );
    _recalculateCategories();
    await _saveCategories();
    _notifyLocalChange();
  }

  Future<void> addExpense(String title, String category, double amount) async {
    if (_categories.any((item) => item.name == category && item.isLocked)) return;
    _expenses.insert(0, Expense(id: DateTime.now().microsecondsSinceEpoch.toString(), title: title, category: category, amount: amount, date: DateTime.now()));
    await _saveExpenses();
    _notifyLocalChange();
  }

  Future<void> removeExpense(String id) async {
    _expenses.removeWhere((expense) => expense.id == id);
    await _saveExpenses();
    _notifyLocalChange();
  }

  double spentByCategory(String name) =>
      _expenses.where((expense) => expense.category == name).fold(0, (sum, expense) => sum + expense.amount);

  /// Yeni ay: harcanabilir fonların bakiyesini gelir-oran hesabına sıfırlar,
  /// tüm harcamaları temizler; kilitli fonların (Özgürlük) birikmiş tutarını korur.
  Future<void> startNewMonth() async {
    _expenses.clear();
    _income = 0;
    _transferAmounts.clear();
    _transferredCategories.clear();
    await preferences.setDouble('income', 0);
    for (var i = 0; i < _categories.length; i++) {
      final category = _categories[i];
      // Tüm sabit tutar kilitlerini kaldır; her kategori oran hesabına dönsün.
      _categories[i] = BudgetCategory(
        name: category.name,
        allocation: category.allocation,
        color: category.color,
        amount: 0,
        customAmount: false,
        locked: category.locked,
        icon: category.icon,
      );
    }
    _recalculateCategories();
    await _saveCategories();
    await _saveExpenses();
    await _saveTransfers();
    _notifyLocalChange();
  }

  /// Tüm yerel bütçe verilerini (gelir, kategoriler, harcamalar, transferler)
  /// hem bellekten hem SharedPreferences'tan temizler; varsayılan kategorilere döner.
  Future<void> wipeAll() async {
    _income = 0;
    _categories = [];
    _expenses = [];
    _transferAmounts = {};
    _transferredCategories = {};
    for (final key in ['income', 'categories', 'expenses', 'transfers']) {
      await preferences.remove(key);
    }
    _categories = _loadCategories();
    _notifyLocalChange();
  }

  double transferAmountFor(String name, double fallback) => _transferAmounts[name] ?? fallback;

  bool isTransferred(String name) => _transferredCategories.contains(name);

  Future<void> setTransferAmount(String name, double amount) async {
    _transferAmounts[name] = amount;
    await _saveTransfers();
    _notifyLocalChange();
  }

  Future<void> setTransferred(String name, bool value) async {
    if (value) {
      _transferredCategories.add(name);
    } else {
      _transferredCategories.remove(name);
    }
    await _saveTransfers();
    _notifyLocalChange();
  }

  void _loadTransfers() {
    final raw = preferences.getString('transfers');
    _transferAmounts = {};
    _transferredCategories = {};
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      _transferAmounts = (json['amounts'] as Map<String, dynamic>? ?? const {}).map((key, value) => MapEntry(key, (value as num).toDouble()));
      _transferredCategories = (json['transferred'] as List? ?? const []).map((value) => value as String).toSet();
    } catch (_) {
      _transferAmounts = {};
      _transferredCategories = {};
    }
  }

  Future<void> _saveTransfers() async {
    await preferences.setString('transfers', jsonEncode({'amounts': _transferAmounts, 'transferred': _transferredCategories.toList()}));
  }

  List<BudgetCategory> _loadCategories() {
    final encoded = preferences.getStringList('categories');
    if (encoded == null) {
      return [
        BudgetCategory(name: 'Özgürlük', allocation: 10, color: 0xFFFBBF24, locked: true, icon: 'lock'),
        BudgetCategory(name: 'Keyif', allocation: 10, color: 0xFFF97316, icon: 'star'),
        BudgetCategory(name: 'Zorunlu', allocation: 56, color: 0xFF3B82F6, icon: 'home'),
        BudgetCategory(name: 'Gelişim', allocation: 8, color: 0xFF8B5CF6, icon: 'school'),
        BudgetCategory(name: 'Hediye', allocation: 8, color: 0xFFEC4899, icon: 'card_giftcard'),
        BudgetCategory(name: 'Acil Durum', allocation: 8, color: 0xFF14B8A6, icon: 'shield'),
      ];
    }
    final categories = encoded.map((value) => BudgetCategory.fromJson(jsonDecode(value) as Map<String, dynamic>)).toList();
    if (!categories.any((category) => category.name.contains('Gelişim'))) {
      categories.add(BudgetCategory(name: 'Gelişim', allocation: 8, color: 0xFF8B5CF6, icon: 'school'));
    }
    return categories.map(applyCanonicalStyle).toList();
  }

  List<Expense> _loadExpenses() {
    final encoded = preferences.getStringList('expenses') ?? const [];
    return encoded.map((value) => Expense.fromJson(jsonDecode(value) as Map<String, dynamic>)).toList();
  }

  void _recalculateCategories() {
    if (_categories.isEmpty) return;
    final totalAllocation = _categories.fold(0.0, (sum, category) => sum + category.allocation);
    if (totalAllocation <= 0) return;
    // Kuruş kuruşuna dağıtım: her fon kendi yüzdesiyle hesaplanır
    // (toplam kesinlikle %100). ±1 kuruşluk yuvarlama farkı yalnızca
    // en büyük paya sahip fon'da (Zorunlu %56) dengelenir — ara havuz yok.
    final totalCents = (_income * 100).round();
    var remainderIndex = -1;
    for (var i = 0; i < _categories.length; i++) {
      if (remainderIndex < 0 || _categories[i].allocation > _categories[remainderIndex].allocation) {
        remainderIndex = i;
      }
    }
    final centsList = List<int>.filled(_categories.length, 0);
    var assignedCents = 0;
    for (var i = 0; i < _categories.length; i++) {
      if (i == remainderIndex) continue;
      final cents = (totalCents * _categories[i].allocation / totalAllocation).round();
      centsList[i] = cents;
      assignedCents += cents;
    }
    centsList[remainderIndex] = totalCents - assignedCents;
    for (var i = 0; i < _categories.length; i++) {
      _categories[i] = _categories[i].withAmount(centsList[i] / 100);
    }
  }

  Future<void> _saveCategories() async {
    await preferences.setStringList('categories', _categories.map((category) => jsonEncode(category.toJson())).toList());
  }

  Future<void> _saveExpenses() async {
    await preferences.setStringList('expenses', _expenses.map((expense) => jsonEncode(expense.toJson())).toList());
  }

  void _notifyLocalChange() {
    onLocalChange?.call();
  }

  /// Firestore'a gönderilecek ortak doküman içeriği.
  Map<String, dynamic> snapshotJson() => {
        'income': _income,
        'categories': _categories.map((category) => category.toJson()).toList(),
        'expenses': _expenses.map((expense) => expense.toJson()).toList(),
        'transfers': {
          'amounts': _transferAmounts,
          'transferred': _transferredCategories.toList(),
        },
      };

  /// Firestore'dan gelen uzak snapshot'ı yerel duruma ve SharedPreferences'a uygular.
  /// Uzak değişiklik geri gönderilmemesi için onLocalChange çağrılmaz.
  Future<void> applySnapshot(Map<String, dynamic> json) async {
    final income = json['income'];
    if (income is num) _income = income.toDouble();

    final categoriesJson = json['categories'];
    if (categoriesJson is List) {
      _categories = categoriesJson
          .map((value) => BudgetCategory.fromJson(Map<String, dynamic>.from(value as Map)))
          .map(applyCanonicalStyle)
          .toList();
    }

    final expensesJson = json['expenses'];
    if (expensesJson is List) {
      _expenses = expensesJson
          .map((value) => Expense.fromJson(Map<String, dynamic>.from(value as Map)))
          .toList();
    }

    final transfersJson = json['transfers'];
    if (transfersJson is Map) {
      final amounts = transfersJson['amounts'];
      final transferred = transfersJson['transferred'];
      if (amounts is Map) {
        _transferAmounts = amounts.map((key, value) => MapEntry(key.toString(), (value as num).toDouble()));
      }
      if (transferred is List) {
        _transferredCategories = transferred.map((value) => value.toString()).toSet();
      }
    }

    _recalculateCategories();
    await preferences.setDouble('income', _income);
    await _saveCategories();
    await _saveExpenses();
    await _saveTransfers();
  }
}
