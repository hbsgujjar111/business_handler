import 'package:get_storage/get_storage.dart';

/// Stores small local settings only. Never store passwords or tokens here
/// (on web this is browser localStorage).
class StorageService {
  StorageService._();

  static final _box = GetStorage();

  static const _selectedBusinessKey = 'selected_business_id';

  static Future<void> saveSelectedBusiness(String id) => _box.write(_selectedBusinessKey, id);

  static String? getSelectedBusiness() => _box.read<String>(_selectedBusinessKey);

  static Future<void> clear() => _box.erase();
}
