import 'package:material_ui/material_ui.dart';

import 'i18n.dart';
import 'sync_service.dart';

/// Firestore bağlantı durumunu gösteren küçük rozet (telefon ve saat ortak).
/// Hata durumunda gerçek Firestore hata mesajı rozetin altında küçük yazıyla
/// gösterilir; rozete dokunulduğunda tam mesajı içeren pencere açılır.
class CloudBadge extends StatelessWidget {
  const CloudBadge({super.key});

  void _showDetails(BuildContext context, CloudStatus status, String label, String? error) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(label),
        content: SelectableText(
          status == CloudStatus.error
              ? (error ?? I18n.t('Bilinmeyen hata', 'Unknown error', 'Unbekannter Fehler', 'Error desconocido', 'Erreur inconnue', 'Erro desconhecido'))
              : I18n.t(
                  'Bulut senkronizasyonu şu anda ${status == CloudStatus.connected ? 'bağlı' : 'bağlanıyor'}.',
                  'Cloud sync is currently ${status == CloudStatus.connected ? 'connected' : 'connecting'}.',
                  'Cloud-Sync ist derzeit ${status == CloudStatus.connected ? 'verbunden' : 'verbindet'}.',
                  'La sincronización en la nube está actualmente ${status == CloudStatus.connected ? 'conectada' : 'conectando'}.',
                  'La synchro cloud est actuellement ${status == CloudStatus.connected ? 'connectée' : 'en cours de connexion'}.',
                  'A sincronização na nuvem está atualmente ${status == CloudStatus.connected ? 'ligada' : 'a ligar'}.',
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(I18n.t('Tamam', 'OK', 'OK', 'Aceptar', 'OK', 'OK'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CloudStatusUpdate>(
      stream: FirestoreSync.instance.status,
      initialData: FirestoreSync.instance.statusValue,
      builder: (context, snapshot) {
        final update = snapshot.data ?? FirestoreSync.instance.statusValue;
        final status = update.status;
        final error = update.error;
        final (label, color, icon) = switch (status) {
          CloudStatus.connected => (I18n.t('Bulut Bağlı', 'Cloud Connected', 'Cloud verbunden', 'Nube conectada', 'Cloud connecté', 'Nuvem ligada'), Colors.green, Icons.cloud_done),
          CloudStatus.error => (I18n.t('Hata', 'Error', 'Fehler', 'Error', 'Erreur', 'Erro'), Colors.red, Icons.cloud_off),
          CloudStatus.connecting => (I18n.t('Bağlanıyor', 'Connecting', 'Verbinde', 'Conectando', 'Connexion', 'A ligar'), Colors.orange, Icons.cloud_outlined),
        };
        return Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onTap: () => _showDetails(context, status, label, error),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 10, color: color),
                const SizedBox(width: 3),
                Text(label, style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
          if (status == CloudStatus.error && error != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  error,
                  style: const TextStyle(fontSize: 8, color: Colors.redAccent),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ]);
      },
    );
  }
}
