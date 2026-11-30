/// Solar Hijri (Shamsi / Jalali) calendar conversion.
/// Port of the standard jalaali algorithm (valid for years -61 .. 3177).

const shamsiMonths = [
  'Farvardin', 'Ordibehesht', 'Khordad', 'Tir', 'Mordad', 'Shahrivar',
  'Mehr', 'Aban', 'Azar', 'Dey', 'Bahman', 'Esfand',
];

// Afghan (Dari) month names - swap with the list above if you prefer them.
const shamsiMonthsAfghan = [
  'Hamal', 'Sawr', 'Jawza', 'Saratan', 'Asad', 'Sunbula',
  'Mizan', 'Aqrab', 'Qaws', 'Jadi', 'Dalw', 'Hut',
];

class ShamsiDate {
  final int year, month, day;
  const ShamsiDate(this.year, this.month, this.day);

  factory ShamsiDate.fromDateTime(DateTime d) =>
      _toJalali(d.year, d.month, d.day);

  factory ShamsiDate.now() => ShamsiDate.fromDateTime(DateTime.now());

  String get monthName => shamsiMonths[month - 1];

  /// e.g. "8 Azar 1405"
  String format() => '$day $monthName $year';

  /// e.g. "1405/09/08"
  String formatNumeric() =>
      '$year/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')}';

  /// e.g. "Azar 1405"
  String formatMonth() => '$monthName $year';

  static bool isLeapYear(int y) => _jalCal(y).leap == 0;

  static int daysInMonth(int y, int m) =>
      m <= 6 ? 31 : (m <= 11 ? 30 : (isLeapYear(y) ? 30 : 29));
}

// ---- helpers (JS-style truncating division / modulo) ----
int _div(int a, int b) => a ~/ b;
int _mod(int a, int b) => a - (a ~/ b) * b;

const _breaks = [
  -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210,
  1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178,
];

({int leap, int gy, int march}) _jalCal(int jy) {
  final gy = jy + 621;
  var leapJ = -14;
  var jp = _breaks[0];
  var jump = 0;
  for (var i = 1; i < _breaks.length; i++) {
    final jm = _breaks[i];
    jump = jm - jp;
    if (jy < jm) break;
    leapJ += _div(jump, 33) * 8 + _div(_mod(jump, 33), 4);
    jp = jm;
  }
  var n = jy - jp;
  leapJ += _div(n, 33) * 8 + _div(_mod(n, 33) + 3, 4);
  if (_mod(jump, 33) == 4 && jump - n == 4) leapJ += 1;
  final leapG = _div(gy, 4) - _div((_div(gy, 100) + 1) * 3, 4) - 150;
  final march = 20 + leapJ - leapG;
  if (jump - n < 6) n = n - jump + _div(jump + 4, 33) * 33;
  var leap = _mod(_mod(n + 1, 33) - 1, 4);
  if (leap == -1) leap = 4;
  return (leap: leap, gy: gy, march: march);
}

int _g2d(int gy, int gm, int gd) {
  var d = _div((gy + _div(gm - 8, 6) + 100100) * 1461, 4) +
      _div(153 * _mod(gm + 9, 12) + 2, 5) +
      gd -
      34840408;
  d = d - _div(_div(gy + 100100 + _div(gm - 8, 6), 100) * 3, 4) + 752;
  return d;
}

int _d2gYear(int jdn) {
  var j = 4 * jdn + 139361631;
  j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
  final i = _div(_mod(j, 1461), 4) * 5 + 308;
  final gm = _mod(_div(i, 153), 12) + 1;
  return _div(j, 1461) - 100100 + _div(8 - gm, 6);
}

ShamsiDate _toJalali(int gy, int gm, int gd) {
  final jdn = _g2d(gy, gm, gd);
  final gy2 = _d2gYear(jdn);
  var jy = gy2 - 621;
  final r = _jalCal(jy);
  final jdn1f = _g2d(gy2, 3, r.march);
  var k = jdn - jdn1f;
  if (k >= 0) {
    if (k <= 185) {
      return ShamsiDate(jy, 1 + _div(k, 31), _mod(k, 31) + 1);
    }
    k -= 186;
  } else {
    jy -= 1;
    k += 179;
    if (r.leap == 1) k += 1;
  }
  return ShamsiDate(jy, 7 + _div(k, 30), _mod(k, 30) + 1);
}
