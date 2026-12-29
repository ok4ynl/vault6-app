import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'cloud_badge.dart';
import 'i18n.dart';
import 'models.dart';
import 'numfmt.dart';
import 'state.dart';
import 'sync_service.dart';
import 'watch_storage.dart';

class WatchSyncService {
  WatchSyncService(this._state);

  static const _channel = MethodChannel('com.butce/watch_sync');
  final AppState _state;

  Future<void> sendSnapshot() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('sendSnapshot', snapshot());
    } on PlatformException {
      return;
    }
  }

  Future<void> requestExpenses() async {
    if (kIsWeb) return;
    try {
      final values = await _channel.invokeListMethod<Map<Object?, Object?>>('requestExpenses');
      if (values == null) return;
      for (final value in values.reversed) {
        final expense = Expense.fromJson(Map<String, dynamic>.from(value));
        await _state.addExpense(expense.title, expense.category, expense.amount);
      }
    } on PlatformException {
      return;
    }
  }

  Map<String, dynamic> snapshot() => {
        'income': _state.income,
        'budget': _state.totalBudget,
        'spent': _state.spent,
        'remaining': _state.remaining,
        'categories': _state.categories.map((category) => {'name': category.name, 'amount': category.amount}).toList(),
        'expenses': _state.expenses.take(10).map((expense) => expense.toJson()).toList(),
        'updatedAt': DateTime.now().toIso8601String(),
      };
}

class WatchPage extends StatefulWidget {
  const WatchPage({required this.state, super.key});

  final AppState state;

  @override
  State<WatchPage> createState() => _WatchPageState();
}

