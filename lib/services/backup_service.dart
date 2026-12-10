import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'storage_service.dart';

// ─────────────────────────────────────────────────────────────
// Google Auth HTTP client
// ─────────────────────────────────────────────────────────────
class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _client.send(request..headers.addAll(_headers));
  }
}

// ─────────────────────────────────────────────────────────────
// BackupService
// ─────────────────────────────────────────────────────────────
class BackupService {
  static const _appFolderName = 'LandlordApp_Backups';
  static const _backupFileName = 'landlord_backup.json';

  static final _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  static GoogleSignInAccount? _currentUser;

  // ─── Sign In ──────────────────────────────────────────────
  static Future<GoogleSignInAccount?> signIn() async {
    try {
      _currentUser = await _googleSignIn.signIn();
      return _currentUser;
    } catch (e) {
      debugPrint('Google Sign-In error: $e');
      return null;
    }
  }

  static Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
  }

  static Future<GoogleSignInAccount?> get currentUser async {
    _currentUser ??= await _googleSignIn.signInSilently();
    return _currentUser;
  }

  static Future<bool> get isSignedIn async =>
      await currentUser != null;

  // ─── Drive API client ─────────────────────────────────────
  static Future<drive.DriveApi?> _getDriveApi() async {
    final user = await currentUser;
    if (user == null) return null;

    final authHeaders = await user.authHeaders;
    final authClient = _GoogleAuthClient(authHeaders);
    return drive.DriveApi(authClient);
  }

  // ─── Get or create app folder in Drive ───────────────────
  static Future<String?> _getOrCreateAppFolder(
      drive.DriveApi driveApi) async {
    // Search for existing folder
    final query =
        "name='$_appFolderName' and mimeType='application/vnd.google-apps.folder' and trashed=false";
    final result = await driveApi.files.list(
      q: query,
      spaces: 'drive',
      $fields: 'files(id, name)',
    );

    if (result.files != null && result.files!.isNotEmpty) {
      return result.files!.first.id;
    }

    // Create folder
    final folder = drive.File()
      ..name = _appFolderName
      ..mimeType = 'application/vnd.google-apps.folder';

    final created = await driveApi.files.create(folder);
    return created.id;
  }

  // ─────────────────────────────────────────────────────────
  // BACKUP — Export all data to Google Drive
  // ─────────────────────────────────────────────────────────
  static Future<BackupResult> backup() async {
    try {
      final driveApi = await _getDriveApi();
      if (driveApi == null) {
        return BackupResult.error('Not signed in to Google');
      }

      // Build JSON snapshot of all Hive data
      final data = _buildBackupJson();
      final jsonBytes = utf8.encode(jsonEncode(data));

      final folderId = await _getOrCreateAppFolder(driveApi);
      if (folderId == null) {
        return BackupResult.error('Could not create Drive folder');
      }

      // Check if backup file already exists (update) or create new
      final query =
          "name='$_backupFileName' and '$folderId' in parents and trashed=false";
      final existing = await driveApi.files.list(
        q: query,
        spaces: 'drive',
        $fields: 'files(id)',
      );

      final timestamp = DateTime.now().toIso8601String();
      final metadata = drive.File()
        ..name = _backupFileName
        ..description = 'Landlord App backup — $timestamp';

      final media = drive.Media(
        Stream.value(jsonBytes),
        jsonBytes.length,
        contentType: 'application/json',
      );

      String fileId;
      if (existing.files != null && existing.files!.isNotEmpty) {
        // Update existing
        final updated = await driveApi.files.update(
          metadata,
          existing.files!.first.id!,
          uploadMedia: media,
        );
        fileId = updated.id!;
      } else {
        // Create new
        metadata.parents = [folderId];
        final created = await driveApi.files.create(
          metadata,
          uploadMedia: media,
        );
        fileId = created.id!;
      }

      final settings = StorageService.getAppSettings();
      settings.lastBackupDate = DateTime.now();
      await StorageService.saveAppSettings(settings);

      return BackupResult.success(
        fileId: fileId,
        recordCount: _countRecords(data),
        timestamp: DateTime.now(),
      );
    } catch (e) {
      return BackupResult.error('Backup failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────
  // RESTORE — Import data from Google Drive
  // ─────────────────────────────────────────────────────────
  static Future<RestoreResult> restore() async {
    try {
      final driveApi = await _getDriveApi();
      if (driveApi == null) {
        return RestoreResult.error('Not signed in to Google');
      }

      final folderId = await _getOrCreateAppFolder(driveApi);
      if (folderId == null) {
        return RestoreResult.error('Could not access Drive folder');
      }

      final query =
          "name='$_backupFileName' and '$folderId' in parents and trashed=false";
      final result = await driveApi.files.list(
        q: query,
        spaces: 'drive',
        $fields: 'files(id, name, modifiedTime)',
      );

      if (result.files == null || result.files!.isEmpty) {
        return RestoreResult.error('No backup found in Google Drive');
      }

      final fileId = result.files!.first.id!;
      final modifiedTime = result.files!.first.modifiedTime;

      // Download backup JSON
      final media = await driveApi.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      final bytes = <int>[];
      await for (final chunk in media.stream) {
        bytes.addAll(chunk);
      }

      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final count = await _restoreFromJson(json);

      return RestoreResult.success(
        recordCount: count,
        backupDate: modifiedTime,
      );
    } catch (e) {
      return RestoreResult.error('Restore failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────
  // Also save a local JSON backup file
  // ─────────────────────────────────────────────────────────
  static Future<File> exportLocalBackup() async {
    final data = _buildBackupJson();
    final json = jsonEncode(data);
    final dir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/landlord_backup_$ts.json');
    await file.writeAsString(json);
    return file;
  }

  static Future<RestoreResult> restoreFromFile(File file) async {
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final count = await _restoreFromJson(json);
      return RestoreResult.success(recordCount: count, backupDate: null);
    } catch (e) {
      return RestoreResult.error('Restore failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────
  // Build JSON from Hive boxes
  // ─────────────────────────────────────────────────────────
  static Map<String, dynamic> _buildBackupJson() {
    final properties = StorageService.getProperties()
        .map((p) => p.toJson())
        .toList();
    final payments = StorageService.getAllPayments()
        .map((p) => p.toJson())
        .toList();
    final expenses = StorageService.getAllExpenses()
        .map((e) => e.toJson())
        .toList();
    final inspections = StorageService.getAllInspections()
        .map((i) => i.toJson())
        .toList();
    // Never put the PIN hash or lock state into a backup file.
    final settings = StorageService.getAppSettings().toJson()
      ..remove('pinHash')
      ..remove('appLockEnabled');

    return {
      'version': '2.0',
      'exportedAt': DateTime.now().toIso8601String(),
      'properties': properties,
      'payments': payments,
      'expenses': expenses,
      'inspections': inspections,
      'tenants': StorageService.getTenants().map((t) => t.toJson()).toList(),
      'leases': StorageService.getLeases().map((l) => l.toJson()).toList(),
      'deposits':
          StorageService.getDeposits().map((d) => d.toJson()).toList(),
      'settings': settings,
    };
  }

  static int _countRecords(Map<String, dynamic> data) {
    int total = 0;
    for (final key in ['properties', 'payments', 'expenses', 'inspections', 'tenants', 'leases', 'deposits']) {
      final list = data[key];
      if (list is List) total += list.length;
    }
    return total;
  }

  static Future<int> _restoreFromJson(Map<String, dynamic> json) async {
    int count = 0;
    await StorageService.restoreFromBackup(json);
    for (final key in ['properties', 'payments', 'expenses', 'inspections', 'tenants', 'leases', 'deposits']) {
      final list = json[key];
      if (list is List) count += list.length;
    }
    return count;
  }
}

// ─────────────────────────────────────────────────────────────
// Result objects
// ─────────────────────────────────────────────────────────────
class BackupResult {
  final bool success;
  final String? errorMessage;
  final String? fileId;
  final int recordCount;
  final DateTime? timestamp;

  BackupResult._({
    required this.success,
    this.errorMessage,
    this.fileId,
    this.recordCount = 0,
    this.timestamp,
  });

  factory BackupResult.success({
    required String fileId,
    required int recordCount,
    required DateTime timestamp,
  }) =>
      BackupResult._(
          success: true,
          fileId: fileId,
          recordCount: recordCount,
          timestamp: timestamp);

  factory BackupResult.error(String msg) =>
      BackupResult._(success: false, errorMessage: msg);
}

class RestoreResult {
  final bool success;
  final String? errorMessage;
  final int recordCount;
  final DateTime? backupDate;

  RestoreResult._({
    required this.success,
    this.errorMessage,
    this.recordCount = 0,
    this.backupDate,
  });

  factory RestoreResult.success(
          {required int recordCount, required DateTime? backupDate}) =>
      RestoreResult._(
          success: true,
          recordCount: recordCount,
          backupDate: backupDate);

  factory RestoreResult.error(String msg) =>
      RestoreResult._(success: false, errorMessage: msg);
}
