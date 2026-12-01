/// Environment configuration.
///
/// Run with:
///   flutter run --dart-define=API_BASE_URL=mock
///   flutter run --dart-define=API_BASE_URL=https://api.example.com
class EnvConfig {
  const EnvConfig({required this.apiBaseUrl, required this.useMock});

  factory EnvConfig.fromEnvironment() {
    const value = String.fromEnvironment('API_BASE_URL', defaultValue: 'mock');
    final isMock = value.isEmpty || value == 'mock';
    return EnvConfig(
      apiBaseUrl: isMock ? 'http://mock.local' : value,
      useMock: isMock,
    );
  }

  final String apiBaseUrl;
  final bool useMock;

  String get wsUrl {
    if (useMock) return 'ws://mock.local/ws/bookings';
    final wsScheme = apiBaseUrl.replaceFirst('http', 'ws');
    return '$wsScheme/ws/bookings';
  }
}
