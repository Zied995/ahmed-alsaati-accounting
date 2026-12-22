import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }
}

class DriveBackupFile {
  final String id;
  final String name;
  final DateTime? createdTime;
  final int sizeBytes;

  const DriveBackupFile({
    required this.id,
    required this.name,
    this.createdTime,
    this.sizeBytes = 0,
  });
}

/// خدمة النسخ الاحتياطي والاستعادة عبر Google Drive API v3
class GoogleDriveService {
  GoogleDriveService._();
  static final GoogleDriveService instance = GoogleDriveService._();

  static const _folderName = 'AhmedAlSaati_Backups';
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  GoogleSignInAccount? get currentUser => _googleSignIn.currentUser;

  Future<GoogleSignInAccount?> signIn() async {
    return await _googleSignIn.signIn();
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }

  Future<drive.DriveApi> _getApi() async {
    final account = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
    if (account == null) {
      throw Exception('يرجى تسجيل الدخول إلى حساب Google أولاً.');
    }
    final headers = await account.authHeaders;
    return drive.DriveApi(_GoogleAuthClient(headers));
  }

  Future<String> _ensureFolderId(drive.DriveApi api) async {
    final list = await api.files.list(
      q: "name = '$_folderName' and mimeType = 'application/vnd.google-apps.folder' and trashed = false",
      $fields: 'files(id,name)',
      pageSize: 5,
    );
    if (list.files != null && list.files!.isNotEmpty) {
      return list.files!.first.id!;
    }
    final folder = drive.File()
      ..name = _folderName
      ..mimeType = 'application/vnd.google-apps.folder';
    final created = await api.files.create(folder, $fields: 'id');
    return created.id!;
  }

  Future<String> uploadBackup(String jsonContent) async {
    final api = await _getApi();
    final folderId = await _ensureFolderId(api);
    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}';
    final fileName = 'ahmed-alsaati-backup-$stamp.json';

    final bytes = utf8.encode(jsonContent);
    final meta = drive.File()
      ..name = fileName
      ..parents = [folderId]
      ..mimeType = 'application/json';

    final created = await api.files.create(
      meta,
      uploadMedia: drive.Media(Stream.value(bytes), bytes.length),
      $fields: 'id,name',
    );
    return created.name ?? fileName;
  }

  Future<List<DriveBackupFile>> listBackups() async {
    final api = await _getApi();
    final folderId = await _ensureFolderId(api);
    final res = await api.files.list(
      q: "'$folderId' in parents and trashed = false and mimeType = 'application/json'",
      orderBy: 'createdTime desc',
      pageSize: 30,
      $fields: 'files(id,name,createdTime,size)',
    );
    final files = res.files ?? [];
    return files
        .map(
          (f) => DriveBackupFile(
            id: f.id!,
            name: f.name ?? 'backup.json',
            createdTime: f.createdTime,
            sizeBytes: int.tryParse(f.size ?? '0') ?? 0,
          ),
        )
        .toList();
  }

  Future<String> downloadBackup(String fileId) async {
    final api = await _getApi();
    final media = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final chunks = <int>[];
    await for (final chunk in media.stream) {
      chunks.addAll(chunk);
    }
    return utf8.decode(chunks);
  }

  Future<void> deleteBackup(String fileId) async {
    final api = await _getApi();
    await api.files.delete(fileId);
  }
}
