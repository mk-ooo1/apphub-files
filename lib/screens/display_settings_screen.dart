import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/admin_service.dart';
import '../services/user_prefs_provider.dart';
import '../utils/theme.dart';

class DisplaySettingsScreen extends StatefulWidget {
  const DisplaySettingsScreen({super.key});

  @override
  State<DisplaySettingsScreen> createState() => _DisplaySettingsScreenState();
}

class _DisplaySettingsScreenState extends State<DisplaySettingsScreen> {
  String _themeSearchQuery = '';

  final List<Map<String, dynamic>> _standardThemes = [
    {'name': 'Teal Emerald', 'key': 'teal', 'color': const Color(0xFF0F5257)},
    {'name': 'Ocean Blue', 'key': 'blue', 'color': const Color(0xFF1E3A8A)},
    {'name': 'Royal Purple', 'key': 'purple', 'color': const Color(0xFF5B21B6)},
    {'name': 'Dark Slate', 'key': 'dark_slate', 'color': const Color(0xFF1F2937)},
    {'name': 'Sunset Orange', 'key': 'orange', 'color': const Color(0xFFC2410C)},
    {'name': 'Forest Green', 'key': 'green', 'color': const Color(0xFF15803D)},
  ];

  @override
  Widget build(BuildContext context) {
    final userPrefs = Provider.of<UserPrefsProvider>(context);

    final scale = userPrefs.textScaleFactor;
    final mode = userPrefs.layoutMode;
    final currentTheme = userPrefs.appTheme;
    final primary = userPrefs.primaryColor;

    final filteredStandardThemes = _standardThemes.where((t) {
      if (_themeSearchQuery.isEmpty) return true;
      return (t['name'] as String).toLowerCase().contains(_themeSearchQuery);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Display & Appearance'),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Live Interactive Studio Preview Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: userPrefs.heroGradient,
                  borderRadius: userPrefs.cardRadius,
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.palette_outlined, color: Colors.white, size: 24),
                            SizedBox(width: 8),
                            Text('Live App Display Preview', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('Active Theme', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const Divider(height: 20, color: Colors.white24),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Font Scaling: ${(scale * 100).toInt()}%', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 2),
                            Text('Net Position: ₹45,200', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16 * scale)),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('Density: ${mode.toUpperCase()}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            const SizedBox(height: 2),
                            const Text('Profit Margin: +24.5%', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Theme Search Bar
              TextField(
                decoration: InputDecoration(
                  hintText: 'Search themes by name or color (e.g. Blue, Crimson)',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.grey.shade100,
                ),
                onChanged: (val) => setState(() => _themeSearchQuery = val.trim().toLowerCase()),
              ),
              const SizedBox(height: 20),

              // 1. Admin Master Themes Section (Streamed Live from Firestore)
              StreamBuilder<AdminConfig>(
                stream: AdminService().watchConfig(),
                builder: (context, snapshot) {
                  final allCustomThemes = snapshot.data?.customThemes ?? [];

                  final filteredCustomThemes = allCustomThemes.where((ct) {
                    if (_themeSearchQuery.isEmpty) return true;
                    return ct.name.toLowerCase().contains(_themeSearchQuery);
                  }).toList();

                  if (filteredCustomThemes.isEmpty && _themeSearchQuery.isEmpty) {
                    return const SizedBox.shrink();
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('⭐ Master Admin Published Themes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
                      const SizedBox(height: 8),
                      if (filteredCustomThemes.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text('No admin custom themes match your search query.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        )
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: filteredCustomThemes.map((ct) {
                              final isSel = currentTheme == 'custom_${ct.id}';
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  avatar: CircleAvatar(backgroundColor: ct.primaryColor, radius: 8),
                                  label: Text('⭐ ${ct.name}'),
                                  selected: isSel,
                                  selectedColor: ct.primaryColor.withValues(alpha: 0.25),
                                  labelStyle: TextStyle(
                                    color: isSel ? ct.primaryColor : Colors.grey.shade800,
                                    fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                  ),
                                  onSelected: (selected) {
                                    if (selected) {
                                      userPrefs.setAppTheme(
                                        'custom_${ct.id}',
                                        customHex: ct.primaryColorHex,
                                        secondaryHex: ct.secondaryColorHex,
                                        appBarTextHex: ct.appBarTextColorHex,
                                        cardTextHex: ct.cardTextColorHex,
                                        cardStyle: ct.cardStyle,
                                        borderRadius: ct.borderRadius,
                                      );
                                    }
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      const SizedBox(height: 24),
                    ],
                  );
                },
              ),

              // 2. Standard Color Themes Palette Section
              const Text('🎨 Standard Color Palettes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
              const SizedBox(height: 8),
              if (filteredStandardThemes.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('No standard color palettes match your search query.', style: TextStyle(fontSize: 12, color: Colors.grey)),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: filteredStandardThemes.map((t) {
                      return _buildColorChip(userPrefs, t['name'], t['key'], t['color']);
                    }).toList(),
                  ),
                ),
              const Divider(height: 36),

              // 3. Font Text Size Scaling Section
              const Text('📏 Font Text Scaling Size', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildScaleChip(userPrefs, 'Small (85%)', 0.85, scale),
                    _buildScaleChip(userPrefs, 'Default (100%)', 1.0, scale),
                    _buildScaleChip(userPrefs, 'Large (115%)', 1.15, scale),
                    _buildScaleChip(userPrefs, 'Extra Large (130%)', 1.30, scale),
                  ],
                ),
              ),
              const Divider(height: 36),

              // 4. Layout & Device Density Mode Section
              const Text('🖥️ Layout & Device Density Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildLayoutChip(userPrefs, '🔄 Auto Responsive', 'auto', mode),
                    _buildLayoutChip(userPrefs, '📱 Mobile Compact', 'mobile', mode),
                    _buildLayoutChip(userPrefs, '💻 Desktop Spacious', 'desktop', mode),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColorChip(UserPrefsProvider prefs, String label, String themeKey, Color color) {
    final isSel = prefs.appTheme == themeKey;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: CircleAvatar(backgroundColor: color, radius: 8),
        label: Text(label),
        selected: isSel,
        selectedColor: color.withValues(alpha: 0.2),
        labelStyle: TextStyle(
          color: isSel ? color : Colors.grey.shade800,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (selected) {
          if (selected) prefs.setAppTheme(themeKey);
        },
      ),
    );
  }

  Widget _buildScaleChip(UserPrefsProvider prefs, String label, double targetScale, double currentScale) {
    final isSel = (currentScale - targetScale).abs() < 0.01;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSel,
        selectedColor: AppColors.primary.withValues(alpha: 0.18),
        labelStyle: TextStyle(
          color: isSel ? AppColors.primary : Colors.grey.shade700,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (selected) {
          if (selected) prefs.setTextScaleFactor(targetScale);
        },
      ),
    );
  }

  Widget _buildLayoutChip(UserPrefsProvider prefs, String label, String targetMode, String currentMode) {
    final isSel = currentMode == targetMode;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSel,
        selectedColor: AppColors.primary.withValues(alpha: 0.18),
        labelStyle: TextStyle(
          color: isSel ? AppColors.primary : Colors.grey.shade700,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (selected) {
          if (selected) prefs.setLayoutMode(targetMode);
        },
      ),
    );
  }
}
