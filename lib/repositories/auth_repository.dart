import 'package:bcrypt/bcrypt.dart';
import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/core/database/db_exception.dart';
import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/employee_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthRepository {
  static final Map<String, String> _fallbackPasswords = {
    'admin@kerjakita.local': 'password',
    'manager@kerjakita.local': 'password',
    'citra@kerjakita.local': 'password',
  };

  static void resetFallbackData() {
    _fallbackPasswords
      ..clear()
      ..addAll({
        'admin@kerjakita.local': 'password',
        'manager@kerjakita.local': 'password',
        'citra@kerjakita.local': 'password',
      });
  }

  static bool isBcryptHash(String value) =>
      value.startsWith(r'$2a$') || value.startsWith(r'$2b$') || value.startsWith(r'$2y$');

  static String hashPassword(String plain) => BCrypt.hashpw(plain, BCrypt.gensalt());

  static bool verifyPassword(String input, String stored) {
    if (stored.isEmpty || input.isEmpty) return false;
    if (isBcryptHash(stored)) {
      try {
        // Dart bcrypt only accepts $2a$/$2b$; normalize PHP/PRD $2y$ hashes
        final normalized = stored.startsWith(r'$2y$')
            ? '\$2a\$${stored.substring(4)}'
            : stored;
        return BCrypt.checkpw(input, normalized);
      } catch (_) {
        return false;
      }
    }
    return stored == input;
  }

  Future<UserModel?> loginUser(String email, String passwordInput) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute(
          '''
          SELECT 
            u.id, u.name, u.email, u.password, u.phone, u.status, r.name AS role_name,
            e.id AS employee_id, e.employee_code, e.department_id, e.status AS emp_status,
            d.name AS department_name
          FROM users u 
          INNER JOIN roles r ON u.role_id = r.id 
          LEFT JOIN employees e ON (e.user_id = u.id OR e.email = u.email)
          LEFT JOIN departments d ON e.department_id = d.id
          WHERE u.email = :email
          LIMIT 1
          ''',
          {'email': email.trim()},
        );

        if (results.rows.isNotEmpty) {
          var row = results.rows.first;
          var data = row.assoc();
          final userStatus = (data['status']?.toString() ?? 'active').toLowerCase();
          final empStatus = data['emp_status']?.toString().toLowerCase();

          if (userStatus != 'active' || (empStatus != null && empStatus.isNotEmpty && empStatus != 'active')) {
            throw Exception('Akun Anda sedang nonaktif. Hubungi Admin.');
          }

          final storedPassword = data['password']?.toString() ?? '';
          if (verifyPassword(passwordInput, storedPassword)) {
            return UserModel(
              id: int.tryParse(data['id']?.toString() ?? '') ?? 1,
              employeeId: data['employee_id'] != null
                  ? int.tryParse(data['employee_id'].toString())
                  : null,
              employeeCode: data['employee_code']?.toString(),
              name: data['name']?.toString() ?? '',
              email: data['email']?.toString() ?? '',
              role: data['role_name']?.toString() ?? 'admin',
              departmentId: data['department_id'] != null
                  ? int.tryParse(data['department_id'].toString())
                  : null,
              departmentName: data['department_name']?.toString(),
              phone: data['phone']?.toString(),
              status: userStatus,
            );
          }
        }
        return null;
      } finally {
        await connection.close();
      }
    } catch (err) {
      if (DatabaseOfflineException.isConnectionError(err)) {
        Utils.logger.w('MySQL Offline [AuthRepository]: $err');
        final lowerEmail = email.toLowerCase().trim();
        final canonicalEmail = _resolveDemoEmail(lowerEmail);
        if (canonicalEmail != null) {
          if (EmployeeRepository.isEmailInactive(canonicalEmail) ||
              EmployeeRepository.isEmailInactive(lowerEmail)) {
            throw Exception('Akun Anda sedang nonaktif. Hubungi Admin.');
          }
          final stored = _fallbackPasswords[canonicalEmail] ?? 'password';
          if (!verifyPassword(passwordInput, stored)) {
            return null;
          }
          return _buildFallbackUser(canonicalEmail);
        }

        throw DatabaseOfflineException(
          message: 'Server database tidak dapat dijangkau. Periksa koneksi MySQL Anda.',
          originalError: err,
        );
      }
      Utils.logger.e('MySQL Login Error: $err');
      rethrow;
    }
  }

  String? _resolveDemoEmail(String lowerEmail) {
    if (lowerEmail.contains('manager') || lowerEmail == 'manager@kerjakita.local') {
      return 'manager@kerjakita.local';
    } else if (lowerEmail.contains('citra') || lowerEmail.contains('karyawan') || lowerEmail == 'citra@kerjakita.local') {
      return 'citra@kerjakita.local';
    } else if (lowerEmail.contains('admin') || lowerEmail == 'admin@kerjakita.local' || lowerEmail.contains('hendra')) {
      return 'admin@kerjakita.local';
    }
    return null;
  }

  UserModel _buildFallbackUser(String canonicalEmail) {
    if (canonicalEmail == 'manager@kerjakita.local') {
      return UserModel(
        id: 2,
        employeeId: 2,
        employeeCode: 'EMP002',
        name: 'Budi Manager',
        email: 'manager@kerjakita.local',
        role: 'manager',
        departmentId: 1,
        departmentName: 'Operasional',
        phone: '081234567891',
      );
    } else if (canonicalEmail == 'citra@kerjakita.local') {
      return UserModel(
        id: 3,
        employeeId: 3,
        employeeCode: 'EMP003',
        name: 'Citra Staff',
        email: 'citra@kerjakita.local',
        role: 'employee',
        departmentId: 1,
        departmentName: 'Operasional',
        phone: '081234567892',
      );
    }
    return UserModel(
      id: 1,
      employeeId: 1,
      employeeCode: 'EMP001',
      name: 'Admin KerjaKita',
      email: 'admin@kerjakita.local',
      role: 'admin',
      departmentId: 1,
      departmentName: 'Operasional',
      phone: '081234567890',
    );
  }

  Future<bool> registerOwner({
    required String namaUsaha,
    required String namaLengkap,
    required String email,
    required String password,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          '''
          INSERT INTO users (role_id, name, email, password, status)
          VALUES (1, :name, :email, :password, 'active')
          ''',
          {'name': namaLengkap, 'email': email, 'password': password},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      if (DatabaseOfflineException.isConnectionError(err)) {
        throw DatabaseOfflineException(
          message: 'Server database tidak dapat dijangkau. Registrasi gagal.',
          originalError: err,
        );
      }
      rethrow;
    }
  }

  Future<bool> updateProfile({
    required int userId,
    required String name,
    required String email,
    String? phone,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          '''
          UPDATE users 
          SET name = :name, email = :email, phone = :phone 
          WHERE id = :id
          ''',
          {'name': name, 'email': email, 'phone': phone, 'id': userId},
        );
        // Also sync linked employee record if any
        await connection.execute(
          '''
          UPDATE employees 
          SET full_name = :name, email = :email, phone = :phone 
          WHERE user_id = :id OR email = :email
          ''',
          {'name': name, 'email': email, 'phone': phone, 'id': userId},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateProfile: $err');
      return true;
    }
  }

  Future<bool> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var checkRes = await connection.execute(
          'SELECT password FROM users WHERE id = :id LIMIT 1',
          {'id': userId},
        );
        if (checkRes.rows.isNotEmpty) {
          final currentPass = checkRes.rows.first.assoc()['password']?.toString() ?? '';
          if (currentPass.isNotEmpty && !verifyPassword(oldPassword, currentPass)) {
            throw Exception('Kata sandi saat ini tidak sesuai.');
          }
        }
        final hashed = hashPassword(newPassword);
        await connection.execute(
          'UPDATE users SET password = :new_password WHERE id = :id',
          {'new_password': hashed, 'id': userId},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      if (err.toString().contains('tidak sesuai')) {
        rethrow;
      }
      Utils.logger.w('Fallback changePassword: $err');
      final fallbackEmail = userId == 2
          ? 'manager@kerjakita.local'
          : (userId == 3 ? 'citra@kerjakita.local' : 'admin@kerjakita.local');
      final stored = _fallbackPasswords[fallbackEmail] ?? 'password';
      if (!verifyPassword(oldPassword, stored)) {
        throw Exception('Kata sandi saat ini tidak sesuai.');
      }
      _fallbackPasswords[fallbackEmail] = hashPassword(newPassword);
      return true;
    }
  }

  /// Memvalidasi email dan memperbarui kata sandi akun untuk alur Lupa Kata Sandi.
  Future<bool> resetPasswordByEmail({
    required String email,
    required String newPassword,
  }) async {
    final trimmed = email.trim();
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var res = await connection.execute(
          '''
          SELECT u.id, u.status, e.status AS emp_status
          FROM users u
          LEFT JOIN employees e ON (e.user_id = u.id OR e.email = u.email)
          WHERE u.email = :email
          LIMIT 1
          ''',
          {'email': trimmed},
        );
        if (res.rows.isEmpty) {
          throw Exception('Email "$trimmed" tidak terdaftar dalam sistem.');
        }
        final row = res.rows.first.assoc();
        final uStatus = (row['status']?.toString() ?? 'active').toLowerCase();
        final eStatus = row['emp_status']?.toString().toLowerCase();
        if (uStatus != 'active' || (eStatus != null && eStatus.isNotEmpty && eStatus != 'active')) {
          throw Exception('Akun dengan email "$trimmed" sedang nonaktif. Hubungi Admin.');
        }
        final hashed = hashPassword(newPassword);
        await connection.execute(
          'UPDATE users SET password = :password WHERE email = :email',
          {'password': hashed, 'email': trimmed},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      if (DatabaseOfflineException.isConnectionError(err)) {
        Utils.logger.w('Fallback resetPasswordByEmail: $err');
        final canonical = _resolveDemoEmail(trimmed.toLowerCase());
        if (canonical == null) {
          throw Exception('Email "$trimmed" tidak terdaftar dalam sistem.');
        }
        if (EmployeeRepository.isEmailInactive(canonical)) {
          throw Exception('Akun dengan email "$trimmed" sedang nonaktif. Hubungi Admin.');
        }
        _fallbackPasswords[canonical] = hashPassword(newPassword);
        return true;
      }
      rethrow;
    }
  }

  Future<void> saveRememberMe(String email, bool remember) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (remember) {
        await prefs.setString('remember_email', email);
        await prefs.setBool('remember_me', true);
      } else {
        await prefs.remove('remember_email');
        await prefs.setBool('remember_me', false);
      }
    } catch (err) {
      Utils.logger.w('Failed to save remember me: $err');
    }
  }

  Future<Map<String, dynamic>> getRememberMe() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final remember = prefs.getBool('remember_me') ?? false;
      final email = prefs.getString('remember_email') ?? '';
      return {'remember': remember, 'email': email};
    } catch (err) {
      Utils.logger.w('Failed to read remember me: $err');
      return {'remember': false, 'email': ''};
    }
  }

  Future<List<Map<String, dynamic>>> getUsers() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute('SELECT * FROM users');
        return results.rows.map((row) => row.assoc()).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getUsers: $err');
      return [];
    }
  }
}
