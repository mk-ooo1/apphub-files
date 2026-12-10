import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/custom_admin_theme.dart';
import '../services/admin_service.dart';

class AdminThemeDesignerScreen extends StatefulWidget {
  final AdminConfig currentConfig;
  const AdminThemeDesignerScreen({super.key, required this.currentConfig});

  @override
  State<AdminThemeDesignerScreen> createState() => _AdminThemeDesignerScreenState();
}

class _AdminThemeDesignerScreenState extends State<AdminThemeDesignerScreen> {
  final _service = AdminService();
  final _uuid = const Uuid();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _primaryHexCtrl;
  late final TextEditingController _secondaryHexCtrl;
  late final TextEditingController _appBarTextHexCtrl;
  late final TextEditingController _cardTextHexCtrl;

  late int _primaryHex;
  late int _secondaryHex;
  late int _accentHex;
  late int _appBarTextHex;
  late int _cardTextHex;
  late String _cardStyle;
  late double _borderRadius;
  late String _fontStyle;
  late List<CustomAdminTheme> _customThemes;

  String? _editingThemeId;
  bool _publishing = false;

  final List<int> _presetSwatches = [
    0xFF0F5257, // Teal Emerald
    0xFF1E3A8A, // Ocean Blue
    0xFF5B21B6, // Royal Purple
    0xFF1F2937, // Dark Slate
    0xFFC2410C, // Sunset Orange
    0xFF15803D, // Forest Green
    0xFFE11D48, // Crimson Red
    0xFF0284C7, // Sky Blue
    0xFF7C3AED, // Violet
    0xFFDB2777, // Hot Pink
    0xFF059669, // Emerald
    0xFFD97706, // Amber Gold
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: 'Royal Emerald');
    _primaryHex = 0xFF0F5257;
    _secondaryHex = 0xFF0B3C40;
    _accentHex = 0xFFFFD700;
    _appBarTextHex = 0xFFFFFFFF;
    _cardTextHex = 0xFFFFFFFF;
    _cardStyle = 'gradient';
    _borderRadius = 16.0;
    _fontStyle = 'inter';

