import 'numfmt.dart';

/// Merkezi dil (tr/en/de/es/fr/pt) ve para birimi yönetimi.
/// `I18n.lang` ve `I18n.currency` build sırasında okunur; dil/para birimi
/// değişince ilgili ekran setState ile yeniden çizilir.
class I18n {
  I18n._();

  /// Desteklenen diller: tr, en, de, es, fr, pt.
  static const List<String> supported = ['tr', 'en', 'de', 'es', 'fr', 'pt'];

  /// Menüde gösterilen dil adları.
  static const Map<String, String> languageNames = {
    'tr': 'Türkçe',
    'en': 'English',
    'de': 'Deutsch',
    'es': 'Español',
    'fr': 'Français',
    'pt': 'Português',
  };

  /// Aktif dil kodu. Liste dışı bir dil algılanırsa 'en' kullanılır.
  static String lang = 'en';

  /// Para birimi sembolü: '₺', '\$', '€' veya '£'.
  static String currency = '₺';

  /// Gizlilik modu: true iken tüm para tutarları '****' olarak maskelenir.
  static bool privacy = false;

  static bool get isTr => lang == 'tr';

  /// Sırasıyla tr, en, de, es, fr, pt metinlerini seçer.
  /// Eksik çeviriler İngilizceye düşer.
  static String t(String tr, String en, [String? de, String? es, String? fr, String? pt]) {
    switch (lang) {
      case 'tr':
        return tr;
      case 'de':
        return de ?? en;
      case 'es':
        return es ?? en;
      case 'fr':
        return fr ?? en;
      case 'pt':
        return pt ?? en;
      default:
        return en;
    }
  }

  /// Kanonik (Türkçe) kategori adını görüntülenecek dile çevirir.
  /// İçeride saklanan adlar her zaman kanonik TR adıdır; çeviri sadece görünüm içindir.
  static const Map<String, Map<String, String>> _categoryNames = {
    'en': {
      'Özgürlük': 'Freedom',
      'Keyif': 'Fun',
      'Zorunlu': 'Necessities',
      'Gelişim': 'Growth',
      'Hediye': 'Giving',
      'Acil Durum': 'Emergency',
    },
    'de': {
      'Özgürlük': 'Freiheit',
      'Keyif': 'Spaß',
      'Zorunlu': 'Notwendiges',
      'Gelişim': 'Wachstum',
      'Hediye': 'Geschenke',
      'Acil Durum': 'Notfall',
    },
    'es': {
      'Özgürlük': 'Libertad',
      'Keyif': 'Diversión',
      'Zorunlu': 'Necesidades',
      'Gelişim': 'Crecimiento',
      'Hediye': 'Regalos',
      'Acil Durum': 'Emergencia',
    },
    'fr': {
      'Özgürlük': 'Liberté',
      'Keyif': 'Plaisir',
      'Zorunlu': 'Nécessités',
      'Gelişim': 'Croissance',
      'Hediye': 'Cadeaux',
      'Acil Durum': 'Urgence',
    },
    'pt': {
      'Özgürlük': 'Liberdade',
      'Keyif': 'Diversão',
      'Zorunlu': 'Necessidades',
      'Gelişim': 'Crescimento',
      'Hediye': 'Presentes',
      'Acil Durum': 'Emergência',
    },
  };

  static String cat(String name) {
    if (lang == 'tr') return name;
    return _categoryNames[lang]?[name] ?? name;
  }

  /// Para birimi sembolüyle biçimlenmiş tutar (binlik '.' / ondalık ',').
  static String money(num value, [int decimals = 2]) => '$currency${formatAmount(value, decimals)}';

  /// Gizlilik modu aktifse '****', değilse para birimli tutar döndürür.
  static String amt(double value, [int decimals = 2]) => privacy ? '****' : money(value, decimals);
}
