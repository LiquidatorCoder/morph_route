/// Local dummy data. Nothing here leaves the device.
library;

class Activity {
  const Activity({
    required this.id,
    required this.title,
    required this.detail,
    required this.cents,
    required this.date,
    required this.method,
    this.slides = false,
  });

  final String id;
  final String title;
  final String detail;
  final int cents;
  final String date;
  final String method;

  /// Its page slides away on a back swipe instead of shrinking into the row.
  final bool slides;
}

const activities = <Activity>[
  Activity(
    id: 'coffee',
    title: 'Blue Door Coffee',
    detail: 'Card payment',
    cents: -480,
    date: 'Today, 09:14',
    method: 'Card ending 4021',
  ),
  Activity(
    id: 'mara',
    title: 'Mara Lind',
    detail: 'Dinner split',
    cents: 3650,
    date: 'Yesterday, 21:40',
    method: 'Wallet transfer',
    slides: true,
  ),
  Activity(
    id: 'rent',
    title: 'Northside Lettings',
    detail: 'Rent',
    cents: -145000,
    date: '1 December',
    method: 'Bank transfer',
  ),
  Activity(
    id: 'salary',
    title: 'Fieldwork Studio',
    detail: 'Salary',
    cents: 420000,
    date: '28 November',
    method: 'Bank transfer',
  ),
];

Activity? activityById(String id) {
  for (final activity in activities) {
    if (activity.id == id) return activity;
  }
  return null;
}

/// Links an activity row to its page.
String activityTag(String id) => 'activity-$id';

class Recipient {
  const Recipient({required this.id, required this.name, required this.handle, required this.lastSent});

  final String id;
  final String name;
  final String handle;
  final String lastSent;

  String get initials => name.split(' ').map((part) => part[0]).join();
}

const recipients = <Recipient>[
  Recipient(id: 'mara', name: 'Mara Lind', handle: '@maralind', lastSent: r'$36.50 on 22 December'),
  Recipient(id: 'theo', name: 'Theo Okafor', handle: '@theo', lastSent: r'$120.00 on 3 December'),
  Recipient(id: 'ines', name: 'Inés Duarte', handle: '@inesd', lastSent: r'$18.00 on 14 November'),
];

/// `-145000` as `−$1,450.00`; [signed] adds a plus to money coming in.
String money(int cents, {bool signed = false, String symbol = r'$'}) {
  final whole = (cents.abs() ~/ 100).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final fraction = (cents.abs() % 100).toString().padLeft(2, '0');
  final sign = cents < 0
      ? '−'
      : signed
      ? '+'
      : '';
  return '$sign$symbol$whole.$fraction';
}
