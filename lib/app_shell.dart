import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'category_style.dart';
import 'cloud_badge.dart';
import 'i18n.dart';
import 'models.dart';
import 'numfmt.dart';
import 'pin_lock.dart';
import 'state.dart';
import 'sync_service.dart';
import 'watch_page.dart';

TextStyle moneyText({double fontSize = 16, FontWeight fontWeight = FontWeight.w700, Color? color}) =>
    TextStyle(fontSize: fontSize, fontWeight: fontWeight, color: color, fontFeatures: const [FontFeature.tabularFigures()]);

class AppShell extends StatefulWidget {
  const AppShell({required this.state, required this.isDark, required this.onToggleTheme, super.key});

  final AppState state;
  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  void _refresh() => setState(() {});

  Future<void> _setLanguage(String code) async {
    I18n.lang = code;
    await widget.state.preferences.setString('lang', code);
    setState(() {});
  }

  Future<void> _setCurrency(String symbol) async {
    I18n.currency = symbol;
    await widget.state.preferences.setString('currency', symbol);
    setState(() {});
  }

  Future<void> _togglePrivacy() async {
    I18n.privacy = !I18n.privacy;
    await widget.state.preferences.setBool('privacy', I18n.privacy);
    setState(() {});
  }

  Future<void> _showPairingCode() async {
    final code = FirestoreSync.instance.pairingCode ?? '';
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(I18n.t('Eşleştirme Kodu', 'Pairing Code', 'Kopplungscode', 'Código de emparejamiento', "Code d'appairage", 'Código de emparelhamento')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(code, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 8)),
          const SizedBox(height: 8),
          Text(I18n.t(
            'Bu kodu saat ekranındaki "Saati Bağla" alanına girin. Kod panoya kopyalandı.',
            'Enter this code in the "Pair Watch" field on the watch screen. The code was copied to clipboard.',
            'Geben Sie diesen Code im Feld „Uhr koppeln“ auf dem Uhrbildschirm ein. Der Code wurde in die Zwischenablage kopiert.',
            'Introduce este código en el campo «Vincular reloj» de la pantalla del reloj. El código se copió al portapapeles.',
            'Saisissez ce code dans le champ « Associer la montre » de l’écran de la montre. Le code a été copié dans le presse-papiers.',
            'Introduza este código no campo «Associar relógio» no ecrã do relógio. O código foi copiado para a área de transferência.',
          )),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(I18n.t('Tamam', 'OK', 'OK', 'Aceptar', 'OK', 'OK'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault6'),
        actions: [
          PopupMenuButton<String>(
            icon: _ChipBadge(I18n.lang.toUpperCase()),
            tooltip: I18n.t('Dil', 'Language', 'Sprache', 'Idioma', 'Langue', 'Idioma'),
            onSelected: _setLanguage,
            itemBuilder: (context) => I18n.supported
                .map((code) => PopupMenuItem(value: code, child: Text('${I18n.languageNames[code]} ${I18n.lang == code ? '✓' : ''}')))
                .toList(),
          ),
          PopupMenuButton<String>(
            icon: _ChipBadge(I18n.currency),
            tooltip: I18n.t('Para birimi', 'Currency', 'Währung', 'Moneda', 'Devise', 'Moeda'),
            onSelected: _setCurrency,
            itemBuilder: (context) => ['₺', '\$', '€', '£']
                .map((symbol) => PopupMenuItem(value: symbol, child: Text('$symbol ${I18n.currency == symbol ? '✓' : ''}')))
                .toList(),
          ),
          IconButton(
            icon: const Icon(Icons.tag),
            tooltip: I18n.t('Eşleştirme kodu', 'Pairing code', 'Kopplungscode', 'Código de emparejamiento', "Code d'appairage", 'Código de emparelhamento'),
            onPressed: _showPairingCode,
          ),
          const Padding(padding: EdgeInsets.only(right: 4), child: CloudBadge()),
          IconButton(
            icon: Icon(hasAppPin(widget.state.preferences) ? Icons.lock : Icons.lock_outline),
            tooltip: I18n.t('Güvenlik şifresi', 'Security PIN', 'Sicherheits-PIN', 'PIN de seguridad', 'Code de sécurité', 'PIN de segurança'),
            onPressed: () => showAppPinDialog(context, widget.state.preferences),
          ),
          IconButton(
            icon: Icon(I18n.privacy ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            tooltip: I18n.t('Gizlilik modu', 'Privacy mode', 'Privatmodus', 'Modo privado', 'Mode privé', 'Modo privado'),
            onPressed: _togglePrivacy,
          ),
          IconButton(
            icon: Icon(widget.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            tooltip: widget.isDark
                ? I18n.t('Açık mod', 'Light mode', 'Heller Modus', 'Modo claro', 'Mode clair', 'Modo claro')
                : I18n.t('Karanlık mod', 'Dark mode', 'Dunkler Modus', 'Modo oscuro', 'Mode sombre', 'Modo escuro'),
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _index,
          children: [
            BudgetTab(state: widget.state, onChanged: _refresh),
            WalletTab(state: widget.state, onChanged: _refresh),
            WatchPage(state: widget.state),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.pie_chart_outline), label: I18n.t('Bütçe', 'Budget', 'Budget', 'Presupuesto', 'Budget', 'Orçamento')),
          NavigationDestination(icon: const Icon(Icons.account_balance_wallet_outlined), label: I18n.t('Cüzdan', 'Wallet', 'Wallet', 'Cartera', 'Portefeuille', 'Carteira')),
          NavigationDestination(icon: const Icon(Icons.watch_outlined), label: I18n.t('Saat', 'Watch', 'Uhr', 'Reloj', 'Montre', 'Relógio')),
        ],
      ),
    );
  }
}

class BudgetTab extends StatefulWidget {
  const BudgetTab({required this.state, required this.onChanged, super.key});

  final AppState state;
  final VoidCallback onChanged;

  @override
  State<BudgetTab> createState() => _BudgetTabState();
}

class _BudgetTabState extends State<BudgetTab> {
  final _incomeController = TextEditingController();
  final Map<String, TextEditingController> _transferControllers = {};
  late double _income;

  @override
  void initState() {
    super.initState();
    _income = widget.state.income;
    _incomeController.clear();
  }

  @override
  void dispose() {
    _incomeController.dispose();
    for (final controller in _transferControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _transferControllerFor(String name) {
    final existing = _transferControllers[name];
    if (existing != null) return existing;
    final controller = TextEditingController();
    _transferControllers[name] = controller;
    return controller;
  }

  Future<void> _copyTransferAmount(double amount) async {
    await Clipboard.setData(ClipboardData(text: amount.toStringAsFixed(2)));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(I18n.t('Tutar panoya kopyalandı.', 'Amount copied to clipboard.', 'Betrag in die Zwischenablage kopiert.', 'Importe copiado al portapapeles.', 'Montant copié dans le presse-papiers.', 'Montante copiado para a área de transferência.'))));
    }
  }

  Future<void> _saveIncome() async {
    final value = parseAmount(_incomeController.text);
    if (value == null || value < 0) return;
    await widget.state.setIncome(value);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _income = value;
      _incomeController.clear();
    });
    widget.onChanged();
  }

  Future<void> _confirmNewMonth() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(I18n.t('Yeni ay başlat', 'Start new month', 'Neuen Monat starten', 'Iniciar nuevo mes', 'Commencer un nouveau mois', 'Iniciar novo mês')),
        content: Text(I18n.t(
          'Bu işlem son işlemleri, banka aktarım işaretlerini ve tüm fon bakiyelerini sıfırlar; tanımlı gelir de kaldırılır.',
          'This clears all transactions, bank transfer checks and all fund balances; the defined income is also removed.',
          'Dadurch werden alle Transaktionen, Banküberweisungs-Markierungen und Fondssalden zurückgesetzt; das definierte Einkommen wird ebenfalls entfernt.',
          'Esto borra todas las transacciones, las marcas de transferencia bancaria y los saldos de todos los fondos; también se elimina el ingreso definido.',
          'Cela efface toutes les transactions, les coches de virement bancaire et les soldes de tous les fonds ; le revenu défini est également supprimé.',
          'Isto limpa todas as transações, as marcações de transferência bancária e os saldos de todos os fundos; o rendimento definido também é removido.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(I18n.t('Başlat', 'Start', 'Starten', 'Iniciar', 'Démarrer', 'Iniciar'))),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.state.startNewMonth();
    setState(() {
      _income = 0;
      _incomeController.clear();
      for (final controller in _transferControllers.values) {
        controller.clear();
      }
    });
    widget.onChanged();
  }

  Future<void> _editCategory(int index, BudgetCategory category) async {
    final nameController = TextEditingController(text: category.name);
    final allocationController = TextEditingController(text: formatAmount(category.allocation, 0));
    final amountController = TextEditingController(text: formatAmount(category.amount, 2));
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(I18n.t('Kategori düzenle', 'Edit category', 'Kategorie bearbeiten', 'Editar categoría', 'Modifier la catégorie', 'Editar categoria')),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameController, textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: I18n.t('Kategori', 'Category', 'Kategorie', 'Categoría', 'Catégorie', 'Categoria'))),
          const SizedBox(height: 16),
          TextField(controller: allocationController, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter()], textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: I18n.t('Oran (%)', 'Ratio (%)', 'Anteil (%)', 'Porcentaje (%)', 'Part (%)', 'Percentagem (%)'))),
          const SizedBox(height: 16),
          TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter()], textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: I18n.t('Tutar (${I18n.currency})', 'Amount (${I18n.currency})', 'Betrag (${I18n.currency})', 'Importe (${I18n.currency})', 'Montant (${I18n.currency})', 'Montante (${I18n.currency})'))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(I18n.t('Kaydet', 'Save', 'Speichern', 'Guardar', 'Enregistrer', 'Guardar'))),
        ],
      ),
    );
    if (result != true) return;
    final allocation = parseAmount(allocationController.text);
    final amount = parseAmount(amountController.text);
    final amountChanged = amount != null && (amount - category.amount).abs() > 0.005;
    await widget.state.updateCategoryDetails(index, nameController.text.trim(), allocation, amountChanged ? amount : null, category.color);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        Expanded(child: Text(I18n.t('Bütçe Planı', 'Budget Plan', 'Budgetplan', 'Plan de presupuesto', 'Plan budgétaire', 'Plano de orçamento'), style: Theme.of(context).textTheme.headlineMedium)),
        IconButton(
          icon: const Icon(Icons.restart_alt),
          tooltip: I18n.t('Yeni ay başlat', 'Start new month', 'Neuen Monat starten', 'Iniciar nuevo mes', 'Commencer un nouveau mois', 'Iniciar novo mês'),
          onPressed: _confirmNewMonth,
        ),
      ]),
      const SizedBox(height: 8),
      Text(I18n.t(
        'Aylık gelir ve kategori oranları iki aşamada otomatik hesaplanır. Tutarları dilediğiniz gibi düzenleyebilirsiniz.',
        'Monthly income and category ratios are calculated automatically in two stages. You can edit amounts freely.',
        'Monatliches Einkommen und Kategorieverhältnisse werden automatisch in zwei Schritten berechnet. Sie können die Beträge frei anpassen.',
        'Los ingresos mensuales y los porcentajes de categoría se calculan automáticamente en dos etapas. Puede editar los importes libremente.',
        'Les revenus mensuels et les ratios de catégories sont calculés automatiquement en deux étapes. Vous pouvez modifier les montants librement.',
        'O rendimento mensal e as percentagens de categoria são calculados automaticamente em duas etapas. Pode editar os montantes livremente.',
      ), style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 20),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(I18n.t('Aylık gelir', 'Monthly income', 'Monatliches Einkommen', 'Ingresos mensuales', 'Revenus mensuels', 'Rendimento mensal'), style: Theme.of(context).textTheme.titleMedium),
        if (_income > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${I18n.t('Mevcut Gelir', 'Current income', 'Aktuelles Einkommen', 'Ingreso actual', 'Revenu actuel', 'Rendimento atual')}: ${I18n.amt(_income, 0)}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
          ),
        Row(children: [
          Expanded(child: TextField(controller: _incomeController, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter()], obscureText: I18n.privacy, textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: I18n.currency))),
          const SizedBox(width: 12),
          FilledButton(onPressed: _saveIncome, child: Text(I18n.t('Uygula', 'Apply', 'Anwenden', 'Aplicar', 'Appliquer', 'Aplicar'))),
        ]),
      ]))),
      const SizedBox(height: 12),
      _SummaryCard(title: I18n.t('Toplam bütçe', 'Total budget', 'Gesamtbudget', 'Presupuesto total', 'Budget total', 'Orçamento total'), amount: state.income, icon: Icons.account_balance_outlined),
      _SummaryCard(title: I18n.t('Harcanan', 'Spent', 'Ausgegeben', 'Gastado', 'Dépensé', 'Gasto'), amount: state.spent, icon: Icons.shopping_cart_outlined),
      _SummaryCard(title: I18n.t('Kalan', 'Remaining', 'Verbleibend', 'Restante', 'Restant', 'Restante'), amount: state.remaining, icon: Icons.savings_outlined, emphasize: true),
      const SizedBox(height: 8),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(I18n.t('Fon dağılımı', 'Fund distribution', 'Fondsverteilung', 'Distribución de fondos', 'Répartition des fonds', 'Distribuição de fundos'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        _DonutChart(categories: state.categories, total: state.totalBudget),
        const SizedBox(height: 8),
        Wrap(spacing: 12, runSpacing: 6, children: state.categories.map((category) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: Color(category.color), shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text('${I18n.cat(category.name)} • ${I18n.amt(category.amount, category.amount.truncateToDouble() == category.amount ? 0 : 2)}', style: Theme.of(context).textTheme.bodySmall?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        ])).toList()),
      ]))),
      const SizedBox(height: 20),
      Text(I18n.t('Kategoriler', 'Categories', 'Kategorien', 'Categorías', 'Catégories', 'Categorias'), style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      ...state.categories.asMap().entries.map((entry) {
        final index = entry.key;
        final category = entry.value;
        final categorySpent = state.spentByCategory(category.name);
        final progress = category.amount == 0 ? 0.0 : (categorySpent / category.amount).clamp(0.0, 1.0);
        final controller = _transferControllerFor(category.name);
        final entered = parseAmount(controller.text) ?? 0;
        final remainingTransfer = category.amount - entered;
        final transferred = state.isTransferred(category.name);
        return Card(child: Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(backgroundColor: Color(category.color), child: Icon(categoryIcon(category), color: Colors.white, size: 18)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(I18n.cat(category.name), style: Theme.of(context).textTheme.titleMedium),
              Text('${I18n.t('Bütçe', 'Budget', 'Budget', 'Presupuesto', 'Budget', 'Orçamento')}: ${I18n.amt(category.amount)} • ${I18n.t('Harcama', 'Spent', 'Ausgegeben', 'Gastado', 'Dépensé', 'Gasto')}: ${I18n.amt(categorySpent)} • %${category.allocation.round()}', style: Theme.of(context).textTheme.bodySmall),
            ])),
            Text(I18n.amt(category.amount - categorySpent), style: moneyText(fontSize: 15)),
            IconButton(icon: const Icon(Icons.edit_outlined), tooltip: I18n.t('Kategoriyi düzenle', 'Edit category', 'Kategorie bearbeiten', 'Editar categoría', 'Modifier la catégorie', 'Editar categoria'), onPressed: () => _editCategory(index, category)),
          ]),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: progress, minHeight: 5),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(I18n.t('Banka aktarımı', 'Bank transfer', 'Banküberweisung', 'Transferencia bancaria', 'Virement bancaire', 'Transferência bancária'), style: Theme.of(context).textTheme.labelLarge)),
            IconButton(icon: const Icon(Icons.copy_outlined), tooltip: I18n.t('Tutarı kopyala', 'Copy amount', 'Betrag kopieren', 'Copiar importe', 'Copier le montant', 'Copiar montante'), onPressed: () => _copyTransferAmount(entered)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Checkbox(value: transferred, onChanged: (value) async {
                await state.setTransferred(category.name, value ?? false);
                widget.onChanged();
              }),
              Text(I18n.t('Aktarıldı', 'Transferred', 'Überwiesen', 'Transferido', 'Viré', 'Transferido'), style: Theme.of(context).textTheme.bodySmall),
            ]),
          ]),
          Row(children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [AmountInputFormatter()],
                obscureText: I18n.privacy,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(labelText: I18n.t('Aktarım tutarı (${I18n.currency})', 'Transfer amount (${I18n.currency})', 'Überweisungsbetrag (${I18n.currency})', 'Importe de transferencia (${I18n.currency})', 'Montant du virement (${I18n.currency})', 'Montante da transferência (${I18n.currency})'), hintText: '0,00', isDense: true),
                onChanged: (value) {
                  final parsed = parseAmount(value);
                  if (parsed != null) state.setTransferAmount(category.name, parsed);
                  setState(() {});
                },
              ),
            ),
            TextButton(
              onPressed: () {
                final fill = remainingTransfer > 0 ? remainingTransfer : 0.0;
                controller.text = formatAmount(fill, 2);
                state.setTransferAmount(category.name, fill);
                setState(() {});
              },
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 32), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              child: Text(I18n.t('Tamamı', 'All', 'Alles', 'Todo', 'Tout', 'Tudo')),
            ),
          ]),
          if (remainingTransfer > 0.009)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text('${I18n.t('Kalan aktarılacak', 'Remaining to transfer', 'Noch zu überweisen', 'Pendiente de transferir', 'Reste à virer', 'Por transferir')}: ${I18n.amt(remainingTransfer)}', style: TextStyle(color: Colors.orange.shade800, fontSize: 12, fontWeight: FontWeight.w600))),
        ])));
      }),
    ]);
  }
}

