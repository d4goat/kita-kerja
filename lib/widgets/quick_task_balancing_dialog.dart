import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kita_kerja/core/utils/utils.dart';
import 'package:kita_kerja/controllers/dashboard_controller.dart';
import 'package:kita_kerja/models/task_model.dart';
import 'package:kita_kerja/models/user_model.dart';
import 'package:kita_kerja/models/workload_model.dart';
import 'package:kita_kerja/widgets/neo_components.dart';

/// Modal dialog untuk Penyeimbangan Beban Kerja (Quick Task Balancing)
/// Memungkinkan pemindahan pekerjaan dari karyawan overload ke karyawan dengan kapasitas tersedia
class QuickTaskBalancingDialog extends StatefulWidget {
  final WorkloadModel sourceEmployee;
  final List<WorkloadModel> candidateEmployees;
  final DashboardController controller;
  final UserModel? currentUser;
  final VoidCallback? onBalanceCompleted;

  const QuickTaskBalancingDialog({
    super.key,
    required this.sourceEmployee,
    required this.candidateEmployees,
    required this.controller,
    this.currentUser,
    this.onBalanceCompleted,
  });

  static Future<bool?> show({
    required BuildContext context,
    required WorkloadModel sourceEmployee,
    required List<WorkloadModel> candidateEmployees,
    required DashboardController controller,
    UserModel? currentUser,
    VoidCallback? onBalanceCompleted,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => QuickTaskBalancingDialog(
        sourceEmployee: sourceEmployee,
        candidateEmployees: candidateEmployees,
        controller: controller,
        currentUser: currentUser,
        onBalanceCompleted: onBalanceCompleted,
      ),
    );
  }

  @override
  State<QuickTaskBalancingDialog> createState() => _QuickTaskBalancingDialogState();
}