    _primaryHexCtrl = TextEditingController(text: '0F5257');
    _secondaryHexCtrl = TextEditingController(text: '0B3C40');
    _appBarTextHexCtrl = TextEditingController(text: 'FFFFFF');
    _cardTextHexCtrl = TextEditingController(text: 'FFFFFF');
    _customThemes = List.from(widget.currentConfig.customThemes);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _primaryHexCtrl.dispose();
    _secondaryHexCtrl.dispose();
    _appBarTextHexCtrl.dispose();
    _cardTextHexCtrl.dispose();
    super.dispose();
  }

  void _loadThemeForEditing(CustomAdminTheme theme) {
    setState(() {
      _editingThemeId = theme.id;
      _nameCtrl.text = theme.name;
      _primaryHex = theme.primaryColorHex;
      _secondaryHex = theme.secondaryColorHex;
      _accentHex = theme.accentColorHex;
      _appBarTextHex = theme.appBarTextColorHex;
      _cardTextHex = theme.cardTextColorHex;
      _cardStyle = theme.cardStyle;
      _borderRadius = theme.borderRadius;
      _fontStyle = theme.fontStyle;

      _primaryHexCtrl.text = theme.primaryColorHex.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
      _secondaryHexCtrl.text = theme.secondaryColorHex.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
      _appBarTextHexCtrl.text = theme.appBarTextColorHex.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
      _cardTextHexCtrl.text = theme.cardTextColorHex.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
    });
  }

  void _resetForm() {
    setState(() {
      _editingThemeId = null;
      _nameCtrl.text = 'Royal Emerald';
      _primaryHex = 0xFF0F5257;
      _secondaryHex = 0xFF0B3C40;
      _accentHex = 0xFFFFD700;
      _appBarTextHex = 0xFFFFFFFF;
      _cardTextHex = 0xFFFFFFFF;
      _cardStyle = 'gradient';
      _borderRadius = 16.0;
      _fontStyle = 'inter';

      _primaryHexCtrl.text = '0F5257';
      _secondaryHexCtrl.text = '0B3C40';
      _appBarTextHexCtrl.text = 'FFFFFF';
      _cardTextHexCtrl.text = 'FFFFFF';
    });
  }

  Future<void> _publishTheme() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a theme name')),
      );
      return;
    }

    setState(() => _publishing = true);

    try {
      final themeToSave = CustomAdminTheme(
        id: _editingThemeId ?? _uuid.v4(),
        name: name,
        primaryColorHex: _primaryHex,
        secondaryColorHex: _secondaryHex,
        accentColorHex: _accentHex,
        appBarTextColorHex: _appBarTextHex,
        cardTextColorHex: _cardTextHex,
        cardStyle: _cardStyle,
        borderRadius: _borderRadius,
        fontStyle: _fontStyle,
      );

      if (_editingThemeId != null) {
        final idx = _customThemes.indexWhere((t) => t.id == _editingThemeId);
        if (idx >= 0) {
          _customThemes[idx] = themeToSave;
        } else {
          _customThemes.add(themeToSave);
        }
      } else {
        _customThemes.add(themeToSave);
      }

      final updatedConfig = AdminConfig(
        isForceUpdateEnabled: widget.currentConfig.isForceUpdateEnabled,
        targetVersion: widget.currentConfig.targetVersion,
        updateMessage: widget.currentConfig.updateMessage,
        updateUrl: widget.currentConfig.updateUrl,
        adminEmail: widget.currentConfig.adminEmail,
        adminPassword: widget.currentConfig.adminPassword,
        upiId: widget.currentConfig.upiId,
        adminWhatsApp: widget.currentConfig.adminWhatsApp,
        broadcastMessage: widget.currentConfig.broadcastMessage,
        broadcastSeverity: widget.currentConfig.broadcastSeverity,
        broadcastStart: widget.currentConfig.broadcastStart,
        broadcastEnd: widget.currentConfig.broadcastEnd,
        plans: widget.currentConfig.plans,
        customThemes: _customThemes,
      );

      await _service.updateConfig(updatedConfig);

      if (mounted) {
        final isEdit = _editingThemeId != null;
        _resetForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEdit ? '🎉 Theme "$name" Updated & Broadcasted Globally!' : '🎉 Theme "$name" Published Globally to All Users!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to publish theme: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _deleteTheme(CustomAdminTheme theme) async {
    setState(() {
      _customThemes.removeWhere((t) => t.id == theme.id);
      if (_editingThemeId == theme.id) _resetForm();
    });

    final updatedConfig = AdminConfig(
      isForceUpdateEnabled: widget.currentConfig.isForceUpdateEnabled,
      targetVersion: widget.currentConfig.targetVersion,
      updateMessage: widget.currentConfig.updateMessage,
      updateUrl: widget.currentConfig.updateUrl,
      adminEmail: widget.currentConfig.adminEmail,
      adminPassword: widget.currentConfig.adminPassword,
      upiId: widget.currentConfig.upiId,
      adminWhatsApp: widget.currentConfig.adminWhatsApp,
      broadcastMessage: widget.currentConfig.broadcastMessage,
      broadcastSeverity: widget.currentConfig.broadcastSeverity,
      broadcastStart: widget.currentConfig.broadcastStart,
      broadcastEnd: widget.currentConfig.broadcastEnd,
      plans: widget.currentConfig.plans,
      customThemes: _customThemes,
    );

    await _service.updateConfig(updatedConfig);
  }

  Widget _buildTextColorChoice(String label, int hex, int selectedGroupHex, Function(int) onSelected) {
    final isSel = selectedGroupHex == hex;
    final color = Color(hex);

    return FilterChip(
      avatar: CircleAvatar(backgroundColor: color, radius: 8, child: isSel ? const Icon(Icons.check, size: 10, color: Colors.blue) : null),
      label: Text(label),
      selected: isSel,
      selectedColor: color.withValues(alpha: 0.2),
      onSelected: (_) => onSelected(hex),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Color(_primaryHex);
    final secondaryColor = Color(_secondaryHex);
    final accentColor = Color(_accentHex);
    final appBarTextColor = Color(_appBarTextHex);
    final cardTextColor = Color(_cardTextHex);
    final isEditing = _editingThemeId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Editing Theme' : 'Master Theme Designer Studio'),
        backgroundColor: Colors.red.shade900,
        actions: [
          if (isEditing)
            TextButton.icon(
              icon: const Icon(Icons.cancel_outlined, color: Colors.white, size: 16),
              label: const Text('Cancel Edit', style: TextStyle(color: Colors.white)),
              onPressed: _resetForm,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header Banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isEditing ? [Colors.purple.shade900, Colors.indigo.shade800] : [Colors.red.shade900, Colors.red.shade700],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(isEditing ? Icons.edit_note : Icons.palette_outlined, color: Colors.white, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isEditing ? 'Editing Published Theme' : 'Admin Premium Theme Creator', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(isEditing ? 'Modify colors & settings below, then tap Update Theme to broadcast updates live.' : 'Design custom themes, text contrast & broadcast them live to all app users in real-time!', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 1. Theme Identity Section
          const Text('1. Theme Identity & Name', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 8),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Theme Title (e.g. Royal Emerald, Sunset Neon)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.title),
              isDense: true,
            ),
          ),
          const SizedBox(height: 20),

          // 2. Color Palette Studio
          const Text('2. Color Palette Studio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 8),

          // Primary Color Picker
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _primaryHexCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Primary Color (#Hex)',
                    prefixText: '#',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (val) {
                    final clean = val.replaceAll('#', '').trim();
                    if (clean.length == 6) {
                      final p = int.tryParse('0xFF$clean');
                      if (p != null) setState(() => _primaryHex = p);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(backgroundColor: primaryColor, radius: 20),
            ],
          ),
          const SizedBox(height: 10),

          // Secondary Color Picker
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _secondaryHexCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Secondary Gradient Color (#Hex)',
                    prefixText: '#',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (val) {
                    final clean = val.replaceAll('#', '').trim();
                    if (clean.length == 6) {
                      final p = int.tryParse('0xFF$clean');
                      if (p != null) setState(() => _secondaryHex = p);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(backgroundColor: secondaryColor, radius: 20),
            ],
          ),
          const SizedBox(height: 12),

          const Text('Preset Swatches (Primary & Secondary):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presetSwatches.map((hex) {
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _primaryHex = hex;
                    _secondaryHex = hex;
                    _primaryHexCtrl.text = hex.toRadixString(16).substring(2).toUpperCase();
                    _secondaryHexCtrl.text = hex.toRadixString(16).substring(2).toUpperCase();
                  });
                },
                child: CircleAvatar(
                  backgroundColor: Color(hex),
                  radius: 16,
                  child: _primaryHex == hex ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),

          // 3. Text & Contrast Studio
          const Text('3. Text Color & Contrast Studio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 8),

          // Header / AppBar Text Color Hex Input + Swatches
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _appBarTextHexCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Header / AppBar Text Color (#Hex)',
                    prefixText: '#',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (val) {
                    final clean = val.replaceAll('#', '').trim();
                    if (clean.length == 6) {
                      final p = int.tryParse('0xFF$clean');
                      if (p != null) setState(() => _appBarTextHex = p);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(backgroundColor: appBarTextColor, radius: 20),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              _buildTextColorChoice('⚪ Pure White', 0xFFFFFFFF, _appBarTextHex, (hex) {
                setState(() {
                  _appBarTextHex = hex;
                  _appBarTextHexCtrl.text = 'FFFFFF';
                });
              }),
              _buildTextColorChoice('🖤 Dark Charcoal', 0xFF1F2937, _appBarTextHex, (hex) {
                setState(() {
                  _appBarTextHex = hex;
                  _appBarTextHexCtrl.text = '1F2937';
                });
              }),
              _buildTextColorChoice('⭐ Gold', 0xFFFFD700, _appBarTextHex, (hex) {
                setState(() {
                  _appBarTextHex = hex;
                  _appBarTextHexCtrl.text = 'FFD700';
                });
              }),
              _buildTextColorChoice('🩵 Light Cyan', 0xFFE0F2FE, _appBarTextHex, (hex) {
                setState(() {
                  _appBarTextHex = hex;
                  _appBarTextHexCtrl.text = 'E0F2FE';
                });
              }),
            ],
          ),
          const SizedBox(height: 14),

          // Hero Card Text Color Hex Input + Swatches
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cardTextHexCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Hero Card Text Color (#Hex)',
                    prefixText: '#',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (val) {
                    final clean = val.replaceAll('#', '').trim();
                    if (clean.length == 6) {
                      final p = int.tryParse('0xFF$clean');
                      if (p != null) setState(() => _cardTextHex = p);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              CircleAvatar(backgroundColor: cardTextColor, radius: 20),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              _buildTextColorChoice('⚪ Pure White', 0xFFFFFFFF, _cardTextHex, (hex) {
                setState(() {
                  _cardTextHex = hex;
                  _cardTextHexCtrl.text = 'FFFFFF';
                });
              }),
              _buildTextColorChoice('🖤 Dark Charcoal', 0xFF1F2937, _cardTextHex, (hex) {
                setState(() {
                  _cardTextHex = hex;
                  _cardTextHexCtrl.text = '1F2937';
                });
              }),
              _buildTextColorChoice('⭐ Gold', 0xFFFFD700, _cardTextHex, (hex) {
                setState(() {
                  _cardTextHex = hex;
                  _cardTextHexCtrl.text = 'FFD700';
                });
              }),
              _buildTextColorChoice('💚 Light Mint', 0xFFD1FAE5, _cardTextHex, (hex) {
                setState(() {
                  _cardTextHex = hex;
                  _cardTextHexCtrl.text = 'D1FAE5';
                });
              }),
            ],
          ),
          const SizedBox(height: 20),

          // 4. Surface & Card Styling
          const Text('4. Surface & Card Styling', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'gradient', label: Text('🎨 Gradient Hero'), icon: Icon(Icons.gradient)),
              ButtonSegment(value: 'solid', label: Text('🟦 Solid Executive'), icon: Icon(Icons.square)),
              ButtonSegment(value: 'glass', label: Text('✨ Glassmorphism'), icon: Icon(Icons.auto_awesome)),
            ],
            selected: {_cardStyle},
            onSelectionChanged: (set) => setState(() => _cardStyle = set.first),
          ),
          const SizedBox(height: 12),

          const Text('Corner Rounding Radius:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 6),
          SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 8.0, label: Text('Compact (8px)')),
              ButtonSegment(value: 16.0, label: Text('Rounded (16px)')),
              ButtonSegment(value: 24.0, label: Text('Pill (24px)')),
            ],
            selected: {_borderRadius},
            onSelectionChanged: (set) => setState(() => _borderRadius = set.first),
          ),
          const SizedBox(height: 24),

          // 5. Live Interactive Device Studio Mockup Preview
          const Text('Live Device Studio Preview', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade300, width: 2),
            ),
            child: Column(
              children: [
                // Mock AppBar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: primaryColor,
                    borderRadius: BorderRadius.circular(_borderRadius / 2),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.account_balance_wallet, color: appBarTextColor, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        _nameCtrl.text.isEmpty ? 'Money Manage' : _nameCtrl.text,
                        style: TextStyle(color: appBarTextColor, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const Spacer(),
                      Icon(Icons.stars, color: accentColor, size: 20),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Mock Summary Card with Custom Card Text Color
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: _cardStyle == 'gradient'
                        ? LinearGradient(colors: [primaryColor, secondaryColor])
                        : null,
                    color: _cardStyle == 'gradient' ? null : primaryColor,
                    borderRadius: BorderRadius.circular(_borderRadius),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Net Balance Position', style: TextStyle(color: cardTextColor.withValues(alpha: 0.8), fontSize: 11)),
                          const SizedBox(height: 4),
                          Text('₹25,400.00', style: TextStyle(color: cardTextColor, fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      CircleAvatar(
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        child: Icon(Icons.trending_up, color: accentColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Mock Contact Tile
                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_borderRadius)),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: primaryColor.withValues(alpha: 0.15),
                      child: Text('R', style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
                    ),
                    title: const Text('Ramesh Traders', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: const Text('2-Way Synced Account', style: TextStyle(fontSize: 11, color: Colors.blue)),
                    trailing: Text('₹5,000', style: TextStyle(fontWeight: FontWeight.bold, color: primaryColor)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Action: Publish / Update Master Theme
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: _publishing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : Icon(isEditing ? Icons.save : Icons.publish),
              label: Text(
                _publishing ? 'Publishing...' : (isEditing ? 'Update Master Theme Globally' : 'Publish Master Theme Globally'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: appBarTextColor),
              ),
              onPressed: _publishing ? null : _publishTheme,
            ),
          ),
          const Divider(height: 36),

          // Currently Published Admin Themes List (Tap to Edit!)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Currently Published Master Themes:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.grey)),
              Text('(Tap any theme to Edit)', style: TextStyle(fontSize: 11, color: Colors.blue.shade700, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          if (_customThemes.isEmpty)
            const Text('No custom themes published yet.', style: TextStyle(color: Colors.grey)),

          ..._customThemes.map((t) {
            final isCurrentlyEditing = _editingThemeId == t.id;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: isCurrentlyEditing ? Colors.purple.shade50 : null,
              shape: isCurrentlyEditing
                  ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.purple.shade400, width: 1.5))
                  : null,
              child: ListTile(
                onTap: () => _loadThemeForEditing(t),
                leading: CircleAvatar(
                  backgroundColor: t.primaryColor,
                  child: Icon(isCurrentlyEditing ? Icons.edit : Icons.palette, color: Colors.white, size: 18),
                ),
                title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Primary: #${t.primaryColorHex.toRadixString(16).substring(2).toUpperCase()} | Style: ${t.cardStyle}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                      tooltip: 'Edit Theme',
                      onPressed: () => _loadThemeForEditing(t),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                      tooltip: 'Delete Theme',
                      onPressed: () => _deleteTheme(t),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
