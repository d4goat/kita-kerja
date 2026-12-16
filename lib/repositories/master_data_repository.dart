import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/core/database/koneksi.dart';
import 'package:kita_kerja/models/master_data_model.dart';

class MasterDataRepository {
  static void _updateFallbackById<T>(
    List<T> list,
    int Function(T) getId,
    int id,
    T Function(T old) transform,
  ) {
    final idx = list.indexWhere((e) => getId(e) == id);
    if (idx >= 0) list[idx] = transform(list[idx]);
  }

  static void resetFallbackData() {
    _fallbackPositions
      ..clear()
      ..addAll(_seedPositions());
    _fallbackDepartments
      ..clear()
      ..addAll(_seedDepartments());
    _fallbackJobCategories
      ..clear()
      ..addAll(_seedJobCategories());
    _fallbackSalaryTypes
      ..clear()
      ..addAll(_seedSalaryTypes());
    _fallbackWorkSchedules
      ..clear()
      ..addAll(_seedWorkSchedules());
  }

  // --- Positions ---
  static List<PositionModel> _seedPositions() => [
    PositionModel(id: 1, name: 'Owner', description: 'Pemilik usaha', usedCount: 1),
    PositionModel(id: 2, name: 'Supervisor', description: 'Pengawas tim', usedCount: 1),
    PositionModel(id: 3, name: 'Staff', description: 'Staf pelaksana', usedCount: 4),
  ];

  static final List<PositionModel> _fallbackPositions = _seedPositions();

