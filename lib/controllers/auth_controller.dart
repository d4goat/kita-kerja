import 'package:flutter/material.dart';
import 'package:kita_kerja/core/services/audit_log_service.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/auth_repository.dart';

class AuthController extends ChangeNotifier {
  final AuthRepository _repository = AuthRepository();

  bool _isVerified = false;
  UserModel? _currentUser;
  bool _isLoading = false;

  bool get isVerified => _isVerified;
  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;

  bool get isAdmin => _currentUser == null || _currentUser!.isAdmin;
  bool get isManager => _currentUser != null && _currentUser!.isManager;
  bool get isEmployee => _currentUser != null && _currentUser!.isEmployee;

  String get initialRouteForRole {
    if (isEmployee) {
      return '/kehadiran';
    } else if (isManager) {
      return '/pekerjaan';
    } else {
      return '/dashboard';
    }
  }

  void loginSuccess(UserModel user) {
    _isVerified = true;
    _currentUser = user;
    AuditLogService.currentUserId = user.id;
    AuditLogService.currentUserName = user.name;
    notifyListeners();
  }

  Future<UserModel?> login(String email, String password) async {
    _isLoading = true;
    notifyListeners();
    try {
      final user = await _repository.loginUser(email, password);
      if (user != null) {
        _isVerified = true;
        _currentUser = user;
        AuditLogService.currentUserId = user.id;
        AuditLogService.currentUserName = user.name;
        await AuditLogService.record(
          action: 'LOGIN',
          tableName: 'users',
          recordId: user.id,
          description: 'Login sebagai ${user.role}.',
        );
      }
      return user;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> registerOwner({
    required String namaUsaha,
    required String namaLengkap,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      return await _repository.registerOwner(
        namaUsaha: namaUsaha,
        namaLengkap: namaLengkap,
        email: email,
        password: password,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<Map<String, dynamic>>> getUsers() async {
    return await _repository.getUsers();
  }

  void loginAsRole(String role) {
    _isVerified = true;
    if (role == 'manager' || role == 'supervisor') {
      _currentUser = UserModel(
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
    } else if (role == 'employee' || role == 'karyawan' || role == 'staff') {
      _currentUser = UserModel(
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
    } else {
      _currentUser = UserModel(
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
    AuditLogService.currentUserId = _currentUser!.id;
    AuditLogService.currentUserName = _currentUser!.name;
    notifyListeners();
  }

  Future<void> logout() async {
    if (_currentUser != null) {
      await AuditLogService.record(
        action: 'LOGOUT',
        tableName: 'users',
        recordId: _currentUser!.id,
        description: 'Logout dari aplikasi.',
      );
    }
    AuditLogService.clearSession();
    _isVerified = false;
    _currentUser = null;
    notifyListeners();
  }

  Future<bool> updateProfile({
    required String name,
    required String email,
    String? phone,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      if (_currentUser != null) {
        await _repository.updateProfile(
          userId: _currentUser!.id,
          name: name,
          email: email,
          phone: phone,
        );
        _currentUser = _currentUser!.copyWith(
          name: name,
          email: email,
          phone: phone,
        );
      }
      return true;
    } catch (err) {
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      if (_currentUser != null) {
        return await _repository.changePassword(
          userId: _currentUser!.id,
          oldPassword: oldPassword,
          newPassword: newPassword,
        );
      }
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resetPasswordByEmail({
    required String email,
    required String newPassword,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final ok = await _repository.resetPasswordByEmail(
        email: email,
        newPassword: newPassword,
      );
      if (ok) {
        await AuditLogService.record(
          action: 'UPDATE',
          tableName: 'users',
          description: 'Mengatur ulang kata sandi untuk email ${email.trim()}.',
        );
      }
      return ok;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveRememberMe(String email, bool remember) async {
    await _repository.saveRememberMe(email, remember);
  }

  Future<Map<String, dynamic>> loadRememberMe() async {
    return await _repository.getRememberMe();
  }
}
