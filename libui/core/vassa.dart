import 'khmer_lunar_data.dart';
import 'statuses.dart';

const vassaCountMode = 'count';
const vassaOrdinationDateMode = 'ordination_date';

final DateTime _lunarBase = DateTime.utc(2019, 1, 1);

int? _lunarMonthPosition(DateTime date) {
  final dayNumber = DateTime.utc(date.year, date.month, date.day)
      .difference(_lunarBase)
      .inDays;
  if (dayNumber < kLunarMonthStarts.first ||
      dayNumber > kLunarMonthStarts.last + 29) {
    return null;
  }

  var low = 0;
  var high = kLunarMonthStarts.length - 1;
  while (low < high) {
    final middle = (low + high + 1) >> 1;
    if (kLunarMonthStarts[middle] <= dayNumber) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  return low;
}

DateTime? _findLunarDay(
  int year, {
  required int monthIndex,
  required int day,
  required bool waning,
}) {
  for (var date = DateTime(year, 1, 1);
      date.year == year;
      date = date.add(const Duration(days: 1))) {
    final position = _lunarMonthPosition(date);
    if (position == null) continue;

    final lunarDayNumber = DateTime.utc(date.year, date.month, date.day)
            .difference(_lunarBase)
            .inDays -
        kLunarMonthStarts[position];
    if (lunarDayNumber < 0 || lunarDayNumber > 29) continue;
    final lunarDay =
        lunarDayNumber < 15 ? lunarDayNumber + 1 : lunarDayNumber - 14;
    if (kLunarMonthIndex[position] == monthIndex &&
        lunarDay == day &&
        (lunarDayNumber >= 15) == waning) {
      return date;
    }
  }
  return null;
}

DateTime? vassaStartDateForYear(int year) {
  final firstWaningDay = _findLunarDay(
    year,
    monthIndex: kLunarMonthNames.indexOf('ទុតិយាសាឍ'),
    day: 1,
    waning: true,
  );
  return firstWaningDay ??
      _findLunarDay(
        year,
        monthIndex: kLunarMonthNames.indexOf('អាសាឍ'),
        day: 1,
        waning: true,
      );
}

DateTime? vassaIncrementDateForYear(int year) => _findLunarDay(
      year,
      monthIndex: kLunarMonthNames.indexOf('អស្សុជ'),
      day: 1,
      waning: true,
    );

bool isManualVassaCountMode(Object? mode) => mode == vassaCountMode;

int? completedVassaCount({
  required Object? ordinationDate,
  required DateTime throughDate,
}) {
  final parsedDate = DateTime.tryParse((ordinationDate ?? '').toString());
  if (parsedDate == null) return null;

  final dateOnly = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
  final throughOnly =
      DateTime(throughDate.year, throughDate.month, throughDate.day);
  final startDate = vassaStartDateForYear(dateOnly.year);
  late final int firstEligibleYear;
  // Before the lunar table, dates inside June-July cannot be classified safely.
  if (startDate != null) {
    firstEligibleYear =
        dateOnly.isAfter(startDate) ? dateOnly.year + 1 : dateOnly.year;
  } else if (dateOnly.year < kLunarFirstYear && dateOnly.month <= 5) {
    firstEligibleYear = dateOnly.year;
  } else if (dateOnly.year < kLunarFirstYear && dateOnly.month >= 8) {
    firstEligibleYear = dateOnly.year + 1;
  } else {
    return null;
  }

  var count = 0;
  for (var year = firstEligibleYear; year <= throughOnly.year; year++) {
    final incrementDate = vassaIncrementDateForYear(year);
    if (incrementDate == null) {
      if (year < kLunarFirstYear && year < throughOnly.year) {
        count++;
        continue;
      }
      return null;
    }
    if (!throughOnly.isBefore(incrementDate)) count++;
  }
  return count;
}

DateTime? ordinationDateForVassaCount({
  required int vassaCount,
  required DateTime throughDate,
  DateTime? existingDate,
}) {
  if (vassaCount < 0) return null;

  final today = DateTime(throughDate.year, throughDate.month, throughDate.day);
  final currentStartDate = vassaStartDateForYear(today.year);
  final currentIncrementDate = vassaIncrementDateForYear(today.year);
  if (currentStartDate == null || currentIncrementDate == null) return null;

  final lastIncrementYear =
      today.isBefore(currentIncrementDate) ? today.year - 1 : today.year;
  final firstEligibleYear = lastIncrementYear - vassaCount + 1;
  final sourceDate = existingDate ?? currentIncrementDate;

  for (final year in [firstEligibleYear, firstEligibleYear - 1]) {
    if (year < 1800) continue;
    final DateTime candidate;
    final int candidateFirstEligibleYear;
    if (existingDate == null) {
      candidate = vassaIncrementDateForYear(year) ??
          _dateWithMonthDayInYear(sourceDate, year);
      candidateFirstEligibleYear = year + 1;
    } else {
      final startDate = vassaStartDateForYear(year) ?? currentStartDate;
      final isOnOrBeforeStart = sourceDate.month < startDate.month ||
          (sourceDate.month == startDate.month &&
              sourceDate.day <= startDate.day);
      candidateFirstEligibleYear = year + (isOnOrBeforeStart ? 0 : 1);
      candidate = _dateWithMonthDayInYear(sourceDate, year);
    }
    if (candidateFirstEligibleYear != firstEligibleYear) continue;

    final calculatedCount = completedVassaCount(
      ordinationDate: candidate,
      throughDate: today,
    );
    if (calculatedCount == vassaCount || calculatedCount == null) {
      return candidate;
    }
  }
  return null;
}

DateTime _dateWithMonthDayInYear(DateTime date, int year) {
  final daysInMonth = DateTime(year, date.month + 1, 0).day;
  return DateTime(
    year,
    date.month,
    date.day > daysInMonth ? daysInMonth : date.day,
  );
}

bool shouldIncrementVassa({
  required Object? status,
  required Object? ordinationDate,
  required DateTime vassaStartDate,
}) {
  if (isVassaExcludedStatus(status)) return false;

  final parsedDate = DateTime.tryParse((ordinationDate ?? '').toString());
  if (parsedDate == null) return true;
  final dateOnly = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
  final startOnly =
      DateTime(vassaStartDate.year, vassaStartDate.month, vassaStartDate.day);
  return !dateOnly.isAfter(startOnly);
}

bool shouldIncrementVassaForRecord({
  required Object? status,
  required Object? vassaMode,
  required Object? ordinationDate,
  required DateTime vassaStartDate,
}) =>
    shouldIncrementVassa(
      status: status,
      ordinationDate: isManualVassaCountMode(vassaMode) ? null : ordinationDate,
      vassaStartDate: vassaStartDate,
    );

bool isVassaExcludedStatus(Object? status) {
  return isFormerMonkStatus(status);
}
