import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/date_text.dart';

void main() {
  test('Hijri and Gregorian text for 28 Nov 2026', () {
    expect(buildDateText(DateTime(2026, 11, 28)),
        'السبت ١٨ جمادى الآخرة ١٤٤٨\n٢٨ نوفمبر ٢٠٢٦');
  });
  test('Arabic digits', () {
    expect(toArabicDigits(2026), '٢٠٢٦');
  });
}