class _QuickTaskBalancingDialogState extends State<QuickTaskBalancingDialog> {
  List<TaskModel> _activeTasks = [];
  bool _isLoadingTasks = true;
  TaskModel? _selectedTask;
  WorkloadModel? _selectedTargetEmployee;
  final TextEditingController _reasonController = TextEditingController(
    text: 'Pemerataan beban kerja & optimalisasi kapasitas tim',
  );
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    // Default target employee jika ada kandidat
    final otherCandidates = widget.candidateEmployees
        .where((e) => e.employeeId != widget.sourceEmployee.employeeId)
        .toList();
    if (otherCandidates.isNotEmpty) {
      _selectedTargetEmployee = otherCandidates.first;
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadTasks() async {
    setState(() => _isLoadingTasks = true);
    final tasks = await widget.controller.getEmployeeActiveTasks(
      widget.sourceEmployee.employeeId,
    );
    if (mounted) {
      setState(() {
        _activeTasks = tasks;
        _isLoadingTasks = false;
        if (_activeTasks.isNotEmpty) {
          _selectedTask = _activeTasks.first;
        }
      });
    }
  }

  Future<void> _executeBalancing() async {
    if (_selectedTask == null || _selectedTargetEmployee == null) return;

    setState(() => _isSubmitting = true);
    try {
      final success = await widget.controller.rebalanceTask(
        taskId: _selectedTask!.id,
        fromEmployeeId: widget.sourceEmployee.employeeId,
        toEmployeeId: _selectedTargetEmployee!.employeeId,
        toEmployeeName: _selectedTargetEmployee!.employeeName,
        taskEstimatedHours: _selectedTask!.estimatedHours,
        reason: _reasonController.text.trim(),
        currentUser: widget.currentUser,
      );

      if (mounted) {
        if (success) {
          widget.onBalanceCompleted?.call();
          Navigator.of(context).pop(true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Utils.neoGreen,
              content: Text(
                'Tugas "${_selectedTask!.title}" berhasil dialihkan ke ${_selectedTargetEmployee!.employeeName}! Beban kerja telah diperbarui.',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: Utils.neoBlack,
                ),
              ),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Utils.neoRed,
              content: Text(
                'Gagal menyeimbangkan tugas. Silakan coba lagi.',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: Utils.neoBlack,
                ),
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final otherCandidates = widget.candidateEmployees
        .where((e) => e.employeeId != widget.sourceEmployee.employeeId)
        .toList();

    final taskHours = _selectedTask?.estimatedHours ?? 0.0;

    // Hitung proyeksi beban kerja sumber
    final srcCapacity = widget.sourceEmployee.capacityHours > 0
        ? widget.sourceEmployee.capacityHours
        : 160.0;
    final projectedSrcHours = (widget.sourceEmployee.assignedHours - taskHours).clamp(0.0, 999.0);
    final projectedSrcPct = (projectedSrcHours / srcCapacity) * 100.0;

    // Hitung proyeksi beban kerja target
    final targetCapacity = (_selectedTargetEmployee?.capacityHours ?? 160.0) > 0
        ? (_selectedTargetEmployee?.capacityHours ?? 160.0)
        : 160.0;
    final targetAssigned = _selectedTargetEmployee?.assignedHours ?? 0.0;
    final projectedTargetHours = targetAssigned + taskHours;
    final projectedTargetPct = (projectedTargetHours / targetCapacity) * 100.0;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      elevation: 0,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        decoration: const BoxDecoration(
          color: Utils.neoCream,
          border: Utils.borderW,
          boxShadow: Utils.shadowXl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Dialog Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: Utils.borderSideWSm),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Utils.neoYellow,
                            border: Utils.borderWSm,
                            boxShadow: Utils.shadowSm,
                          ),
                          child: const Icon(Icons.sync_alt, size: 20, color: Utils.neoBlack),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PENYEIMBANGAN BEBAN KERJA',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Utils.neoBlack,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Alihkan pekerjaan ke rekan kerja dengan kapasitas normal/tersedia',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: Utils.neoBlack,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Utils.neoCream,
                          border: Border.all(color: Utils.neoBlack, width: 2),
                        ),
                        child: const Icon(Icons.close, size: 16, color: Utils.neoBlack),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Dialog Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A. Karyawan Sumber (Overload) Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Utils.neoCream,
                        border: Utils.borderW,
                        boxShadow: Utils.shadowSm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.warning_amber_rounded, size: 20, color: Utils.neoRed),
                                  const SizedBox(width: 8),
                                  Text(
                                    'KARYAWAN KELEBIHAN BEBAN (SUMBER)',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Utils.neoBlack,
                                    ),
                                  ),
                                ],
                              ),
                              NeoBadge.workload(widget.sourceEmployee.status),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${widget.sourceEmployee.employeeName} (${widget.sourceEmployee.employeeCode}) • Departemen ${widget.sourceEmployee.departmentName}',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Utils.neoBlack,
                            ),
                          ),
                          const SizedBox(height: 8),
                          NeoWorkloadMeter(
                            percentage: widget.sourceEmployee.percentage,
                            label: widget.sourceEmployee.employeeName,
                            detailText: '${widget.sourceEmployee.assignedHours.toInt()}j / ${widget.sourceEmployee.capacityHours.toInt()}j Kapasitas (${widget.sourceEmployee.percentageText})',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // B. Pilih Tugas yang Dialihkan
                    Text(
                      'PILIH PEKERJAAN YANG DIALIHKAN',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Utils.neoBlack,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_isLoadingTasks) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: Utils.neoBlack,
                            strokeWidth: 3,
                          ),
                        ),
                      ),
                    ] else if (_activeTasks.isEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Utils.neoCream,
                          border: Utils.borderWSm,
                        ),
                        child: Center(
                          child: Text(
                            'Tidak ada pekerjaan aktif yang dapat dialihkan.',
                            style: GoogleFonts.inter(fontSize: 13, color: Utils.neoBlack),
                          ),
                        ),
                      ),
                    ] else ...[
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _activeTasks.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final task = _activeTasks[index];
                          final isSelected = _selectedTask?.id == task.id;

                          return InkWell(
                            onTap: () {
                              setState(() => _selectedTask = task);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isSelected ? Utils.neoYellow.withValues(alpha: 0.35) : Utils.neoCream,
                                border: isSelected ? Utils.borderW : Utils.borderWSm,
                                boxShadow: isSelected ? Utils.shadowSm : null,
                              ),
                              child: Row(
                                children: [
                                  RadioGroup<int>(
                                    groupValue: _selectedTask?.id,
                                    onChanged: (val) {
                                      setState(() => _selectedTask = task);
                                    },
                                    child: Radio<int>(
                                      value: task.id,
                                      activeColor: Utils.neoBlack,
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          task.title,
                                          style: GoogleFonts.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: Utils.neoBlack,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            NeoTag(label: task.categoryName.isNotEmpty ? task.categoryName : 'Umum'),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Tenggat: ${task.deadline.isNotEmpty ? task.deadline : '-'}',
                                              style: GoogleFonts.inter(fontSize: 11, color: Utils.neoBlack),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Utils.neoBlack,
                                      border: Utils.borderWSm,
                                    ),
                                    child: Text(
                                      '${task.estimatedHours.toInt()} Jam',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Utils.neoCream,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 20),

                    // C. Pilih Karyawan Penerima
                    Text(
                      'PILIH KARYAWAN PENERIMA (KAPASITAS TERSEDIA)',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Utils.neoBlack,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (otherCandidates.isEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Utils.neoCream,
                          border: Utils.borderWSm,
                        ),
                        child: Text(
                          'Tidak ada karyawan lain yang tersedia untuk menerima tugas saat ini.',
                          style: GoogleFonts.inter(fontSize: 13, color: Utils.neoBlack),
                        ),
                      ),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Utils.neoCream,
                          border: Utils.borderW,
                          boxShadow: Utils.shadowSm,
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedTargetEmployee?.employeeId,
                            isExpanded: true,
                            dropdownColor: Utils.neoCream,
                            icon: const Icon(Icons.keyboard_arrow_down, color: Utils.neoBlack),
                            items: otherCandidates.map((candidate) {
                              final availableH = candidate.availableCapacityHours.toInt();
                              return DropdownMenuItem<int>(
                                value: candidate.employeeId,
                                child: Text(
                                  '${candidate.employeeName} (${candidate.departmentName}) • Beban: ${candidate.percentageText} [Tersedia ${availableH}j]',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Utils.neoBlack,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedTargetEmployee = otherCandidates.firstWhere(
                                    (e) => e.employeeId == val,
                                  );
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // D. Simulasi Dampak Penyeimbangan (Live Impact Simulator)
                    if (_selectedTask != null && _selectedTargetEmployee != null) ...[
                      Text(
                        'SIMULASI DAMPAK PENYEIMBANGAN',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Utils.neoBlack,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Utils.neoCream,
                          border: Utils.borderW,
                          boxShadow: Utils.shadowSm,
                        ),
                        child: Row(
                          children: [
                            // Kolom Karyawan Sumber
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.sourceEmployee.employeeName,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Utils.neoBlack,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text(
                                        widget.sourceEmployee.percentageText,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Utils.neoRed,
                                          decoration: TextDecoration.lineThrough,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.arrow_forward, size: 14, color: Utils.neoBlack),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${projectedSrcPct.toStringAsFixed(1).replaceAll('.', ',')}%',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: projectedSrcPct <= 100 ? Utils.neoGreen : Utils.neoYellow,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${widget.sourceEmployee.assignedHours.toInt()}j ➔ ${projectedSrcHours.toInt()}j (-${taskHours.toInt()}j)',
                                    style: GoogleFonts.inter(fontSize: 11, color: Utils.neoBlack),
                                  ),
                                ],
                              ),
                            ),
                            Container(width: 2, height: 48, color: Utils.neoBlack),
                            const SizedBox(width: 14),

                            // Kolom Karyawan Target
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _selectedTargetEmployee!.employeeName,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Utils.neoBlack,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text(
                                        _selectedTargetEmployee!.percentageText,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: Utils.neoBlack,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Icon(Icons.arrow_forward, size: 14, color: Utils.neoBlack),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${projectedTargetPct.toStringAsFixed(1).replaceAll('.', ',')}%',
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: projectedTargetPct <= 100 ? Utils.neoGreen : Utils.neoRed,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${targetAssigned.toInt()}j ➔ ${projectedTargetHours.toInt()}j (+${taskHours.toInt()}j)',
                                    style: GoogleFonts.inter(fontSize: 11, color: Utils.neoBlack),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // E. Alasan Penyeimbangan (Opsional)
                    Text(
                      'CATATAN / ALASAN PENYEIMBANGAN',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Utils.neoBlack,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Utils.neoCream,
                        border: Utils.borderW,
                        boxShadow: Utils.shadowSm,
                      ),
                      child: TextField(
                        controller: _reasonController,
                        maxLines: 2,
                        style: GoogleFonts.inter(fontSize: 13, color: Utils.neoBlack),
                        decoration: const InputDecoration(
                          hintText: 'Masukkan catatan alasan pengalihan tugas...',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 3. Dialog Footer Actions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(top: Utils.borderSideWSm),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  NeoButton(
                    text: 'Batal',
                    variant: NeoButtonVariant.neutral,
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  NeoButton(
                    text: _isSubmitting ? 'Memproses...' : 'Terapkan Penyeimbangan',
                    variant: NeoButtonVariant.primary,
                    icon: const Icon(Icons.sync_alt, size: 16),
                    onPressed: (_selectedTask == null || _selectedTargetEmployee == null || _isSubmitting)
                        ? null
                        : _executeBalancing,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
