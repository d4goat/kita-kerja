import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kita_kerja/controllers/auth_controller.dart';
import 'package:kita_kerja/controllers/dashboard_controller.dart';
import 'package:kita_kerja/controllers/employee_controller.dart';
import 'package:kita_kerja/controllers/salary_controller.dart';
import 'package:kita_kerja/controllers/task_controller.dart';
import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/main.dart';
import 'package:kita_kerja/models/report_model.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/attendance_repository.dart';
import 'package:kita_kerja/repositories/auth_repository.dart';
import 'package:kita_kerja/repositories/dashboard_repository.dart';
import 'package:kita_kerja/repositories/employee_repository.dart';
import 'package:kita_kerja/repositories/master_data_repository.dart';
import 'package:kita_kerja/repositories/salary_repository.dart';
import 'package:kita_kerja/repositories/task_repository.dart';
import 'package:kita_kerja/screens/dashboard_screen.dart';
import 'package:kita_kerja/screens/karyawan_form_screen.dart';
import 'package:kita_kerja/screens/karyawan_screen.dart';
import 'package:kita_kerja/screens/kehadiran_screen.dart';
import 'package:kita_kerja/screens/login_screen.dart';
import 'package:kita_kerja/screens/pekerjaan_form_screen.dart';
import 'package:kita_kerja/screens/settings_screen.dart';
import 'package:provider/provider.dart';

