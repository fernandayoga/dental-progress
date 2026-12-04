import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/patient_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../patients/domain/patient_model.dart';
import '../data/evaluation_pdf_service.dart';
import '../domain/photo_model.dart';

class PhotoEvaluationScreen extends ConsumerStatefulWidget {
  final PatientModel patient;
  final List<PhotoModel> photos;

  const PhotoEvaluationScreen({
    super.key,
    required this.patient,
    required this.photos,
  });

  @override
  ConsumerState<PhotoEvaluationScreen> createState() =>
      _PhotoEvaluationScreenState();
}

class _PhotoEvaluationScreenState extends ConsumerState<PhotoEvaluationScreen> {
  final _notesController = TextEditingController();
  final List<String> _selectedIds = [];
  String _filterCategory = 'Semua';
  bool _includeWatermark = true;
  bool _isGenerating = false;

  late final List<PhotoModel> _sortedPhotos;
  late final List<String> _availableCategories;

  @override
  void initState() {
    super.initState();
    // Chronological ascending default makes sense for clinical evaluation
    _sortedPhotos = List<PhotoModel>.from(widget.photos)
      ..sort((a, b) => a.documentationDate.compareTo(b.documentationDate));

    final cats = <String>{'Semua'};
    for (final p in _sortedPhotos) {
      if (p.category.trim().isNotEmpty) {
        cats.add(p.category.trim());
      }
    }
    _availableCategories = cats.toList();

    // Pre-select all photos initially? Or let user pick?
    // Let user pick cleanly, or provide 1-tap "Pilih Semua" button right at top.
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  List<PhotoModel> get _filteredPhotos {
    if (_filterCategory == 'Semua') return _sortedPhotos;
    return _sortedPhotos
        .where((p) => p.category.trim() == _filterCategory)
        .toList();
  }

  void _togglePhotoSelection(String photoId) {
    setState(() {
      if (_selectedIds.contains(photoId)) {
        _selectedIds.remove(photoId);
      } else {
        _selectedIds.add(photoId);
      }
    });
  }

  void _selectAllVisible() {
    setState(() {
      for (final p in _filteredPhotos) {
        if (!_selectedIds.contains(p.id)) {
          _selectedIds.add(p.id);
        }
      }
    });
  }

  void _clearSelection() {
    setState(() => _selectedIds.clear());
  }

  Future<void> _generateAndOpenDocument() async {
    if (_selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal 1 foto untuk dimasukkan ke evaluasi.'),
        ),
      );
      return;
    }

    setState(() => _isGenerating = true);

