import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/clinical_network_image.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../patients/domain/patient_model.dart';
import '../domain/photo_model.dart';
import 'dental_camera_screen.dart';
import 'photos_controller.dart';

class PhotoDetailScreen extends ConsumerStatefulWidget {
  final PhotoModel photo;
  final PatientModel? patient;

  const PhotoDetailScreen({
    super.key,
    required this.photo,
    this.patient,
  });

  @override
  ConsumerState<PhotoDetailScreen> createState() => _PhotoDetailScreenState();
}

class _PhotoDetailScreenState extends ConsumerState<PhotoDetailScreen> {
  final _notesFormKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late PhotoModel _currentPhoto;
  bool _isEditingNotes = false;
  late final TextEditingController _notesController;
  bool _isSavingNotes = false;
  bool _isReplacingPhoto = false;

  @override
  void initState() {
    super.initState();
    _currentPhoto = widget.photo;
    _notesController = TextEditingController(text: _currentPhoto.notes);
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveNotes() async {
    if (_notesFormKey.currentState != null &&
        !_notesFormKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSavingNotes = true);
    try {
      final patientId = widget.patient?.id ?? _currentPhoto.patientId;
      final controller = ref.read(
        patientPhotosControllerProvider(patientId).notifier,
      );

      final updated = await controller.updatePhoto(
        _currentPhoto.id,
        notes: _notesController.text,
      );

      if (updated != null && mounted) {
        setState(() {
          _currentPhoto = updated;
          _isEditingNotes = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo notes updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update notes: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingNotes = false);
      }
    }
  }

  Future<void> _showReplacePhotoSheet() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                'Ganti File Foto',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
              title: const Text('Ambil Foto Baru (Kamera)'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
              title: const Text('Pilih Foto Baru (Galeri)'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    String? filePath;
    Uint8List? fileBytes;
    String fileName = 'dental_photo.jpg';

    if (source == ImageSource.camera) {
      final result = await Navigator.of(context).push<DentalCameraResult>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) =>
              DentalCameraScreen(initialCategory: _currentPhoto.category),
        ),
      );
      if (result == null) return;
      filePath = kIsWeb ? null : result.file.path;
      fileBytes = result.bytes;
      if (result.file.name.isNotEmpty) {
        fileName = result.file.name;
      }
    } else {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
      if (picked == null) return;
      filePath = kIsWeb ? null : picked.path;
      fileBytes = await picked.readAsBytes();
      if (picked.name.isNotEmpty) {
        fileName = picked.name;
      }
    }

    if (!mounted) return;
    setState(() => _isReplacingPhoto = true);

    try {
      final patientId = widget.patient?.id ?? _currentPhoto.patientId;
      final controller = ref.read(
        patientPhotosControllerProvider(patientId).notifier,
      );
      final updated = await controller.updatePhoto(
        _currentPhoto.id,
        filePath: filePath,
        fileBytes: fileBytes,
        fileName: fileName,
      );

      if (updated != null && mounted) {
        setState(() => _currentPhoto = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File foto berhasil diperbarui')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengganti foto: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isReplacingPhoto = false);
      }
    }
  }

  Future<void> _handleDeletePhoto() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete Photo?',
      message:
          'Are you sure you want to permanently delete this clinical photo? It will be removed from storage.',
      confirmLabel: 'Delete Photo',
      isDestructive: true,
    );

