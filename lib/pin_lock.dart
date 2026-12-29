import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'state.dart';
import 'sync_service.dart';

// ---------- PIN yardımcıları ----------

String _hashValue(String value) => sha256.convert(utf8.encode(value)).toString();

String _hashPin(String pin) => _hashValue(pin);

String _hashRecoveryWord(String word) => _hashValue(word.trim().toLowerCase());

bool hasAppPin(SharedPreferences prefs) => prefs.containsKey('pin_hash');

Future<void> saveAppPin(SharedPreferences prefs, String pin, String recoveryWord) async {
  await prefs.setString('pin_hash', _hashPin(pin));
  await prefs.setString('recovery_hash', _hashRecoveryWord(recoveryWord));
}

Future<void> clearAppPin(SharedPreferences prefs) async {
  await prefs.remove('pin_hash');
  await prefs.remove('recovery_hash');
}

bool verifyAppPin(SharedPreferences prefs, String pin) => prefs.getString('pin_hash') == _hashPin(pin);

bool verifyRecoveryWord(SharedPreferences prefs, String word) {
  final hash = prefs.getString('recovery_hash');
  return hash != null && hash == _hashRecoveryWord(word);
}

// ---------- PIN belirleme / değiştirme / kapatma ----------

/// AppBar'daki kilit ikonundan çağrılır.
Future<void> showAppPinDialog(BuildContext context, SharedPreferences prefs) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!hasAppPin(prefs)) {
    final result = await _pinSetupDialog(context);
    if (result == null) return;
    await saveAppPin(prefs, result.pin, result.word);
    messenger.showSnackBar(SnackBar(content: Text(I18n.t('Şifre belirlendi.', 'PIN set.', 'PIN festgelegt.', 'PIN establecida.', 'Code PIN défini.', 'PIN definida.'))));
    return;
  }

  final action = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(I18n.t('Güvenlik şifresi', 'Security PIN', 'Sicherheits-PIN', 'PIN de seguridad', 'Code de sécurité', 'PIN de segurança')),
      content: Text(I18n.t('6 haneli şifreniz aktif.', 'Your 6-digit PIN is active.', 'Ihr 6-stelliger PIN ist aktiv.', 'Tu PIN de 6 dígitos está activo.', 'Votre code PIN à 6 chiffres est actif.', 'O seu PIN de 6 dígitos está ativo.')),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
        TextButton(onPressed: () => Navigator.of(dialogContext).pop('change'), child: Text(I18n.t('Değiştir', 'Change', 'Ändern', 'Cambiar', 'Modifier', 'Alterar'))),
        TextButton(onPressed: () => Navigator.of(dialogContext).pop('disable'), child: Text(I18n.t('Kapat', 'Disable', 'Deaktivieren', 'Desactivar', 'Désactiver', 'Desativar'))),
      ],
    ),
  );
  if (!context.mounted) return;

  if (action == 'change') {
    final result = await _pinSetupDialog(context);
    if (result == null) return;
    await saveAppPin(prefs, result.pin, result.word);
    messenger.showSnackBar(SnackBar(content: Text(I18n.t('Şifre güncellendi.', 'PIN updated.', 'PIN aktualisiert.', 'PIN actualizada.', 'Code PIN mis à jour.', 'PIN atualizada.'))));
  } else if (action == 'disable') {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(I18n.t('Şifreyi kapat', 'Disable PIN', 'PIN deaktivieren', 'Desactivar PIN', 'Désactiver le code PIN', 'Desativar PIN')),
        content: Text(I18n.t('6 haneli şifre kaldırılsın mı?', 'Remove the 6-digit PIN?', '6-stelligen PIN entfernen?', '¿Eliminar el PIN de 6 dígitos?', 'Supprimer le code PIN à 6 chiffres ?', 'Remover o PIN de 6 dígitos?')),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(I18n.t('Kapat', 'Disable', 'Deaktivieren', 'Desactivar', 'Désactiver', 'Desativar'))),
        ],
      ),
    );
    if (confirmed == true) {
      await clearAppPin(prefs);
      messenger.showSnackBar(SnackBar(content: Text(I18n.t('Şifre kapatıldı.', 'PIN disabled.', 'PIN deaktiviert.', 'PIN desactivada.', 'Code PIN désactivé.', 'PIN desativada.'))));
    }
  }
}

