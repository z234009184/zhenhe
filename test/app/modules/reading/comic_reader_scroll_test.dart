import 'dart:convert';
import 'dart:io';

import 'package:zhenhe/app/modules/reading/views/comic_pages.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('漫画图片可纵向滚动，点击后仍可放大', (tester) async {
    final directory = Directory.systemTemp.createTempSync('comic-scroll-');
    final image = File('${directory.path}/page.png');
    image.writeAsBytesSync(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/r1sAAAAASUVORK5CYII=',
      ),
    );
    addTearDown(() => directory.deleteSync(recursive: true));

    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            controller: controller,
            itemCount: 3,
            itemBuilder: (_, index) => SizedBox(
              height: 600,
              child: ComicPageImage(file: image, fit: BoxFit.fitWidth),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ComicPageImage).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));

    await tester.tap(find.byType(ComicPageImage).first);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ExtendedImage && widget.mode == ExtendedImageMode.gesture,
      ),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('关闭图片放大'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });
}
