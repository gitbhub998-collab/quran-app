class Station {
  const Station({
    required this.id,
    required this.title,
    required this.shortName,
    required this.country,
    required this.url,
  });

  final String id;
  final String title;
  final String shortName;
  final String country;
  final String url;
}

const List<Station> kStations = [
  Station(
    id: 'cairo',
    title: 'إذاعة القرآن الكريم\nمن القاهرة',
    shortName: 'القاهرة',
    country: 'مصر',
    url: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
  ),
  Station(
    id: 'saudi',
    title: 'إذاعة القرآن الكريم\nمن السعودية',
    shortName: 'السعودية',
    country: 'المملكة',
    url: 'https://stream.radiojar.com/0tpy1h0kxtzuv',
  ),
];
