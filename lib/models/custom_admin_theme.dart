import 'package:flutter/material.dart';

class CustomAdminTheme {
  final String id;
  final String name;
  final int primaryColorHex;
  final int secondaryColorHex;
  final int accentColorHex;
  final int appBarTextColorHex; // Custom Header/AppBar Text Color
  final int cardTextColorHex; // Custom Card/Hero Text Color
  final String cardStyle; // 'gradient', 'glass', 'solid'
  final double borderRadius; // 8.0, 16.0, 24.0
  final String fontStyle; // 'inter', 'poppins', 'roboto'

  CustomAdminTheme({
    required this.id,
    required this.name,
    required this.primaryColorHex,
    int? secondaryColorHex,
    int? accentColorHex,
    int? appBarTextColorHex,
    int? cardTextColorHex,
    this.cardStyle = 'gradient',
    this.borderRadius = 16.0,
    this.fontStyle = 'inter',
  })  : secondaryColorHex = secondaryColorHex ?? primaryColorHex,
        accentColorHex = accentColorHex ?? 0xFFFFD700,
        appBarTextColorHex = appBarTextColorHex ?? 0xFFFFFFFF,
        cardTextColorHex = cardTextColorHex ?? 0xFFFFFFFF;

  Color get primaryColor => Color(primaryColorHex);
  Color get secondaryColor => Color(secondaryColorHex);
  Color get accentColor => Color(accentColorHex);
  Color get appBarTextColor => Color(appBarTextColorHex);
  Color get cardTextColor => Color(cardTextColorHex);

  LinearGradient get gradient => LinearGradient(
        colors: [primaryColor, secondaryColor],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'primaryColorHex': primaryColorHex,
      'secondaryColorHex': secondaryColorHex,
      'accentColorHex': accentColorHex,
      'appBarTextColorHex': appBarTextColorHex,
      'cardTextColorHex': cardTextColorHex,
      'cardStyle': cardStyle,
      'borderRadius': borderRadius,
      'fontStyle': fontStyle,
    };
  }

  factory CustomAdminTheme.fromMap(Map<String, dynamic> map) {
    return CustomAdminTheme(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Custom Theme',
      primaryColorHex: map['primaryColorHex'] ?? map['colorHex'] ?? 0xFF0F5257,
      secondaryColorHex: map['secondaryColorHex'] ?? map['colorHex'] ?? 0xFF0B3C40,
      accentColorHex: map['accentColorHex'] ?? 0xFFFFD700,
      appBarTextColorHex: map['appBarTextColorHex'] ?? 0xFFFFFFFF,
      cardTextColorHex: map['cardTextColorHex'] ?? 0xFFFFFFFF,
      cardStyle: map['cardStyle'] ?? 'gradient',
      borderRadius: (map['borderRadius'] ?? 16.0).toDouble(),
      fontStyle: map['fontStyle'] ?? 'inter',
    );
  }
}
