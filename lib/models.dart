class Expense {
  Expense({required this.id, required this.title, required this.category, required this.amount, required this.date})
      : assert(amount >= 0);

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        title: json['title'] as String,
        category: json['category'] as String,
        amount: (json['amount'] as num).toDouble(),
        date: DateTime.parse(json['date'] as String),
      );

  final String id;
  final String title;
  final String category;
  final double amount;
  final DateTime date;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'amount': amount,
        'date': date.toIso8601String(),
      };
}

class BudgetCategory {
  BudgetCategory({required this.name, required this.allocation, required this.color, double? amount, this.customAmount = false, this.locked = false, this.icon = ''})
      : assert(allocation >= 0),
        amount = amount ?? 0;

  factory BudgetCategory.fromJson(Map<String, dynamic> json) => BudgetCategory(
        name: json['name'] as String,
        allocation: (json['allocation'] as num).toDouble(),
        color: json['color'] as int,
        amount: json['amount'] == null ? null : (json['amount'] as num).toDouble(),
        customAmount: json['customAmount'] as bool? ?? false,
        locked: json['locked'] as bool? ?? false,
        icon: json['icon'] as String? ?? '',
      );

  static const Map<String, String> defaultIcons = {
    'Özgürlük': 'lock',
    'Keyif': 'star',
    'Zorunlu': 'home',
    'Gelişim': 'school',
    'Hediye': 'card_giftcard',
    'Acil Durum': 'shield',
  };

  final String name;
  final double allocation;
  final int color;
  final double amount;
  final bool customAmount;
  final bool locked;
  final String icon;

  bool get isLocked => locked || name == 'Özgürlük';

  String get effectiveIcon => icon.isNotEmpty ? icon : (defaultIcons[name] ?? 'category');

  double getBudget(double income) => ((income * allocation) / 100 * 100).round() / 100;

  BudgetCategory withAmount(double amount, {bool custom = false}) => BudgetCategory(name: name, allocation: allocation, color: color, amount: amount, customAmount: custom, locked: locked, icon: icon);

  Map<String, dynamic> toJson() => {'name': name, 'allocation': allocation, 'color': color, 'amount': amount, 'customAmount': customAmount, 'locked': locked, 'icon': icon};
}

