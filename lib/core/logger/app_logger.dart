import 'dart:collection';

/// Tiny logging wrapper.
///
/// Never log tokens, passwords or personal data. Redaction is applied to every
/// message before it is printed or stored in the in-memory ring buffer.
class AppLogger {
  AppLogger._();

  static final AppLogger instance = AppLogger._();

  final Queue<String> _recent = Queue<String>();
  static const _redacted = '[REDACTED]';

  void debug(String message, {String tag = 'app'}) =>
      _log('DEBUG', tag, message);

  void info(String message, {String tag = 'app'}) => _log('INFO', tag, message);

  void warning(String message, {String tag = 'app'}) =>
      _log('WARN', tag, message);

  void error(String message, {String tag = 'app', Object? error}) =>
      _log('ERROR', tag, error == null ? message : '$message | $error');

  void _log(String level, String tag, String message) {
    final safe = _redact(message);
    final line = '${DateTime.now().toIso8601String()} $level [$tag] $safe';
    _recent.addLast(line);
    if (_recent.length > 100) {
      _recent.removeFirst();
    }
    // ignore: avoid_print
    print(line);
  }

  String _redact(String input) {
    var output = input.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9._-]+'),
      'Bearer $_redacted',
    );
    output = output.replaceAll(
      RegExp(
        r'(token|password|email)\s*[:=]\s*[^,\s]+',
        caseSensitive: false,
      ),
      r'$1=' + _redacted,
    );
    return output;
  }

  List<String> get recent => List<String>.unmodifiable(_recent);

  void clear() => _recent.clear();
}
