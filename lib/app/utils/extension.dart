
import 'dart:math';

import 'package:get/get.dart';

extension IntStringExtension on int {
  String twoDigits() {
    if (this >= 10) return "$this";
    return "0$this";
  }

  String timeFormat() {
    int minute = this ~/ 60;
    int second = this % 60;
    return '${minute.twoDigits()}:${second.twoDigits()}';
  }

}

extension ScaleNum on num {
  double get pt {
    return this * min(Get.width, Get.height) / 375;
  }
  num removeDecimalZero() {
    bool isHasZero = truncateToDouble() == this;
    if (isHasZero) {
      return toInt();
    }
    return this;
  }

  String removeDecimalZeroFormat() {
    return toStringAsFixed(truncateToDouble() == this ? 0 : 1);
  }
}

extension DateTimeExtension on DateTime {
  bool isToday() {
    final today = DateTime.now();
    return isEqual(today);
  }

  bool isEqual(DateTime otherDate) {
    if (year == otherDate.year &&
        month == otherDate.month &&
        day == otherDate.day) {
      return true;
    } else {
      return false;
    }
  }

  bool isBeforeDay(DateTime otherDate) {
    if (year > otherDate.year) return false;
    if (month > otherDate.month) return false;
    if (day >= otherDate.day) return false;
    return true;
  }

  bool isAfterDay(DateTime otherDate) {
    if (year < otherDate.year) return false;
    if (month < otherDate.month) return false;
    if (day <= otherDate.day) return false;
    return true;
  }

  String getWeekToChinese() {
    if (isToday()) {
      return '今日';
    }
    switch (weekday) {
      case 1:
        return '周一';
      case 2:
        return '周二';
      case 3:
        return '周三';
      case 4:
        return '周四';
      case 5:
        return '周五';
      case 6:
        return '周六';
      case 7:
        return '周日';
      default:
        return '未知';
    }
  }

  String stringFormat() {
    return '$year-${month.twoDigits()}-${day.twoDigits()}';
  }

  String stringFormat2() {
    return '${month.twoDigits()}.${day.twoDigits()}';
  }

}

extension DurationExt on Duration {
  String toFormatString() {
    var microseconds = inMicroseconds;

    var hours = microseconds ~/ Duration.microsecondsPerHour;
    microseconds = microseconds.remainder(Duration.microsecondsPerHour);

    if (microseconds < 0) microseconds = -microseconds;

    var minutes = microseconds ~/ Duration.microsecondsPerMinute;
    microseconds = microseconds.remainder(Duration.microsecondsPerMinute);

    var minutesPadding = minutes < 10 ? "0" : "";

    var seconds = microseconds ~/ Duration.microsecondsPerSecond;
    microseconds = microseconds.remainder(Duration.microsecondsPerSecond);

    var secondsPadding = seconds < 10 ? "0" : "";

    return "${hours > 0 ? '$hours:' : ''}"
        "$minutesPadding$minutes:"
        "$secondsPadding$seconds";
  }
}

extension TrimString on String {
  String trimAll() {
    var result = replaceAll(' ', '');
    result = result.replaceAll('\r', '');
    result = result.replaceAll('\n', '');
    return result;
  }
}