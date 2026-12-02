String _dateKey(DateTime value) => '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

DateTime _at(int dayOffset, int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + dayOffset, hour);
}

List<Map<String, dynamic>> buildMockServices() {
  return [
    _service(
      's1',
      'Deep cleaning',
      'Cleaning',
      2500,
      120,
      'Kathmandu Clean Co.',
      'Durbar Marg, Kathmandu',
      27.7125,
      85.3258,
      4.8,
    ),
    _service(
      's2',
      'AC repair',
      'Repair',
      3200,
      90,
      'PatanCool Technical',
      'Jhamsikhel, Lalitpur',
      27.6805,
      85.3090,
      4.6,
    ),
    _service(
      's3',
      'Hair styling',
      'Beauty',
      900,
      60,
      'Thamel Style Studio',
      'Thamel, Kathmandu',
      27.7154,
      85.3123,
      4.9,
    ),
    _service(
      's4',
      'Laptop setup',
      'Tech',
      1800,
      75,
      'Putalisadak IT Hub',
      'Putalisadak, Kathmandu',
      27.7031,
      85.3228,
      4.5,
    ),
    _service(
      's5',
      'Grocery delivery',
      'Delivery',
      350,
      45,
      'Boudha Express Mart',
      'Boudha, Kathmandu',
      27.7215,
      85.3620,
      4.4,
    ),
    _service(
      's6',
      'Math tutoring',
      'Tutoring',
      1200,
      60,
      'Kumaripati Mentors',
      'Kumaripati, Lalitpur',
      27.6683,
      85.3206,
      4.7,
    ),
  ];
}

Map<String, dynamic> _service(
  String id,
  String name,
  String category,
  double price,
  int minutes,
  String providerName,
  String area,
  double lat,
  double lng,
  double rating,
) {
  return {
    'id': id,
    'name': name,
    'description':
        '$name across Kathmandu Valley ($area) by a verified ServeEasy partner.',
    'category': category,
    'price': price,
    'duration_minutes': minutes,
    'active': true,
    'provider_name': providerName,
    'provider_location': {'lat': lat, 'lng': lng},
    'rating': rating,
  };
}

List<Map<String, dynamic>> buildMockSlots() {
  const hours = [9, 10, 11, 14, 17, 19];
  final slots = <Map<String, dynamic>>[];
  for (var service = 1; service <= 6; service++) {
    for (var day = 0; day < 3; day++) {
      for (final hour in hours) {
        final start = _at(day, hour);
        slots.add({
          'id': 'slot-$service-$day-$hour',
          'service_id': 's$service',
          'date': _dateKey(start),
          'start_time': start.toIso8601String(),
          'available': !(service == 1 && day == 0 && hour == 9),
        });
      }
    }
  }
  slots.add({
    'id': 'taken',
    'service_id': 's1',
    'date': _dateKey(_at(0, 12)),
    'start_time': _at(0, 12).toIso8601String(),
    'available': false,
  });
  return slots;
}

List<Map<String, dynamic>> buildMockBookings({String customerName = 'You'}) {
  return [
    _booking(
      'b1',
      's1',
      'Deep cleaning',
      customerName,
      'PENDING',
      1,
      10,
      'Lazimpat, Ward 2, Kathmandu',
    ),
    _booking(
      'b2',
      's2',
      'AC repair',
      customerName,
      'CONFIRMED',
      2,
      11,
      'Jhamsikhel, Ward 3, Lalitpur',
    ),
    _booking(
      'b3',
      's4',
      'Laptop setup',
      customerName,
      'IN_PROGRESS',
      0,
      14,
      'New Baneshwor, Ward 10, Kathmandu',
    ),
    _booking(
      'b4',
      's3',
      'Hair styling',
      customerName,
      'COMPLETED',
      -1,
      14,
      'Thamel, Ward 26, Kathmandu',
    ),
    _booking(
      'b5',
      's5',
      'Grocery delivery',
      customerName,
      'CANCELLED',
      -2,
      16,
      'Boudha, Ward 6, Kathmandu',
    ),
  ];
}

Map<String, dynamic> _booking(
  String id,
  String serviceId,
  String serviceName,
  String customerName,
  String status,
  int dayOffset,
  int hour,
  String address,
) {
  final start = _at(dayOffset, hour);
  final created = start.subtract(const Duration(days: 2));
  final timeline = <Map<String, dynamic>>[
    {
      'status': 'PENDING',
      'changed_at': created.toIso8601String(),
      'note': 'Created'
    },
  ];

  if (status != 'PENDING') {
    timeline.add({
      'status': 'CONFIRMED',
      'changed_at': created.add(const Duration(hours: 1)).toIso8601String(),
    });
  }
  if (status == 'IN_PROGRESS' || status == 'COMPLETED') {
    timeline
        .add({'status': 'IN_PROGRESS', 'changed_at': start.toIso8601String()});
  }
  if (status == 'COMPLETED') {
    timeline.add({
      'status': 'COMPLETED',
      'changed_at': start.add(const Duration(hours: 2)).toIso8601String(),
    });
  }
  if (status == 'CANCELLED') {
    timeline.add({
      'status': 'CANCELLED',
      'changed_at': created.add(const Duration(hours: 3)).toIso8601String(),
    });
  }

  return {
    'id': id,
    'service_id': serviceId,
    'service_name': serviceName,
    'customer_name': customerName,
    'date': start.toIso8601String(),
    'slot': {
      'id': 'slot-$id',
      'start_time': start.toIso8601String(),
      'available': true,
    },
    'status': status,
    'notes': 'Call when reaching the main gate.',
    'address': address,
    'created_at': created.toIso8601String(),
    'updated_at': timeline.last['changed_at'],
    'timeline': timeline,
  };
}
