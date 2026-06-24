import 'package:flutter/foundation.dart';

/// 数据恢复后通知各页面重新加载
class AppDataRefresh extends ChangeNotifier {
  static final AppDataRefresh instance = AppDataRefresh._();
  AppDataRefresh._();

  void notifyDataRestored() => notifyListeners();
}