    try {
      final authState = ref.read(authControllerProvider);
      final rawName = authState.dentist?.name.trim() ?? '';
      final dentistName =
          rawName.isNotEmpty ? rawName : 'Dental Progress Practitioner';

      final photoById = {for (final p in _sortedPhotos) p.id: p};
      final selectedPhotos = _selectedIds
          .map((id) => photoById[id])
          .whereType<PhotoModel>()
          .toList();

      final pdfBytes = await EvaluationPdfService.generateEvaluationPdf(
        patient: widget.patient,
        selectedPhotos: selectedPhotos,
        dentistName: dentistName,
        evaluationNotes: _notesController.text,
        includeWatermark: _includeWatermark,
      );

      if (!mounted) return;

      final safePatientId =
          widget.patient.patientId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final fileName =
          'Evaluasi_${safePatientId}_${DateFormatter.toIsoDateString(DateTime.now())}.pdf';

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => _EvaluationPdfPreviewScreen(
            pdfBytes: pdfBytes,
            fileName: fileName,
            patientName: widget.patient.name,
            photoCount: selectedPhotos.length,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat dokumen evaluasi: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visiblePhotos = _filteredPhotos;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Evaluasi Perawatan'),
        actions: [
          if (_selectedIds.isNotEmpty)
            TextButton(
              onPressed: _clearSelection,
              child: const Text(
                'Reset',
                style: TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          const SizedBox(width: AppDimensions.xs),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppDimensions.md),
              children: [
                // Patient Context Card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppDimensions.roundedMd,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      PatientAvatar(name: widget.patient.name, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.patient.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${widget.patient.patientId} • Pilih beberapa foto untuk dijadikan 1 dokumen PDF',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.md),

                // Selection Control Header & Category Filter
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'PILIH FOTO (${_selectedIds.length} / ${_sortedPhotos.length} DIPILIH)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _selectAllVisible,
                      icon: const Icon(Icons.done_all_rounded, size: 15),
                      label: const Text(
                        'Pilih Semua',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),

                if (_availableCategories.length > 2) ...[
                  const SizedBox(height: AppDimensions.xs),
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _availableCategories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = _availableCategories[index];
                        final selected = _filterCategory == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: selected,
                          onSelected: (_) {
                            setState(() => _filterCategory = cat);
                          },
                          selectedColor: AppColors.primaryLight,
                          backgroundColor: AppColors.surface,
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? AppColors.primaryDark
                                : AppColors.textSecondary,
                          ),
                          side: BorderSide(
                            color:
                                selected ? AppColors.primary : AppColors.border,
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: AppDimensions.sm),

                // Multi-select Photo Grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.80,
                  ),
                  itemCount: visiblePhotos.length,
                  itemBuilder: (context, index) {
                    final photo = visiblePhotos[index];
                    final selectedIdx = _selectedIds.indexOf(photo.id);
                    final isSelected = selectedIdx >= 0;

                    return GestureDetector(
                      onTap: () => _togglePhotoSelection(photo.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppDimensions.roundedMd,
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                            width: isSelected ? 2.2 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color:
                                        AppColors.primary.withValues(alpha: 0.14),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Container(
                                    color: AppColors.surfaceMuted,
                                    child: photo.imageUrl.isEmpty
                                        ? const Icon(
                                            Icons.image_outlined,
                                            color: AppColors.textTertiary,
                                            size: 32,
                                          )
                                        : CachedNetworkImage(
                                            imageUrl: photo.imageUrl,
                                            fit: BoxFit.cover,
                                            placeholder: (_, __) => const Center(
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            errorWidget: (_, __, ___) =>
                                                const Icon(
                                              Icons.broken_image_outlined,
                                              color: AppColors.textTertiary,
                                            ),
                                          ),
                                  ),
                                  // Selection Order Badge
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.primary
                                            : Colors.black.withValues(alpha: 0.45),
                                        borderRadius:
                                            AppDimensions.roundedPill,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 1.4,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isSelected
                                                ? Icons.check_rounded
                                                : Icons.add_rounded,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                          if (isSelected) ...[
                                            const SizedBox(width: 3),
                                            Text(
                                              '#${selectedIdx + 1}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  StatusBadge.category(photo.category),
                                  const SizedBox(height: 4),
                                  Text(
                                    DateFormatter.format(
                                      photo.documentationDate,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppDimensions.md),

                // Evaluation Notes & Watermark Options
                Container(
                  padding: const EdgeInsets.all(AppDimensions.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppDimensions.roundedMd,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppTextField(
                        label: 'Catatan / Kesimpulan Evaluasi (Opsional)',
                        hint:
                            'Contoh: Progres alignment insisivus baik, lanjutkan kontrol bulan depan...',
                        controller: _notesController,
                        maxLines: 3,
                        maxLength: 1000,
                      ),
                      const SizedBox(height: AppDimensions.xs),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        activeTrackColor: AppColors.primary,
                        title: const Text(
                          'Sertakan Watermark Nama Dokter',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Menampilkan nama dokter di setiap foto dokumen PDF',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        value: _includeWatermark,
                        onChanged: (val) =>
                            setState(() => _includeWatermark = val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.md),
              ],
            ),
          ),

          // Sticky Bottom Generate CTA
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: AppButton(
                label: _isGenerating
                    ? 'Menyusun Dokumen PDF...'
                    : 'Buat & Download Dokumen (${_selectedIds.length} Foto)',
                icon: Icons.picture_as_pdf_rounded,
                isLoading: _isGenerating,
                onPressed: _selectedIds.isEmpty || _isGenerating
                    ? null
                    : _generateAndOpenDocument,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EvaluationPdfPreviewScreen extends StatelessWidget {
  final Uint8List pdfBytes;
  final String fileName;
  final String patientName;
  final int photoCount;

  const _EvaluationPdfPreviewScreen({
    required this.pdfBytes,
    required this.fileName,
    required this.patientName,
    required this.photoCount,
  });

  Future<void> _downloadPdf(BuildContext context) async {
    try {
      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengunduh PDF: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dokumen Evaluasi Siap Download',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(
              '$patientName • $photoCount Foto',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded, color: AppColors.primary),
            tooltip: 'Download PDF',
            onPressed: () => _downloadPdf(context),
          ),
          const SizedBox(width: AppDimensions.xs),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PdfPreview(
              build: (_) async => pdfBytes,
              pdfFileName: fileName,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              allowPrinting: true,
              allowSharing: true,
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: AppButton(
                label: 'Download Dokumen PDF ($fileName)',
                icon: Icons.download_rounded,
                onPressed: () => _downloadPdf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

