import 'package:flutter_test/flutter_test.dart';
import 'package:kita_kerja/controllers/auth_controller.dart';
import 'package:kita_kerja/controllers/employee_controller.dart';
import 'package:kita_kerja/controllers/master_data_controller.dart';
import 'package:kita_kerja/controllers/salary_controller.dart';
import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/core/services/audit_log_service.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/master_data_repository.dart';
import 'package:kita_kerja/repositories/salary_repository.dart';

void main() {
  late int originalPort;

  setUpAll(() {
    originalPort = DatabaseConnection.port;
    DatabaseConnection.port = 1;
  });

  tearDownAll(() {
    DatabaseConnection.port = originalPort;
  });

  group('Modul 8: Proteksi Hapus Data Master', () {
    test('jumlah pemakai dihitung dari relasi karyawan dan pekerjaan', () async {
      final repo = MasterDataRepository();

      final positions = await repo.getPositions();
      final staff = positions.firstWhere((p) => p.name == 'Staff');
      expect(staff.usedCount, 4);

      final categories = await repo.getJobCategories();
      final administration = categories.firstWhere((c) => c.name == 'Administrasi');
      expect(administration.usedCount, 2);

      final salaryTypes = await repo.getSalaryTypes();
      expect(salaryTypes.firstWhere((s) => s.name == 'Harian').usedCount, 0);
    });

    test('data master yang sudah dipakai tidak dapat dihapus permanen', () async {
      final repo = MasterDataRepository();

      final deleted = await repo.deleteMasterItem(table: 'positions', id: 3);

      expect(deleted, isFalse);
      final positions = await repo.getPositions();
      expect(positions.any((p) => p.id == 3), isTrue);
    });

    test('data master tanpa referensi dapat dihapus permanen', () async {
      final repo = MasterDataRepository();
      await repo.addSalaryType('Harian Test', 'Jenis gaji tanpa karyawan');
      final added = (await repo.getSalaryTypes()).lastWhere((s) => s.name == 'Harian Test');

      final deleted = await repo.deleteMasterItem(table: 'salary_types', id: added.id);

      expect(deleted, isTrue);
      final salaryTypes = await repo.getSalaryTypes();
      expect(salaryTypes.any((s) => s.id == added.id), isFalse);
    });

    test('controller mengekspos tabel aktif dan menolak hapus data terpakai', () async {
      final controller = MasterDataController();
      controller.setSelectedTab(0);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.currentTable, 'positions');
      expect(controller.usageUnit, 'karyawan');
      expect(await controller.deleteItem(3), isFalse);
      expect(controller.currentItems.any((item) => item['id'] == 3), isTrue);
    });
  });

  group('Modul 9: Audit Trail', () {
    setUp(() {
      AuditLogService.resetFallbackData();
      SalaryRepository.resetFallbackData();
    });

    test('AuditLogService mencatat aktivitas walau database offline', () async {
      AuditLogService.currentUserId = 1;
      AuditLogService.currentUserName = 'Admin KerjaKita';

      await AuditLogService.record(
        action: 'UPDATE',
        tableName: 'salaries',
        recordId: 9,
        description: 'Mengubah nominal gaji Citra Staff.',
      );

      final logs = await AuditLogService.getLogs();
      expect(logs, hasLength(1));
      expect(logs.first['action'], 'UPDATE');
      expect(logs.first['table_name'], 'salaries');
      expect(logs.first['user_name'], 'Admin KerjaKita');
      expect(logs.first['description'], contains('Citra Staff'));
    });

    test('login dan logout tercatat serta sesi audit dibersihkan', () async {
      final auth = AuthController();

      final user = await auth.login('admin@kerjakita.local', 'password');
      expect(user, isNotNull);
      expect(AuditLogService.currentUserId, user!.id);

      await auth.logout();
      expect(AuditLogService.currentUserId, isNull);

      final logs = await AuditLogService.getLogs();
      expect(logs.map((log) => log['action']), containsAll(['LOGIN', 'LOGOUT']));
    });

    test('perubahan nominal gaji tercatat di audit log', () async {
      final admin = UserModel(
        id: 1,
        name: 'Admin KerjaKita',
        email: 'admin@kerjakita.local',
        role: 'admin',
      );
      AuditLogService.currentUserId = admin.id;
      AuditLogService.currentUserName = admin.name;

      final controller = SalaryController();
      await controller.setPeriod(10, 2026, admin);
      await controller.generatePayroll(admin);

      final target = controller.salaries.first.copyWith(
        bonusAmount: 250000,
        status: 'processed',
      );
      expect(await controller.updateSalary(target, admin), isTrue);

      final logs = await AuditLogService.getLogs();
      expect(logs.any((log) => log['table_name'] == 'salaries'), isTrue);
      expect(logs.first['action'], 'UPDATE');
      expect(logs.first['description'], contains('nominal gaji'));
    });

    test('deaktivasi karyawan tercatat di audit log', () async {
      AuditLogService.currentUserId = 1;
      AuditLogService.currentUserName = 'Admin KerjaKita';

      final controller = EmployeeController();
      await controller.loadEmployees();
      expect(await controller.toggleEmployeeStatus(3, 'active'), isTrue);

      final logs = await AuditLogService.getLogs();
      expect(logs.first['action'], 'DEACTIVATE');
      expect(logs.first['table_name'], 'employees');
      expect(logs.first['description'], contains('Citra Staff'));
    });
  });
}
