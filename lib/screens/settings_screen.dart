import 'package:flutter/material.dart';
import '../services/theme_service.dart';
import '../services/storage_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    _themeService.addListener(_rebuild);
  }

  @override
  void dispose() {
    _themeService.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isPro = StorageService.isPro;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Appearance ──────────────────────────────
          _header('Appearance'),
          _card([
            _themeToggleTile(context),
          ]),

          const SizedBox(height: 20),

          // ── Account ──────────────────────────────
          _header('Account'),
          _card([
            _tile(
              icon: Icons.workspace_premium,
              iconColor: const Color(0xFFF59E0B),
              title: isPro ? 'Pro Member' : 'Free Plan',
              sub: isPro
                  ? 'All features unlocked'
                  : 'Upgrade to unlock unlimited properties',
              trailing: isPro
                  ? const Icon(Icons.check_circle, color: Color(0xFF0F766E))
                  : FilledButton.tonal(
                      onPressed: () {},
                      child: const Text('Upgrade'),
                    ),
            ),
          ]),

          const SizedBox(height: 20),

          // ── About ──────────────────────────────
          _header('About'),
          _card([
            _tile(
              icon: Icons.info_outline,
              title: 'App Version',
              sub: '4.1.0',
            ),
            _divider(),
            _tile(
              icon: Icons.privacy_tip_outlined,
              title: 'Privacy Policy',
              onTap: () {},
            ),
            _divider(),
            _tile(
              icon: Icons.description_outlined,
              title: 'Terms of Service',
              onTap: () {},
            ),
          ]),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  Widget _themeToggleTile(BuildContext context) {
    final mode = _themeService.mode;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              mode == ThemeMode.dark
                  ? Icons.dark_mode_outlined
                  : mode == ThemeMode.light
                      ? Icons.light_mode_outlined
                      : Icons.brightness_auto_outlined,
              color: Theme.of(context).colorScheme.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Theme',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15)),
                Text(
                  mode == ThemeMode.dark
                      ? 'Dark'
                      : mode == ThemeMode.light
                          ? 'Light'
                          : 'Follow system',
                  style: TextStyle(
                      color: Colors.grey.shade500, fontSize: 12),
                ),
              ],
            ),
          ),
          // Segmented control
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                _themeBtn(
                    context, ThemeMode.light, Icons.light_mode_outlined),
                _themeBtn(context, ThemeMode.system,
                    Icons.brightness_auto_outlined),
                _themeBtn(
                    context, ThemeMode.dark, Icons.dark_mode_outlined),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeBtn(BuildContext context, ThemeMode m, IconData icon) {
    final selected = _themeService.mode == m;
    return GestureDetector(
      onTap: () => _themeService.setMode(m),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 36,
        height: 32,
        decoration: BoxDecoration(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon,
            size: 18,
            color: selected
                ? Colors.white
                : Colors.grey.shade500),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  Widget _header(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
        child: Text(t.toUpperCase(),
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: 0.6,
                color: Colors.grey.shade500)),
      );

  Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: Theme.of(context).dividerColor.withOpacity(0.5)),
        ),
        child: Column(children: children),
      );

  Widget _tile({
    required IconData icon,
    Color? iconColor,
    required String title,
    String? sub,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: (iconColor ?? cs.primary).withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon,
            color: iconColor ?? cs.primary, size: 20),
      ),
      title: Text(title,
          style: const TextStyle(
              fontWeight: FontWeight.w600, fontSize: 15)),
      subtitle: sub != null
          ? Text(sub,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12))
          : null,
      trailing: trailing ??
          (onTap != null
              ? Icon(Icons.chevron_right,
                  color: Colors.grey.shade400, size: 18)
              : null),
      onTap: onTap,
    );
  }

  Widget _divider() => Divider(
      height: 1, color: Theme.of(context).dividerColor.withOpacity(0.4));
}
