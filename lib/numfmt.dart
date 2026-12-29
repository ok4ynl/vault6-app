import 'package:flutter/services.dart';

/// Binlik ayracı '.' ve ondalık ayracı ',' olan Türkçe sayı biçimi.
/// Örn: 30000 -> "30.000", 30000.5 -> "30.000,50".

String _groupThousands(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Sayısal değeri görüntüleme metnine çevirir (ondalık ayracı virgül).
String formatAmount(num value, [int decimals = 2]) {
  final negative = value < 0;
  final fixed = value.abs().toDouble().toStringAsFixed(decimals);
  final dot = fixed.indexOf('.');
  final intPart = dot < 0 ? fixed : fixed.substring(0, dot);
  final fracPart = dot < 0 ? '' : fixed.substring(dot + 1);
  return '${negative ? '-' : ''}${_groupThousands(intPart)}${decimals > 0 ? ',$fracPart' : ''}';
}

/// Biçimlendirilmiş metni sayısal değere çevirir.
/// "30.000,50" -> 30000.5, "30.000" -> 30000, "12,5" -> 12.5.
double? parseAmount(String text) {
  var normalized = text.trim().replaceAll('.', '').replaceAll(',', '.');
  if (normalized.startsWith('.')) normalized = '0$normalized';
  if (normalized == '-' || normalized.isEmpty) return null;
  return double.tryParse(normalized);
}

/// Yazarken otomatik binlik noktası ve virgül ondalık ekleyen giriş biçimlendirici.
/// Nokta yalnızca otomatik binlik ayracı olarak eklenir; ondalık için virgül kullanılır.
class AmountInputFormatter extends TextInputFormatter {
  const AmountInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text;
    if (text.isEmpty) return newValue;

    var negative = false;
    if (text.startsWith('-')) {
      negative = true;
      text = text.substring(1);
    }

    final hadComma = text.contains(',');
    final parts = text.split(',');
    var intDigits = parts[0].replaceAll(RegExp(r'[^0-9]'), '');
    var fracDigits = parts.length > 1 ? parts.sublist(1).join('').replaceAll(RegExp(r'[^0-9]'), '') : '';
    if (fracDigits.length > 2) fracDigits = fracDigits.substring(0, 2);
    intDigits = intDigits.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    if (intDigits.isEmpty && fracDigits.isEmpty) {
      return TextEditingValue(text: hadComma ? '0,' : '', selection: TextSelection.collapsed(offset: hadComma ? 2 : 0));
    }

    final intDisplay = intDigits.isEmpty ? '0' : _groupThousands(intDigits);
    final display = '${negative ? '-' : ''}$intDisplay${hadComma ? ',$fracDigits' : ''}';
    return TextEditingValue(text: display, selection: TextSelection.collapsed(offset: display.length));
  }
}
