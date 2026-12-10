import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const primary = Color(0xFF0F5257); // teal-green default
  static const gave = Color(0xFFD32F2F); // red — money out
  static const got = Color(0xFF2E7D32); // green — money in
  static const bg = Color(0xFFF7F8FA);
}

ThemeData buildAppTheme({
  Color primaryColor = AppColors.primary,
  Color appBarTextColor = Colors.white,
}) {
  final base = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: primaryColor,
    scaffoldBackgroundColor: AppColors.bg,
  );
  return base.copyWith(
    textTheme: GoogleFonts.interTextTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: primaryColor,
      foregroundColor: appBarTextColor,
      elevation: 0,
      centerTitle: false,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primaryColor,
      foregroundColor: appBarTextColor,
    ),
  );
}
