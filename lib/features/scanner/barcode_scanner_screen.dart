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
  const ScanFeedback.ok(
    this.message, {
    this.quantity,
    this.onStep,
    this.onSetCount,
  }) : ok = true;
  const ScanFeedback.problem(this.message)
    : ok = false,
      quantity = null,
      onStep = null,
      onSetCount = null;

  final String message;
  final bool ok;

  /// The scanned item's quantity on the sale (for example "6"). With
  /// [onStep]/[onSetCount] the scanner shows − 6 + so 6 of the same item
  /// need one scan, not six.
  final String? quantity;

  /// One more (+1) or one less (-1). Returns the updated feedback.
  final Future<ScanFeedback> Function(int step)? onStep;

  /// Typed count (for example 6). Returns the updated feedback.
  final Future<ScanFeedback> Function(int count)? onSetCount;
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

  /// Tests run without a camera; the rest of the screen still works.
  @visibleForTesting
  static bool useCamera = true;

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final MobileScannerController? _controller =
      BarcodeScannerScreen.useCamera
      ? MobileScannerController(
          formats: const [BarcodeFormat.all],
          detectionSpeed: DetectionSpeed.normal,
        )
      : null;

  /// The same code seen again this soon is the same item still in view.
  static const _repeatGap = Duration(milliseconds: 1800);

  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _busy = false;
  bool _done = false;
  ScanFeedback? _feedback;

  @override
  void dispose() {
    _controller?.dispose();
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

  Future<void> _run(Future<ScanFeedback> Function() action) async {
    setState(() => _busy = true);
    final feedback = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _feedback = feedback;
    });
  }

  Future<void> _typeCount(ScanFeedback f) async {
    final n = await showDialog<int>(
      context: context,
      builder: (_) => _CountDialog(current: f.quantity ?? ''),
    );
    if (n != null && mounted) await _run(() => f.onSetCount!(n));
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
            if (_controller case final controller?)
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: controller,
              builder: (context, state, _) {
                if (state.torchState == TorchState.unavailable) {
                  return const SizedBox.shrink();
                }
                final on = state.torchState == TorchState.on;
                return IconButton(
                  tooltip: on ? AppStrings.lightOff : AppStrings.lightOn,
                  icon: Icon(on ? Icons.flash_on : Icons.flash_off),
                  onPressed: controller.toggleTorch,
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
                  if (_controller case final controller?)
                    MobileScanner(
                      controller: controller,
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
                    if (feedback != null &&
                        feedback.ok &&
                        feedback.onStep != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _QuantityRow(
                        quantity: feedback.quantity ?? '',
                        enabled: !_busy,
                        onMinus: () => _run(() => feedback.onStep!(-1)),
                        onPlus: () => _run(() => feedback.onStep!(1)),
                        onType: feedback.onSetCount == null
                            ? null
                            : () => _typeCount(feedback),
                      ),
                    ],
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

/// − 6 + under the camera for the item just scanned. Tap the number to
/// type it.
class _QuantityRow extends StatelessWidget {
  const _QuantityRow({
    required this.quantity,
    required this.enabled,
    required this.onMinus,
    required this.onPlus,
    required this.onType,
  });

  final String quantity;
  final bool enabled;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onType;

  @override
  Widget build(BuildContext context) {
    Widget square(IconData icon, String tip, VoidCallback onTap) => SizedBox(
      width: 64,
      height: 56,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: enabled ? onTap : null,
        child: Icon(icon, semanticLabel: tip),
      ),
    );
    return Row(
      children: [
        square(Icons.remove, AppStrings.decrease, onMinus),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: SizedBox(
            height: 56,
            child: OutlinedButton(
              onPressed: enabled ? onType : null,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      quantity,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.numeric(AppTypography.heading),
                    ),
                  ),
                  if (onType != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(Icons.edit_outlined, size: 18),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        square(Icons.add, AppStrings.increase, onPlus),
      ],
    );
  }
}

/// "How many?" for the scanned item.
class _CountDialog extends StatefulWidget {
  const _CountDialog({required this.current});

  final String current;

  @override
  State<_CountDialog> createState() => _CountDialogState();
}

class _CountDialogState extends State<_CountDialog> {
  late final _count = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  void _submit() {
    final n = int.tryParse(_count.text.trim());
    if (n == null || n < 1 || n > 9999) {
      setState(() => _error = AppStrings.howManyError);
      return;
    }
    Navigator.of(context).pop(n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppStrings.howMany),
      content: FieldShell(
        label: AppStrings.howManyLabel(widget.current),
        errorText: _error,
        child: TextField(
          controller: _count,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 4,
          decoration: appInputDecoration(
            hasError: _error != null,
          ).copyWith(counterText: ''),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton.primary(
          label: AppStrings.ok,
          expand: false,
          large: false,
          onPressed: _submit,
        ),
      ],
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