void main() {
  late int originalDbPort;

  setUpAll(() {
    originalDbPort = DatabaseConnection.port;
    DatabaseConnection.port = 33999;
  });

  tearDownAll(() {
    DatabaseConnection.port = originalDbPort;
  });

  group('Audit Security Fixes: Password Verification, Reset & Inactive Block', () {
    late AuthRepository authRepo;
    late EmployeeRepository empRepo;

    setUp(() {
      AuthRepository.resetFallbackData();
      EmployeeRepository.resetFallbackData();
      authRepo = AuthRepository();
      empRepo = EmployeeRepository();
    });

    test('verifyPassword validates BCrypt hashes and rejects wrong passwords', () {
      final hash = AuthRepository.hashPassword('rahasia123');
      expect(AuthRepository.isBcryptHash(hash), isTrue);
      expect(AuthRepository.verifyPassword('rahasia123', hash), isTrue);
      expect(AuthRepository.verifyPassword('salah', hash), isFalse);
      expect(AuthRepository.verifyPassword('', hash), isFalse);
      expect(AuthRepository.verifyPassword('password', r'$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi'), isTrue);
      expect(AuthRepository.verifyPassword('wrong', r'$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi'), isFalse);
      expect(AuthRepository.verifyPassword('password', 'password'), isTrue);
      expect(AuthRepository.verifyPassword('wrong', 'password'), isFalse);
    });

    test('loginUser rejects wrong password even in fallback mode', () async {
      final badUser = await authRepo.loginUser('admin@kerjakita.local', 'bukan_password');
      expect(badUser, isNull);

      final goodUser = await authRepo.loginUser('admin@kerjakita.local', 'password');
      expect(goodUser, isNotNull);
      expect(goodUser!.role, 'admin');
    });

    test('deactivated employee cannot log in and resetPasswordByEmail updates password', () async {
      // Nonaktifkan Citra (id: 3, citra@kerjakita.local)
      await empRepo.toggleEmployeeStatus(3, 'active');
      expect(EmployeeRepository.isEmailInactive('citra@kerjakita.local'), isTrue);

      await expectLater(
        () => authRepo.loginUser('citra@kerjakita.local', 'password'),
        throwsA(predicate((e) => e.toString().contains('nonaktif'))),
      );

      // Reset password untuk manager yang masih aktif
      final resetOk = await authRepo.resetPasswordByEmail(
        email: 'manager@kerjakita.local',
        newPassword: 'passwordBaru99',
      );
      expect(resetOk, isTrue);

      // Password lama ditolak, password baru diterima
      expect(await authRepo.loginUser('manager@kerjakita.local', 'password'), isNull);
      final loggedIn = await authRepo.loginUser('manager@kerjakita.local', 'passwordBaru99');
      expect(loggedIn, isNotNull);
      expect(loggedIn!.role, 'manager');
    });
  });

  group('Audit RBAC Fixes: Manager Scoping & Route Guards', () {
    setUp(() {
      DashboardRepository.resetFallbackWorkloads();
      EmployeeRepository.resetFallbackData();
      SalaryRepository.resetFallbackData();
    });

    test('Manager Dashboard scopes data to supervised team', () async {
      final dashCtrl = DashboardController();
      final manager = UserModel(
        id: 2,
        employeeId: 2,
        name: 'Budi Manager',
        email: 'manager@kerjakita.local',
        role: 'manager',
      );

      await dashCtrl.loadDashboard(manager);
      expect(dashCtrl.dashboardData, isNotNull);
      // Team Budi Manager consists of Budi (2) + Citra (3), Dedi (4), Eka (5), Fajar (6) = 5 (excludes Admin id 1)
      expect(dashCtrl.dashboardData!.totalEmployees, 5);
    });

    test('Manager SalaryController scopes salaries to supervised team', () async {
      final salCtrl = SalaryController();
      salCtrl.setSelectedMonth(9);
      salCtrl.setSelectedYear(2026);
      final manager = UserModel(
        id: 2,
        employeeId: 2,
        name: 'Budi Manager',
        email: 'manager@kerjakita.local',
        role: 'manager',
      );

      await salCtrl.loadSalaries(manager);
      final supervisedIds = EmployeeRepository.getFallbackSupervisedIds(2);
      expect(salCtrl.salaries, isNotEmpty);
      expect(
        salCtrl.salaries.every((s) => supervisedIds.contains(s.employeeId)),
        isTrue,
      );
    });

    test('MyApp.resolveGuardedRoute enforces authentication and role permissions', () {
      final auth = AuthController();

      // Unauthenticated user redirected to LoginScreen
      final unauthWidget = MyApp.resolveGuardedRoute(
        const RouteSettings(name: '/karyawan-form'),
        auth,
      );
      expect(unauthWidget, isA<LoginScreen>());

      // Manager cannot access Admin-only routes (/karyawan-form, /user-list)
      auth.loginAsRole('manager');
      expect(
        MyApp.resolveGuardedRoute(const RouteSettings(name: '/karyawan-form'), auth),
        isA<DashboardScreen>(),
      );
      expect(
        MyApp.resolveGuardedRoute(const RouteSettings(name: '/pekerjaan-form'), auth),
        isA<PekerjaanFormScreen>(),
      );

      // Employee cannot access /pekerjaan-form or /master-data
      auth.loginAsRole('employee');
      expect(
        MyApp.resolveGuardedRoute(const RouteSettings(name: '/pekerjaan-form'), auth),
        isA<KehadiranScreen>(),
      );
      expect(
        MyApp.resolveGuardedRoute(const RouteSettings(name: '/master-data'), auth),
        isA<KehadiranScreen>(),
      );

      // Admin can access /karyawan-form
      auth.loginAsRole('admin');
      expect(
        MyApp.resolveGuardedRoute(const RouteSettings(name: '/karyawan-form'), auth),
        isA<KaryawanFormScreen>(),
      );
    });

    test('EmployeeController.loadEmployees scopes to own record for employee role', () async {
      final empCtrl = EmployeeController();
      final employee = UserModel(
        id: 3,
        employeeId: 3,
        name: 'Citra Staff',
        email: 'citra@kerjakita.local',
        role: 'employee',
      );

      await empCtrl.loadEmployees(currentUser: employee);
      expect(empCtrl.employees.length, 1);
      expect(empCtrl.employees.first.id, 3);
      expect(empCtrl.employees.first.fullName, 'Citra Staff');
    });

    testWidgets('KaryawanScreen renders PROFIL SAYA card on tab 0 and SLIP GAJI on tab 1 for employee', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final auth = AuthController()..loginAsRole('employee');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => EmployeeController()),
            ChangeNotifierProvider(create: (_) => SalaryController()),
          ],
          child: const MaterialApp(
            home: KaryawanScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 6)));
      await tester.pumpAndSettle();

      // Tab 0 (PROFIL SAYA) must show profile details, not the salary table
      expect(find.text('PROFIL SAYA'), findsOneWidget);
      expect(find.text('JABATAN'), findsOneWidget);
      expect(find.text('JADWAL KERJA'), findsOneWidget);
      expect(find.text('GAJI BERSIH'), findsNothing);

      // Switch to Tab 1 (SLIP GAJI)
      await tester.tap(find.text('SLIP GAJI'));
      await tester.pump();
      await tester.runAsync(() => Future.delayed(const Duration(seconds: 6)));
      await tester.pumpAndSettle();

      expect(find.text('GAJI BERSIH'), findsOneWidget);
      expect(find.text('JADWAL KERJA'), findsNothing);
    });
  });

  group('Audit Bug Fixes #1-#8 Verification', () {
    setUp(() {
      EmployeeRepository.resetFallbackData();
      MasterDataRepository.resetFallbackData();
      TaskRepository.resetFallbackData();
    });

    test('#1 & #7: toMysqlDateTime normalizes HH:mm and clockOut rejects missing clockIn', () async {
      expect(AttendanceRepository.toMysqlDateTime('2026-09-01', '08:00'), '2026-09-01 08:00:00');
      expect(AttendanceRepository.toMysqlDateTime('2026-09-01', '2026-09-01 17:30:00'), '2026-09-01 17:30:00');
      expect(AttendanceRepository.toMysqlDateTime('2026-09-01', '-'), isNull);
      expect(AttendanceRepository.toMysqlDateTime('2026-09-01', ''), isNull);

      final attRepo = AttendanceRepository();
      final clockOutResult = await attRepo.clockOut(employeeId: 999);
      expect(clockOutResult, isFalse);
    });

    test('#3 & #6: SettingsScreen.calculateWorkingHours & MasterDataRepository fallback mutations', () async {
      expect(SettingsScreen.calculateWorkingHours('08:00:00', '17:00:00', '60'), '8.0');
      expect(SettingsScreen.calculateWorkingHours('07:00:00', '15:00:00', '60'), '7.0');
      expect(SettingsScreen.calculateWorkingHours('22:00', '06:00', '60'), '7.0');

      final masterRepo = MasterDataRepository();
      await masterRepo.updatePosition(3, 'Staff Senior', 'Staf senior', 'active');
      await masterRepo.togglePositionStatus(3, 'active');
      final positions = await masterRepo.getPositions();
      final staff = positions.firstWhere((p) => p.id == 3);
      expect(staff.name, 'Staff Senior');
      expect(staff.status, 'inactive');

      await masterRepo.updateWorkSchedule(
        id: 2,
        name: 'Shift Pagi Revisi',
        startTime: '06:30',
        endTime: '14:30',
        breakMinutes: 60,
        workingHours: 7.0,
        status: 'active',
      );
      final schedules = await masterRepo.getWorkSchedules();
      expect(schedules.firstWhere((s) => s.id == 2).name, 'Shift Pagi Revisi');
    });

    test('#4 & #5: ReportFilter.period filters report data and fallback getAttendances/getTasks scope supervisorId', () async {
      final dashRepo = DashboardRepository();
      final report7d = await dashRepo.getReportData(const ReportFilter(period: '7_days'));
      final reportAll = await dashRepo.getReportData(const ReportFilter(period: 'all'));

      expect(report7d.summaryKPIs['total_tasks'], lessThan(reportAll.summaryKPIs['total_tasks']));
      expect(report7d.lineChartData.length, lessThan(reportAll.lineChartData.length));

      final attRepo = AttendanceRepository();
      expect(await attRepo.getAttendances(supervisorId: 2), isNotEmpty);
      expect(await attRepo.getAttendances(supervisorId: 99), isEmpty);

      final taskRepo = TaskRepository();
      expect(await taskRepo.getTasks(supervisorId: 2), isNotEmpty);
      expect(await taskRepo.getTasks(supervisorId: 99), isEmpty);
    });

    test('#8: EmployeeRepository.formatNextEmployeeCode generates sequential codes', () async {
      expect(EmployeeRepository.formatNextEmployeeCode(['EMP001', 'EMP006', 'EMP010']), 'EMP011');
      final empRepo = EmployeeRepository();
      expect(await empRepo.getNextEmployeeCode(), 'EMP007');
    });

    testWidgets('#2: Edit forms render safely when selected supervisor or assignee is inactive', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final auth = AuthController()..loginAsRole('admin');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => EmployeeController()),
          ],
          child: const MaterialApp(
            home: KaryawanFormScreen(
              employeeToEdit: {
                'id': 3,
                'employee_code': 'EMP003',
                'full_name': 'Citra Staff',
                'email': 'citra@kerjakita.local',
                'phone': '081234',
                'position_id': 3,
                'department_id': 1,
                'salary_type_id': 1,
                'work_schedule_id': 1,
                'supervisor_id': 999,
                'supervisor_name': 'Eks Supervisor',
                'join_date': '2024-03-01',
                'status': 'active',
              },
            ),
          ),
        ),
      );

      for (int i = 0; i < 12; i++) {
        await tester.pump();
        if (find.textContaining('Eks Supervisor').evaluate().isNotEmpty) break;
        await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      }
      await tester.pumpAndSettle();

      expect(find.textContaining('Eks Supervisor'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => TaskController()),
          ],
          child: const MaterialApp(
            home: PekerjaanFormScreen(
              taskToEdit: {
                'id': 1,
                'category_id': 1,
                'assigned_to': 999,
                'assigned_to_name': 'Eks Karyawan',
                'employee_code': 'EMP099',
                'title': 'Tugas Lama',
                'description': 'Deskripsi',
                'priority': 'medium',
                'status': 'in_progress',
                'estimated_hours': 8.0,
                'actual_hours': 2.0,
                'start_date': '2026-09-01',
                'deadline': '2026-09-05',
              },
            ),
          ),
        ),
      );

      for (int i = 0; i < 12; i++) {
        await tester.pump();
        if (find.textContaining('Eks Karyawan (Nonaktif)').evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
      }
      await tester.pumpAndSettle();

      expect(find.textContaining('Eks Karyawan (Nonaktif)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
