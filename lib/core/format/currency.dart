import 'package:intl/intl.dart';

/// Shared formatter for Nepali Rupee (`NPR`) service prices.
abstract final class AppCurrency {
  static final NumberFormat _whole = NumberFormat('#,##0');

  static String formatNpr(num amount) => 'Rs. ${_whole.format(amount.round())}';
}
