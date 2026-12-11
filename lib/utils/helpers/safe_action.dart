import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'snackbar_helper.dart';

/// Runs a network/database action and shows a message instead of failing silently.
///
/// - [FormatException] is used for validation errors; its message is shown as a warning.
/// - [PostgrestException] shows the database message.
/// - Anything else shows [failureMessage].
///
/// Returns true when the action finished without an error.
Future<bool> runSafely(
  Future<void> Function() action, {
  String? successMessage,
  String failureMessage = 'Something went wrong. Please try again.',
}) async {
  try {
    await action();
    if (successMessage != null) SnackbarHelper.successSnackBar(successMessage);
    return true;
  } on FormatException catch (e) {
    SnackbarHelper.warningSnackBar(e.message);
    return false;
  } on PostgrestException catch (e) {
    debugPrint('Supabase error: ${e.message}');
    SnackbarHelper.errorSnackBar('$failureMessage (${e.message})');
    return false;
  } catch (e) {
    debugPrint('Action failed: $e');
    SnackbarHelper.errorSnackBar(failureMessage);
    return false;
  }
}
