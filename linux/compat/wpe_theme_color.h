#pragma once

#include <wpe/webkit.h>

// flutter_inappwebview_linux 0.1.0-beta.1 无条件调用 WPE 2.50 才提供的 API。
// 旧版不支持读取页面主题色，返回 FALSE 让插件保留可空结果；新版使用原生实现。
// 上游问题：https://github.com/pichillilorenzo/flutter_inappwebview/issues/2780
#if !WEBKIT_CHECK_VERSION(2, 50, 0)
static inline gboolean webkit_web_view_get_theme_color(WebKitWebView*,
                                                      WebKitColor*) {
  return FALSE;
}
#endif
