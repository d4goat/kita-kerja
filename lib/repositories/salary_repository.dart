import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/models/salary_model.dart';
import 'package:kita_kerja/repositories/employee_repository.dart';

class SalaryRepository {
  static final List<SalaryModel> _fallbackSalaries = _seedSalaries();

  /// Tarif lembur per jam memakai konvensi bulanan Indonesia: gaji pokok / 173.
  /// shortcut: 173 jam/bulan, ganti bila perusahaan punya tarif lembur sendiri.
  static const double overtimeHoursPerMonth = 173.0;

  static double overtimeHourlyRate(double basicSalary) =>
      basicSalary / overtimeHoursPerMonth;

  static double calculateOvertimeAmount(int overtimeMinutes, double basicSalary) =>
      overtimeHourlyRate(basicSalary) * (overtimeMinutes / 60.0);

  static List<SalaryModel> _seedSalaries() => [
    SalaryModel(
      id: 1,
      employeeId: 3,
      employeeName: 'Citra Staff',
      employeeCode: 'EMP003',
      departmentName: 'Operasional',
      salaryTypeName: 'Bulanan',
      periodMonth: 9,
      periodYear: 2026,
      basicSalary: 4500000.0,
      overtimeAmount: 0.0,
      bonusAmount: 250000.0,
      deductionAmount: 50000.0,
      netSalary: 4700000.0,
      status: 'processed',
      notes: 'Gaji September 2026',
    ),
    SalaryModel(
      id: 2,
      employeeId: 4,
      employeeName: 'Dedi Staff',
      employeeCode: 'EMP004',
      departmentName: 'Pemasaran',
      salaryTypeName: 'Bulanan',
      periodMonth: 9,
      periodYear: 2026,
      basicSalary: 4500000.0,
      overtimeAmount: 0.0,
      bonusAmount: 100000.0,
      deductionAmount: 0.0,
      netSalary: 4600000.0,
      status: 'draft',
      notes: 'Menunggu approval',
    ),
    SalaryModel(
      id: 3,
      employeeId: 5,
      employeeName: 'Eka Staff',
      employeeCode: 'EMP005',
      departmentName: 'Teknologi',
      salaryTypeName: 'Bulanan',
      periodMonth: 9,
      periodYear: 2026,
      basicSalary: 5000000.0,
      overtimeAmount: 150000.0,
      bonusAmount: 300000.0,
      deductionAmount: 100000.0,
      netSalary: 5350000.0,
      status: 'paid',
      notes: 'Sudah ditransfer',
    ),
    SalaryModel(
      id: 4,
      employeeId: 6,
      employeeName: 'Fajar Staff',
      employeeCode: 'EMP006',
      departmentName: 'Teknologi',
      salaryTypeName: 'Kontrak',
      periodMonth: 9,
      periodYear: 2026,
      basicSalary: 4000000.0,
      overtimeAmount: 0.0,
      bonusAmount: 0.0,
      deductionAmount: 0.0,
      netSalary: 4000000.0,
      status: 'draft',
      notes: 'Kontrak',
    ),
  ];

