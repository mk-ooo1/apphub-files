import 'package:flutter/material.dart';

class CustomAdminTheme {
  final String id;
  final String name;
  final int primaryColorHex;
  final int secondaryColorHex;
  final String style; // 'gradient', 'solid', 'neon'

  CustomAdminTheme({
    required this.id,
    required this.name,
    required this.primaryColorHex,
    int? secondaryColorHex,
    this.style = 'gradient',
  }) : secondaryColorHex = secondaryColorHex ?? primaryColorHex;

  Color get primaryColor => Color(primaryColorHex);
  Color get secondaryColor => Color(secondaryColorHex);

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
      'style': style,
    };
  }

  factory CustomAdminTheme.fromMap(Map<String, dynamic> map) {
    return CustomAdminTheme(
      id: map['id'] ?? '',
      name: map['name'] ?? 'Custom Theme',
      primaryColorHex: map['primaryColorHex'] ?? map['colorHex'] ?? 0xFF0F5257,
      secondaryColorHex: map['secondaryColorHex'] ?? map['colorHex'] ?? 0xFF0B3C40,
      style: map['style'] ?? 'gradient',
    );
  }
}
