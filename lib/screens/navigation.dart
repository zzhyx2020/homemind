import 'package:flutter/material.dart';

/// 首页子页面跳转参数
class HealthNavigation {
  final int memberId;
  final int tabIndex; // 0=记录 1=医疗档案 2=药物管理

  const HealthNavigation({required this.memberId, this.tabIndex = 0});
}

typedef HomeTabNavigator = void Function(int tabIndex, {HealthNavigation? health});
