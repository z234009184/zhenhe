import 'package:zhenhe/app/common/widgets/celebrity_card.dart';
import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('演职员头像和角色为空时使用占位内容且不崩溃', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CelebrityCard(
            celebrity: DoubanCelebritySimple(
              id: '1001',
              name: '无头像演员',
              avatar: null,
              role: null,
              roleTitle: null,
            ),
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    expect(find.text('无头像演员'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('演职员姓名和头像同时为空时仍可安全展示', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CelebrityCard(celebrity: DoubanCelebritySimple(id: '1002')),
        ),
      ),
    );

    expect(find.text('未知影人'), findsOneWidget);
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