class _WatchPageState extends State<WatchPage> {
  late final WatchSyncService _sync;
  final _customAmountController = TextEditingController();
  final _pairCodeController = TextEditingController();
  String? _category;
  bool _syncing = false;
  _WatchMode _mode = _WatchMode.apple;
  Timer? _clockTimer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _sync = WatchSyncService(widget.state);
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    final spendable = widget.state.spendableCategories;
    if (spendable.isNotEmpty) _category = spendable.first.name;
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _customAmountController.dispose();
    _pairCodeController.dispose();
    super.dispose();
  }

  String get _timeText =>
      '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}:${_now.second.toString().padLeft(2, '0')}';

  String get _dateText => '${_now.day.toString().padLeft(2, '0')}.${_now.month.toString().padLeft(2, '0')}.${_now.year}';

  Future<void> _recordExpense(double amount) async {
    if (_category == null) return;
    await widget.state.addExpense(I18n.t('Saat harcaması', 'Watch expense', 'Uhrenausgabe', 'Gasto del reloj', 'Dépense de la montre', 'Despesa do relógio'), _category!, amount);
    setState(() {});
  }

  Future<void> _undoLastExpense() async {
    if (widget.state.expenses.isEmpty) return;
    await widget.state.removeExpense(widget.state.expenses.first.id);
    setState(() {});
  }

  Future<void> _recordCustom() async {
    final value = parseAmount(_customAmountController.text);
    if (value != null && value > 0) await _recordExpense(value);
  }

  Widget _quickButton(String label, VoidCallback onPressed) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 30), textStyle: const TextStyle(fontSize: 11)),
      child: Text(label, overflow: TextOverflow.ellipsis),
    );
  }

  Future<void> _showPairDialog() async {
    _pairCodeController.text = FirestoreSync.instance.pairingCode ?? '';
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.all(8),
        titlePadding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        contentPadding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        actionsPadding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
        title: Text(I18n.t('Saati Bağla', 'Pair Watch', 'Uhr koppeln', 'Vincular reloj', 'Associer la montre', 'Associar relógio'), style: const TextStyle(fontSize: 14)),
        content: SingleChildScrollView(
          child: TextField(
            controller: _pairCodeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            autofocus: true,
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              labelText: I18n.t('6 haneli eşleştirme kodu', '6-digit pairing code', '6-stelliger Kopplungscode', 'Código de emparejamiento de 6 dígitos', "Code d'appairage à 6 chiffres", 'Código de emparelhamento de 6 dígitos'),
              counterText: '',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              labelStyle: const TextStyle(fontSize: 10),
            ),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 32), textStyle: const TextStyle(fontSize: 12)),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12), minimumSize: const Size(0, 32), textStyle: const TextStyle(fontSize: 12)),
            onPressed: () => Navigator.of(dialogContext).pop(_pairCodeController.text.trim()),
            child: Text(I18n.t('Bağlan', 'Connect', 'Verbinden', 'Conectar', 'Connecter', 'Ligar')),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty || !mounted) return;
    await FirestoreSync.instance.setPairingCode(code);
    if (mounted) _showWatchSnack(I18n.t('Saat $code koduna bağlandı.', 'Watch connected to code $code.', 'Uhr mit Code $code verbunden.', 'Reloj conectado al código $code.', 'Montre associée au code $code.', 'Relógio associado ao código $code.'));
  }

  Future<void> _togglePrivacy() async {
    I18n.privacy = !I18n.privacy;
    await widget.state.preferences.setBool('privacy', I18n.privacy);
    setState(() {});
  }

  void _showWatchSnack(String message) {
    final isRealWatch = MediaQuery.of(context).size.width < 300;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11),
        ),
        behavior: isRealWatch ? SnackBarBehavior.floating : SnackBarBehavior.fixed,
        margin: isRealWatch ? const EdgeInsets.fromLTRB(28, 0, 28, 48) : null,
      ),
    );
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    await _sync.sendSnapshot();
    await _sync.requestExpenses();
    await exportWatchSnapshot(_sync.snapshot());
    if (mounted) {
      _showWatchSnack(I18n.t('Saat senkronizasyonu güncellendi.', 'Watch sync updated.', 'Uhr-Synchronisierung aktualisiert.', 'Sincronización del reloj actualizada.', 'Synchro de la montre mise à jour.', 'Sincronização do relógio atualizada.'));
    }
    setState(() => _syncing = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final spendable = state.spendableCategories;
    final isApple = _mode == _WatchMode.apple;
    final isRealWatch = MediaQuery.of(context).size.width < 300;
    if (isRealWatch) {
      return Scaffold(
        body: SafeArea(
          child: Container(
            color: const Color(0xFF0F172A),
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(children: [
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 0,
                  runSpacing: 0,
                  children: [
                    const CloudBadge(),
                    IconButton(
                      onPressed: _togglePrivacy,
                      icon: Icon(I18n.privacy ? Icons.visibility_off : Icons.visibility, color: Colors.white70, size: 18),
                      visualDensity: VisualDensity.compact,
                      tooltip: I18n.t('Gizlilik modu', 'Privacy mode', 'Privatmodus', 'Modo privado', 'Mode privé', 'Modo privado'),
                    ),
                    IconButton(
                      onPressed: _showPairDialog,
                      icon: const Icon(Icons.link, color: Colors.white70, size: 18),
                      visualDensity: VisualDensity.compact,
                      tooltip: I18n.t('Saati Bağla', 'Pair Watch', 'Uhr koppeln', 'Vincular reloj', 'Associer la montre', 'Associar relógio'),
                    ),
                    IconButton(
                      onPressed: _syncing ? null : _syncNow,
                      icon: const Icon(Icons.sync, color: Colors.white70),
                      visualDensity: VisualDensity.compact,
                      tooltip: I18n.t('Saat senkronizasyonu', 'Watch sync', 'Uhr-Sync', 'Sincronización del reloj', 'Synchro de la montre', 'Sincronização do relógio'),
                    ),
                  ],
                ),
                _watchContent(state, spendable, isApple),
              ]),
            ),
          ),
        ),
      );
    }
    final maxWidth = MediaQuery.of(context).size.width - 16;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(
              spacing: 4,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<_WatchMode>(
                  segments: const [
                    ButtonSegment(value: _WatchMode.apple, icon: Icon(Icons.watch_outlined, size: 16), label: Text('Apple Watch', style: TextStyle(fontSize: 11))),
                    ButtonSegment(value: _WatchMode.wear, icon: Icon(Icons.circle_outlined, size: 16), label: Text('Wear OS', style: TextStyle(fontSize: 11))),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (selection) => setState(() => _mode = selection.first),
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                ),
                const CloudBadge(),
                IconButton(
                  onPressed: _togglePrivacy,
                  icon: Icon(I18n.privacy ? Icons.visibility_off : Icons.visibility, size: 18),
                  visualDensity: VisualDensity.compact,
                  tooltip: I18n.t('Gizlilik modu', 'Privacy mode', 'Privatmodus', 'Modo privado', 'Mode privé', 'Modo privado'),
                ),
                IconButton(
                  onPressed: _showPairDialog,
                  icon: const Icon(Icons.link, size: 18),
                  visualDensity: VisualDensity.compact,
                  tooltip: I18n.t('Saati Bağla', 'Pair Watch', 'Uhr koppeln', 'Vincular reloj', 'Associer la montre', 'Associar relógio'),
                ),
                IconButton(
                  onPressed: _syncing ? null : _syncNow,
                  icon: const Icon(Icons.sync),
                  visualDensity: VisualDensity.compact,
                  tooltip: I18n.t('Saat senkronizasyonu', 'Watch sync', 'Uhr-Sync', 'Sincronización del reloj', 'Synchro de la montre', 'Sincronização do relógio'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              width: isApple ? 280 : (maxWidth < 330 ? maxWidth : 330),
              height: isApple ? 340 : 330,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                shape: isApple ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: isApple ? BorderRadius.circular(42) : null,
                border: Border.all(color: const Color(0xFF475569), width: isApple ? 6 : 10),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 16, spreadRadius: 2)],
              ),
              child: isApple
                  ? ClipRRect(borderRadius: BorderRadius.circular(34), child: _watchFace(state, spendable))
                  : ClipOval(child: _watchFace(state, spendable)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _watchFace(AppState state, List<BudgetCategory> spendable) {
    final isApple = _mode == _WatchMode.apple;
    return Container(
      color: const Color(0xFF0F172A),
      padding: EdgeInsets.all(isApple ? 16 : 36),
      child: SingleChildScrollView(child: _watchContent(state, spendable, isApple)),
    );
  }

  Widget _watchContent(AppState state, List<BudgetCategory> spendable, bool isApple) {
    final textTheme = Theme.of(context).textTheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(_timeText, style: TextStyle(fontSize: isApple ? 22 : 18, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1)),
      Text(_dateText, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      const Divider(color: Colors.white24, height: 10),
      Row(children: [
        _MiniStat(label: I18n.t('Bütçe', 'Budget', 'Budget', 'Presupuesto', 'Budget', 'Orçamento'), value: state.totalBudget),
        _MiniStat(label: I18n.t('Harcama', 'Spent', 'Ausgegeben', 'Gastado', 'Dépensé', 'Gasto'), value: state.spent),
        _MiniStat(label: I18n.t('Kalan', 'Remaining', 'Verbleibend', 'Restante', 'Restant', 'Restante'), value: state.remaining, emphasize: true),
      ]),
      const SizedBox(height: 8),
      SizedBox(
        height: 30,
        child: spendable.isEmpty
            ? Center(child: Text(I18n.t('Kullanılabilir kategori yok.', 'No spendable categories.', 'Keine verfügbaren Kategorien.', 'No hay categorías disponibles.', 'Aucune catégorie disponible.', 'Sem categorias disponíveis.'), style: const TextStyle(color: Colors.white54, fontSize: 11)))
            : ListView(
                scrollDirection: Axis.horizontal,
                children: spendable
                    .map((category) => Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: ChoiceChip(
                            label: Text(I18n.cat(category.name), style: const TextStyle(fontSize: 10), overflow: TextOverflow.ellipsis),
                            selected: _category == category.name,
                            onSelected: (_) => setState(() => _category = category.name),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                          ),
                        ))
                    .toList(),
              ),
      ),
      const SizedBox(height: 8),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 2.6,
        children: [
          ...[25.0, 50.0, 100.0].map((amount) => _quickButton(I18n.amt(amount, 0), () => _recordExpense(amount))),
          _quickButton(I18n.t('Özel', 'Custom', 'Eigen', 'Manual', 'Manuel', 'Manual'), _recordCustom),
        ],
      ),
      const SizedBox(height: 6),
      Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isApple ? double.infinity : 190),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _customAmountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: const [AmountInputFormatter()],
              textInputAction: TextInputAction.done,
              style: const TextStyle(color: Colors.white, fontSize: 12),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                labelText: I18n.t('Özel tutar (${I18n.currency})', 'Custom amount (${I18n.currency})', 'Eigener Betrag (${I18n.currency})', 'Importe personalizado (${I18n.currency})', 'Montant personnalisé (${I18n.currency})', 'Montante personalizado (${I18n.currency})'),
                labelStyle: const TextStyle(color: Colors.white54, fontSize: 11),
                enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white24), borderRadius: BorderRadius.circular(8)),
                focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white38), borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: state.expenses.isEmpty ? null : _undoLastExpense,
              icon: const Icon(Icons.undo, size: 14),
              label: Text(I18n.t('Son harcamayı geri al', 'Undo last expense', 'Letzte Ausgabe rückgängig', 'Deshacer último gasto', 'Annuler la dernière dépense', 'Anular última despesa'), style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 28)),
            ),
            const SizedBox(height: 8),
            Text(I18n.t('Son işlemler', 'Recent transactions', 'Letzte Transaktionen', 'Transacciones recientes', 'Transactions récentes', 'Transações recentes'), style: textTheme.labelLarge?.copyWith(color: Colors.white70, fontSize: 12)),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 145),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ...state.expenses.take(3).map((expense) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: Row(children: [
                          Expanded(
                            child: Text(I18n.cat(expense.category), style: const TextStyle(color: Colors.white, fontSize: 11), overflow: TextOverflow.ellipsis),
                          ),
                          Text(I18n.amt(expense.amount, 0), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                        ]),
                      )),
                  const SizedBox(height: 48),
                ]),
              ),
            ),
          ]),
        ),
      ),
      if (!isApple) const SizedBox(height: 64),
    ]);
  }
}

enum _WatchMode { apple, wear }

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.emphasize = false});

  final String label;
  final double value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(children: [
        Text(I18n.amt(value, 0), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: emphasize ? Colors.amberAccent : Colors.white, fontFeatures: const [FontFeature.tabularFigures()]), overflow: TextOverflow.ellipsis, maxLines: 1),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 9), overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}
