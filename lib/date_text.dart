import 'package:hijri/hijri_calendar.dart';

const _hijriMonths = [
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

const _gregorianMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

// DateTime.weekday: Monday = 1 ... Sunday = 7.
const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

String toArabicDigits(Object value) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return value
      .toString()
      .split('')
      .map((c) {
        final d = int.tryParse(c);
        return d == null ? c : digits[d];
      })
      .join();
}

/// Two lines: weekday + Hijri date, then the Gregorian date.
String buildDateText(DateTime date) {
  final h = HijriCalendar.fromDate(date);
  final hijri = '${_weekdays[date.weekday - 1]} ${toArabicDigits(h.hDay)} '
      '${_hijriMonths[h.hMonth - 1]} ${toArabicDigits(h.hYear)}';
  final greg = '${toArabicDigits(date.day)} ${_gregorianMonths[date.month - 1]} '
      '${toArabicDigits(date.year)}';
  return '$hijri\n$greg';
}
