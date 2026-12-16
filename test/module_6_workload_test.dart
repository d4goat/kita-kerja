import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_kerja/controllers/dashboard_controller.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/models/workload_model.dart';
import 'package:kita_kerja/repositories/dashboard_repository.dart';
import 'package:kita_kerja/repositories/task_repository.dart';
import 'package:kita_kerja/widgets/quick_task_balancing_dialog.dart';

void main() {
  group('Modul 6: Model & Repository Beban Kerja (workload_records)', () {
    late DashboardRepository dashboardRepo;
    late TaskRepository taskRepo;

    setUp(() {
      DashboardRepository.resetFallbackWorkloads();
      TaskRepository.resetFallbackData();
      dashboardRepo = DashboardRepository();
      taskRepo = TaskRepository();
    });

    test('WorkloadModel serialization, status helpers, and capacity calculation', () {
      final model = WorkloadModel(
        id: 1,
        employeeId: 4,
        employeeName: 'Dedi Staff',
        employeeCode: 'EMP004',
        departmentName: 'Pemasaran',
        capacityHours: 160.0,
        assignedHours: 180.0,
        actualHours: 90.0,
        percentage: 112.5,
        status: 'overload',
        periodStart: '2026-09-01',
        periodEnd: '2026-09-30',
      );

      expect(model.isOverload, isTrue);
      expect(model.isUnderload, isFalse);
      expect(model.isNormal, isFalse);
      expect(model.availableCapacityHours, 0.0);
      expect(model.percentageText, '112,5%');
      expect(model.statusLabel, 'Kelebihan Beban');

      final map = model.toMap();
      expect(map['employee_id'], 4);
      expect(map['workload_percentage'], 112.5);
      expect(map['status'], 'overload');

      final fromMap = WorkloadModel.fromMap(map);
      expect(fromMap.employeeName, 'Dedi Staff');
      expect(fromMap.percentage, 112.5);
      expect(fromMap.isOverload, isTrue);
    });

    test('generateWorkloadSnapshot generates snapshot records and updates period', () async {
      final success = await dashboardRepo.generateWorkloadSnapshot(
        periodStart: DateTime(2026, 9, 1),
        periodEnd: DateTime(2026, 9, 30),
      );

      expect(success, isTrue);

      final records = await dashboardRepo.getWorkloadRecords();
      expect(records, isNotEmpty);
      expect(records.first.periodStart, contains('2026-09'));
      expect(records.first.periodEnd, contains('2026-09'));
    });

    test('rebalanceTask transfers task from overloaded employee to available employee', () async {
      // Dedi (4) memiliki 180j (112.5% [overload]), Fajar (6) memiliki 60j (37.5% [underload])
      final initialRecords = await dashboardRepo.getWorkloadRecords();
      final dediBefore = initialRecords.firstWhere((w) => w.employeeId == 4);
      final fajarBefore = initialRecords.firstWhere((w) => w.employeeId == 6);

      expect(dediBefore.isOverload, isTrue);
      expect(fajarBefore.percentage, 37.5);

      // Lakukan rebalance task 2 (est: 20 jam) dari Dedi ke Fajar
      final success = await dashboardRepo.rebalanceTask(
        taskId: 2,
        fromEmployeeId: 4,
        toEmployeeId: 6,
        toEmployeeName: 'Fajar Staff',
        taskEstimatedHours: 20.0,
        reason: 'Optimalisasi sprint pemasaran',
      );

      expect(success, isTrue);

      // Verifikasi jam berkurang pada Dedi dan bertambah pada Fajar
      final updatedRecords = await dashboardRepo.getWorkloadRecords();
      final dediAfter = updatedRecords.firstWhere((w) => w.employeeId == 4);
      final fajarAfter = updatedRecords.firstWhere((w) => w.employeeId == 6);

      expect(dediAfter.assignedHours, 160.0);
      expect(dediAfter.percentage, 100.0);
      expect(dediAfter.isOverload, isFalse); // Sekarang normal, tidak overload lagi!

      expect(fajarAfter.assignedHours, 80.0);
      expect(fajarAfter.percentage, 50.0);

      // Verifikasi penugasan task di TaskRepository juga diperbarui
      final tasks = await taskRepo.getTasks();
      final task2 = tasks.firstWhere((t) => t.id == 2);
      expect(task2.assignedTo, 6);
    });
  });

  group('Modul 6: DashboardController Task Balancing Integration', () {
    late DashboardController controller;
    final adminUser = UserModel(
      id: 1,
      name: 'Super Admin',
      email: 'admin@kitakerja.id',
      role: 'admin',
    );

    setUp(() {
      DashboardRepository.resetFallbackWorkloads();
      TaskRepository.resetFallbackData();
      controller = DashboardController();
    });

    test('loadDashboard loads workloads and detects overloaded employee', () async {
      await controller.loadDashboard(adminUser);

      expect(controller.dashboardData, isNotNull);
      expect(controller.dashboardData!.workloadList, isNotEmpty);
      expect(controller.dashboardData!.overloadedEmployee, isNotNull);
      expect(controller.dashboardData!.overloadedEmployee!.employeeId, 4);

      // Candidates harus mengecualikan yang overload
      final candidates = controller.balanceCandidates;
      expect(candidates.every((w) => !w.isOverload), isTrue);
    });

    test('controller rebalanceTask refreshes dashboard and clears overload alert', () async {
      await controller.loadDashboard(adminUser);
      expect(controller.dashboardData!.overloadedEmployee, isNotNull);

      // Jalankan rebalance dari Dedi (4) ke Fajar (6)
      final ok = await controller.rebalanceTask(
        taskId: 2,
        fromEmployeeId: 4,
        toEmployeeId: 6,
        toEmployeeName: 'Fajar Staff',
        taskEstimatedHours: 20.0,
        currentUser: adminUser,
      );

      expect(ok, isTrue);
      expect(controller.dashboardData, isNotNull);

      // Karena Dedi turun dari 112.5% ke 100%, status overload teratasi
      expect(controller.dashboardData!.overloadedEmployee, isNull);
    });
  });

  group('Modul 6: QuickTaskBalancingDialog Widget Test', () {
    testWidgets('QuickTaskBalancingDialog renders candidate info, simulator, and inputs', (WidgetTester tester) async {
      DashboardRepository.resetFallbackWorkloads();
      TaskRepository.resetFallbackData();
      final controller = DashboardController();

      final source = WorkloadModel(
        id: 2,
        employeeId: 4,
        employeeName: 'Dedi Staff',
        employeeCode: 'EMP004',
        departmentName: 'Pemasaran',
        capacityHours: 160.0,
        assignedHours: 180.0,
        actualHours: 90.0,
        percentage: 112.5,
        status: 'overload',
      );

      final candidate = WorkloadModel(
        id: 4,
        employeeId: 6,
        employeeName: 'Fajar Staff',
        employeeCode: 'EMP006',
        departmentName: 'Teknologi',
        capacityHours: 160.0,
        assignedHours: 60.0,
        actualHours: 20.0,
        percentage: 37.5,
        status: 'underload',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuickTaskBalancingDialog(
              sourceEmployee: source,
              candidateEmployees: [source, candidate],
              controller: controller,
            ),
          ),
        ),
      );

      // Verifikasi komponen dialog
      expect(find.text('PENYEIMBANGAN BEBAN KERJA'), findsOneWidget);
      expect(find.textContaining('Dedi Staff'), findsWidgets);
      expect(find.text('KARYAWAN KELEBIHAN BEBAN (SUMBER)'), findsOneWidget);
      expect(find.text('PILIH PEKERJAAN YANG DIALIHKAN'), findsOneWidget);
      expect(find.text('PILIH KARYAWAN PENERIMA (KAPASITAS TERSEDIA)'), findsOneWidget);
      expect(find.text('Terapkan Penyeimbangan'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);
    });
  });
}