/// İki alanlı (yeni şifre + tekrar) + kurtarma kelimesi PIN belirleme penceresi.
/// Başarılıysa PIN ve kurtarma kelimesini, vazgeçilirse null döndürür.
Future<({String pin, String word})?> _pinSetupDialog(BuildContext context) async {
  final pinController = TextEditingController();
  final confirmController = TextEditingController();
  final wordController = TextEditingController();
  String? error;
  var obscureText = true;
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(I18n.t('6 haneli şifre belirle', 'Set 6-digit PIN', '6-stelligen PIN festlegen', 'Establecer PIN de 6 dígitos', 'Définir un code PIN à 6 chiffres', 'Definir PIN de 6 dígitos')),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: pinController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            obscureText: obscureText,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: I18n.t('Yeni şifre', 'New PIN', 'Neue PIN', 'PIN nuevo', 'Nouveau code PIN', 'Novo PIN'),
              counterText: '',
              suffixIcon: IconButton(
                icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setDialogState(() => obscureText = !obscureText),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: confirmController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            obscureText: obscureText,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: I18n.t('Şifre tekrar', 'Confirm PIN', 'PIN wiederholen', 'Confirmar PIN', 'Confirmer le code PIN', 'Confirmar PIN'),
              counterText: '',
              suffixIcon: IconButton(
                icon: Icon(obscureText ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setDialogState(() => obscureText = !obscureText),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: wordController,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: I18n.t('Kurtarma kelimesi', 'Recovery word', 'Wiederherstellungswort', 'Palabra de recuperación', 'Mot de récupération', 'Palavra de recuperação'),
              helperText: I18n.t('Şifreyi unutursanız bu kelimeyle açabilirsiniz.', 'You can unlock with this word if you forget the PIN.', 'Damit können Sie die Sperre bei vergessenem PIN aufheben.', 'Podrás desbloquear con esta palabra si olvidas el PIN.', 'Vous pourrez déverrouiller avec ce mot si vous oubliez le code PIN.', 'Poderá desbloquear com esta palavra se esquecer o PIN.'),
            ),
          ),
          if (error != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(error!, style: const TextStyle(color: Colors.red, fontSize: 11))),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
          FilledButton(
            onPressed: () {
              final pin = pinController.text.trim();
              if (pin.length != 6 || !RegExp(r'^\d{6}$').hasMatch(pin)) {
                setDialogState(() => error = I18n.t('Şifre 6 haneli olmalı.', 'PIN must be 6 digits.', 'PIN muss 6-stellig sein.', 'El PIN debe tener 6 dígitos.', 'Le code PIN doit comporter 6 chiffres.', 'O PIN deve ter 6 dígitos.'));
                return;
              }
              if (pin != confirmController.text.trim()) {
                setDialogState(() => error = I18n.t('Şifreler eşleşmiyor.', 'PINs do not match.', 'PINs stimmen nicht überein.', 'Los PIN no coinciden.', 'Les codes PIN ne correspondent pas.', 'Os PINs não coincidem.'));
                return;
              }
              final word = wordController.text.trim();
              if (word.isEmpty) {
                setDialogState(() => error = I18n.t('Kurtarma kelimesi gerekli.', 'Recovery word is required.', 'Wiederherstellungswort ist erforderlich.', 'La palabra de recuperación es obligatoria.', 'Le mot de récupération est obligatoire.', 'A palavra de recuperação é obrigatória.'));
                return;
              }
              Navigator.of(dialogContext).pop(pin);
            },
            child: Text(I18n.t('Kaydet', 'Save', 'Speichern', 'Guardar', 'Enregistrer', 'Guardar')),
          ),
        ],
      ),
    ),
  );
  final word = wordController.text.trim();
  pinController.dispose();
  confirmController.dispose();
  wordController.dispose();
  if (result == null) return null;
  return (pin: result, word: word);
}