  Future<List<SalaryModel>> getSalaries({
    int periodMonth = 9,
    int periodYear = 2026,
    int? departmentId,
    int? supervisorId,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        Map<String, dynamic> params = {'month': periodMonth, 'year': periodYear};
        List<String> conditions = ['s.period_month = :month', 's.period_year = :year'];
        String joinSup = '';

        if (departmentId != null && departmentId > 0) {
          conditions.add('e.department_id = :dept_id');
          params['dept_id'] = departmentId;
        }

        if (supervisorId != null && supervisorId > 0) {
          joinSup = 'LEFT JOIN employee_supervisors es ON e.id = es.employee_id';
          conditions.add('(es.supervisor_id = :sup_id OR e.id = :sup_id)');
          params['sup_id'] = supervisorId;
        }

        String whereClause = 'WHERE ${conditions.join(" AND ")}';
        String query = '''
          SELECT DISTINCT
            s.id, s.employee_id, s.period_month, s.period_year,
            s.basic_salary, s.overtime_amount, s.bonus_amount, s.deduction_amount, s.net_salary, s.status, s.notes,
            e.full_name AS employee_name, e.employee_code,
            d.name AS department_name,
            st.name AS salary_type_name
          FROM salaries s
          INNER JOIN employees e ON s.employee_id = e.id
          INNER JOIN departments d ON e.department_id = d.id
          INNER JOIN salary_types st ON e.salary_type_id = st.id
          $joinSup
          $whereClause
          ORDER BY s.id ASC
        ''';

        var results = await connection.execute(query, params);
        return results.rows.map((row) => SalaryModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('MySQL Salaries Fallback: $err');
      final supervisedIds = (supervisorId != null && supervisorId > 0)
          ? EmployeeRepository.getFallbackSupervisedIds(supervisorId)
          : null;
      return _fallbackSalaries.where((s) {
        bool m = s.periodMonth == periodMonth && s.periodYear == periodYear;
        bool supMatch = supervisedIds == null || supervisedIds.contains(s.employeeId);
        return m && supMatch;
      }).toList();
    }
  }

  Future<List<SalaryModel>> getMySalaries({
    required int employeeId,
    int? periodYear,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        Map<String, dynamic> params = {'employee_id': employeeId};
        List<String> conditions = ['s.employee_id = :employee_id'];

        if (periodYear != null) {
          conditions.add('s.period_year = :year');
          params['year'] = periodYear;
        }

        String whereClause = 'WHERE ${conditions.join(" AND ")}';
        String query = '''
          SELECT 
            s.id, s.employee_id, s.period_month, s.period_year,
            s.basic_salary, s.overtime_amount, s.bonus_amount, s.deduction_amount, s.net_salary, s.status, s.notes,
            e.full_name AS employee_name, e.employee_code,
            d.name AS department_name,
            st.name AS salary_type_name
          FROM salaries s
          INNER JOIN employees e ON s.employee_id = e.id
          INNER JOIN departments d ON e.department_id = d.id
          INNER JOIN salary_types st ON e.salary_type_id = st.id
          $whereClause
          ORDER BY s.period_year DESC, s.period_month DESC
        ''';

        var results = await connection.execute(query, params);
        return results.rows.map((row) => SalaryModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('MySQL MySalaries Fallback: $err');
      return _fallbackSalaries.where((s) => s.employeeId == employeeId).toList();
    }
  }

  Future<bool> updateSalaryStatus(int id, String status) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'UPDATE salaries SET status = :status WHERE id = :id',
          {'id': id, 'status': status},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateSalaryStatus: $err');
      final index = _fallbackSalaries.indexWhere((s) => s.id == id);
      if (index >= 0) {
        _fallbackSalaries[index] = _fallbackSalaries[index].copyWith(status: status);
      }
      return true;
    }
  }

