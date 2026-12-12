import 'package:flutter/material.dart';
import 'package:kita_kerja/core/services/audit_log_service.dart';
import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/models/salary_model.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/salary_repository.dart';

class SalaryController extends ChangeNotifier {
  final SalaryRepository _repository = SalaryRepository();

  List<SalaryModel> _salaries = [];
  List<SalaryModel> _mySalaries = [];
  bool _isLoading = false;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  int _selectedDeptId = 0;

  List<SalaryModel> get salaries => _salaries;
  List<SalaryModel> get mySalaries => _mySalaries;
  bool get isLoading => _isLoading;
  int get selectedMonth => _selectedMonth;
  int get selectedYear => _selectedYear;
  int get selectedDeptId => _selectedDeptId;

  void setSelectedMonth(int month) {
    _selectedMonth = month;
    notifyListeners();
  }

  void setSelectedYear(int year) {
    _selectedYear = year;
    notifyListeners();
  }

  void setSelectedDeptId(int deptId) {
    _selectedDeptId = deptId;
    notifyListeners();
  }

  Future<void> setPeriod(int month, int year, UserModel? currentUser) async {
    _selectedMonth = month;
    _selectedYear = year;
    await loadSalaries(currentUser);
  }

  Future<PayrollGenerationResult> generatePayroll(UserModel? currentUser) async {
    _isLoading = true;
    notifyListeners();
    try {
      final result = await _repository.generatePayroll(
        month: _selectedMonth,
        year: _selectedYear,
      );
      await loadSalaries(currentUser);
      return result;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateSalary(SalaryModel salary, UserModel? currentUser) async {
    _isLoading = true;
    notifyListeners();
    try {
      final success = await _repository.updateSalary(salary);
      if (success) {
        await AuditLogService.record(
          action: 'UPDATE',
          tableName: 'salaries',
          recordId: salary.id,
          description:
              'Mengubah nominal gaji ${salary.employeeName} periode ${salary.periodMonth}/${salary.periodYear} menjadi ${Utils.formatRupiah(salary.netSalary)}.',
        );
        await loadSalaries(currentUser);
      }
      return success;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<int> getOvertimeMinutes({
    required int employeeId,
    required int month,
    required int year,
  }) {
    return _repository.getOvertimeMinutes(
      employeeId: employeeId,
      month: month,
      year: year,
    );
  }

  Future<void> loadSalaries(UserModel? currentUser) async {
    _isLoading = true;
    notifyListeners();
    try {
      if (currentUser != null && currentUser.isEmployee) {
        _mySalaries = await _repository.getMySalaries(
          employeeId: currentUser.employeeId ?? 3,
          periodYear: _selectedYear,
        );
      } else {
        final supId = (currentUser != null && currentUser.isManager)
            ? (currentUser.employeeId ?? 2)
            : null;
        _salaries = await _repository.getSalaries(
          periodMonth: _selectedMonth,
          periodYear: _selectedYear,
          departmentId: _selectedDeptId > 0 ? _selectedDeptId : null,
          supervisorId: supId,
        );
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateSalaryStatus(int id, String status, UserModel? currentUser) async {
    _isLoading = true;
    notifyListeners();
    try {
      final success = await _repository.updateSalaryStatus(id, status);
      if (success) {
        final matches = _salaries.where((s) => s.id == id);
        final target = matches.isEmpty ? 'karyawan #$id' : matches.first.employeeName;
        await AuditLogService.record(
          action: 'UPDATE',
          tableName: 'salaries',
          recordId: id,
          description: 'Mengubah status gaji $target menjadi $status.',
        );
        await loadSalaries(currentUser);
      }
      return success;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
