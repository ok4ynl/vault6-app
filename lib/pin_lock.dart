import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'sync_service.dart';

// ---------- PIN yardımcıları ----------

String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

bool hasAppPin(SharedPreferences prefs) => prefs.containsKey('pin_hash');

Future<void> saveAppPin(SharedPreferences prefs, String pin) => prefs.setString('pin_hash', _hashPin(pin));

Future<void> clearAppPin(SharedPreferences prefs) => prefs.remove('pin_hash');

bool verifyAppPin(SharedPreferences prefs, String pin) => prefs.getString('pin_hash') == _hashPin(pin);

// ---------- PIN belirleme / değiştirme / kapatma ----------

/// AppBar'daki kilit ikonundan çağrılır.
Future<void> showAppPinDialog(BuildContext context, SharedPreferences prefs) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!hasAppPin(prefs)) {
    final pin = await _pinSetupDialog(context);
    if (pin == null) return;
    await saveAppPin(prefs, pin);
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
    final pin = await _pinSetupDialog(context);
    if (pin == null) return;
    await saveAppPin(prefs, pin);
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

/// İki alanlı (yeni şifre + tekrar) PIN belirleme penceresi.
/// Başarılıysa girilen PIN'i, vazgeçilirse null döndürür.
Future<String?> _pinSetupDialog(BuildContext context) async {
  final pinController = TextEditingController();
  final confirmController = TextEditingController();
  String? error;
  var obscureText = true;
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(I18n.t('6 haneli şifre belirle', 'Set 6-digit PIN', '6-stelligen PIN festlegen', 'Establecer PIN de 6 dígitos', 'Définir un code PIN à 6 chiffres', 'Definir PIN de 6 dígitos')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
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
          if (error != null)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(error!, style: const TextStyle(color: Colors.red, fontSize: 11))),
        ]),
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
              Navigator.of(dialogContext).pop(pin);
            },
            child: Text(I18n.t('Kaydet', 'Save', 'Speichern', 'Guardar', 'Enregistrer', 'Guardar')),
          ),
        ],
      ),
    ),
  );
  pinController.dispose();
  confirmController.dispose();
  return result;
}

// ---------- Kilit ekranı ----------

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({required this.prefs, required this.onUnlocked, super.key});

  final SharedPreferences prefs;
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

  Future<void> _tryUnlock() async {
    if (verifyAppPin(widget.prefs, _entered)) {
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
    final codeController = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(I18n.t('Şifremi Unuttum', 'Forgot PIN', 'PIN vergessen', 'Olvidé el PIN', 'Code PIN oublié', 'Esqueci o PIN')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(I18n.t('Şifreyi sıfırlamak için 6 haneli kasa/saat eşleştirme kodunuzu girin.', 'Enter your 6-digit vault/watch pairing code to reset the PIN.', 'Geben Sie Ihren 6-stelligen Tresor-/Uhr-Kopplungscode ein, um die PIN zurückzusetzen.', 'Introduce tu código de emparejamiento de bóveda/reloj de 6 dígitos para restablecer el PIN.', 'Saisissez votre code d’appairage coffre/montre à 6 chiffres pour réinitialiser le code PIN.', 'Introduza o seu código de emparelhamento de cofre/relógio de 6 dígitos para repor o PIN.')),
          const SizedBox(height: 8),
          TextField(
            controller: codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: I18n.t('Eşleştirme kodu', 'Pairing code', 'Kopplungscode', 'Código de emparejamiento', "Code d'appairage", 'Código de emparelhamento'), counterText: ''),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(I18n.t('Vazgeç', 'Cancel', 'Abbrechen', 'Cancelar', 'Annuler', 'Cancelar'))),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(codeController.text.trim()),
            child: Text(I18n.t('Sıfırla', 'Reset', 'Zurücksetzen', 'Restablecer', 'Réinitialiser', 'Repor')),
          ),
        ],
      ),
    );
    codeController.dispose();
    if (result == null || result.isEmpty || !mounted) return;
    if (result == FirestoreSync.instance.pairingCode) {
      await clearAppPin(widget.prefs);
      if (mounted) widget.onUnlocked();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(I18n.t('Kod eşleşmedi.', 'Code does not match.', 'Code stimmt nicht überein.', 'El código no coincide.', 'Le code ne correspond pas.', 'O código não corresponde.'))));
    }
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
