import 'package:zhenhe/app/common/douban_review_bottom_sheet.dart';
import 'package:zhenhe/app/data/douban_review_entity.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('展示真实短评元数据并支持展开收起', (tester) async {
    final updatedAt = DateTime.now().subtract(const Duration(hours: 2));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DoubanReviewBottomSheet(
            doubanId: '1292052',
            movieName: '测试影片',
            vodId: 1,
            reviewLoader:
                (
                  doubanId, {
                  start = 0,
                  limit = 20,
                  forceRefresh = false,
                }) async {
                  return DoubanLoadResult.success(
                    DoubanReviewPage(
                      reviews: [
                        DoubanReviewEntity(
                          id: 'review-1',
                          author: '真实用户',
                          rating: 4.5,
                          publishTime: '2026-07-23',
                          usefulCount: 18,
                          reviewUrl: '',
                          content: List.filled(31, '真实短评').join(),
                        ),
                      ],
                    ),
                    fromCache: true,
                    updatedAt: updatedAt,
                  );
                },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('豆瓣短评'), findsOneWidget);
    expect(find.text('数据来自豆瓣'), findsOneWidget);
    expect(find.text('缓存'), findsOneWidget);
    expect(find.text('真实用户'), findsOneWidget);
    expect(find.text('展开'), findsOneWidget);

    await tester.tap(find.text('展开'));
    await tester.pump();
    expect(find.text('收起'), findsOneWidget);
  });

  testWidgets('失败和真实空数据使用不同状态', (tester) async {
    var shouldFail = true;
    Future<DoubanLoadResult<DoubanReviewPage>> loader(
      String doubanId, {
      int start = 0,
      int limit = 20,
      bool forceRefresh = false,
    }) async {
      if (shouldFail) {
        return DoubanLoadResult.failure(
          const DoubanFailure(DoubanFailureType.blocked, 'blocked'),
        );
      }
      return DoubanLoadResult.success(const DoubanReviewPage(reviews: []));
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DoubanReviewBottomSheet(
            doubanId: '1292052',
            movieName: '测试影片',
            vodId: 1,
            reviewLoader: loader,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('豆瓣正在进行访问验证，请稍后重试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('暂无短评数据'), findsOneWidget);
  });

  testWidgets('手机入口使用可拖拽底部面板', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () {
                showDoubanReviewBottomSheet(
                  context: context,
                  doubanId: '1292052',
                  movieName: '测试影片',
                  vodId: 1,
                  reviewLoader:
                      (
                        doubanId, {
                        start = 0,
                        limit = 20,
                        forceRefresh = false,
                      }) async {
                        return DoubanLoadResult.success(
                          const DoubanReviewPage(reviews: []),
                        );
                      },
                );
              },
              child: const Text('打开'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.byType(DraggableScrollableSheet), findsOneWidget);
    expect(find.text('豆瓣短评'), findsOneWidget);
  });

  testWidgets('刷新失败时保留已有短评并显示缓存提示', (tester) async {
    var callCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DoubanReviewBottomSheet(
            doubanId: '1292052',
            movieName: '测试影片',
            vodId: 1,
            reviewLoader:
                (
                  doubanId, {
                  start = 0,
                  limit = 20,
                  forceRefresh = false,
                }) async {
                  callCount++;
                  if (callCount > 1) {
                    return DoubanLoadResult.failure(
                      const DoubanFailure(DoubanFailureType.network, 'network'),
                    );
                  }
                  return DoubanLoadResult.success(
                    DoubanReviewPage(
                      reviews: [
                        DoubanReviewEntity(
                          id: 'review-1',
                          author: '保留的用户',
                          reviewUrl: '',
                          content: '刷新失败后仍然可见',
                        ),
                      ],
                    ),
                  );
                },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('刷新豆瓣短评'));
    await tester.pumpAndSettle();

    expect(find.text('保留的用户'), findsOneWidget);
    expect(find.text('刷新失败后仍然可见'), findsOneWidget);
    expect(find.textContaining('当前展示缓存内容'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });
}
