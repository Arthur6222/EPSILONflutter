import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;

class SupabaseService {
  static final SupabaseClient _client = Supabase.instance.client;

  // ─── AUTH ────────────────────────────────────────────────────────────────

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  static Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signUp(
      email: email,
      password: password,
    );
  }

  static Future<void> signOut() async {
    await _client.auth.signOut();
  }

  static User? get currentUser => _client.auth.currentUser;

  // ─── FILE UPLOAD ─────────────────────────────────────────────────────────

  /// Upload un fichier dans Supabase Storage
  /// Retourne l'URL publique du fichier uploadé
  static Future<UploadResult> uploadFile(File file) async {
    final user = currentUser;
    if (user == null) throw Exception('Utilisateur non connecté');

    final fileName = path.basename(file.path);
    final mimeType = lookupMimeType(file.path) ?? 'application/octet-stream';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final storagePath = '${user.id}/$timestamp\_$fileName';

    // Upload dans le bucket "uploads"
    await _client.storage.from('uploads').upload(
          storagePath,
          file,
          fileOptions: FileOptions(contentType: mimeType, upsert: false),
        );

    // Récupère l'URL publique
    final publicUrl =
        _client.storage.from('uploads').getPublicUrl(storagePath);

    // Enregistre les métadonnées en base de données
    await _client.from('fichiers').insert({
      'user_id': user.id,
      'nom': fileName,
      'storage_path': storagePath,
      'url': publicUrl,
      'taille': await file.length(),
      'type_mime': mimeType,
    });

    return UploadResult(url: publicUrl, fileName: fileName);
  }

  /// Récupère la liste des fichiers de l'utilisateur connecté
  static Future<List<Map<String, dynamic>>> getUserFiles() async {
    final user = currentUser;
    if (user == null) throw Exception('Utilisateur non connecté');

    final response = await _client
        .from('fichiers')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  /// Supprime un fichier
  static Future<void> deleteFile({
    required String fileId,
    required String storagePath,
  }) async {
    await _client.storage.from('uploads').remove([storagePath]);
    await _client.from('fichiers').delete().eq('id', fileId);
  }
}

class UploadResult {
  final String url;
  final String fileName;

  UploadResult({required this.url, required this.fileName});
}