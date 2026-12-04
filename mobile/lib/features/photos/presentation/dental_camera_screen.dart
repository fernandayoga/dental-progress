import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import 'widgets/dental_frame_overlay.dart';

class DentalCameraResult {
  final XFile file;
  final Uint8List bytes;
  final String? selectedCategory;

  const DentalCameraResult({
    required this.file,
    required this.bytes,
    this.selectedCategory,
  });
}

class DentalCameraScreen extends StatefulWidget {
  final String initialCategory;

  const DentalCameraScreen({
    super.key,
    required this.initialCategory,
  });

  @override
  State<DentalCameraScreen> createState() => _DentalCameraScreenState();
}

class _DentalCameraScreenState extends State<DentalCameraScreen> {
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  CameraController? _controller;
  bool _isInitializing = true;
  String? _cameraError;
  bool _isCapturing = false;
  FlashMode _flashMode = FlashMode.off;

  late String _activeGuide;
  XFile? _capturedFile;
  Uint8List? _capturedBytes;

  final List<String> _guideOptions = const [
    'Upper Occlusal',
    'Lower Occlusal',
    'Frontal Smile',
    'PasFoto',
    'Right Lateral',
    'Left Lateral',
    'None',
  ];

  @override
  void initState() {
    super.initState();
    _activeGuide = _guideOptions.contains(widget.initialCategory)
        ? widget.initialCategory
        : 'Upper Occlusal';
    _initCameras();
  }

  Future<void> _initCameras() async {
    setState(() {
      _isInitializing = true;
      _cameraError = null;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) return;

      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _cameraError = 'Tidak ada kamera terdeteksi di perangkat ini.';
        });
        return;
      }

      // Prefer back camera on mobile if available
      final backIdx = cameras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      _cameras = cameras;
      _selectedCameraIndex = backIdx >= 0 ? backIdx : 0;

      await _startController(_cameras[_selectedCameraIndex]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _cameraError = 'Gagal mengakses kamera: $e';
      });
    }
  }

  Future<void> _startController(CameraDescription camera) async {
    final prevController = _controller;
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await prevController?.dispose();
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _isInitializing = false;
        _cameraError = null;
      });
    } catch (e) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _controller = null;
        _isInitializing = false;
        _cameraError = 'Kamera tidak dapat diinisialisasi: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    setState(() => _isInitializing = true);
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _startController(_cameras[_selectedCameraIndex]);
  }

  Future<void> _toggleFlash() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final nextMode =
        _flashMode == FlashMode.off ? FlashMode.torch : FlashMode.off;
    try {
      await ctrl.setFlashMode(nextMode);
      if (mounted) {
        setState(() => _flashMode = nextMode);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Flash tidak didukung pada perangkat/browser ini.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _takePicture() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _isCapturing) return;

    setState(() => _isCapturing = true);
    try {
      final file = await ctrl.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _capturedFile = file;
        _capturedBytes = bytes;
        _isCapturing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCapturing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil foto: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _fallbackSystemPicker(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      Navigator.of(context).pop(
        DentalCameraResult(
          file: file,
          bytes: bytes,
          selectedCategory: _activeGuide == 'None' ? null : _activeGuide,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih foto: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _confirmCapturedPhoto() {
    if (_capturedFile == null || _capturedBytes == null) return;
    Navigator.of(context).pop(
      DentalCameraResult(
        file: _capturedFile!,
        bytes: _capturedBytes!,
        selectedCategory: _activeGuide == 'None' ? null : _activeGuide,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Top Clinical Camera Controls
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              color: Colors.black,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Tutup Kamera',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: Text(
                      'Clinical Dental Camera',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_capturedBytes == null && !kIsWeb && _controller != null)
                    IconButton(
                      icon: Icon(
                        _flashMode == FlashMode.torch
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        color: _flashMode == FlashMode.torch
                            ? AppColors.warning
                            : Colors.white,
                      ),
                      tooltip: 'Toggle Flash',
                      onPressed: _toggleFlash,
                    ),
                  if (_capturedBytes == null && _cameras.length > 1)
                    IconButton(
                      icon: const Icon(
                        Icons.cameraswitch_rounded,
                        color: Colors.white,
                      ),
                      tooltip: 'Ganti Kamera',
                      onPressed: _switchCamera,
                    ),
                ],
              ),
            ),

            // Frame Guide Selector Bar (Occlusal Atas / Bawah / PasFoto / dll.)
            Container(
              height: 44,
              color: const Color(0xFF0F172A),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _guideOptions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final option = _guideOptions[index];
                  final isSelected = _activeGuide == option;
                  final isOcclusal = option == 'Upper Occlusal' ||
                      option == 'Lower Occlusal';
                  final label = option == 'None' ? 'Tanpa Frame' : option;

                  return GestureDetector(
                    onTap: () => setState(() => _activeGuide = option),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : Colors.white.withValues(alpha: 0.1),
                        borderRadius: AppDimensions.roundedPill,
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF2DD4BF)
                              : (isOcclusal
                                  ? const Color(0xFF2DD4BF).withValues(alpha: 0.45)
                                  : Colors.white24),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isOcclusal) ...[
                            Icon(
                              option == 'Upper Occlusal'
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                          ],
                          Text(
                            label,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Camera Preview or Captured Review Viewport
            Expanded(
              child: _buildViewport(),
            ),

            // Bottom Action Bar
            _buildBottomControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildViewport() {
    if (_capturedBytes != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: Colors.black,
            child: Image.memory(_capturedBytes!, fit: BoxFit.contain),
          ),
          DentalFrameOverlay(
            category: _activeGuide,
            dimOutside: false,
            showLabels: false,
          ),
        ],
      );
    }

    if (_isInitializing) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 12),
            Text(
              'Mempersiapkan kamera klinis...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (_cameraError != null || _controller == null || !_controller!.value.isInitialized) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_rounded,
                color: Colors.white54,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                _cameraError ?? 'Kamera belum siap digunakan.',
                style: const TextStyle(color: Colors.white, fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Anda dapat mencoba ulang akses kamera atau mengambil foto via kamera sistem / galeri.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _initCameras,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Coba Lagi'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _fallbackSystemPicker(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: const Text('Kamera Sistem'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _fallbackSystemPicker(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 18),
                    label: const Text('Pilih Galeri'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white24,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: CameraPreview(_controller!),
          ),
          DentalFrameOverlay(category: _activeGuide),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    if (_capturedBytes != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        color: Colors.black,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _capturedFile = null;
                    _capturedBytes = null;
                  });
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Foto Ulang'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _confirmCapturedPhoto,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Gunakan Foto'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      color: Colors.black,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            icon: const Icon(
              Icons.photo_library_outlined,
              color: Colors.white70,
              size: 26,
            ),
            tooltip: 'Pilih dari Galeri',
            onPressed: () => _fallbackSystemPicker(ImageSource.gallery),
          ),
          GestureDetector(
            onTap: _isCapturing ? null : _takePicture,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              padding: const EdgeInsets.all(4),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isCapturing ? Colors.grey : AppColors.primary,
                ),
                child: _isCapturing
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Icon(
                        Icons.camera_alt_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
              ),
            ),
          ),
          const SizedBox(width: 48), // Balances gallery icon
        ],
      ),
    );
  }
}

