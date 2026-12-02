/// Display-only date helpers. No business rules (AC-42): nothing here decides highlighting.
abstract final class DateDisplay {
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// 2021-11-30 → "30 Nov 2021".
  static String long(DateTime date) => '${date.day} ${_months[date.month - 1]} ${date.year}';

  /// The API's YYYY-MM-DD.
  static String iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// Parses YYYY-MM-DD as a date-only UTC value, so no timezone can shift the day.
  static DateTime parseIsoDate(String value) {
    final parts = value.split('-').map(int.parse).toList();
    return DateTime.utc(parts[0], parts[1], parts[2]);
  }

  /// The device's local date, only to bound the date picker. The API re-validates against the
  /// Asia/Kolkata business date and decides everything else (BR-10, AC-42).
  static DateTime deviceToday() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// The date picker's starting date: the chosen date, unless it lies after the device's today.
  static DateTime pickerInitialDate(DateTime? chosen) {
    final today = deviceToday();
    return chosen != null && !chosen.isAfter(today) ? chosen : today;
  }
}
