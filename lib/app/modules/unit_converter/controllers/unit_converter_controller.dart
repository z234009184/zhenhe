import 'package:get/get.dart';

enum UnitType {
  length, // 长度
  weight, // 重量
  temperature, // 温度
  area, // 面积
  volume, // 体积
  time, // 时间
}

class UnitConverterController extends GetxController {
  // 当前选择的换算类型
  Rx<UnitType> selectedType = UnitType.length.obs;

  // 输入值
  RxString inputValue = ''.obs;

  // 输出值
  RxString outputValue = ''.obs;

  // 输入单位
  RxString inputUnit = ''.obs;

  // 输出单位
  RxString outputUnit = ''.obs;

  // 换算类型列表
  List<Map<String, dynamic>> get unitTypes => [
    {
      'type': UnitType.length,
      'name': '长度',
      'icon': '📏',
      'units': [
        {'name': '毫米', 'symbol': 'mm', 'factor': 1.0},
        {'name': '厘米', 'symbol': 'cm', 'factor': 10.0},
        {'name': '米', 'symbol': 'm', 'factor': 1000.0},
        {'name': '千米', 'symbol': 'km', 'factor': 1000000.0},
        {'name': '英寸', 'symbol': 'in', 'factor': 25.4},
        {'name': '英尺', 'symbol': 'ft', 'factor': 304.8},
        {'name': '码', 'symbol': 'yd', 'factor': 914.4},
        {'name': '英里', 'symbol': 'mi', 'factor': 1609344.0},
      ],
    },
    {
      'type': UnitType.weight,
      'name': '重量',
      'icon': '⚖️',
      'units': [
        {'name': '毫克', 'symbol': 'mg', 'factor': 1.0},
        {'name': '克', 'symbol': 'g', 'factor': 1000.0},
        {'name': '千克', 'symbol': 'kg', 'factor': 1000000.0},
        {'name': '吨', 'symbol': 't', 'factor': 1000000000.0},
        {'name': '盎司', 'symbol': 'oz', 'factor': 28349.5},
        {'name': '磅', 'symbol': 'lb', 'factor': 453592.0},
        {'name': '英石', 'symbol': 'st', 'factor': 6350293.18},
      ],
    },
    {
      'type': UnitType.temperature,
      'name': '温度',
      'icon': '🌡️',
      'units': [
        {'name': '摄氏度', 'symbol': '°C', 'factor': 1.0},
        {'name': '华氏度', 'symbol': '°F', 'factor': 1.0},
        {'name': '开尔文', 'symbol': 'K', 'factor': 1.0},
      ],
    },
    {
      'type': UnitType.area,
      'name': '面积',
      'icon': '📐',
      'units': [
        {'name': '平方毫米', 'symbol': 'mm²', 'factor': 1.0},
        {'name': '平方厘米', 'symbol': 'cm²', 'factor': 100.0},
        {'name': '平方米', 'symbol': 'm²', 'factor': 1000000.0},
        {'name': '平方千米', 'symbol': 'km²', 'factor': 1000000000000.0},
        {'name': '公顷', 'symbol': 'ha', 'factor': 10000000000.0},
        {'name': '英亩', 'symbol': 'ac', 'factor': 4046856422.4},
      ],
    },
    {
      'type': UnitType.volume,
      'name': '体积',
      'icon': '🧪',
      'units': [
        {'name': '毫升', 'symbol': 'ml', 'factor': 1.0},
        {'name': '升', 'symbol': 'L', 'factor': 1000.0},
        {'name': '立方米', 'symbol': 'm³', 'factor': 1000000.0},
        {'name': '加仑(美)', 'symbol': 'gal', 'factor': 3785.41},
        {'name': '加仑(英)', 'symbol': 'gal', 'factor': 4546.09},
        {'name': '品脱', 'symbol': 'pt', 'factor': 473.176},
        {'name': '夸脱', 'symbol': 'qt', 'factor': 946.353},
      ],
    },
    {
      'type': UnitType.time,
      'name': '时间',
      'icon': '⏰',
      'units': [
        {'name': '秒', 'symbol': 's', 'factor': 1.0},
        {'name': '分钟', 'symbol': 'min', 'factor': 60.0},
        {'name': '小时', 'symbol': 'h', 'factor': 3600.0},
        {'name': '天', 'symbol': 'd', 'factor': 86400.0},
        {'name': '周', 'symbol': 'w', 'factor': 604800.0},
        {'name': '月', 'symbol': 'mo', 'factor': 2629746.0},
        {'name': '年', 'symbol': 'y', 'factor': 31556952.0},
      ],
    },
  ];

