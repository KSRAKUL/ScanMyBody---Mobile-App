import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settings = AppSettings.instance;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  Future<void> _editServer() async {
    final controller = TextEditingController(text: _settings.serverUrl);
    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Server address', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            hintText: 'http://192.168.1.5:8000',
            helperText: 'Leave empty to use the default server',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save and test')),
        ],
      ),
    );
    if (url == null) return;
    await _settings.setServerUrl(url);
    final reachable = await ApiService().isServerReachable();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(reachable ? 'Connected to the server' : 'Saved, but the server did not respond'),
      backgroundColor: reachable ? AppColors.success : AppColors.danger,
    ));
  }

  @override
  void dispose() {
    _settings.removeListener(_refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bgColor = palette.background;
    final cardColor = palette.card;
    final textColor = palette.text;
    final subtextColor = palette.subtext;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
            ),
            child: Icon(Icons.arrow_back_ios_new, size: 18, color: textColor),
          ),
        ),
        title: Text('Settings', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: textColor)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Preferences', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: subtextColor)),
              const SizedBox(height: 12),
              _buildToggleSetting(Icons.dark_mode_outlined, 'Dark Mode', 'Switch to dark theme', _settings.isDarkMode, _settings.setDarkMode, cardColor, textColor, subtextColor),
              _buildToggleSetting(Icons.history, 'Save History', 'Keep scans on this device', _settings.saveHistory, _settings.setSaveHistory, cardColor, textColor, subtextColor),
              GestureDetector(
                onTap: _editServer,
                child: _buildInfoItem(Icons.dns_outlined, 'Server', _settings.serverUrl, cardColor, textColor),
              ),
              const SizedBox(height: 24),
              Text('About', style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: subtextColor)),
              const SizedBox(height: 12),
              _buildInfoItem(Icons.info_outline, 'Version', '1.1.0', cardColor, textColor),
              _buildInfoItem(Icons.psychology, 'AI Model', 'EfficientNet-B0', cardColor, textColor),
              _buildInfoItem(Icons.verified, 'Test accuracy', '98.2%', cardColor, textColor),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.warning),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('This app is for research and education only. Always consult a medical professional.',
                        style: GoogleFonts.poppins(fontSize: 12, color: AppColors.warning)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToggleSetting(IconData icon, String title, String subtitle, bool value, Function(bool) onChanged, Color cardColor, Color textColor, Color subtextColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.primaryBlue.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: AppColors.primaryBlue, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500, color: textColor)),
                Text(subtitle, style: GoogleFonts.poppins(fontSize: 11, color: subtextColor)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged, activeColor: AppColors.primaryBlue),
        ],
      ),
    );
  }

  Widget _buildInfoItem(IconData icon, String title, String value, Color cardColor, Color textColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: AppColors.success, size: 22),
          ),
          const SizedBox(width: 14),
          Text(title, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w500, color: textColor)),
          const SizedBox(width: 14),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primaryBlue))),
        ],
      ),
    );
  }
}