  Future<bool> updateSalary(SalaryModel salary) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          '''
          UPDATE salaries SET
            basic_salary = :basic_salary,
            overtime_amount = :overtime_amount,
            bonus_amount = :bonus_amount,
            deduction_amount = :deduction_amount,
            status = :status,
            notes = :notes
          WHERE id = :id
          ''',
          {
            'id': salary.id,
            'basic_salary': salary.basicSalary,
            'overtime_amount': salary.overtimeAmount,
            'bonus_amount': salary.bonusAmount,
            'deduction_amount': salary.deductionAmount,
            'status': salary.status,
            'notes': salary.notes,
          },
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateSalary: $err');
      final index = _fallbackSalaries.indexWhere((s) => s.id == salary.id);
      if (index >= 0) _fallbackSalaries[index] = salary;
      return true;
    }
  }

  Future<int> getOvertimeMinutes({
    required int employeeId,
    required int month,
    required int year,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        final results = await connection.execute(
          '''
          SELECT COALESCE(SUM(overtime_minutes), 0) AS total
          FROM attendances
          WHERE employee_id = :employee_id
            AND MONTH(attendance_date) = :month
            AND YEAR(attendance_date) = :year
          ''',
          {'employee_id': employeeId, 'month': month, 'year': year},
        );
        if (results.rows.isEmpty) return 0;
        return int.tryParse(
              results.rows.first.assoc()['total']?.toString() ?? '',
            ) ??
            0;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getOvertimeMinutes: $err');
      return 0;
    }
  }

  Future<PayrollGenerationResult> generatePayroll({
    required int month,
    required int year,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        final employees = await connection.execute(
          "SELECT id FROM employees WHERE status = 'active' ORDER BY id ASC",
        );
        final existing = await connection.execute(
          'SELECT employee_id FROM salaries WHERE period_month = :month AND period_year = :year',
          {'month': month, 'year': year},
        );
        final existingIds = existing.rows
            .map((row) => int.tryParse(row.assoc()['employee_id']?.toString() ?? '') ?? 0)
            .toSet();

        int created = 0;
        int skipped = 0;

        for (final row in employees.rows) {
          final employeeId = int.tryParse(row.assoc()['id']?.toString() ?? '') ?? 0;
          if (employeeId == 0) continue;
          if (existingIds.contains(employeeId)) {
            skipped++;
            continue;
          }

          final last = await connection.execute(
            '''
            SELECT basic_salary FROM salaries
            WHERE employee_id = :employee_id
            ORDER BY period_year DESC, period_month DESC
            LIMIT 1
            ''',
            {'employee_id': employeeId},
          );
          final basic = last.rows.isEmpty
              ? 0.0
              : double.tryParse(last.rows.first.assoc()['basic_salary']?.toString() ?? '') ?? 0.0;

          final overtime = await connection.execute(
            '''
            SELECT COALESCE(SUM(overtime_minutes), 0) AS total
            FROM attendances
            WHERE employee_id = :employee_id
              AND MONTH(attendance_date) = :month
              AND YEAR(attendance_date) = :year
            ''',
            {'employee_id': employeeId, 'month': month, 'year': year},
          );
          final overtimeMinutes = overtime.rows.isEmpty
              ? 0
              : int.tryParse(overtime.rows.first.assoc()['total']?.toString() ?? '') ?? 0;

          await connection.execute(
            '''
            INSERT INTO salaries
              (employee_id, period_month, period_year, basic_salary, overtime_amount,
               bonus_amount, deduction_amount, status, notes)
            VALUES
              (:employee_id, :month, :year, :basic_salary, :overtime_amount,
               0, 0, 'draft', :notes)
            ''',
            {
              'employee_id': employeeId,
              'month': month,
              'year': year,
              'basic_salary': basic,
              'overtime_amount': calculateOvertimeAmount(overtimeMinutes, basic),
              'notes': 'Dibuat otomatis dari presensi',
            },
          );
          created++;
        }

        return PayrollGenerationResult(created: created, skipped: skipped);
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback generatePayroll: $err');
      return _generateFallbackPayroll(month, year);
    }
  }

  PayrollGenerationResult _generateFallbackPayroll(int month, int year) {
    final existingIds = _fallbackSalaries
        .where((s) => s.periodMonth == month && s.periodYear == year)
        .map((s) => s.employeeId)
        .toSet();

    final latestByEmployee = <int, SalaryModel>{};
    for (final salary in _fallbackSalaries) {
      final previous = latestByEmployee[salary.employeeId];
      if (previous == null ||
          salary.periodYear > previous.periodYear ||
          (salary.periodYear == previous.periodYear &&
              salary.periodMonth > previous.periodMonth)) {
        latestByEmployee[salary.employeeId] = salary;
      }
    }

    int created = 0;
    int skipped = 0;
    latestByEmployee.forEach((employeeId, latest) {
      if (existingIds.contains(employeeId)) {
        skipped++;
        return;
      }
      _fallbackSalaries.add(
        SalaryModel(
          id: _fallbackSalaries.length + 1,
          employeeId: employeeId,
          employeeName: latest.employeeName,
          employeeCode: latest.employeeCode,
          departmentName: latest.departmentName,
          salaryTypeName: latest.salaryTypeName,
          periodMonth: month,
          periodYear: year,
          basicSalary: latest.basicSalary,
          netSalary: latest.basicSalary,
          status: 'draft',
          notes: 'Dibuat otomatis dari presensi',
        ),
      );
      created++;
    });

    return PayrollGenerationResult(created: created, skipped: skipped);
  }

  static void resetFallbackData() {
    _fallbackSalaries
      ..clear()
      ..addAll(_seedSalaries());
  }
}

class PayrollGenerationResult {
  final int created;
  final int skipped;

  const PayrollGenerationResult({required this.created, required this.skipped});
}
