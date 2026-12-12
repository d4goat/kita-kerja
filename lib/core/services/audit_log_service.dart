import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/core/utils/utils.dart';

/// Audit trail aktivitas penting. Kegagalan mencatat log tidak boleh
/// membatalkan aksi utama, jadi error selalu ditelan dan diarahkan ke fallback.
class AuditLogService {
  static int? currentUserId;
  static String? currentUserName;

  static final List<Map<String, dynamic>> _fallbackLogs = [];

  static Future<void> record({
    required String action,
    String? tableName,
    int? recordId,
    String? description,
  }) async {
    final createdAt = DateTime.now().toIso8601String().substring(0, 19);
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          '''
          INSERT INTO audit_logs (user_id, action, table_name, record_id, description)
          VALUES (:user_id, :action, :table_name, :record_id, :description)
          ''',
          {
            'user_id': currentUserId,
            'action': action,
            'table_name': tableName,
            'record_id': recordId,
            'description': description,
          },
        );
        return;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback audit log: $err');
      _fallbackLogs.insert(0, {
        'user_id': currentUserId,
        'user_name': currentUserName,
        'action': action,
        'table_name': tableName,
        'record_id': recordId,
        'description': description,
        'created_at': createdAt,
      });
      if (_fallbackLogs.length > 100) _fallbackLogs.removeLast();
    }
  }

  static Future<List<Map<String, dynamic>>> getLogs() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        final results = await connection.execute(
          '''
          SELECT a.id, a.user_id, a.action, a.table_name, a.record_id,
                 a.description, a.created_at, u.name AS user_name
          FROM audit_logs a
          LEFT JOIN users u ON a.user_id = u.id
          ORDER BY a.id DESC
          LIMIT 50
          ''',
        );
        return results.rows.map((row) => row.assoc()).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getAuditLogs: $err');
      return List<Map<String, dynamic>>.from(_fallbackLogs);
    }
  }

  static void clearSession() {
    currentUserId = null;
    currentUserName = null;
  }

  static void resetFallbackData() {
    _fallbackLogs.clear();
    clearSession();
  }
}
