import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/product_import.dart';

/// Settings > Import products: add many products at once from a CSV file
/// (for example a list made in Excel or Google Sheets).
class ImportProductsScreen extends StatefulWidget {
  const ImportProductsScreen({super.key});

  @override
  State<ImportProductsScreen> createState() => _ImportProductsScreenState();
}

class _ImportProductsScreenState extends State<ImportProductsScreen> {
  ImportPreview? _preview;
  ImportResult? _result;
  String? _fileName;
  bool _busy = false;
  int _done = 0;

  Future<void> _choose() async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickFiles();
    if (picked.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = <int>[];
      await for (final chunk in picked.first.readAsByteStream()) {
        bytes.addAll(chunk);
      }
      final text = utf8.decode(bytes, allowMalformed: true);
      setState(() {
        _fileName = picked.first.name;
        _preview = ProductImport.parse(text);
        _result = null;
      });
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(AppStrings.importReadFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final preview = _preview;
    if (preview == null || preview.rows.isEmpty) return;
    final session = context.read<SessionProvider>().session;
    setState(() {
      _busy = true;
      _done = 0;
    });
    final result = await ProductImport(
      products: session.products,
      categories: session.categories,
    ).run(preview.rows, onProgress: (n) {
      if (mounted) setState(() => _done = n);
    });
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
      _preview = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.importTitle)),
      body: ListView(
        padding: AppSpacing.screenPadding.copyWith(
          top: AppSpacing.lg,
          bottom: AppSpacing.xxxl,
        ),
        children: [
          if (result != null)
            _ResultCard(result: result)
          else if (preview != null)
            _PreviewCard(fileName: _fileName ?? '', preview: preview)
          else
            const _HowTo(),
          const SizedBox(height: AppSpacing.lg),
          if (_busy && preview != null)
            Column(
              children: [
                LinearProgressIndicator(
                  value: preview.rows.isEmpty
                      ? null
                      : _done / preview.rows.length,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  AppStrings.importProgress(_done, preview.rows.length),
                  style: AppTypography.caption,
                ),
              ],
            )
          else if (preview != null && preview.rows.isNotEmpty) ...[
            AppButton.primary(
              label: AppStrings.importButton(preview.rows.length),
              icon: Icons.playlist_add,
              onPressed: _import,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: AppStrings.importOtherFile,
              expand: true,
              onPressed: _choose,
            ),
          ] else
            AppButton.secondary(
              label: result == null
                  ? AppStrings.importChooseFile
                  : AppStrings.importAnotherFile,
              icon: Icons.upload_file,
              isLoading: _busy,
              onPressed: _choose,
            ),
          if (result != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: AppStrings.done,
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.importHowTitle, style: AppTypography.heading),
            const SizedBox(height: AppSpacing.sm),
            Text(AppStrings.importHowBody, style: AppTypography.body),
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.green50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                AppStrings.importExample,
                style: TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(AppStrings.importHowNote, style: AppTypography.caption),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.fileName, required this.preview});

  final String fileName;
  final ImportPreview preview;

  @override
  Widget build(BuildContext context) {
    final cats = preview.categories.toList()..sort();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(fileName, style: AppTypography.caption),
            const SizedBox(height: AppSpacing.xs),
            Text(
              AppStrings.importFound(preview.rows.length, cats.length),
              style: AppTypography.heading,
            ),
            if (cats.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final c in cats)
                    Chip(
                      label: Text(c),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(AppStrings.importExistingNote, style: AppTypography.caption),
            _Problems(problems: preview.problems),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final ImportResult result;

  @override
  Widget build(BuildContext context) {
    final r = result;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 40),
            const SizedBox(height: AppSpacing.sm),
            Text(AppStrings.importAdded(r.added), style: AppTypography.heading),
            if (r.categorized > 0)
              Text(
                AppStrings.importCategorized(r.categorized),
                style: AppTypography.body,
              ),
            if (r.skipped.isNotEmpty)
              Text(
                AppStrings.importSkipped(r.skipped),
                style: AppTypography.body,
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(AppStrings.importAfterNote, style: AppTypography.caption),
            _Problems(problems: r.problems),
          ],
        ),
      ),
    );
  }
}

class _Problems extends StatelessWidget {
  const _Problems({required this.problems});

  final List<ImportProblem> problems;

  @override
  Widget build(BuildContext context) {
    if (problems.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.importProblems(problems.length),
            style: AppTypography.bodyStrong.copyWith(color: AppColors.dangerText),
          ),
          for (final p in problems.take(20))
            Text('• $p', style: AppTypography.caption),
          if (problems.length > 20)
            Text(
              AppStrings.importMoreProblems(problems.length - 20),
              style: AppTypography.caption,
            ),
        ],
      ),
    );
  }
}
