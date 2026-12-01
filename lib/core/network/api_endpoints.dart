class ApiEndpoints {
  static const register = '/auth/register';
  static const login = '/auth/login';
  static const services = '/services';
  static const devices = '/devices';
  static const bookings = '/bookings';
  static const myBookings = '/bookings/me';

  static String service(String id) => '/services/$id';
  static String slots(String serviceId) => '/services/$serviceId/slots';
  static String booking(String id) => '/bookings/$id';
  static String cancelBooking(String id) => '/bookings/$id/cancel';
}
