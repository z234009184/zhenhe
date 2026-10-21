import 'package:get/get.dart';
import 'package:lottie/lottie.dart';

class DBLottieUtil {
  static Future<LottieComposition?> doLottieDecoder(List<int> bytes) {
    return LottieComposition.decodeZip(bytes, filePicker: (files) {
      return files.firstWhereOrNull(
              (f) => f.name.startsWith('animations/') && f.name.endsWith('.json'));
    });
  }
}