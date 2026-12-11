import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:intl/intl.dart';
import '../services/backup_service.dart';
import '../services/storage_service.dart';
import 'package:share_plus/share_plus.dart';
import 'paywall_screen.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static const _teal  = Color(0xFF0F766E);
  static const _amber = Color(0xFFF59E0B);

  bool _loading = false;
  String? _statusMsg;
  bool _statusOk = true;
  GoogleSignInAccount? _user;

  final _dateFmt = DateFormat('MMM d, yyyy  h:mm a');

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final u = await BackupService.currentUser;
    if (mounted) setState(() => _user = u);
  }

  // ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final settings = StorageService.getAppSettings();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Backup & Restore'),
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Google Account card
            _accountCard(),
            const SizedBox(height: 16),

            // Last backup info
            if (settings.lastBackupDate != null)
              _infoTile(
                icon: Icons.cloud_done,
                label: 'Last Backup',
                value: _dateFmt.format(settings.lastBackupDate!),
                color: Colors.green.shade700,
              ),

            const SizedBox(height: 8),

            // Status message
            if (_statusMsg != null) _statusBanner(),
            const SizedBox(height: 8),

            // Backup section
            _sectionCard(
              icon: Icons.cloud_upload_outlined,
              title: 'Backup to Google Drive',
              subtitle:
                  'Your data is saved to a private folder in your Google Drive',
              color: _teal,
              children: [
                _actionButton(
                  label: 'Backup Now',
                  icon: Icons.backup,
                  color: _teal,
                  onPressed: _user == null ? null : _doBackup,
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Restore section
            _sectionCard(
              icon: Icons.cloud_download_outlined,
              title: 'Restore from Google Drive',
              subtitle:
                  'WARNING: This will replace ALL current data with the backup',
              color: Colors.orange.shade700,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border:
                        Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber,
                          color: Colors.orange.shade700, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Restoring will overwrite all existing properties, '
                          'payments and expenses. This cannot be undone.',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.orange.shade800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _actionButton(
                  label: 'Restore from Drive',
                  icon: Icons.restore,
                  color: Colors.orange.shade700,
                  onPressed: _user == null ? null : _confirmRestore,
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Local backup section
            _sectionCard(
              icon: Icons.phone_android,
              title: 'Local Backup',
              subtitle:
                  'Export backup as a JSON file to share or store locally',
              color: Colors.indigo.shade600,
              children: [
                _actionButton(
                  label: 'Export Local Backup',
                  icon: Icons.download,
                  color: Colors.indigo.shade600,
                  onPressed: _doLocalBackup,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Data summary
            _dataSummary(),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // Google Account Card
  // ─────────────────────────────────────────────────────────
  Widget _accountCard() {
    return Card(
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _teal.withOpacity(0.1),
              backgroundImage: _user?.photoUrl != null
                  ? NetworkImage(_user!.photoUrl!)
                  : null,
              child: _user?.photoUrl == null
                  ? Icon(
                      _user != null
                          ? Icons.person
                          : Icons.cloud_off,
                      color: _teal,
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _user != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_user!.displayName ?? 'Google Account',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14)),
                        Text(_user!.email,
                            style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600)),
                      ],
                    )
                  : const Text(
                      'Sign in to enable Google Drive backup',
                      style:
                          TextStyle(fontSize: 13, color: Colors.grey),
                    ),
            ),
            if (_user == null)
              ElevatedButton.icon(
                onPressed: _signIn,
                icon: const Icon(Icons.login, size: 16),
                label: const Text('Sign In'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                ),
              )
            else
              TextButton(
                onPressed: _signOut,
                child: Text('Sign Out',
                    style:
                        TextStyle(color: Colors.red.shade600)),
              ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────
  // Data summary
  // ─────────────────────────────────────────────────────────
  Widget _dataSummary() {
    final props = StorageService.getProperties().length;
    final pays  = StorageService.getAllPayments().length;
    final exps  = StorageService.getAllExpenses().length;
    final insp  = StorageService.getAllInspections().length;

    return Card(
      elevation: 1,
      color: Colors.grey.shade50,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Data Summary',
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _summaryChip('Properties', props, Icons.home),
                _summaryChip('Payments',   pays,  Icons.payments),
                _summaryChip('Expenses',   exps,  Icons.receipt),
                _summaryChip('Inspections',insp,  Icons.checklist),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryChip(String label, int count, IconData icon) =>
      Column(children: [
        Icon(icon, color: _teal, size: 20),
        const SizedBox(height: 4),
        Text('$count',
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ]);

  // ─────────────────────────────────────────────────────────
  // Actions
  // ─────────────────────────────────────────────────────────
  Future<void> _signIn() async {
    setState(() => _loading = true);
    final user = await BackupService.signIn();
    setState(() {
      _user = user;
      _loading = false;
      if (user == null) {
        _statusOk = false;
        _statusMsg = 'Sign-in cancelled or failed.';
      } else {
        _statusOk = true;
        _statusMsg = 'Signed in as ${user.email}';
      }
    });
  }

  Future<void> _signOut() async {
    await BackupService.signOut();
    setState(() {
      _user = null;
      _statusMsg = null;
    });
  }

  Future<void> _doBackup() async {
    if (!StorageService.isPro) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PaywallScreen()),
      );
      if (mounted) setState(() {});
      return;
    }
    setState(() {
      _loading = true;
      _statusMsg = null;
    });
    final result = await BackupService.backup();
    setState(() {
      _loading = false;
      _statusOk = result.success;
      _statusMsg = result.success
          ? '✅ Backup complete — ${result.recordCount} records saved to Google Drive'
          : '❌ ${result.errorMessage}';
    });
  }

  Future<void> _confirmRestore() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore Backup?'),
        content: const Text(
          'This will REPLACE all your current data with the backup from '
          'Google Drive. This action cannot be undone.\n\nAre you sure?',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white),
            child: const Text('Yes, Restore'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _loading = true;
      _statusMsg = null;
    });
    final result = await BackupService.restore();
    setState(() {
      _loading = false;
      _statusOk = result.success;
      _statusMsg = result.success
          ? '✅ Restore complete — ${result.recordCount} records restored'
          : '❌ ${result.errorMessage}';
    });
  }

  Future<void> _doLocalBackup() async {
    setState(() => _loading = true);
    try {
      final file = await BackupService.exportLocalBackup();
      // The file lives in the app's private folder, so hand it to the share
      // sheet (Drive, email, Files) or the user could never reach it.
      await Share.shareXFiles([XFile(file.path)], text: 'Landlord Rent Expense Tracker backup');
      setState(() {
        _loading = false;
        _statusOk = true;
        _statusMsg = '✅ Local backup saved: ${file.path.split('/').last}';
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _statusOk = false;
        _statusMsg = '❌ Local backup failed: $e';
      });
    }
  }

  // ─────────────────────────────────────────────────────────
  // Widget helpers
  // ─────────────────────────────────────────────────────────
  Widget _statusBanner() => Container(
        width: double.infinity,
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _statusOk
              ? Colors.green.shade50
              : Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _statusOk
                ? Colors.green.shade200
                : Colors.red.shade200,
          ),
        ),
        child: Text(
          _statusMsg!,
          style: TextStyle(
            fontSize: 13,
            color: _statusOk
                ? Colors.green.shade800
                : Colors.red.shade800,
          ),
        ),
      );

  Widget _infoTile(
      {required IconData icon,
      required String label,
      required String value,
      required Color color}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: color)),
          ]),
        ]),
      );

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) =>
      SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton.icon(
          onPressed: _loading ? null : onPressed,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : Icon(icon, size: 18),
          label: Text(label),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            disabledBackgroundColor: color.withOpacity(0.5),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        ),
      );

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required List<Widget> children,
  }) =>
      Card(
        elevation: 2,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: color)),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              ]),
              const Divider(height: 20),
              ...children,
            ],
          ),
        ),
      );
}
