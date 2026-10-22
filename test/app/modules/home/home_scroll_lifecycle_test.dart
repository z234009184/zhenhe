import 'package:zhenhe/app/modules/home/controllers/home_category_controller.dart';
import 'package:zhenhe/app/modules/home_more/controllers/home_more_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('首页分类释放其滚动控制器', () {
    final controller = HomeCategoryController('电影');
    controller.onClose();
    expect(() => controller.scroll.addListener(() {}), throwsFlutterError);
  });

  test('更多影片页释放其滚动控制器', () {
    final controller = HomeMoreController();
    controller.onClose();
    expect(() => controller.scroll.addListener(() {}), throwsFlutterError);
  });
}
