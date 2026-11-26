import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/field_shell.dart';

/// What happened after a scan in continuous mode (shown on the screen).
class ScanFeedback {
  const ScanFeedback.ok(this.message) : ok = true;
  const ScanFeedback.problem(this.message) : ok = false;

  final String message;
  final bool ok;
}

/// Opens the camera and returns the first barcode read, or null.
Future<String?> scanOneBarcode(BuildContext context) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );

/// Camera barcode scanner. Works offline: the reader is built into the app.
///
/// Without [onScan] it closes on the first code and returns it. With
/// [onScan] it stays open (scan item after item at the counter) and shows
/// the feedback for each code until the owner taps Done.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({
    super.key,
    this.onScan,
    this.title,
    this.finishLabel,
  });

  /// With [onScan]: shows this button next to Done; it closes the scanner
  /// with `true` (Quick sale: record the sale now).
  final String? finishLabel;

  final Future<ScanFeedback> Function(String code)? onScan;
  final String? title;

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.all],
    detectionSpeed: DetectionSpeed.normal,
  );

  /// The same code seen again this soon is the same item still in view.
  static const _repeatGap = Duration(milliseconds: 1800);

  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;
  bool _done = false;
  ScanFeedback? _feedback;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || _done) return;
    final code = capture.barcodes
        .map((b) => b.rawValue?.trim())
        .firstWhere((v) => v != null && v.isNotEmpty, orElse: () => null);
    if (code == null) return;
    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastAt) < _repeatGap) return;
    _lastCode = code;
    _lastAt = now;
    await _handle(code);
  }

  Future<void> _handle(String code) async {
    HapticFeedback.mediumImpact();
    final onScan = widget.onScan;
    if (onScan == null) {
      _done = true;
      Navigator.of(context).pop(code);
      return;
    }
    setState(() => _busy = true);
    final feedback = await onScan(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _feedback = feedback;
    });
  }

  Future<void> _typeCode() async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _TypeCodeDialog(),
    );
    if (code != null && mounted) await _handle(code);
  }

  @override
  Widget build(BuildContext context) {
    final feedback = _feedback;
    final continuous = widget.onScan != null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text(widget.title ?? AppStrings.scanBarcode),
          actions: [
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, state, _) {
                if (state.torchState == TorchState.unavailable) {
                  return const SizedBox.shrink();
                }
                final on = state.torchState == TorchState.on;
                return IconButton(
                  tooltip: on ? AppStrings.lightOff : AppStrings.lightOn,
                  icon: Icon(on ? Icons.flash_on : Icons.flash_off),
                  onPressed: _controller.toggleTorch,
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    errorBuilder: (context, error) => _CameraError(error),
                  ),
                  const IgnorePointer(child: _ScanFrame()),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.lg,
                AppSpacing.screen,
                AppSpacing.lg,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (feedback == null)
                      Text(
                        AppStrings.scanHint,
                        textAlign: TextAlign.center,
                        style: AppTypography.body.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: feedback.ok
                                ? AppColors.successTint
                                : AppColors.warningTint,
                            borderRadius: AppRadius.controlAll,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                feedback.ok
                                    ? Icons.check_circle_outline
                                    : Icons.warning_amber_rounded,
                                color: feedback.ok
                                    ? AppColors.successText
                                    : AppColors.warningText,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  feedback.message,
                                  style: AppTypography.bodyStrong.copyWith(
                                    color: feedback.ok
                                        ? AppColors.successText
                                        : AppColors.warningText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton.secondary(
                            label: AppStrings.typeCode,
                            icon: Icons.keyboard_outlined,
                            onPressed: _busy ? null : _typeCode,
                          ),
                        ),
                        if (continuous) ...[
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: widget.finishLabel == null
                                ? AppButton.primary(
                                    label: AppStrings.done,
                                    large: false,
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                  )
                                : AppButton.secondary(
                                    label: AppStrings.done,
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                  ),
                          ),
                        ],
                      ],
                    ),
                    if (continuous && widget.finishLabel != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      AppButton.primary(
                        label: widget.finishLabel!,
                        icon: Icons.check,
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(true),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Corner guide showing where to hold the barcode.
class _ScanFrame extends StatelessWidget {
  const _ScanFrame();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FractionallySizedBox(
        widthFactor: 0.78,
        child: AspectRatio(
          aspectRatio: 1.6,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.mustard500, width: 3),
              borderRadius: AppRadius.cardAll,
            ),
          ),
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError(this.error);

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white,
                size: 48,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                denied ? AppStrings.cameraDenied : AppStrings.cameraFailed,
                textAlign: TextAlign.center,
                style: AppTypography.body.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fallback when the camera can't read a code (worn label, no camera).
class _TypeCodeDialog extends StatefulWidget {
  const _TypeCodeDialog();

  @override
  State<_TypeCodeDialog> createState() => _TypeCodeDialogState();
}

class _TypeCodeDialogState extends State<_TypeCodeDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    final c = _code.text.trim();
    if (c.isNotEmpty) Navigator.of(context).pop(c);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppStrings.typeCode),
      content: FieldShell(
        label: AppStrings.barcodeLabel,
        child: TextField(
          controller: _code,
          autofocus: true,
          maxLength: 64,
          keyboardType: TextInputType.visiblePassword,
          decoration: appInputDecoration(hasError: false).copyWith(counterText: ''),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton.primary(
          label: AppStrings.useCode,
          expand: false,
          large: false,
          onPressed: _submit,
        ),
      ],
    );
  }
}
