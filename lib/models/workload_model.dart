class WorkloadModel {
  final int id;
  final int employeeId;
  final String employeeName;
  final String employeeCode;
  final String departmentName;
  final double capacityHours;
  final double assignedHours;
  final double actualHours;
  final double percentage;
  final String status; // underload, normal, high, overload
  final String notes;
  final String periodStart;
  final String periodEnd;

  WorkloadModel({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    this.employeeCode = '',
    this.departmentName = '',
    required this.capacityHours,
    required this.assignedHours,
    required this.actualHours,
    required this.percentage,
    required this.status,
    this.notes = '',
    this.periodStart = '',
    this.periodEnd = '',
  });

  bool get isOverload =>
      percentage > 100.0 || status == 'high' || status == 'overload';

  bool get isUnderload =>
      status == 'underload' || (percentage < 70.0 && !isOverload);

  bool get isNormal =>
      status == 'normal' || (percentage >= 70.0 && percentage <= 100.0);

  double get availableCapacityHours {
    final diff = capacityHours - assignedHours;
    return diff > 0 ? diff : 0.0;
  }

  String get percentageText => '${percentage.toStringAsFixed(1).replaceAll('.', ',')}%';

  String get statusLabel {
    switch (status.toLowerCase()) {
      case 'overload':
        return 'Kelebihan Beban';
      case 'high':
        return 'Beban Tinggi';
      case 'underload':
        return 'Kapasitas Tersedia';
      case 'normal':
      default:
        return 'Beban Normal';
    }
  }

  WorkloadModel copyWith({
    int? id,
    int? employeeId,
    String? employeeName,
    String? employeeCode,
    String? departmentName,
    double? capacityHours,
    double? assignedHours,
    double? actualHours,
    double? percentage,
    String? status,
    String? notes,
    String? periodStart,
    String? periodEnd,
  }) {
    return WorkloadModel(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      employeeCode: employeeCode ?? this.employeeCode,
      departmentName: departmentName ?? this.departmentName,
      capacityHours: capacityHours ?? this.capacityHours,
      assignedHours: assignedHours ?? this.assignedHours,
      actualHours: actualHours ?? this.actualHours,
      percentage: percentage ?? this.percentage,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'employee_id': employeeId,
      'employee_name': employeeName,
      'employee_code': employeeCode,
      'department_name': departmentName,
      'capacity_hours': capacityHours,
      'assigned_hours': assignedHours,
      'actual_hours': actualHours,
      'workload_percentage': percentage,
      'status': status,
      'notes': notes,
      'period_start': periodStart,
      'period_end': periodEnd,
    };
  }

  factory WorkloadModel.fromMap(Map<String, dynamic> map) {
    double pct = double.tryParse(map['workload_percentage']?.toString() ?? '') ??
        (double.tryParse(map['percentage']?.toString() ?? '') ?? 0.0);
    return WorkloadModel(
      id: int.tryParse(map['id']?.toString() ?? '') ?? 0,
      employeeId: int.tryParse(map['employee_id']?.toString() ?? '') ?? 0,
      employeeName: map['employee_name']?.toString() ??
          (map['name']?.toString() ?? ''),
      employeeCode: map['employee_code']?.toString() ?? '',
      departmentName: map['department_name']?.toString() ?? '',
      capacityHours: double.tryParse(map['capacity_hours']?.toString() ?? '') ?? 0.0,
      assignedHours: double.tryParse(map['assigned_hours']?.toString() ?? '') ?? 0.0,
      actualHours: double.tryParse(map['actual_hours']?.toString() ?? '') ?? 0.0,
      percentage: pct,
      status: map['status']?.toString() ?? 'normal',
      notes: map['notes']?.toString() ?? '',
      periodStart: map['period_start']?.toString() ?? '',
      periodEnd: map['period_end']?.toString() ?? '',
    );
  }
}