// ---------- Kilit ekranı ----------

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({required this.state, required this.onUnlocked, super.key});

  final AppState state;
  final VoidCallback onUnlocked;

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _entered = '';
  bool _error = false;

  void _onDigit(String digit) {
    if (_entered.length >= 6) return;
    setState(() {
      _entered += digit;
      _error = false;
    });
    if (_entered.length == 6) _tryUnlock();
  }

  void _onDelete() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  SharedPreferences get _prefs => widget.state.preferences;

  Future<void> _tryUnlock() async {
    if (verifyAppPin(_prefs, _entered)) {
      widget.onUnlocked();
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      setState(() {
        _entered = '';
        _error = true;
      });
    }
  }

  Future<void> _forgotPin() async {
    final wordController = TextEditingController();
    final codeController = TextEditingController();
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(I18n.t('Şifremi Unuttum', 'Forgot PIN', 'PIN vergessen', 'Olvidé el PIN', 'Code PIN oublié', 'Esqueci o PIN')),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(I18n.t('Kurtarma kelimenizi veya 6 haneli kasa/saat eşleştirme kodunuzu girin.', 'Enter your recovery word or 6-digit vault/watch pairing code.', 'Geben Sie Ihr Wiederherstellungswort oder den 6-stelligen Tresor-/Uhr-Kopplungscode ein.', 'Introduce tu palabra de recuperación o el código de emparejamiento de bóveda/reloj de 6 dígitos.', 'Saisissez votre mot de récupération ou le code d’appairage coffre/montre à 6 chiffres.', 'Introduza a sua palavra de recuperação ou o código de emparelhamento de cofre/relógio de 6 dígitos.')),
            const SizedBox(height: 8),
            TextField(
              controller: wordController,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: I18n.t('Kurtarma kelimesi', 'Recovery word', 'Wiederherstellungswort', 'Palabra de recuperación', 'Mot de récupération', 'Palavra de recuperação')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: I18n.t('Eşleştirme kodu (isteğe bağlı)', 'Pairing code (optional)', 'Kopplungscode (optional)', 'Código de emparejamiento (opcional)', 'Code d’appairage (facultatif)', 'Código de emparelhamento (opcional)'), counterText: ''),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop('wipe'),
                child: Text(I18n.t('Kurtarma kelimesini de unuttum', 'I forgot the recovery word too', 'Wiederherstellungswort auch vergessen', 'También olvidé la palabra de recuperación', 'J’ai aussi oublié le mot de récupération', 'Também esqueci a palavra de recuperação'), style: const TextStyle(fontSize: 12)),
              ),
            ),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('recover'),
              child: Text(I18n.t('Kilidi Aç', 'Unlock', 'Entsperren', 'Desbloquear', 'Déverrouiller', 'Desbloquear')),
            ),
          ],
        ),
      ),
    );
    final word = wordController.text.trim();
    final code = codeController.text.trim();
    wordController.dispose();
    codeController.dispose();
    if (!mounted) return;

    if (action == 'wipe') {
      await _confirmDataWipe();
      return;
    }
    if (action != 'recover') return;

    final wordOk = word.isNotEmpty && verifyRecoveryWord(_prefs, word);
    final codeOk = code.isNotEmpty && code == FirestoreSync.instance.pairingCode;
    if (wordOk || codeOk) {
      await clearAppPin(_prefs);
      if (mounted) widget.onUnlocked();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(I18n.t('Bilgi eşleşmedi.', 'Does not match.', 'Stimmt nicht überein.', 'No coincide.', 'Ne correspond pas.', 'Não corresponde.'))));
    }
  }

  /// Seçenek B: kurtarma kelimesi de unutulduğunda iki aşamalı onayla
  /// tüm yerel bütçe verilerini silip kilidi açar.
  Future<void> _confirmDataWipe() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(I18n.t('Verileri Sıfırla ve Kilidi Aç', 'Erase Data & Unlock', 'Daten löschen & entsperren', 'Borrar datos y desbloquear', 'Effacer les données et déverrouiller', 'Apagar dados e desbloquear')),
        content: Text(I18n.t('Tüm yerel bütçe verileriniz silinecek ve kilit kaldırılacak. Bu işlem geri alınamaz.', 'All local budget data will be erased and the lock removed. This cannot be undone.', 'Alle lokalen Budgetdaten werden gelöscht und die Sperre entfernt. Dies kann nicht rückgängig gemacht werden.', 'Se borrarán todos los datos de presupuesto locales y se quitará el bloqueo. No se puede deshacer.', 'Toutes les données budgétaires locales seront effacées et le verrou supprimé. Action irréversible.', 'Todos os dados de orçamento locais serão apagados e o bloqueio removido. Não pode ser anulado.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(I18n.t('Sıfırla ve Aç', 'Erase & Unlock', 'Löschen & entsperren', 'Borrar y desbloquear', 'Effacer et déverrouiller', 'Apagar e desbloquear'))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.state.wipeAll();
    await clearAppPin(_prefs);
    if (mounted) widget.onUnlocked();
  }

  Widget _key(String label, {IconData? icon, VoidCallback? onTap}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: icon != null ? Icon(icon, size: 26) : Text(label, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
        ),
      ),
    );
  }

  Widget _keyRow(List<Widget> children) => Row(children: children);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(children: [
            const Spacer(),
            Icon(Icons.lock_outline, size: 48, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(I18n.t('6 Haneli Şifre Girin', 'Enter 6-digit PIN', '6-stellige PIN eingeben', 'Introduce el PIN de 6 dígitos', 'Saisissez le code PIN à 6 chiffres', 'Introduza o PIN de 6 dígitos'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(6, (index) {
                final filled = index < _entered.length;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _error ? Colors.redAccent : (filled ? theme.colorScheme.primary : Colors.grey.shade400),
                    border: Border.all(color: _error ? Colors.redAccent : theme.colorScheme.primary.withValues(alpha: 0.5)),
                  ),
                );
              }),
            ),
            if (_error)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(I18n.t('Hatalı şifre, tekrar deneyin.', 'Wrong PIN, try again.', 'Falsche PIN, erneut versuchen.', 'PIN incorrecto, inténtalo de nuevo.', 'Code PIN erroné, réessayez.', 'PIN incorreto, tente novamente.'), style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ),
            const Spacer(),
            _keyRow([
              _key('1', onTap: () => _onDigit('1')),
              _key('2', onTap: () => _onDigit('2')),
              _key('3', onTap: () => _onDigit('3')),
            ]),
            _keyRow([
              _key('4', onTap: () => _onDigit('4')),
              _key('5', onTap: () => _onDigit('5')),
              _key('6', onTap: () => _onDigit('6')),
            ]),
            _keyRow([
              _key('7', onTap: () => _onDigit('7')),
              _key('8', onTap: () => _onDigit('8')),
              _key('9', onTap: () => _onDigit('9')),
            ]),
            _keyRow([
              const Spacer(),
              _key('0', onTap: () => _onDigit('0')),
              _key('', icon: Icons.backspace_outlined, onTap: _onDelete),
            ]),
            TextButton(
              onPressed: _forgotPin,
              child: Text(I18n.t('Şifremi Unuttum', 'Forgot PIN', 'PIN vergessen', 'Olvidé el PIN', 'Code PIN oublié', 'Esqueci o PIN')),
            ),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    );
  }
}
