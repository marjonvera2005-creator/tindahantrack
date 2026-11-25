import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../models/category.dart';
import '../../../repositories/category_repository.dart';

/// Add or rename a category. Returns the saved category, or null.
Future<Category?> showCategoryNameDialog(
  BuildContext context, {
  required CategoryRepository repository,
  Category? existing,
}) => showDialog<Category>(
  context: context,
  builder: (_) =>
      _CategoryNameDialog(repository: repository, existing: existing),
);

class _CategoryNameDialog extends StatefulWidget {
  const _CategoryNameDialog({required this.repository, this.existing});

  final CategoryRepository repository;
  final Category? existing;

  @override
  State<_CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<_CategoryNameDialog> {
  late final _controller = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = AppStrings.categoryNameRequired);
      return;
    }
    if (text.length > AppConstants.categoryNameMax) {
      setState(() => _error = AppStrings.categoryNameTooLong);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final existing = widget.existing;
    final result = existing == null
        ? await widget.repository.create(text)
        : await widget.repository.rename(existing.id, text);
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        Navigator.of(context).pop(value);
      case Err(:final failure):
        setState(() {
          _saving = false;
          _error = switch (failure) {
            AppFailure.duplicateName => AppStrings.categoryNameInUse,
            AppFailure.invalidInput => AppStrings.categoryNameRequired,
            _ => AppStrings.saveFailed,
          };
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.existing == null;
    return AlertDialog(
      title: Text(isNew ? AppStrings.addCategory : AppStrings.renameCategory),
      content: FieldShell(
        label: AppStrings.categoryNameLabel,
        errorText: _error,
        child: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: AppConstants.categoryNameMax,
          textCapitalization: TextCapitalization.words,
          decoration: appInputDecoration(
            hasError: _error != null,
            hintText: AppStrings.categoryNameHint,
          ).copyWith(counterText: ''),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        AppButton.primary(
          label: isNew ? AppStrings.add : AppStrings.save,
          expand: false,
          large: false,
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
