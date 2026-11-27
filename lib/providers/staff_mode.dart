import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app_lock_provider.dart';

/// Staff mode (Phase 19): a staff member opened the app with their PIN.
/// Screens hide owner-only things (costs, profit, editing, voids, reports,
/// settings) when this is true.
extension StaffMode on BuildContext {
  /// Watches the mode in build(); false when there is no lock provider
  /// (some screen tests).
  bool get isStaff {
    try {
      return select<AppLockProvider, bool>((l) => l.isStaff);
    } on ProviderNotFoundException {
      return false;
    }
  }

  /// Same, for callbacks (does not rebuild).
  bool get isStaffNow {
    try {
      return read<AppLockProvider>().isStaff;
    } on ProviderNotFoundException {
      return false;
    }
  }

  /// The staff member's id for new sales, or null for the owner.
  String? get staffIdNow {
    try {
      return read<AppLockProvider>().staff?.id;
    } on ProviderNotFoundException {
      return null;
    }
  }
}
