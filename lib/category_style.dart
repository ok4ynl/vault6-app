import 'package:material_ui/material_ui.dart';

import 'models.dart';

const Map<String, String> kCategoryIconKeys = {
  'Özgürlük': 'lock',
  'Keyif': 'star',
  'Zorunlu': 'home',
  'Gelişim': 'school',
  'Hediye': 'card_giftcard',
  'Acil Durum': 'shield',
};

const Map<String, int> kCategoryColors = {
  'Özgürlük': 0xFFFBBF24,
  'Keyif': 0xFFF97316,
  'Zorunlu': 0xFF3B82F6,
  'Gelişim': 0xFF8B5CF6,
  'Hediye': 0xFFEC4899,
  'Acil Durum': 0xFF14B8A6,
};

/// Kanonik fon oranları — toplamı kesinlikle %100.
const Map<String, double> kCategoryAllocations = {
  'Özgürlük': 10,
  'Keyif': 10,
  'Zorunlu': 56,
  'Gelişim': 8,
  'Hediye': 8,
  'Acil Durum': 8,
};

IconData categoryIconData(String iconKey) => switch (iconKey) {
      'lock' => Icons.lock_outline,
      'star' => Icons.star_outline,
      'home' => Icons.home_outlined,
      'school' => Icons.school_outlined,
      'card_giftcard' => Icons.card_giftcard,
      'shield' => Icons.health_and_safety,
      _ => Icons.category_outlined,
    };

IconData categoryIcon(BudgetCategory category) => categoryIconData(category.effectiveIcon);

BudgetCategory applyCanonicalStyle(BudgetCategory category) {
  final color = kCategoryColors[category.name];
  final iconKey = kCategoryIconKeys[category.name];
  final allocation = kCategoryAllocations[category.name];
  if (color == null && iconKey == null && allocation == null) return category;
  return BudgetCategory(
    name: category.name,
    allocation: allocation ?? category.allocation,
    color: color ?? category.color,
    amount: category.amount,
    customAmount: false,
    locked: category.locked,
    icon: iconKey ?? category.icon,
  );
}