    if (confirmed && mounted) {
      final patientId = widget.patient?.id ?? _currentPhoto.patientId;
      final success = await ref
          .read(patientPhotosControllerProvider(patientId).notifier)
          .deletePhoto(_currentPhoto.id);

      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo deleted successfully')),
        );
        context.pop();
      }
    }
  }

  void _openFullScreenViewer() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            iconTheme: const IconThemeData(color: Colors.white, size: 22),
            actionsIconTheme: const IconThemeData(color: Colors.white, size: 22),
            title: Text(
              '${_currentPhoto.category} • ${DateFormatter.format(_currentPhoto.documentationDate)}',
              style: const TextStyle(fontSize: 14, color: Colors.white),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: ClinicalNetworkImage(
                imageUrl: _currentPhoto.imageUrl,
                fit: BoxFit.contain,
                placeholderColor: Colors.black,
                iconColor: Colors.white54,
                errorIconSize: 48,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Photo Inspection'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_camera_back_outlined),
            tooltip: 'Ganti File Foto',
            onPressed: _isReplacingPhoto ? null : _showReplacePhotoSheet,
          ),
          IconButton(
            icon: const Icon(Icons.fullscreen_rounded),
            tooltip: 'Full Screen Zoom',
            onPressed: _openFullScreenViewer,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
            tooltip: 'Delete Photo',
            onPressed: _handleDeletePhoto,
          ),
          const SizedBox(width: AppDimensions.xs),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Dark Medical Inspection Viewport (Priority Focus)
            GestureDetector(
              onTap: _openFullScreenViewer,
              child: Container(
                height: 340,
                color: const Color(0xFF0F172A),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: ClinicalNetworkImage(
                        imageUrl: _currentPhoto.imageUrl,
                        fit: BoxFit.contain,
                        placeholderColor: const Color(0xFF0F172A),
                        iconColor: Colors.white54,
                        errorIconSize: 48,
                      ),
                    ),
                    if (_isReplacingPhoto)
                      Container(
                        color: Colors.black54,
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Colors.white),
                              SizedBox(height: 10),
                              Text(
                                'Mengganti file foto...',
                                style: TextStyle(color: Colors.white, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: GestureDetector(
                        onTap: _isReplacingPhoto ? null : _showReplacePhotoSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.9),
                            borderRadius: AppDimensions.roundedSm,
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 14),
                              SizedBox(width: 4),
                              Text(
                                'Ubah Foto',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: AppDimensions.roundedSm,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.zoom_in_rounded, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'Pinch to zoom / Tap fullscreen',
                              style: TextStyle(color: Colors.white, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Metadata & Clinical Information
            Padding(
              padding: const EdgeInsets.all(AppDimensions.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Badges Row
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
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusBadge.category(_currentPhoto.category),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: AppDimensions.roundedSm,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    DateFormatter.format(_currentPhoto.documentationDate),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (widget.patient != null) ...[
                          const SizedBox(height: AppDimensions.sm),
                          const Divider(height: 1),
                          const SizedBox(height: AppDimensions.sm),
                          Row(
                            children: [
                              const Icon(Icons.person_outline_rounded, size: 16, color: AppColors.textSecondary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Patient: ${widget.patient!.name} (${widget.patient!.patientId})',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),

                  // Clinical Observation Notes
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Clinical Notes',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                            ),
                            if (!_isEditingNotes)
                              TextButton.icon(
                                icon: const Icon(Icons.edit_outlined, size: 15),
                                label: const Text('Edit Notes'),
                                onPressed: () {
                                  setState(() {
                                    _notesController.text = _currentPhoto.notes;
                                    _isEditingNotes = true;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (_isEditingNotes) ...[
                          Form(
                            key: _notesFormKey,
                            child: AppTextField(
                              controller: _notesController,
                              hint: 'Add or update clinical observation notes...',
                              maxLines: 4,
                              maxLength: 1000,
                              validator: Validators.note,
                            ),
                          ),
                          const SizedBox(height: AppDimensions.md),
                          Row(
                            children: [
                              Expanded(
                                child: AppButton(
                                  label: 'Cancel',
                                  variant: AppButtonVariant.secondary,
                                  onPressed: _isSavingNotes
                                      ? null
                                      : () {
                                          setState(() => _isEditingNotes = false);
                                        },
                                ),
                              ),
                              const SizedBox(width: AppDimensions.sm),
                              Expanded(
                                child: AppButton(
                                  label: 'Save Notes',
                                  variant: AppButtonVariant.primary,
                                  isLoading: _isSavingNotes,
                                  onPressed: _handleSaveNotes,
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          Text(
                            _currentPhoto.notes.isNotEmpty
                                ? _currentPhoto.notes
                                : 'No clinical observation notes recorded for this photo.',
                            style: TextStyle(
                              fontSize: 13,
                              color: _currentPhoto.notes.isNotEmpty
                                  ? AppColors.textPrimary
                                  : AppColors.textTertiary,
                              fontStyle: _currentPhoto.notes.isNotEmpty
                                  ? FontStyle.normal
                                  : FontStyle.italic,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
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