  // 获取当前类型的单位列表
  List<Map<String, dynamic>> get currentUnits {
    return unitTypes.firstWhere(
      (type) => type['type'] == selectedType.value,
    )['units'];
  }

  @override
  void onInit() {
    super.onInit();
    // 初始化默认单位
    _setDefaultUnits();
  }

  // 设置默认单位
  void _setDefaultUnits() {
    final units = currentUnits;
    if (units.isNotEmpty) {
      inputUnit.value = units.first['symbol'];
      outputUnit.value = units.length > 1
          ? units[1]['symbol']
          : units.first['symbol'];
    }
  }

  // 选择换算类型
  void selectType(UnitType type) {
    selectedType.value = type;
    inputValue.value = '';
    outputValue.value = '';
    _setDefaultUnits();
  }

  // 选择输入单位
  void selectInputUnit(String unit) {
    inputUnit.value = unit;
    _convert();
  }

  // 选择输出单位
  void selectOutputUnit(String unit) {
    outputUnit.value = unit;
    _convert();
  }

  // 输入值变化
  void onInputChanged(String value) {
    inputValue.value = value;
    _convert();
  }

  // 执行换算
  void _convert() {
    if (inputValue.value.isEmpty) {
      outputValue.value = '';
      return;
    }

    try {
      final input = double.parse(inputValue.value);
      final result = _performConversion(input);
      outputValue.value = result
          .toStringAsFixed(6)
          .replaceAll(RegExp(r'\.?0+$'), '');
    } catch (e) {
      outputValue.value = '输入错误';
    }
  }

  // 执行具体的换算计算
  double _performConversion(double input) {
    if (selectedType.value == UnitType.temperature) {
      return _convertTemperature(input);
    }

    final inputFactor = _getUnitFactor(inputUnit.value);
    final outputFactor = _getUnitFactor(outputUnit.value);

    // 先转换为基准单位，再转换为目标单位
    final baseValue = input * inputFactor;
    return baseValue / outputFactor;
  }

  // 温度换算
  double _convertTemperature(double input) {
    if (inputUnit.value == '°C' && outputUnit.value == '°F') {
      return input * 9 / 5 + 32;
    } else if (inputUnit.value == '°F' && outputUnit.value == '°C') {
      return (input - 32) * 5 / 9;
    } else if (inputUnit.value == '°C' && outputUnit.value == 'K') {
      return input + 273.15;
    } else if (inputUnit.value == 'K' && outputUnit.value == '°C') {
      return input - 273.15;
    } else if (inputUnit.value == '°F' && outputUnit.value == 'K') {
      return (input - 32) * 5 / 9 + 273.15;
    } else if (inputUnit.value == 'K' && outputUnit.value == '°F') {
      return (input - 273.15) * 9 / 5 + 32;
    }
    return input;
  }

  // 获取单位换算因子
  double _getUnitFactor(String unitSymbol) {
    final units = currentUnits;
    final unit = units.firstWhere((u) => u['symbol'] == unitSymbol);
    return unit['factor'];
  }

  // 交换输入输出单位
  void swapUnits() {
    final tempUnit = inputUnit.value;
    final tempValue = inputValue.value;

    inputUnit.value = outputUnit.value;
    outputUnit.value = tempUnit;
    inputValue.value = outputValue.value;
    outputValue.value = tempValue;
  }

  // 清空输入
  void clearInput() {
    inputValue.value = '';
    outputValue.value = '';
  }
}
