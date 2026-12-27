import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get_storage/get_storage.dart';

import '../models/dhikr_model.dart';

class DhikrProvider extends ChangeNotifier {
  static const String _storageKey = 'nuun_dhikr_list_v2';
  static const String _selectedKey = 'nuun_dhikr_selected_v1';

  final GetStorage _box = GetStorage('FabrikodQuran');
  List<DhikrItem> _items = [];
  int _selectedIndex = 0;

  DhikrProvider() {
    _load();
  }

  List<DhikrItem> get items => _items;
  int get selectedIndex => _selectedIndex;
  DhikrItem get current => _items[_selectedIndex.clamp(0, _items.length - 1)];

  void _load() {
    final defaults = buildDefaultDhikrList();
    final defaultsById = {for (final d in defaults) d.id: d};
    final raw = _box.read(_storageKey);
    if (raw is List && raw.isNotEmpty) {
      bool migrated = false;
      _items = raw.map((e) {
        final item = DhikrItem.fromJson(Map<String, dynamic>.from(e as Map));
        final def = defaultsById[item.id];
        if (def != null &&
            (item.arabicTitle.isEmpty ||
                (item.id == 'open_counter' && item.arabicTitle.isNotEmpty) ||
                (item.id == 'salawat' &&
                    item.arabic ==
                        'اللَّهُمَّ صَلِّ عَلَىٰ سَيِّدِنَا مُحَمَّدٍ وَعَلَىٰ آلِ سَيِّدِنَا مُحَمَّدٍ'))) {
          migrated = true;
          return DhikrItem(
            id: item.id,
            title: def.title,
            arabicTitle: def.arabicTitle,
            arabic: item.id == 'salawat' ? def.arabic : item.arabic,
            meaning: item.id == 'salawat' ? def.meaning : item.meaning,
            target: item.target,
            count: item.count,
          );
        }
        return item;
      }).toList();
      if (_box.read('nuun_dhikr_order_v3') != true) {
        final orderRank = <String, int>{
          for (int i = 0; i < defaults.length; i++) defaults[i].id: i,
        };
        final customItems =
            _items.where((e) => !orderRank.containsKey(e.id)).toList();
        final builtInItems =
            _items.where((e) => orderRank.containsKey(e.id)).toList()
              ..sort((a, b) => orderRank[a.id]!.compareTo(orderRank[b.id]!));
        _items = [...customItems, ...builtInItems];
        _box.write('nuun_dhikr_order_v3', true);
        migrated = true;
      }
      if (migrated) _save();
    } else {
      _items = defaults;
      _save();
    }
    final savedIdx = _box.read(_selectedKey);
    if (savedIdx is int && savedIdx >= 0 && savedIdx < _items.length) {
      _selectedIndex = savedIdx;
    }
  }

  void _save() {
    _box.write(_storageKey, _items.map((e) => e.toJson()).toList());
    _box.write(_selectedKey, _selectedIndex);
  }

  void select(int index) {
    if (index < 0 || index >= _items.length) return;
    _selectedIndex = index;
    _save();
    notifyListeners();
  }

  void increment() {
    final item = current;
    item.count += 1;
    if (!kIsWeb) {
      if (item.target > 0 && item.count == item.target) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    }
    _save();
    notifyListeners();
  }

  void decrement() {
    final item = current;
    if (item.count <= 0) return;
    item.count -= 1;
    _save();
    notifyListeners();
  }

  void resetCurrent() {
    current.count = 0;
    _save();
    notifyListeners();
  }

  void addDhikr({
    required String title,
    required String arabic,
    required String meaning,
    required int target,
  }) {
    final newItem = DhikrItem(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim().isEmpty ? 'Custom Dhikr' : title.trim(),
      arabic: arabic.trim(),
      meaning: meaning.trim(),
      target: target,
    );
    _items.insert(0, newItem);
    _selectedIndex = 0;
    _save();
    notifyListeners();
  }

  void updateDhikr(
    int index, {
    required String title,
    required String arabic,
    required String meaning,
    required int target,
  }) {
    if (index < 0 || index >= _items.length) return;
    final old = _items[index];
    _items[index] = DhikrItem(
      id: old.id,
      title: title.trim().isEmpty ? old.title : title.trim(),
      arabicTitle: old.arabicTitle,
      arabic: arabic.trim(),
      meaning: meaning.trim(),
      target: target < 0 ? 0 : target,
      count: old.count,
    );
    _save();
    notifyListeners();
  }

  void deleteDhikr(int index) {
    if (_items.length <= 1 || index < 0 || index >= _items.length) return;
    _items.removeAt(index);
    if (_selectedIndex >= _items.length) {
      _selectedIndex = _items.length - 1;
    }
    _save();
    notifyListeners();
  }
}
