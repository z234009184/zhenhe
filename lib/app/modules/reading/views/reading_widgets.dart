import 'package:zhenhe/app/design/components/zh_nav_action.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/reading/reading_book.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/glass/app_glass_navigation_scaffold.dart';
import '../controllers/reading_session.dart';
import 'reading_style.dart';

class ReadingShell extends StatelessWidget {
  const ReadingShell({
    super.key,
    required this.title,
    required this.child,
    this.bookStyle = false,
    this.trailingAction,
    this.showNavigationBar = true,
  });
  final String title;
  final Widget child;
  final bool bookStyle;
  final ZhNavAction? trailingAction;

  /// 嵌入文音 Tab 时由上层分段承担标题，不显示标题栏与返回按钮。
  final bool showNavigationBar;
  @override
  Widget build(BuildContext context) => Obx(() {
    final s = Get.find<ReadingSession>();
    final colors = ReadingColors.of(context);
    final background = bookStyle ? colors.background : AppColors.background;
    final body = SafeArea(
      child: s.invalidated.value
          ? const ReadingNotice('登录状态已变化，请返回后重新进入阅读')
          : Material(
              color: bookStyle ? colors.background : AppColors.background,
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: bookStyle ? colors.foreground : AppColors.textPrimary,
                ),
                child: child,
              ),
            ),
    );
    final page = showNavigationBar
        ? AppGlassNavigationScaffold(
            title: title,
            trailingAction: trailingAction,
            backgroundColor: background,
            body: body,
          )
        : Scaffold(backgroundColor: background, body: body);
    if (!bookStyle) return page;
    return Theme(
      data: Theme.of(context).copyWith(
        appBarTheme: AppBarTheme(
          foregroundColor: colors.foreground,
          titleTextStyle: TextStyle(
            color: colors.foreground,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      child: page,
    );
  });
}

class ReadingNotice extends StatelessWidget {
  const ReadingNotice(
    this.message, {
    super.key,
    this.action,
    this.label = '重试',
    this.primaryAction = false,
    this.actionIcon,
  });
  final String message, label;
  final VoidCallback? action;
  final bool primaryAction;
  final IconData? actionIcon;
  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_stories_outlined,
              size: 40,
              color: AppColors.primary,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.secondary, height: 1.5),
            ),
            if (action != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: primaryAction && actionIcon != null
                    ? ReadingActionButton(
                        label: label,
                        icon: actionIcon!,
                        onPressed: action,
                        primary: true,
                      )
                    : OutlinedButton(onPressed: action, child: Text(label)),
              ),
          ],
        ),
      ),
    );
  }
}

class ReadingCover extends StatelessWidget {
  const ReadingCover(this.book, {super.key, this.width = 64, this.height = 88});
  final ReadingBook book;
  final double width, height;
  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    final fallback = Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary.withValues(alpha: .22), colors.surface],
        ),
      ),
      child: Center(
        child: Text(
          book.name,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: book.coverUrl.isEmpty
          ? fallback
          : Image.network(
              book.coverUrl,
              width: width,
              height: height,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

class ReadingBookTile extends StatelessWidget {
  const ReadingBookTile(
    this.book, {
    super.key,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });
  final ReadingBook book;
  final VoidCallback onTap;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      leading: ReadingCover(book, width: 44, height: 64),
      title: Text(
        book.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: colors.foreground,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle ?? book.author,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: colors.secondary, fontSize: 13, height: 1.45),
      ),
      trailing:
          trailing ??
          Icon(Icons.chevron_right_rounded, color: colors.secondary),
      onTap: onTap,
    );
  }
}

Future<void> readingAction(
  ReadingSession session,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (e) {
    session.report(e);
  }
}
