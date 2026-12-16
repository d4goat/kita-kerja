import 'package:flutter/material.dart';
import 'package:kita_kerja/models/dashboard_summary_model.dart';
import 'package:kita_kerja/models/report_model.dart';
import 'package:kita_kerja/models/task_model.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/repositories/dashboard_repository.dart';
import 'package:kita_kerja/repositories/task_repository.dart';

class DashboardController extends ChangeNotifier {
  final DashboardRepository _repository = DashboardRepository();
  final TaskRepository _taskRepository = TaskRepository();

  DashboardSummaryModel? _dashboardData;
  DashboardReportData? _reportData;
  ReportFilter _reportFilter = const ReportFilter();
  bool _isLoading = false;
  bool _isReportLoading = false;
  bool _isBalancing = false;

  DashboardSummaryModel? get dashboardData => _dashboardData;
  DashboardReportData? get reportData => _reportData;
  ReportFilter get reportFilter => _reportFilter;
  bool get isLoading => _isLoading;
  bool get isReportLoading => _isReportLoading;
  bool get isBalancing => _isBalancing;

  /// Daftar kandidat karyawan dengan kapasitas normal/tersedia untuk menerima pelimpahan tugas
  List<WorkloadModel> get balanceCandidates {
    final list = _dashboardData?.workloadList ?? [];
    return list.where((w) => !w.isOverload).toList();
  }

  /// Mengambil daftar tugas aktif (belum selesai) milik karyawan tertentu
  Future<List<TaskModel>> getEmployeeActiveTasks(int employeeId) async {
    try {
      final allTasks = await _taskRepository.getMyTasks(employeeId: employeeId);
      return allTasks.where((t) => t.status != 'completed').toList();
    } catch (e) {
      return [];
    }
  }

  /// Melakukan penyeimbangan beban kerja (Quick Task Balancing)
  Future<bool> rebalanceTask({
    required int taskId,
    required int fromEmployeeId,
    required int toEmployeeId,
    String? toEmployeeName,
    double? taskEstimatedHours,
    String? reason,
    UserModel? currentUser,
  }) async {
    _isBalancing = true;
    notifyListeners();
    try {
      final success = await _repository.rebalanceTask(
        taskId: taskId,
        fromEmployeeId: fromEmployeeId,
        toEmployeeId: toEmployeeId,
        toEmployeeName: toEmployeeName,
        taskEstimatedHours: taskEstimatedHours,
        reason: reason,
      );

      if (success) {
        await loadDashboard(currentUser);
      }
      return success;
    } finally {
      _isBalancing = false;
      notifyListeners();
    }
  }

  /// Menghasilkan snapshot beban kerja periodik ke tabel `workload_records`
  Future<bool> triggerWorkloadSnapshot(
    UserModel? currentUser, {
    DateTime? periodStart,
    DateTime? periodEnd,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final success = await _repository.generateWorkloadSnapshot(
        periodStart: periodStart,
        periodEnd: periodEnd,
      );
      if (success) {
        await loadDashboard(currentUser);
      }
      return success;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadDashboard(UserModel? currentUser) async {
    _isLoading = true;
    notifyListeners();
    try {
      if (currentUser != null && currentUser.isEmployee) {
        _dashboardData = await _repository.getEmployeeDashboardData(
          currentUser.employeeId ?? 3,
        );
      } else if (currentUser != null && currentUser.isManager) {
        _dashboardData = await _repository.getAdminDashboardData(
          supervisorId: currentUser.employeeId ?? 2,
        );
      } else {
        _dashboardData = await _repository.getAdminDashboardData();
      }
      // Muat juga data pelaporan analitik
      await loadReport(currentUser, notify: false);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadReport(UserModel? currentUser, {bool notify = true}) async {
    _isReportLoading = true;
    if (notify) notifyListeners();
    try {
      final empId = currentUser != null && currentUser.isEmployee
          ? (currentUser.employeeId ?? 3)
          : null;
      final supId = currentUser != null && currentUser.isManager
          ? (currentUser.employeeId ?? 2)
          : null;

      _reportData = await _repository.getReportData(
        _reportFilter,
        employeeId: empId,
        supervisorId: supId,
      );
    } finally {
      _isReportLoading = false;
      if (notify) notifyListeners();
    }
  }

  Future<void> updateFilter(ReportFilter newFilter, UserModel? currentUser) async {
    _reportFilter = newFilter;
    await loadReport(currentUser);
  }
}
