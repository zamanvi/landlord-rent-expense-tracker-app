import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import '../main.dart';
import '../services/storage_service.dart';

/// PIN helpers. Only a salted hash is stored, never the PIN.
class AppLock {
  static String hash(String pin) =>
      sha256.convert(utf8.encode('landlord_pin_v1:$pin')).toString();

  static bool verify(String pin) {
    final s = StorageService.getAppSettings();
    return s.pinHash.isNotEmpty && s.pinHash == hash(pin);
  }

  static bool get isEnabled {
    final s = StorageService.getAppSettings();
    return s.appLockEnabled && s.pinHash.isNotEmpty;
  }
}

/// Wraps the whole app. Locks at start and again after the app has been in
/// the background for a minute.
class AppLockGate extends StatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate>
    with WidgetsBindingObserver {
  bool _locked = false;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _locked = AppLock.isEnabled;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final p = _pausedAt;
      if (p != null &&
          AppLock.isEnabled &&
          DateTime.now().difference(p) > const Duration(seconds: 60)) {
        setState(() => _locked = true);
      }
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_locked)
          Positioned.fill(
            child: LockScreen(onUnlocked: () => setState(() => _locked = false)),
          ),
      ],
    );
  }
}

class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.onUnlocked});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  bool _wrong = false;
  int _fails = 0;
  int _waitSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// After 5 wrong PINs the keypad pauses for 30 seconds.
  void _startWait() {
    _waitSeconds = 30;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _waitSeconds--);
      if (_waitSeconds <= 0) {
        t.cancel();
        setState(() => _fails = 0);
      }
    });
  }

  void _tap(String d) {
    if (_waitSeconds > 0) return;
    if (_pin.length >= 6) return;
    setState(() {
      _pin += d;
      _wrong = false;
    });
    if (_pin.length >= 4 && AppLock.verify(_pin)) {
      widget.onUnlocked();
    } else if (_pin.length == 6) {
      setState(() {
        _pin = '';
        _wrong = true;
        _fails++;
        if (_fails >= 5) _startWait();
      });
    }
  }

  void _back() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Widget _key(String label, VoidCallback onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: SizedBox(
            height: 64,
            child: OutlinedButton(
              onPressed: onTap,
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 40, color: kPrimary),
                const SizedBox(height: 12),
                const Text('Enter your PIN',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    6,
                    (i) => Container(
                      margin: const EdgeInsets.all(5),
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _pin.length ? kPrimary : Colors.grey.shade300,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 28,
                  child: _waitSeconds > 0
                      ? Text('Too many tries. Wait $_waitSeconds s',
                          style: const TextStyle(color: Color(0xFFDC2626)))
                      : _wrong
                          ? const Text('Wrong PIN',
                              style: TextStyle(color: Color(0xFFDC2626)))
                          : Text('4 to 6 digits',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey.shade500)),
                ),
                for (final row in const [
                  ['1', '2', '3'],
                  ['4', '5', '6'],
                  ['7', '8', '9'],
                ])
                  Row(children: [for (final d in row) _key(d, () => _tap(d))]),
                Row(children: [
                  const Expanded(child: SizedBox()),
                  _key('0', () => _tap('0')),
                  _key('⌫', _back),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
