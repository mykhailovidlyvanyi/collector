class Banknote {
  final int? id;
  final String? country;
  final int denomination;       // завжди int, required
  final int? year;              // тепер int?, може бути null
  final String? description;
  final String? details;
  final String frontImagePath;
  final String backImagePath;
  final String? currencyName;

  Banknote({
    this.id,
    this.country,
    required this.denomination,
    this.year,                  // nullable
    this.description,
    this.details,
    required this.frontImagePath,
    required this.backImagePath,
    this.currencyName,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'country': country,
    'denomination': denomination,
    'year': year,           // int? → збережеться як int або null
    'description': description,
    'details': details,
    'frontImagePath': frontImagePath,
    'backImagePath': backImagePath,
    'currencyName': currencyName,
  };

  factory Banknote.fromMap(Map<String, dynamic> map) => Banknote(
    id: map['id'] as int?,
    country: map['country'] as String?,
    denomination: map['denomination'] as int,
    year: map['year'] != null ? map['year'] as int : null,  // читаємо як int?
    description: map['description'] as String?,
    details: map['details'] as String?,
    frontImagePath: map['frontImagePath'] as String,
    backImagePath: map['backImagePath'] as String,
    currencyName: map['currencyName'] as String?,
  );
}
