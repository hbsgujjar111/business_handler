/// A user-picked range of days (both ends inclusive).
typedef CustomRange = ({DateTime start, DateTime end});

/// Period used for the Sales / Toy cost / Expenses / Profit cards.
/// Balances (wallet, owed) are never filtered by period.
enum StatsPeriod {
  thisMonth,
  lastMonth,
  allTime,
  custom;

  String get label {
    switch (this) {
      case StatsPeriod.thisMonth:
        return 'This month';
      case StatsPeriod.lastMonth:
        return 'Last month';
      case StatsPeriod.allTime:
        return 'All time';
      case StatsPeriod.custom:
        return 'Custom';
    }
  }

  /// [from] is inclusive and [to] is exclusive, in the device's local time.
  /// Both are null for [allTime]. [now] is a parameter so this can be tested.
  ({DateTime? from, DateTime? to}) range(DateTime now, {CustomRange? custom}) {
    switch (this) {
      case StatsPeriod.thisMonth:
        return (from: DateTime(now.year, now.month, 1), to: DateTime(now.year, now.month + 1, 1));
      case StatsPeriod.lastMonth:
        return (from: DateTime(now.year, now.month - 1, 1), to: DateTime(now.year, now.month, 1));
      case StatsPeriod.allTime:
        return (from: null, to: null);
      case StatsPeriod.custom:
        if (custom == null) return (from: null, to: null);
        // Both days are included: [start 00:00, end + 1 day 00:00).
        return (
          from: DateTime(custom.start.year, custom.start.month, custom.start.day),
          to: DateTime(custom.end.year, custom.end.month, custom.end.day + 1),
        );
    }
  }
}
