import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// 导航方向
enum TVDirection { up, down, left, right }

/// TV遥控器管理器
/// 负责管理焦点导航、按键映射和TV端交互
class TVRemoteManager extends GetxController {
  static TVRemoteManager get instance => Get.find<TVRemoteManager>();

  // 焦点管理
  final List<FocusNode> _focusNodes = [];
  int _currentFocusIndex = 0;

  // 焦点状态
  final RxBool _isFocused = false.obs;
  final RxInt _focusedIndex = 0.obs;

  // 按键映射
  final Map<LogicalKeyboardKey, VoidCallback> _keyMappings = {};

  // 获取当前焦点状态
  bool get isFocused => _isFocused.value;
  int get focusedIndex => _focusedIndex.value;

  @override
  void onInit() {
    super.onInit();
    _setupKeyMappings();
  }

  @override
  void onClose() {
    // 清理焦点节点
    for (var node in _focusNodes) {
      node.dispose();
    }
    _focusNodes.clear();
    super.onClose();
  }

  /// 设置按键映射
  void _setupKeyMappings() {
    _keyMappings[LogicalKeyboardKey.arrowUp] = () => moveFocus(TVDirection.up);
    _keyMappings[LogicalKeyboardKey.arrowDown] =
        () => moveFocus(TVDirection.down);
    _keyMappings[LogicalKeyboardKey.arrowLeft] =
        () => moveFocus(TVDirection.left);
    _keyMappings[LogicalKeyboardKey.arrowRight] =
        () => moveFocus(TVDirection.right);
    _keyMappings[LogicalKeyboardKey.enter] = selectCurrent;
    _keyMappings[LogicalKeyboardKey.space] = selectCurrent;
    _keyMappings[LogicalKeyboardKey.escape] = goBack;
    _keyMappings[LogicalKeyboardKey.backspace] = goBack;
  }

  /// 注册焦点节点
  FocusNode registerFocusNode() {
    final focusNode = FocusNode();
    _focusNodes.add(focusNode);
    return focusNode;
  }

  /// 移除焦点节点
  void unregisterFocusNode(FocusNode focusNode) {
    _focusNodes.remove(focusNode);
    focusNode.dispose();
  }

  /// 设置焦点节点列表
  void setFocusNodes(List<FocusNode> nodes) {
    // 清理旧节点
    for (var node in _focusNodes) {
      node.dispose();
    }
    _focusNodes.clear();

    // 设置新节点
    _focusNodes.addAll(nodes);
    _currentFocusIndex = 0;
    _focusedIndex.value = 0;
  }

  /// 移动焦点
  void moveFocus(TVDirection direction) {
    if (_focusNodes.isEmpty) return;

    int newIndex = _currentFocusIndex;

    switch (direction) {
      case TVDirection.up:
        newIndex =
            (_currentFocusIndex - 1 + _focusNodes.length) % _focusNodes.length;
        break;
      case TVDirection.down:
        newIndex = (_currentFocusIndex + 1) % _focusNodes.length;
        break;
      case TVDirection.left:
        newIndex =
            (_currentFocusIndex - 1 + _focusNodes.length) % _focusNodes.length;
        break;
      case TVDirection.right:
        newIndex = (_currentFocusIndex + 1) % _focusNodes.length;
        break;
    }

    _setFocus(newIndex);
  }

  /// 设置焦点
  void _setFocus(int index) {
    if (index < 0 || index >= _focusNodes.length) return;

    // 取消当前焦点
    if (_currentFocusIndex < _focusNodes.length) {
      _focusNodes[_currentFocusIndex].unfocus();
    }

    // 设置新焦点
    _currentFocusIndex = index;
    _focusedIndex.value = index;
    _focusNodes[index].requestFocus();
    _isFocused.value = true;
  }

  /// 选择当前焦点项
  void selectCurrent() {
    if (_currentFocusIndex < _focusNodes.length) {
      _focusNodes[_currentFocusIndex].requestFocus();
      // 触发点击事件
      _focusNodes[_currentFocusIndex].nextFocus();
    }
  }

  /// 返回上一页
  void goBack() {
    if (Navigator.canPop(Get.context!)) {
      Get.back();
    }
  }

  /// 处理按键事件
  KeyEventResult handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      final callback = _keyMappings[event.logicalKey];
      if (callback != null) {
        callback();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  /// 重置焦点
  void resetFocus() {
    _currentFocusIndex = 0;
    _focusedIndex.value = 0;
    _isFocused.value = false;
    for (var node in _focusNodes) {
      node.unfocus();
    }
  }

  /// 设置初始焦点
  void setInitialFocus() {
    if (_focusNodes.isNotEmpty) {
      _setFocus(0);
    }
  }
}
