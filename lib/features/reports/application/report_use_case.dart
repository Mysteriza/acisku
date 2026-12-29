import '../data/report_repository.dart';
import '../domain/period.dart';
import '../domain/report.dart';

/// Application use-case for report computation.
///
/// Keeps period-to-range resolution and repository orchestration out of the
/// Reports widget so the page only renders state and handles user input.
class ReportUseCase {
  ReportUseCase(this._repository);

  final ReportRepository _repository;

  Future<Report> compute({
    required PeriodReport period,
    FilterReport filter = const FilterReport(),
    RangePeriod? special,
    DateTime? now,
  }) {
    return _repository.compute(
      range: computeRange(period, special: special, now: now),
      filter: filter,
      now: now,
    );
  }
}