class _DonutChart extends StatelessWidget {
  const _DonutChart({required this.categories, required this.total});

  final List<BudgetCategory> categories;
  final double total;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      width: double.infinity,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size.infinite, painter: _DonutPainter(categories)),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 110),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(I18n.t('Toplam Bütçe', 'Total Budget', 'Gesamtbudget', 'Presupuesto total', 'Budget total', 'Orçamento total'), style: Theme.of(context).textTheme.labelSmall),
                Text(I18n.amt(total, total.truncateToDouble() == total ? 0 : 2), style: moneyText(fontSize: 20)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.categories);

  final List<BudgetCategory> categories;

  @override
  void paint(Canvas canvas, Size size) {
    final total = categories.fold<double>(0, (sum, category) => sum + category.amount);
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide / 2) - 14;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 20;
    if (total <= 0) {
      paint.color = const Color(0xFFE2E8F0);
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
      return;
    }
    var startAngle = -math.pi / 2;
    for (final category in categories) {
      if (category.amount <= 0) continue;
      final sweep = (category.amount / total) * 2 * math.pi;
      paint.color = Color(category.color);
      canvas.drawArc(rect, startAngle + 0.02, sweep - 0.04, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) => true;
}

class _ChipBadge extends StatelessWidget {
  const _ChipBadge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ??
        AppBarTheme.of(context).foregroundColor ??
        Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color, height: 1.1)),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.amount, required this.icon, this.emphasize = false});

  final String title;
  final double amount;
  final IconData icon;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Card(child: ListTile(leading: Icon(icon, size: 32), title: Text(title), trailing: Text(I18n.amt(amount), style: moneyText(fontSize: 18, color: emphasize ? Theme.of(context).colorScheme.primary : null))));
  }
}