  Future<List<PositionModel>> getPositions() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute('''
          SELECT p.*,
            (SELECT COUNT(*) FROM employees e WHERE e.position_id = p.id) AS used_count
          FROM positions p
          ORDER BY p.id ASC
        ''');
        return results.rows.map((row) => PositionModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getPositions: $err');
      return _fallbackPositions;
    }
  }

  Future<bool> addPosition(String name, String description) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'INSERT INTO positions (name, description, status) VALUES (:name, :description, :status)',
          {'name': name, 'description': description, 'status': 'active'},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback addPosition: $err');
      _fallbackPositions.add(PositionModel(id: _fallbackPositions.length + 1, name: name, description: description));
      return true;
    }
  }

  Future<bool> updatePosition(int id, String name, String description, String status) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'UPDATE positions SET name = :name, description = :description, status = :status WHERE id = :id',
          {'name': name, 'description': description, 'status': status, 'id': id},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updatePosition: $err');
      _updateFallbackById<PositionModel>(_fallbackPositions, (e) => e.id, id, (old) => PositionModel(
        id: old.id, name: name, description: description, status: status, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  Future<bool> togglePositionStatus(int id, String currentStatus) async {
    final next = currentStatus == 'active' ? 'inactive' : 'active';
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute('UPDATE positions SET status = :status WHERE id = :id', {'status': next, 'id': id});
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback togglePositionStatus: $err');
      _updateFallbackById<PositionModel>(_fallbackPositions, (e) => e.id, id, (old) => PositionModel(
        id: old.id, name: old.name, description: old.description, status: next, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  // --- Departments ---
  static List<DepartmentModel> _seedDepartments() => [
    DepartmentModel(id: 1, name: 'Operasional', description: 'Tim operasional perusahaan', usedCount: 3),
    DepartmentModel(id: 2, name: 'Pemasaran', description: 'Tim pemasaran dan promosi', usedCount: 1),
    DepartmentModel(id: 3, name: 'Teknologi', description: 'Tim teknologi dan pengembangan sistem', usedCount: 2),
  ];

  static final List<DepartmentModel> _fallbackDepartments = _seedDepartments();

  Future<List<DepartmentModel>> getDepartments() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute('''
          SELECT d.*,
            (SELECT COUNT(*) FROM employees e WHERE e.department_id = d.id) AS used_count
          FROM departments d
          ORDER BY d.id ASC
        ''');
        return results.rows.map((row) => DepartmentModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getDepartments: $err');
      return _fallbackDepartments;
    }
  }

  Future<bool> addDepartment(String name, String description) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'INSERT INTO departments (name, description, status) VALUES (:name, :description, :status)',
          {'name': name, 'description': description, 'status': 'active'},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback addDepartment: $err');
      _fallbackDepartments.add(DepartmentModel(id: _fallbackDepartments.length + 1, name: name, description: description));
      return true;
    }
  }

  Future<bool> updateDepartment(int id, String name, String description, String status) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'UPDATE departments SET name = :name, description = :description, status = :status WHERE id = :id',
          {'name': name, 'description': description, 'status': status, 'id': id},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateDepartment: $err');
      _updateFallbackById<DepartmentModel>(_fallbackDepartments, (e) => e.id, id, (old) => DepartmentModel(
        id: old.id, name: name, description: description, status: status, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  Future<bool> toggleDepartmentStatus(int id, String currentStatus) async {
    final next = currentStatus == 'active' ? 'inactive' : 'active';
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute('UPDATE departments SET status = :status WHERE id = :id', {'status': next, 'id': id});
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback toggleDepartmentStatus: $err');
      _updateFallbackById<DepartmentModel>(_fallbackDepartments, (e) => e.id, id, (old) => DepartmentModel(
        id: old.id, name: old.name, description: old.description, status: next, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  // --- Job Categories ---
  static List<JobCategoryModel> _seedJobCategories() => [
    JobCategoryModel(id: 1, name: 'Operasional', description: 'Pekerjaan operasional harian', usedCount: 1),
    JobCategoryModel(id: 2, name: 'Administrasi', description: 'Pekerjaan administrasi', usedCount: 2),
    JobCategoryModel(id: 3, name: 'Teknologi', description: 'Pekerjaan yang berkaitan dengan teknologi', usedCount: 2),
  ];

  static final List<JobCategoryModel> _fallbackJobCategories = _seedJobCategories();

  Future<List<JobCategoryModel>> getJobCategories() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute('''
          SELECT jc.*,
            (SELECT COUNT(*) FROM tasks t WHERE t.category_id = jc.id) AS used_count
          FROM job_categories jc
          ORDER BY jc.id ASC
        ''');
        return results.rows.map((row) => JobCategoryModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getJobCategories: $err');
      return _fallbackJobCategories;
    }
  }

  Future<bool> addJobCategory(String name, String description) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'INSERT INTO job_categories (name, description, status) VALUES (:name, :description, :status)',
          {'name': name, 'description': description, 'status': 'active'},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback addJobCategory: $err');
      _fallbackJobCategories.add(JobCategoryModel(id: _fallbackJobCategories.length + 1, name: name, description: description));
      return true;
    }
  }

  Future<bool> updateJobCategory(int id, String name, String description, String status) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'UPDATE job_categories SET name = :name, description = :description, status = :status WHERE id = :id',
          {'name': name, 'description': description, 'status': status, 'id': id},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateJobCategory: $err');
      _updateFallbackById<JobCategoryModel>(_fallbackJobCategories, (e) => e.id, id, (old) => JobCategoryModel(
        id: old.id, name: name, description: description, status: status, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  Future<bool> toggleJobCategoryStatus(int id, String currentStatus) async {
    final next = currentStatus == 'active' ? 'inactive' : 'active';
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute('UPDATE job_categories SET status = :status WHERE id = :id', {'status': next, 'id': id});
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback toggleJobCategoryStatus: $err');
      _updateFallbackById<JobCategoryModel>(_fallbackJobCategories, (e) => e.id, id, (old) => JobCategoryModel(
        id: old.id, name: old.name, description: old.description, status: next, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  // --- Salary Types ---
  static List<SalaryTypeModel> _seedSalaryTypes() => [
    SalaryTypeModel(id: 1, name: 'Bulanan', description: 'Gaji berdasarkan periode bulanan', usedCount: 5),
    SalaryTypeModel(id: 2, name: 'Harian', description: 'Gaji berdasarkan hari kerja', usedCount: 0),
    SalaryTypeModel(id: 3, name: 'Kontrak', description: 'Gaji berdasarkan kontrak kerja', usedCount: 1),
  ];

  static final List<SalaryTypeModel> _fallbackSalaryTypes = _seedSalaryTypes();

  Future<List<SalaryTypeModel>> getSalaryTypes() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute('''
          SELECT st.*,
            (SELECT COUNT(*) FROM employees e WHERE e.salary_type_id = st.id) AS used_count
          FROM salary_types st
          ORDER BY st.id ASC
        ''');
        return results.rows.map((row) => SalaryTypeModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getSalaryTypes: $err');
      return _fallbackSalaryTypes;
    }
  }

  Future<bool> addSalaryType(String name, String description) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'INSERT INTO salary_types (name, description, status) VALUES (:name, :description, :status)',
          {'name': name, 'description': description, 'status': 'active'},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback addSalaryType: $err');
      _fallbackSalaryTypes.add(SalaryTypeModel(id: _fallbackSalaryTypes.length + 1, name: name, description: description));
      return true;
    }
  }

  Future<bool> updateSalaryType(int id, String name, String description, String status) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          'UPDATE salary_types SET name = :name, description = :description, status = :status WHERE id = :id',
          {'name': name, 'description': description, 'status': status, 'id': id},
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateSalaryType: $err');
      _updateFallbackById<SalaryTypeModel>(_fallbackSalaryTypes, (e) => e.id, id, (old) => SalaryTypeModel(
        id: old.id, name: name, description: description, status: status, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  Future<bool> toggleSalaryTypeStatus(int id, String currentStatus) async {
    final next = currentStatus == 'active' ? 'inactive' : 'active';
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute('UPDATE salary_types SET status = :status WHERE id = :id', {'status': next, 'id': id});
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback toggleSalaryTypeStatus: $err');
      _updateFallbackById<SalaryTypeModel>(_fallbackSalaryTypes, (e) => e.id, id, (old) => SalaryTypeModel(
        id: old.id, name: old.name, description: old.description, status: next, usedCount: old.usedCount,
      ));
      return true;
    }
  }

  // --- Work Schedules ---
  static List<WorkScheduleModel> _seedWorkSchedules() => [
    WorkScheduleModel(id: 1, name: 'Jam Kerja Normal', startTime: '08:00', endTime: '17:00', breakMinutes: 60, workingHours: 8.0, usedCount: 5),
    WorkScheduleModel(id: 2, name: 'Shift Pagi', startTime: '07:00', endTime: '15:00', breakMinutes: 60, workingHours: 7.0, usedCount: 1),
  ];

  static final List<WorkScheduleModel> _fallbackWorkSchedules = _seedWorkSchedules();

  Future<List<WorkScheduleModel>> getWorkSchedules() async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        var results = await connection.execute('''
          SELECT ws.*,
            (SELECT COUNT(*) FROM employees e WHERE e.work_schedule_id = ws.id) AS used_count
          FROM work_schedules ws
          ORDER BY ws.id ASC
        ''');
        return results.rows.map((row) => WorkScheduleModel.fromMap(row.assoc())).toList();
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback getWorkSchedules: $err');
      return _fallbackWorkSchedules;
    }
  }

  Future<bool> addWorkSchedule({
    required String name,
    required String startTime,
    required String endTime,
    required int breakMinutes,
    required double workingHours,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          '''
          INSERT INTO work_schedules (name, start_time, end_time, break_minutes, working_hours, status)
          VALUES (:name, :start_time, :end_time, :break_minutes, :working_hours, 'active')
          ''',
          {
            'name': name,
            'start_time': startTime,
            'end_time': endTime,
            'break_minutes': breakMinutes,
            'working_hours': workingHours,
          },
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback addWorkSchedule: $err');
      _fallbackWorkSchedules.add(
        WorkScheduleModel(
          id: _fallbackWorkSchedules.length + 1,
          name: name,
          startTime: startTime,
          endTime: endTime,
          breakMinutes: breakMinutes,
          workingHours: workingHours,
        ),
      );
      return true;
    }
  }

  Future<bool> updateWorkSchedule({
    required int id,
    required String name,
    required String startTime,
    required String endTime,
    required int breakMinutes,
    required double workingHours,
    required String status,
  }) async {
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute(
          '''
          UPDATE work_schedules 
          SET name = :name, start_time = :start_time, end_time = :end_time, 
              break_minutes = :break_minutes, working_hours = :working_hours, status = :status
          WHERE id = :id
          ''',
          {
            'id': id,
            'name': name,
            'start_time': startTime,
            'end_time': endTime,
            'break_minutes': breakMinutes,
            'working_hours': workingHours,
            'status': status,
          },
        );
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback updateWorkSchedule: $err');
      _updateFallbackById<WorkScheduleModel>(_fallbackWorkSchedules, (e) => e.id, id, (old) => WorkScheduleModel(
        id: old.id,
        name: name,
        startTime: startTime,
        endTime: endTime,
        breakMinutes: breakMinutes,
        workingHours: workingHours,
        status: status,
        usedCount: old.usedCount,
      ));
      return true;
    }
  }

  Future<bool> toggleWorkScheduleStatus(int id, String currentStatus) async {
    final next = currentStatus == 'active' ? 'inactive' : 'active';
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        await connection.execute('UPDATE work_schedules SET status = :status WHERE id = :id', {'status': next, 'id': id});
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback toggleWorkScheduleStatus: $err');
      _updateFallbackById<WorkScheduleModel>(_fallbackWorkSchedules, (e) => e.id, id, (old) => WorkScheduleModel(
        id: old.id,
        name: old.name,
        startTime: old.startTime,
        endTime: old.endTime,
        breakMinutes: old.breakMinutes,
        workingHours: old.workingHours,
        status: next,
        usedCount: old.usedCount,
      ));
      return true;
    }
  }

  // --- Delete guard (PRD 6.8 & 9) ---
  static const Map<String, String> _referenceQueries = {
    'positions': 'SELECT COUNT(*) AS total FROM employees WHERE position_id = :id',
    'departments': 'SELECT COUNT(*) AS total FROM employees WHERE department_id = :id',
    'job_categories': 'SELECT COUNT(*) AS total FROM tasks WHERE category_id = :id',
    'salary_types': 'SELECT COUNT(*) AS total FROM employees WHERE salary_type_id = :id',
    'work_schedules': 'SELECT COUNT(*) AS total FROM employees WHERE work_schedule_id = :id',
  };

  /// Menghapus permanen hanya bila data belum dipakai. Data yang sudah
  /// direferensikan wajib dinonaktifkan agar riwayat tetap utuh.
  Future<bool> deleteMasterItem({required String table, required int id}) async {
    final usageQuery = _referenceQueries[table];
    if (usageQuery == null) return false;
    try {
      var connection = await DatabaseConnection.getConnection();
      try {
        final usage = await connection.execute(usageQuery, {'id': id});
        final total = int.tryParse(usage.rows.first.assoc()['total']?.toString() ?? '') ?? 0;
        if (total > 0) return false;

        await connection.execute('DELETE FROM $table WHERE id = :id', {'id': id});
        return true;
      } finally {
        await connection.close();
      }
    } catch (err) {
      Utils.logger.w('Fallback deleteMasterItem: $err');
      return _deleteFallbackItem(table, id);
    }
  }

  bool _deleteFallbackItem(String table, int id) {
    switch (table) {
      case 'positions':
        final item = _fallbackPositions.where((e) => e.id == id);
        if (item.isEmpty || item.first.usedCount > 0) return false;
        _fallbackPositions.removeWhere((e) => e.id == id);
        return true;
      case 'departments':
        final item = _fallbackDepartments.where((e) => e.id == id);
        if (item.isEmpty || item.first.usedCount > 0) return false;
        _fallbackDepartments.removeWhere((e) => e.id == id);
        return true;
      case 'job_categories':
        final item = _fallbackJobCategories.where((e) => e.id == id);
        if (item.isEmpty || item.first.usedCount > 0) return false;
        _fallbackJobCategories.removeWhere((e) => e.id == id);
        return true;
      case 'salary_types':
        final item = _fallbackSalaryTypes.where((e) => e.id == id);
        if (item.isEmpty || item.first.usedCount > 0) return false;
        _fallbackSalaryTypes.removeWhere((e) => e.id == id);
        return true;
      case 'work_schedules':
        final item = _fallbackWorkSchedules.where((e) => e.id == id);
        if (item.isEmpty || item.first.usedCount > 0) return false;
        _fallbackWorkSchedules.removeWhere((e) => e.id == id);
        return true;
      default:
        return false;
    }
  }
}
