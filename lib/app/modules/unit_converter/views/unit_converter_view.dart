import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';

import '../../../common/liquid_glass_widget.dart';
import '../../../design/colors/color_font.dart';
import '../controllers/unit_converter_controller.dart';

class UnitConverterView extends GetView<UnitConverterController> {
  const UnitConverterView({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: AppColors.background,
      navigationBar: CupertinoNavigationBar(
        backgroundColor: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 0.5),
        ),
        middle: Text(
          '单位换算',
          style: AppTextStyle.headlineSmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: LiquidGlassBackButton(
          color: AppColors.textPrimary,
          onTap: () => Get.back(),
        ),
      ),
      child: SafeArea(
        child: GetX<UnitConverterController>(
          builder: (controller) {
            return Column(
              children: [
                // 换算类型选择
                _buildTypeSelector(controller),

                // 主换算区域
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // 输入区域
                        _buildInputSection(controller),

                        const SizedBox(height: 20),

                        // 交换按钮
                        _buildSwapButton(controller),

                        const SizedBox(height: 20),

                        // 输出区域
                        _buildOutputSection(controller),

                        const SizedBox(height: 30),

                        // 数字键盘
                        _buildNumberPad(controller),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // 换算类型选择器
  Widget _buildTypeSelector(UnitConverterController controller) {
    return Container(
      height: 60,
      margin: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: controller.unitTypes.length,
        itemBuilder: (context, index) {
          final type = controller.unitTypes[index];
          final isSelected = controller.selectedType.value == type['type'];

          return GestureDetector(
            onTap: () => controller.selectType(type['type']),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: const BoxDecoration(),
                    child: Text(
                      type['icon'],
                      style: const TextStyle(
                        fontSize: 16,
                        decoration: TextDecoration.none,
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    type['name'],
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // 输入区域
  Widget _buildInputSection(UnitConverterController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '输入',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.transparent),
                  ),
                  child: CupertinoTextField(
                    controller: TextEditingController(
                      text: controller.inputValue.value,
                    ),
                    onChanged: controller.onInputChanged,
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: AppTextStyle.headlineMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    placeholder: '请输入数值',
                    placeholderStyle: AppTextStyle.bodyLarge.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    decoration: null,
                    padding: EdgeInsets.zero,
                    cursorColor: AppColors.primary,
                    showCursor: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _buildUnitSelector(
                controller,
                controller.inputUnit.value,
                controller.selectInputUnit,
                '输入单位',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 输出区域
  Widget _buildOutputSection(UnitConverterController controller) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '输出',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  controller.outputValue.value.isEmpty
                      ? '0'
                      : controller.outputValue.value,
                  style: AppTextStyle.headlineMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _buildUnitSelector(
                controller,
                controller.outputUnit.value,
                controller.selectOutputUnit,
                '输出单位',
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 单位选择器
  Widget _buildUnitSelector(
    UnitConverterController controller,
    String currentUnit,
    Function(String) onChanged,
    String title,
  ) {
    return GestureDetector(
      onTap: () => _showUnitPicker(controller, currentUnit, onChanged, title),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              currentUnit,
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              CupertinoIcons.chevron_down,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  // 显示单位选择器
  void _showUnitPicker(
    UnitConverterController controller,
    String currentUnit,
    Function(String) onChanged,
    String title,
  ) {
    showCupertinoModalPopup(
      context: Get.context!,
      builder: (context) => Container(
        height: 300,
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '选择$title',
                    style: AppTextStyle.headlineSmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  LiquidGlassButton(
                    label: '完成',
                    onTap: () => Get.back(),
                    child: Text(
                      '完成',
                      style: AppTextStyle.bodyMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 单位列表
            Expanded(
              child: CupertinoPicker(
                itemExtent: 40,
                onSelectedItemChanged: (index) {
                  final units = controller.currentUnits;
                  if (index < units.length) {
                    onChanged(units[index]['symbol']);
                  }
                },
                children: controller.currentUnits.map((unit) {
                  return Center(
                    child: Text(
                      '${unit['name']} (${unit['symbol']})',
                      style: AppTextStyle.bodyMedium.copyWith(
                        color: AppColors.textPrimary,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 交换按钮
  Widget _buildSwapButton(UnitConverterController controller) {
    return Center(
      child: GestureDetector(
        onTap: controller.swapUnits,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(CupertinoIcons.arrow_up_arrow_down, size: 24),
        ),
      ),
    );
  }

  // 数字键盘
  Widget _buildNumberPad(UnitConverterController controller) {
    final numbers = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '.'],
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: numbers.map((row) {
          return Row(
            children: row.map((item) {
              return Expanded(
                child: GestureDetector(
                  onTap: () => _onNumberPadTap(controller, item),
                  child: Container(
                    height: 60,
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: item == 'C'
                          ? AppColors.error
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Center(
                      child: Text(
                        item,
                        style: AppTextStyle.headlineSmall.copyWith(
                          color: item == 'C'
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        }).toList(),
      ),
    );
  }

  // 数字键盘点击处理
  void _onNumberPadTap(UnitConverterController controller, String item) {
    if (item == 'C') {
      controller.clearInput();
    } else {
      final currentValue = controller.inputValue.value;
      if (item == '.' && currentValue.contains('.')) {
        return; // 避免重复小数点
      }
      controller.onInputChanged(currentValue + item);
    }
  }
}
