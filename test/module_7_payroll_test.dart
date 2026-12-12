import 'package:flutter_test/flutter_test.dart';
import 'package:kita_kerja/controllers/salary_controller.dart';
import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/models/salary_model.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/salary_repository.dart';

void main() {
  // Arahkan koneksi ke port tertutup agar test selalu memakai data fallback,
  // bukan database MySQL milik developer.
  late int originalPort;
  setUpAll(() {
    originalPort = DatabaseConnection.port;
    DatabaseConnection.port = 1;
  });
  tearDownAll(() {
    DatabaseConnection.port = originalPort;
  });

  group('Modul 7: Kalkulasi Lembur & Gaji', () {
    test('tarif lembur memakai gaji pokok / 173 jam per bulan', () {
      expect(SalaryRepository.overtimeHourlyRate(4500000), closeTo(26011.56, 0.01));
      expect(
        SalaryRepository.calculateOvertimeAmount(90, 4500000),
        closeTo(39017.34, 0.01),
      );
      expect(SalaryRepository.calculateOvertimeAmount(0, 4500000), 0);
    });

    test('copyWith menghitung ulang gaji bersih', () {
      final salary = SalaryModel(
        id: 1,
        employeeId: 3,
        periodMonth: 9,
        periodYear: 2026,
        basicSalary: 4500000,
        overtimeAmount: 0,
        bonusAmount: 250000,
        deductionAmount: 50000,
        netSalary: 4700000,
      );

      final updated = salary.copyWith(
        basicSalary: 5000000,
        overtimeAmount: 150000,
        bonusAmount: 100000,
        deductionAmount: 50000,
        status: 'processed',
      );

      expect(updated.netSalary, 5200000);
      expect(updated.status, 'processed');
      expect(updated.basicSalary, 5000000);
    });
  });

  group('Modul 7: Generate & Ubah Payroll', () {
    setUp(() {
      SalaryRepository.resetFallbackData();
    });

    test('generatePayroll membuat draft untuk karyawan aktif dan melewati periode yang sudah ada', () async {
      final repo = SalaryRepository();

      final first = await repo.generatePayroll(month: 10, year: 2026);
      expect(first.created, 4);
      expect(first.skipped, 0);

      final salaries = await repo.getSalaries(periodMonth: 10, periodYear: 2026);
      expect(salaries, hasLength(4));
      expect(salaries.every((s) => s.status == 'draft'), isTrue);
      expect(salaries.every((s) => s.basicSalary > 0), isTrue);

      final second = await repo.generatePayroll(month: 10, year: 2026);
      expect(second.created, 0);
      expect(second.skipped, 4);
    });

    test('updateSalary menyimpan komponen dan gaji bersih baru', () async {
      final repo = SalaryRepository();
      await repo.generatePayroll(month: 10, year: 2026);

      final salaries = await repo.getSalaries(periodMonth: 10, periodYear: 2026);
      final updated = salaries.first.copyWith(
        basicSalary: 5000000,
        bonusAmount: 100000,
        status: 'processed',
        notes: 'Sudah ditinjau admin',
      );

      expect(await repo.updateSalary(updated), isTrue);

      final reloaded = await repo.getSalaries(periodMonth: 10, periodYear: 2026);
      final saved = reloaded.firstWhere((s) => s.id == updated.id);
      expect(saved.basicSalary, 5000000);
      expect(saved.bonusAmount, 100000);
      expect(saved.netSalary, 5100000);
      expect(saved.status, 'processed');
      expect(saved.notes, 'Sudah ditinjau admin');
    });
  });

  group('Modul 7: SalaryController', () {
    final admin = UserModel(
      id: 1,
      name: 'Super Admin',
      email: 'admin@kerjakita.local',
      role: 'admin',
    );

    setUp(() {
      SalaryRepository.resetFallbackData();
    });

    test('setPeriod lalu generatePayroll memuat draft pada periode terpilih', () async {
      final controller = SalaryController();

      await controller.setPeriod(10, 2026, admin);
      expect(controller.salaries, isEmpty);

      final result = await controller.generatePayroll(admin);
      expect(result.created, 4);
      expect(controller.selectedMonth, 10);
      expect(controller.selectedYear, 2026);
      expect(controller.salaries, hasLength(4));
    });
  });
}
