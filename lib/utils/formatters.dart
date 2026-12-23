import 'package:intl/intl.dart';

final _brlFormat = NumberFormat.currency(
  locale: 'pt_BR',
  symbol: 'R\$',
  decimalDigits: 2,
);

final _dateFormat = DateFormat('dd/MM/yyyy', 'pt_BR');
final _timeFormat = DateFormat('HH:mm', 'pt_BR');
final _isoDateFormat = DateFormat('yyyy-MM-dd');

String formatBrl(num value) => _brlFormat.format(value);

String formatDateBr(DateTime date) => _dateFormat.format(date);

String formatTimeBr(DateTime dateTime) => _timeFormat.format(dateTime.toLocal());

String formatIsoDate(DateTime date) => _isoDateFormat.format(date);

/// Data atual no fuso de Brasilia (UTC-3, sem horario de verao desde 2019).
/// Garante consistencia com `(now() AT TIME ZONE 'America/Sao_Paulo')::date`.
DateTime hojeBrasil() {
  final br = DateTime.now().toUtc().subtract(const Duration(hours: 3));
  return DateTime(br.year, br.month, br.day);
}

String formatNumeroPedido(int numero) => '#${numero.toString().padLeft(3, '0')}';

String formatElapsed(DateTime createdAt, DateTime now) {
  final diff = now.toUtc().difference(createdAt.toUtc());
  if (diff.isNegative || diff.inMinutes < 1) {
    return 'agora';
  }
  if (diff.inMinutes < 60) {
    return 'há ${diff.inMinutes} min';
  }
  final hours = diff.inHours;
  final mins = diff.inMinutes % 60;
  return 'há ${hours}h${mins.toString().padLeft(2, '0')}';
}

int elapsedMinutes(DateTime createdAt, DateTime now) {
  final diff = now.toUtc().difference(createdAt.toUtc());
  return diff.isNegative ? 0 : diff.inMinutes;
}