class WalletTab extends StatefulWidget {
  const WalletTab({required this.state, required this.onChanged, super.key});

  final AppState state;
  final VoidCallback onChanged;

  @override
  State<WalletTab> createState() => _WalletTabState();
}

class _WalletTabState extends State<WalletTab> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  String? _category;

  @override
  void initState() {
    super.initState();
    final spendable = widget.state.spendableCategories;
    _category = spendable.isNotEmpty ? spendable.first.name : null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _addExpense() async {
    final amount = parseAmount(_amountController.text);
    if (amount == null || amount <= 0 || _titleController.text.trim().isEmpty || _category == null) return;
    await widget.state.addExpense(_titleController.text.trim(), _category!, amount);
    _titleController.clear();
    _amountController.clear();
    widget.onChanged();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(I18n.t('Harcama kaydedildi.', 'Expense saved.', 'Ausgabe gespeichert.', 'Gasto guardado.', 'Dépense enregistrée.', 'Despesa guardada.'))));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text(I18n.t('Cüzdan & Harcamalar', 'Wallet & Expenses', 'Wallet & Ausgaben', 'Cartera y gastos', 'Portefeuille et dépenses', 'Carteira e despesas'), style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(I18n.t('Yeni harcama', 'New expense', 'Neue Ausgabe', 'Nuevo gasto', 'Nouvelle dépense', 'Nova despesa'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        TextField(controller: _titleController, textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: I18n.t('Açıklama', 'Description', 'Beschreibung', 'Descripción', 'Description', 'Descrição'))),
        const SizedBox(height: 10),
        TextField(controller: _amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter()], textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: I18n.t('Tutar (${I18n.currency})', 'Amount (${I18n.currency})', 'Betrag (${I18n.currency})', 'Importe (${I18n.currency})', 'Montant (${I18n.currency})', 'Montante (${I18n.currency})'))),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(initialValue: _category, decoration: InputDecoration(labelText: I18n.t('Kategori', 'Category', 'Kategorie', 'Categoría', 'Catégorie', 'Categoria')), items: state.spendableCategories.map((category) => DropdownMenuItem(value: category.name, child: Text(I18n.cat(category.name)))).toList(), onChanged: (value) => setState(() => _category = value)),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _addExpense, icon: const Icon(Icons.add), label: Text(I18n.t('Harcama ekle', 'Add expense', 'Ausgabe hinzufügen', 'Añadir gasto', 'Ajouter une dépense', 'Adicionar despesa')))),
      ]))),
      const SizedBox(height: 20),
      Row(children: [Text(I18n.t('Son harcamalar', 'Recent expenses', 'Letzte Ausgaben', 'Gastos recientes', 'Dépenses récentes', 'Despesas recentes'), style: Theme.of(context).textTheme.titleLarge), const Spacer(), Text('${state.expenses.length} ${I18n.t('kayıt', 'records', 'Einträge', 'registros', 'enregistrements', 'registos')}')]),
      const SizedBox(height: 8),
      if (state.expenses.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(I18n.t('Henüz harcama yok.', 'No expenses yet.', 'Noch keine Ausgaben.', 'Aún no hay gastos.', 'Aucune dépense pour le moment.', 'Ainda sem despesas.')))))
      else ...state.expenses.map((expense) {
        BudgetCategory? match;
        for (final category in state.categories) {
          if (category.name == expense.category) {
            match = category;
            break;
          }
        }
        return Card(child: ListTile(
          leading: CircleAvatar(child: Icon(match == null ? Icons.receipt_long_outlined : categoryIcon(match), size: 18)),
          title: Text(expense.title),
          subtitle: Text('${I18n.cat(expense.category)} • ${expense.date.day}.${expense.date.month}.${expense.date.year}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(I18n.amt(expense.amount), style: moneyText(fontSize: 15)),
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
              await state.removeExpense(expense.id);
              widget.onChanged();
            }),
          ]),
        ));
      }),
    ]);
  }
}
