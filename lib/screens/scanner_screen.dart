import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/leaf_classifier_service.dart';
import '../theme/leafcheck_theme.dart';
import '../widgets/plant_library_view.dart';
import '../widgets/viewfinder_overlay.dart';
import 'result_screen.dart';

enum _ActiveTab { scanner, library }

/// Primary offline herbal leaf scanner and medicinal plant library screen.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    this.classifierService,
    this.enableCamera = true,
  });

  final LeafClassifierService? classifierService;

  /// Allows widget tests to disable hardware camera initialization.
  final bool enableCamera;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver {
  late final LeafClassifierService _classifier;
  late final bool _ownsClassifier;
  final ImagePicker _imagePicker = ImagePicker();

  _ActiveTab _activeTab = _ActiveTab.scanner;

  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isInitializingCamera = false;
  String? _cameraError;

  FlashMode _flashMode = FlashMode.off;
  bool _isModelLoading = true;
  bool _isProcessing = false;

  Offset? _focusPoint;
  Timer? _focusIndicatorTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsClassifier = widget.classifierService == null;
    _classifier = widget.classifierService ?? LeafClassifierService();
    _initializeResources();
  }

  Future<void> _initializeResources() async {
    await _loadModel();
    if (widget.enableCamera && _activeTab == _ActiveTab.scanner && mounted) {
      await _initializeCamera();
    }
  }

  Future<void> _loadModel() async {
    if (mounted) {
      setState(() => _isModelLoading = true);
    }
    await _classifier.initialize();
    if (mounted) {
      setState(() => _isModelLoading = false);
    }
  }

  Future<void> _initializeCamera() async {
    if (!widget.enableCamera ||
        _activeTab != _ActiveTab.scanner ||
        _isInitializingCamera) {
      return;
    }
    _isInitializingCamera = true;

    try {
      final cameras = await availableCameras();
      if (!mounted || _activeTab != _ActiveTab.scanner) return;

      if (cameras.isEmpty) {
        setState(() {
          _cameraError = 'No camera detected on this device.';
          _isCameraInitialized = false;
        });
        return;
      }

      final selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      if (!mounted || _activeTab != _ActiveTab.scanner) {
        await controller.dispose();
        return;
      }

      try {
        await controller.setFlashMode(_flashMode);
      } on CameraException {
        _flashMode = FlashMode.off;
      }

      final previous = _cameraController;
      _cameraController = controller;
      if (previous != null) {
        await previous.dispose();
      }

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _cameraError = null;
        });
      }
    } on CameraException catch (error) {
      if (mounted) {
        setState(() {
          _cameraError = error.description ?? 'Camera access unavailable.';
          _isCameraInitialized = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _cameraError = 'Unable to start camera: $error';
          _isCameraInitialized = false;
        });
      }
    } finally {
      _isInitializingCamera = false;
    }
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    if (mounted) {
      setState(() {
        _isCameraInitialized = false;
        _flashMode = FlashMode.off;
      });
    }
    if (controller != null) {
      await controller.dispose();
    }
  }

  Future<void> _switchTab(_ActiveTab nextTab) async {
    if (_activeTab == nextTab || !mounted) return;

    setState(() => _activeTab = nextTab);

    if (nextTab == _ActiveTab.library) {
      await _disposeCamera();
    } else if (widget.enableCamera &&
        _cameraController == null &&
        !_isInitializingCamera) {
      await _initializeCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.enableCamera) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _disposeCamera();
    } else if (state == AppLifecycleState.resumed) {
      if (_activeTab == _ActiveTab.scanner &&
          _cameraController == null &&
          !_isInitializingCamera) {
        _initializeCamera();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusIndicatorTimer?.cancel();
    _cameraController?.dispose();
    if (_ownsClassifier) {
      _classifier.dispose();
    }
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    final nextMode =
        _flashMode == FlashMode.off ? FlashMode.torch : FlashMode.off;
    try {
      await controller.setFlashMode(nextMode);
      if (mounted) {
        setState(() => _flashMode = nextMode);
      }
    } on CameraException {
      if (mounted) {
        _showMessage('Flash is not available on this camera.');
      }
    }
  }

  Future<void> _onTapToFocus(
    TapDownDetails details,
    BoxConstraints constraints,
  ) async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;

    final localPos = details.localPosition;
    final normalized = Offset(
      (localPos.dx / constraints.maxWidth).clamp(0.0, 1.0),
      (localPos.dy / constraints.maxHeight).clamp(0.0, 1.0),
    );

    _focusIndicatorTimer?.cancel();
    setState(() => _focusPoint = localPos);
    _focusIndicatorTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) {
        setState(() => _focusPoint = null);
      }
    });

    try {
      await controller.setFocusPoint(normalized);
      await controller.setExposurePoint(normalized);
    } on CameraException {
      // Some devices/simulators do not support manual focus points.
    }
  }

  Future<void> _captureAndClassify() async {
    final controller = _cameraController;
    if (_isProcessing ||
        controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }

    if (!_ensureModelReady()) return;

    setState(() => _isProcessing = true);
    try {
      // High-resolution still capture (never use preview stream frames).
      final xFile = await controller.takePicture();
      final bytes = await xFile.readAsBytes();

      // Keep scanning strictly stateless with no saved scan artifacts.
      try {
        await File(xFile.path).delete();
      } catch (_) {}

      await _classifyAndNavigate(bytes);
    } on CameraException catch (error) {
      _showMessage(error.description ?? 'Failed to capture photo.');
    } catch (error) {
      _showMessage('Scan failed: $error');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isProcessing) return;
    if (!_ensureModelReady()) return;

    try {
      final picked = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;

      setState(() => _isProcessing = true);
      final bytes = await picked.readAsBytes();
      await _classifyAndNavigate(bytes);
    } catch (error) {
      _showMessage('Unable to read image from gallery: $error');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  bool _ensureModelReady() {
    if (_classifier.isReady) return true;
    _showMessage(
      _classifier.loadError ??
          'Offline model is still loading. Please wait a moment.',
    );
    return false;
  }

  Future<void> _classifyAndNavigate(Uint8List imageBytes) async {
    final outcome = await _classifier.classifyImageBytes(imageBytes);
    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultScreen(
          imageBytes: imageBytes,
          outcome: outcome,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isScanner = _activeTab == _ActiveTab.scanner;

    return Scaffold(
      backgroundColor: isScanner ? Colors.black : LeafCheckColors.warmOffWhite,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (isScanner) ...[
            _buildPreviewArea(),
            const ViewfinderOverlay(),
            if (_focusPoint != null) ViewfinderOverlay(focusPoint: _focusPoint),
          ],
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                if (!_isModelLoading && _classifier.loadError != null)
                  _buildModelWarningBanner(),
                if (isScanner) ...[
                  const Spacer(),
                  _buildGuidancePill(),
                  const SizedBox(height: 16),
                  _buildBottomControls(),
                  _buildAiDisclaimerFooter(darkBackground: true),
                ] else ...[
                  Expanded(
                    child: PlantLibraryView(
                      plants: _classifier.database.allPlants,
                      isLoading: _isModelLoading,
                    ),
                  ),
                  _buildAiDisclaimerFooter(darkBackground: false),
                ],
              ],
            ),
          ),
          if (_isProcessing) _buildProcessingOverlay(),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final isScanner = _activeTab == _ActiveTab.scanner;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: isScanner
                  ? Colors.black.withValues(alpha: 0.45)
                  : LeafCheckColors.softLeafSurface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isScanner ? Colors.white24 : LeafCheckColors.subtleBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.eco_rounded,
                  size: 17,
                  color: isScanner
                      ? LeafCheckColors.mintHighlight
                      : LeafCheckColors.forestGreen,
                ),
                const SizedBox(width: 6),
                Text(
                  'LeafCheck',
                  style: TextStyle(
                    color: isScanner ? Colors.white : LeafCheckColors.charcoalText,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _TopModeSwitcher(
            activeTab: _activeTab,
            onSelect: _switchTab,
          ),
          const Spacer(),
          if (isScanner)
            _CircleIconButton(
              icon: _flashMode == FlashMode.torch
                  ? Icons.flash_on_rounded
                  : Icons.flash_off_rounded,
              tooltip: _flashMode == FlashMode.torch
                  ? 'Turn flash off'
                  : 'Turn flash on',
              onPressed: _isCameraInitialized ? _toggleFlash : null,
            ),
        ],
      ),
    );
  }

  Widget _buildAiDisclaimerFooter({required bool darkBackground}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Text(
        'LeafCheck is AI and can make mistakes — always double-check.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: darkBackground ? Colors.white70 : LeafCheckColors.mutedText,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
      ),
    );
  }

  Widget _buildPreviewArea() {
    final controller = _cameraController;
    if (_isCameraInitialized &&
        controller != null &&
        controller.value.isInitialized) {
      return LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _onTapToFocus(details, constraints),
            child: SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: constraints.maxWidth,
                  height: constraints.maxWidth * controller.value.aspectRatio,
                  child: CameraPreview(controller),
                ),
              ),
            ),
          );
        },
      );
    }

    return Container(
      color: const Color(0xFF101C15),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _cameraError != null
                ? Icons.no_photography_outlined
                : Icons.camera_alt_outlined,
            size: 48,
            color: LeafCheckColors.mintHighlight,
          ),
          const SizedBox(height: 12),
          Text(
            _cameraError ??
                (widget.enableCamera
                    ? 'Initializing camera...'
                    : 'Camera preview disabled'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 15),
          ),
          if (_cameraError != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _initializeCamera,
              style: OutlinedButton.styleFrom(
                foregroundColor: LeafCheckColors.mintHighlight,
                side: const BorderSide(color: LeafCheckColors.mintHighlight),
                minimumSize: const Size(160, 42),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry Camera'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModelWarningBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: LeafCheckColors.cautionBg.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: LeafCheckColors.cautionAmber,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _classifier.loadError!,
              style: const TextStyle(
                color: LeafCheckColors.charcoalText,
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ),
          TextButton(
            onPressed: _loadModel,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

 Widget _buildGuidancePill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'Center a leaf • Tap preview to focus',
        style: TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 0, 36, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _CircleIconButton(
            icon: Icons.photo_library_rounded,
            tooltip: 'Pick from gallery',
            size: 52,
            onPressed: _isProcessing ? null : _pickFromGallery,
          ),
          const SizedBox(width: 28),
          GestureDetector(
            onTap: (_isCameraInitialized && !_isProcessing)
                ? _captureAndClassify
                : null,
            child: Semantics(
              button: true,
              label: 'Capture leaf photo',
              child: Container(
                width: 78,
                height: 78,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _isCameraInitialized
                        ? Colors.white
                        : Colors.white38,
                    width: 4,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isCameraInitialized
                        ? LeafCheckColors.mintHighlight
                        : Colors.white24,
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: LeafCheckColors.forestGreen,
                    size: 32,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 80),
        ],
      ),
    );
  }

  Widget _buildProcessingOverlay() {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.6),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            color: LeafCheckColors.warmOffWhite,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: LeafCheckColors.forestGreen),
              SizedBox(height: 14),
              Text(
                'Analyzing leaf offline...',
                style: TextStyle(
                  color: LeafCheckColors.charcoalText,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopModeSwitcher extends StatelessWidget {
  const _TopModeSwitcher({
    required this.activeTab,
    required this.onSelect,
  });

  final _ActiveTab activeTab;
  final ValueChanged<_ActiveTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final isScanner = activeTab == _ActiveTab.scanner;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isScanner
            ? Colors.black.withValues(alpha: 0.52)
            : LeafCheckColors.softLeafSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isScanner ? Colors.white24 : LeafCheckColors.subtleBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModePill(
            label: 'Scanner',
            selected: isScanner,
            onDark: isScanner,
            onTap: () => onSelect(_ActiveTab.scanner),
          ),
          _ModePill(
            label: 'Library',
            selected: !isScanner,
            onDark: isScanner,
            onTap: () => onSelect(_ActiveTab.library),
          ),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.onDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool onDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color fgColor;

    if (selected) {
      bgColor = onDark ? LeafCheckColors.mintHighlight : LeafCheckColors.forestGreen;
      fgColor = onDark ? LeafCheckColors.forestGreen : Colors.white;
    } else {
      bgColor = Colors.transparent;
      fgColor = onDark ? Colors.white70 : LeafCheckColors.charcoalText;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: fgColor,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.48),
      shape: const CircleBorder(
        side: BorderSide(color: Colors.white24),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        icon: Icon(
          icon,
          color: onPressed != null ? Colors.white : Colors.white38,
        ),
      ),
    );
  }
}