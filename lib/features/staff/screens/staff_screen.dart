import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/result.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/field_shell.dart';
import '../../../models/staff.dart';
import '../../../providers/app_lock_provider.dart';
import '../../../providers/session_provider.dart';
import '../../../repositories/staff_repository.dart';
import '../../../session/owner_session.dart';
import '../../authentication/screens/pin_setup_screen.dart';

/// Owner only (Settings → Staff): add helpers with their own PIN, see what
/// each sold today, and remove them.
class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  late final OwnerSession _session = context.read<SessionProvider>().session;
  List<StaffWithToday>? _staff;
  StreamSubscription<Set<AppTable>>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
    _changes = _session.changes
        .watch({AppTable.staff, AppTable.sales})
        .listen((_) => _load());
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await _session.staff.listWithToday();
    if (mounted) setState(() => _staff = list);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _add() async {
    final added = await showDialog<bool>(
      context: context,
      builder: (_) => _AddStaffDialog(session: _session),
    );
    if (added == true && mounted) _say(AppStrings.staffAdded);
  }

  Future<void> _remove(StaffMember member) async {
    final ok = await ConfirmSheet.show(
      context,
      title: AppStrings.removeStaffTitle,
      message: AppStrings.removeStaffMessage(member.name),
      confirmLabel: AppStrings.removeStaff,
      isDanger: true,
    );
    if (!ok || !mounted) return;
    final r = await _session.staff.remove(member.id);
    if (mounted) _say(r.isOk ? AppStrings.staffRemoved : AppStrings.saveFailed);
  }

  @override
  Widget build(BuildContext context) {
    final hasPin = context.select<AppLockProvider, bool>((l) => l.hasPin);
    final staff = _staff;
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.staffTitle)),
      floatingActionButton: hasPin
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: _add,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(AppStrings.addStaff),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.lg,
          AppSpacing.screen,
          96,
        ),
        children: [
          Text(AppStrings.staffIntro, style: AppTypography.body),
          const SizedBox(height: AppSpacing.lg),
          if (!hasPin)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.staffNeedsPinTitle,
                      style: AppTypography.heading,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      AppStrings.staffNeedsPinMessage,
                      style: AppTypography.body,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppButton.primary(
                      label: AppStrings.setPin,
                      icon: Icons.lock_outline,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PinSetupScreen(
                            mode: PinSetupMode.settings,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (staff == null)
            const Center(child: CircularProgressIndicator())
          else if (staff.isEmpty)
            Text(AppStrings.staffEmpty, style: AppTypography.caption)
          else ...[
            Card(
              child: Column(
                children: [
                  for (final s in staff)
                    ListTile(
                      leading: CircleAvatar(
                        child: Text(s.staff.name.characters.first.toUpperCase()),
                      ),
                      title: Text(s.staff.name),
                      subtitle: Text(
                        AppStrings.staffToday(
                          s.salesToday,
                          Money.format(s.totalTodayCentavos),
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () => _remove(s.staff),
                        child: Text(AppStrings.removeStaff),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(AppStrings.staffPinLengthNote, style: AppTypography.caption),
          ],
        ],
      ),
    );
  }
}

class _AddStaffDialog extends StatefulWidget {
  const _AddStaffDialog({required this.session});

  final OwnerSession session;

  @override
  State<_AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<_AddStaffDialog> {
  final _name = TextEditingController();
  final _pin = TextEditingController();
  final _again = TextEditingController();
  String? _nameError;
  String? _pinError;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _pin.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final lock = context.read<AppLockProvider>();
    final digits = lock.pinLength;
    setState(() {
      _nameError = null;
      _pinError = null;
    });
    if (_pin.text.length != digits) {
      setState(() => _pinError = AppStrings.staffPinHint(digits));
      return;
    }
    if (_pin.text != _again.text) {
      setState(() => _pinError = AppStrings.staffPinsDontMatch);
      return;
    }
    setState(() => _busy = true);
    Result<StaffMember> r;
    try {
      r = await widget.session.staff.add(
        name: _name.text,
        pin: _pin.text,
        pinLength: digits,
        isOwnerPin: lock.pinService.isOwnerPin,
      );
    } catch (_) {
      // Never leave the dialog stuck on "Saving".
      r = const Err(AppFailure.database);
    }
    if (!mounted) return;
    switch (r) {
      case Ok():
        Navigator.of(context).pop(true);
      case Err(:final detail):
        setState(() {
          _busy = false;
          switch (detail) {
            case StaffRule.name:
              _nameError = AppStrings.staffNameNeeded;
            case StaffRule.nameTaken:
              _nameError = AppStrings.staffNameTaken;
            case StaffRule.tooMany:
              _nameError = AppStrings.staffTooMany;
            case StaffRule.pin:
              _pinError = AppStrings.staffPinHint(digits);
            case StaffRule.pinTaken:
              _pinError = AppStrings.staffPinTaken;
            default:
              _nameError = AppStrings.saveFailed;
          }
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = context.select<AppLockProvider, int>((l) => l.pinLength);
    Widget pinField(TextEditingController c, String label, {String? error}) =>
        FieldShell(
          label: label,
          errorText: error,
          child: TextField(
            controller: c,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: digits,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            enableSuggestions: false,
            autocorrect: false,
            decoration: appInputDecoration(
              hasError: error != null,
            ).copyWith(counterText: '', hintText: '•' * digits),
          ),
        );

    return AlertDialog(
      title: Text(AppStrings.addStaff),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldShell(
              label: AppStrings.staffNameLabel,
              errorText: _nameError,
              child: TextField(
                controller: _name,
                autofocus: true,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                decoration: appInputDecoration(
                  hasError: _nameError != null,
                ).copyWith(counterText: ''),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            pinField(_pin, AppStrings.staffPinLabel),
            const SizedBox(height: AppSpacing.md),
            pinField(_again, AppStrings.staffPinAgainLabel, error: _pinError),
            const SizedBox(height: AppSpacing.xs),
            Text(AppStrings.staffPinHint(digits), style: AppTypography.caption),
          ],
        ),
      ),
      actions: [
        AppButton.text(
          label: AppStrings.cancel,
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        ),
        AppButton.primary(
          label: AppStrings.addStaff,
          expand: false,
          large: false,
          isLoading: _busy,
          onPressed: _save,
        ),
      ],
    );
  }
}
