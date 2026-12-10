import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';
import 'app_lock.dart';
import 'paywall_screen.dart';

/// Automation and security settings.
/// Free: auto monthly rent, app lock. Pro: late fee rules, weekly Drive backup.
class AutomationScreen extends StatefulWidget {
  const AutomationScreen({super.key});

  @override
  State<AutomationScreen> createState() => _AutomationScreenState();
}

class _AutomationScreenState extends State<AutomationScreen> {
  late AppSettings _s;
  final _feeCtrl = TextEditingController();
  final _graceCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _feeCtrl.dispose();
    _graceCtrl.dispose();
    super.dispose();
  }

  void _load() {
    _s = StorageService.getAppSettings();
    _feeCtrl.text = _s.lateFeeValue == 0 ? '' : _s.lateFeeValue.toString();
    _graceCtrl.text = _s.graceDays.toString();
  }

  Future<void> _save() async {
    await StorageService.saveAppSettings(_s);
    if (mounted) setState(() {});
  }

  Future<bool> _needPro() async {
    if (StorageService.isPro) return true;
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PaywallScreen()));
    if (mounted) setState(_load);
    return StorageService.isPro;
  }

  Future<String?> _askPin(String title) async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(hintText: '4 to 6 digits'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('OK')),
        ],
      ),
    );
    // Not disposed here: the dialog is still animating out and its TextField
    // would hit a framework assertion. The controller is garbage collected.
    return r;
  }

  Future<void> _toggleLock(bool on) async {
    if (on) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Before you set a PIN'),
          content: const Text(
              'If you forget the PIN, the only way back in is to reinstall '
              'the app, which erases data on this phone. Make a Google Drive '
              'backup first (Backup & Restore).'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('I understand')),
          ],
        ),
      );
      if (go != true) return;
      final a = await _askPin('Choose a PIN');
      if (a == null || !RegExp(r'^\d{4,6}$').hasMatch(a)) {
        if (a != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('PIN must be 4 to 6 digits')));
        }
        return;
      }
      final b = await _askPin('Enter the PIN again');
      if (b != a) {
        if (b != null && mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('PINs do not match')));
        }
        return;
      }
      _s.pinHash = AppLock.hash(a);
      _s.appLockEnabled = true;
    } else {
      final cur = await _askPin('Enter your PIN to turn off');
      if (cur == null || !AppLock.verify(cur)) {
        if (cur != null && mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Wrong PIN')));
        }
        return;
      }
      _s.appLockEnabled = false;
      _s.pinHash = '';
    }
    await _save();
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
        child: Text(t,
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Color(0xFF6B7280))),
      );

  @override
  Widget build(BuildContext context) {
    final pro = StorageService.isPro;
    final last = _s.lastBackupDate;
    return Scaffold(
      appBar: AppBar(title: const Text('Automation & Security')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section('RENT'),
          Card(
            child: SwitchListTile(
              title: const Text('Create monthly rent automatically'),
              subtitle: const Text(
                  'Adds each month\'s rent entry from the property rent and due day.'),
              value: _s.autoRent,
              onChanged: (v) async {
                _s.autoRent = v;
                await _save();
                if (v) await StorageService.generateMonthlyRent();
              },
            ),
          ),
          _section('LATE FEES  (PRO)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    value: _s.lateFeeType,
                    decoration: const InputDecoration(labelText: 'Late fee'),
                    items: const [
                      DropdownMenuItem(value: 'none', child: Text('No late fee')),
                      DropdownMenuItem(
                          value: 'flat', child: Text('Flat amount (\$)')),
                      DropdownMenuItem(
                          value: 'percent', child: Text('Percent of rent (%)')),
                    ],
                    onChanged: (v) async {
                      if (!await _needPro()) return;
                      _s.lateFeeType = v ?? 'none';
                      await _save();
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _feeCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        labelText: _s.lateFeeType == 'percent'
                            ? 'Fee (% of rent)'
                            : 'Fee (\$)'),
                    onChanged: (v) {
                      _s.lateFeeValue = double.tryParse(v) ?? 0;
                    },
                    onEditingComplete: () async {
                      if (!await _needPro()) return;
                      await _save();
                      FocusScope.of(context).unfocus();
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _graceCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Grace days after due date'),
                    onChanged: (v) {
                      _s.graceDays = int.tryParse(v) ?? 3;
                    },
                    onEditingComplete: () async {
                      if (!await _needPro()) return;
                      await _save();
                      FocusScope.of(context).unfocus();
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    pro
                        ? 'The fee is added once to rent that is still unpaid after the grace days.'
                        : 'Late fee rules are a Pro feature.',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF6B7280)),
                  ),
                ],
              ),
            ),
          ),
          // PIN setup is retired for now (no reset path). The switch stays
          // only for people who already turned the lock on, so they can turn
          // it off. New users never see it.
          if (_s.appLockEnabled) ...[
            _section('SECURITY'),
            Card(
              child: SwitchListTile(
                title: const Text('App lock (PIN)'),
                subtitle: const Text(
                    'PIN lock is being retired. Turn it off with your PIN.'),
                value: _s.appLockEnabled,
                onChanged: _toggleLock,
              ),
            ),
          ],
          _section('BACKUP  (PRO)'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Weekly Google Drive backup'),
                  subtitle: Text(last == null
                      ? 'No backup yet. Sign in under Backup & Restore first.'
                      : 'Last backup: ${DateFormat('MMM d, y').format(last)}'),
                  value: _s.autoBackup,
                  onChanged: (v) async {
                    if (v && !await _needPro()) return;
                    _s.autoBackup = v;
                    await _save();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Automatic backup runs when you open the app, if you are signed in to Google and the last backup is more than 7 days old.',
            style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
          ),
        ],
      ),
    );
  }
}
