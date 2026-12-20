/// Базові типи й домішка, спільні для сутностей складу.
library;

/// Довжина дати у форматі `РРРР-ММ-ДД`.
const isoDateLength = 10;

/// Сутність, яка вміє повідомити власний ідентифікатор.
abstract interface class Identifiable {
  /// Унікальний ідентифікатор сутності.
  String get id;
}

/// Сутність, прив’язана до моменту часу.
abstract class Dated {
  /// Створює сутність з датою.
  const Dated();

  /// Дата події, до якої прив’язана сутність (UTC, без часу).
  DateTime get date;
}

/// Домішка «вік»: обчислює, скільки днів минуло з дати сутності.
///
/// Обмеження `on Dated` дозволяє домішці читати [Dated.date] і водночас
/// не дає підмішати її до класів, які не мають дати.
mixin Aging on Dated {
  /// Скільки днів минуло від [date] до [today].
  int ageInDays({required DateTime today}) => today.difference(date).inDays;

  /// Чи минуло від [date] до [today] більше за [maxAge].
  bool isStale({
    required DateTime today,
    Duration maxAge = const Duration(days: 90),
  }) => today.difference(date) > maxAge;
}

/// Службова примітка зі складу. Має дату, але вік їй не потрібен.
class AuditNote extends Dated {
  /// Створює примітку [text] від дати [date].
  const AuditNote(this.text, this.date);

  /// Текст примітки.
  final String text;

  @override
  final DateTime date;
}
