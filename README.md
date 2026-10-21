# 🎬 Danbo - 增强版影视播放应用

一款功能强大的 Flutter 影视播放应用，集成了弹幕、豆瓣数据、影人详情等丰富功能。

[![Flutter](https://img.shields.io/badge/Flutter-3.29+-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.0+-0175C2?logo=dart)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## 📑 目录

- [核心特性](#-核心特性)
- [快速开始](#-快速开始)
- [功能详解](#-功能详解)
- [技术栈](#️-技术栈)
- [项目结构](#-项目结构)
- [配置说明](#-配置说明)
- [开发指南](#-开发指南)
- [常见问题](#-常见问题)
- [更新日志](#-更新日志)
- [贡献指南](#-贡献指南)
- [许可证](#-许可证)

---

## ✨ 核心特性

### 🎯 播放功能
- ✅ **多源播放** - 支持多个播放源切换
- ✅ **画中画模式** - iOS/Android 原生 PiP 支持
- ✅ **倍速播放** - 0.5x ~ 2.0x 倍速调节
- ✅ **播放历史** - 自动记录播放进度
- ✅ **断点续播** - 继续上次播放位置
- ✅ **高性能弹幕** - Canvas 渲染，支持海量弹幕

### 📺 内容管理
- ✅ **分类浏览** - 电影、电视剧、综艺、动漫
- ✅ **智能搜索** - 快速搜索影视内容
- ✅ **收藏管理** - 收藏喜欢的影视
- ✅ **观看历史** - 自动记录观看记录
- ✅ **豆瓣集成** - 自动获取豆瓣详细信息

### 💬 社区功能
- ✅ **豆瓣短评** - 查看用户评论和评分
- ✅ **影人详情** - 完整的演员、导演资料
- ✅ **影人跳转** - 演员作品、合作人物闭环
- ✅ **图片放大** - 剧照、海报放大查看

### 🎨 界面设计
- ✅ **现代化 UI** - Material Design 3
- ✅ **深色/浅色模式** - 自动适配系统主题
- ✅ **响应式布局** - 手机、平板自适应
- ✅ **流畅动画** - 卡片动画、过渡效果

---

## 🚀 快速开始

### 环境要求

- **Flutter**: 3.29 或更高版本
- **Dart**: 3.0 或更高版本
- **iOS**: 13.0+ (支持 PiP 需要 iOS 15+)
- **Android**: 5.0+ (API 21+)

### 安装步骤

#### 1. 克隆项目
```bash
git clone https://github.com/yourusername/danbo.git
cd danbo
```

#### 2. 安装依赖
```bash
flutter pub get
```

#### 3. 运行应用
```bash
# 查看可用设备
flutter devices

# 运行到指定设备
flutter run

# 或指定设备 ID
flutter run -d <device_id>
```

#### 4. 构建发布版本
```bash
# iOS
flutter build ios --release

# Android
flutter build apk --release
# 或 App Bundle
flutter build appbundle --release
```

### 快速体验新功能

#### 🎬 弹幕功能（30秒体验）
1. 打开应用 → 选择任意影视
2. 点击播放 → 进入播放器
3. 点击全屏 → 全屏模式
4. 点击弹幕图标（眼睛）→ 开启弹幕

**提示**：
- 弹幕数据自动缓存 24 小时
- 切换剧集时弹幕自动更新
- 关闭弹幕完全停止渲染，节省性能

#### 💬 豆瓣短评（1分钟体验）
1. 打开应用 → 选择任意影视
2. 进入详情页 → 滚动到底部
3. 点击"豆瓣短评" → 查看评论
4. 滚动到底部 → 自动加载更多

**提示**：
- 自动搜索并缓存豆瓣 ID
- 评论数据自动去重
- 支持无限滚动加载

#### 👤 影人详情（2分钟体验）
1. 进入影视详情页 → 查看演职员
2. 点击演员卡片 → 进入影人详情
3. 查看影人资料、作品、合作人物
4. 点击其他演员 → 形成跳转闭环

---

## 🎯 功能详解

### 1. 🎬 弹幕系统

#### 功能特点
- **高性能渲染**：使用 `canvas_danmaku` 插件，基于 Canvas 渲染
- **智能缓存**：弹幕数据缓存 24 小时，减少网络请求
- **自动重载**：切换剧集时自动加载对应弹幕
- **性能优化**：关闭时完全停止，不占用资源

#### 使用方法
1. 进入播放器全屏模式
2. 点击右侧控制栏的弹幕按钮（眼睛图标）
3. 弹幕自动滚动显示
4. 再次点击按钮关闭弹幕

#### 技术实现
```dart
// 弹幕控制器
DanmakuScreen(
  createdController: (controller) {
    this.danmakuController = controller;
  },
  option: DanmakuOption(
    fontSize: 14,
    area: 0.3,  // 弹幕显示区域：30%
    duration: 15, // 弹幕滚动时长：15秒
  ),
)

// 添加弹幕
danmakuController.addDanmaku(
  DanmakuContentItem(
    text: '弹幕内容',
    color: Colors.white,
  ),
);
```

#### 数据来源
- API: `https://api.efjhl.cn/api/dm/?key=xxx&url=视频地址`
- 格式: `[[时间, "类型", "#颜色", "", "内容", "", "", "字号"], ...]`

---

### 2. 💬 豆瓣短评功能

#### 功能特点
- **智能搜索**：自动匹配最佳豆瓣 ID
- **本地缓存**：豆瓣 ID 缓存，避免重复搜索
- **双重去重**：JavaScript 和 Flutter 双重去重
- **无限滚动**：支持翻页加载更多评论

#### 使用位置
- 影视介绍页面
- 影视详情页面

#### 数据展示
- **评论人**：用户头像和昵称
- **评分**：用户给出的评分（5星制）
- **时间**：评论发布时间
- **点赞数**：有用数统计
- **内容**：评论正文（最多10行）

#### 技术实现
```dart
// 使用 WebView 抓取豆瓣短评
final url = 'https://movie.douban.com/subject/$doubanId/comments?start=$start&limit=20';

// JavaScript 提取评论数据
const comments = document.querySelectorAll('.comment-item');
comments.forEach(item => {
  const author = item.querySelector('.comment-info a').textContent;
  const rating = item.querySelector('.rating')?.getAttribute('title');
  const content = item.querySelector('.comment-content .short').textContent;
  // ...
});
```

#### 数据来源
- 豆瓣短评页面：`/subject/{id}/comments?start={page}&limit=20&status=P&sort=new_score`
- 豆瓣搜索 API：`/j/subject_suggest?q={影片名}`

---

### 3. 🎭 豆瓣影视详情功能

#### 功能特点
- **异步加载**：不阻塞播放，后台加载豆瓣数据
- **智能缓存**：豆瓣数据缓存 7 天
- **降级策略**：加载失败时显示原始数据源
- **WebView 抓取**：模拟真实浏览器，绕过反爬虫

#### 数据展示

**有豆瓣数据时显示：**
1. **剧情简介**：更详细的影片介绍
2. **导演**：带头像的导演卡片（横向滚动）
3. **编剧**：带头像的编剧卡片（横向滚动）
4. **演员**：带头像的演员卡片（横向滚动）
5. **剧照**：横向滚动的剧照画廊（可放大）
6. **豆瓣短评**：评论入口（仅有豆瓣 ID 时显示）

**无豆瓣数据时显示：**
- 保持原始数据源的信息（向下兼容）

#### 操作方法
1. 进入影视介绍或详情页面
2. 系统自动检查并获取豆瓣 ID
3. 后台异步加载豆瓣详细数据
4. 加载成功后自动刷新页面显示
5. 点击演职员卡片进入影人详情
6. 点击剧照放大查看，支持左右滑动

#### 技术实现
```dart
// 自动加载豆瓣数据
@override
void onInit() {
  super.onInit();
  
  // 检查并获取豆瓣 ID
  checkAndFetchDoubanId().then((_) {
    // 加载完整豆瓣详情
    loadDoubanMovieDetail();
  });
}

// 响应式 UI
Obx(() {
  final doubanData = controller.doubanMovieDetail.value;
  if (doubanData != null) {
    return MovieContentWidgetEnhanced(
      movieEntity: controller.movieEntity,
      doubanDetail: doubanData,
    );
  }
  return MovieContentWidget(movieEntity: controller.movieEntity);
})
```

#### 数据来源
- 豆瓣电影详情：`https://movie.douban.com/subject/{id}/`
- 豆瓣演员列表：`https://movie.douban.com/subject/{id}/celebrities`
- 豆瓣剧照页面：`https://movie.douban.com/subject/{id}/photos`

---

### 4. 👤 影人详情功能

#### 功能特点
- **完整资料**：姓名、性别、出生日期、出生地、职业、IMDb 等
- **人物简介**：影人的详细介绍
- **人物图片**：横向滚动的影人照片画廊（可放大）
- **代表作品**：收藏最多的 5 部作品（带评分）
- **合作人物**：合作最多的影人（可点击跳转）
- **跳转闭环**：影人 → 作品 → 影人，形成完整闭环

#### UI 设计
- **Hero Header**：渐变背景 + 居中头像
- **卡片布局**：圆角卡片 + 阴影效果
- **动画效果**：
  - 头像弹性缩放（`Curves.elasticOut`）
  - 卡片淡入 + 向上移动
  - 列表项依次弹出（每个延迟 80-100ms）
- **亮度适配**：自动适配深色/浅色模式

#### 使用方法
1. 从影视详情页点击演员卡片
2. 进入影人详情页面
3. 查看影人资料、简介、图片
4. 点击代表作品（显示提示，需数据源集成）
5. 点击合作人物跳转到其详情页
6. 点击图片放大查看

#### 技术实现
```dart
// 影人详情数据结构
class DoubanCelebrityDetailEntity {
  final String? id;
  final String? name;
  final String? nameEn;
  final String? avatar;
  final String? gender;
  final String? birthDate;
  final String? birthPlace;
  final String? profession;
  final String? summary;
  final List<String>? photos;
  final List<DoubanWorkSimple>? topWorks;
  final List<DoubanCelebritySimple>? cooperators;
}

// WebView 抓取影人数据
final url = 'https://www.douban.com/personage/$celebrityId/';

// JavaScript 提取数据
const nameElement = document.querySelector('h1.subject-name');
const avatarElement = document.querySelector('.avatar-container img.avatar');
const propertyList = document.querySelector('ul.subject-property');
// ...
```

#### 数据来源
- 豆瓣影人详情：`https://www.douban.com/personage/{id}/`

---

### 5. 📱 其他核心功能

#### 画中画（PiP）模式
- **iOS**: 原生 PiP 支持（iOS 15+）
- **Android**: 原生 PiP 支持（Android 8.0+）
- **功能**：
  - 自动检测设备支持
  - 点击 PiP 按钮进入画中画
  - 小窗口播放视频
  - 点击小窗口恢复全屏

#### 播放历史
- **自动记录**：观看进度自动保存
- **断点续播**：下次播放从上次位置继续
- **历史列表**：查看所有观看记录
- **一键清空**：清除历史记录

#### 收藏管理
- **快速收藏**：点击收藏按钮添加
- **取消收藏**：再次点击取消
- **收藏列表**：查看所有收藏的影视
- **同步云端**：登录后云端同步（需配置）

#### 搜索功能
- **即时搜索**：输入时实时搜索
- **历史记录**：记录搜索历史
- **智能排序**：按相关度排序结果
- **分类筛选**：按类型筛选结果

---

## 🏗️ 技术栈

### 核心框架
- **Flutter** `3.29+` - 跨平台 UI 框架
- **Dart** `3.0+` - 编程语言
- **GetX** `^4.6.5` - 状态管理、路由、依赖注入

### 播放相关
- **video_player** `^2.8.7` - 视频播放核心
- **canvas_danmaku** `^0.2.7` - 高性能弹幕渲染
- **picture_in_picture** - 画中画模式

### 网络请求
- **dio** `^5.7.0` - HTTP 客户端
- **dio_cache_interceptor** `^4.0.3` - 网络缓存
- **webview_flutter** `^4.11.3` - WebView（数据抓取）

### UI 组件
- **cached_network_image** `^3.4.1` - 图片缓存加载
- **photo_view** `^0.15.0` - 图片放大查看
- **flutter_html** - HTML 渲染
- **lottie** - 动画效果

### 数据存储
- **get_storage** `^2.1.1` - 轻量级键值存储
- **sqflite** `^2.4.1` - SQLite 数据库
- **shared_preferences** - 简单数据持久化

### 其他工具
- **logger** `^2.5.0` - 日志系统
- **intl** - 国际化
- **package_info_plus** - 应用信息
- **device_info_plus** - 设备信息

---

## 📦 项目结构

```
lib/
├── app/
│   ├── common/                      # 公共组件
│   │   ├── widgets/                 # 可复用 UI 组件
│   │   │   ├── celebrity_card.dart  # 影人卡片
│   │   │   └── photo_gallery.dart   # 图片画廊
│   │   ├── video_player/            # 视频播放器
│   │   │   ├── player_controller.dart
│   │   │   └── player_widget.dart
│   │   ├── douban_id_mixin.dart     # 豆瓣 ID 混入
│   │   ├── douban_review_bottom_sheet.dart  # 短评弹窗
│   │   ├── movie_content_widget.dart         # 原始影视内容
│   │   └── movie_content_widget_enhanced.dart # 增强影视内容
│   │
│   ├── data/                        # 数据实体类
│   │   ├── movie_detail_entity.dart       # 影视实体
│   │   ├── douban_movie_detail_entity.dart # 豆瓣影视实体
│   │   ├── douban_review_entity.dart      # 豆瓣短评实体
│   │   └── ...
│   │
│   ├── modules/                     # 功能模块
│   │   ├── home/                    # 首页
│   │   ├── search/                  # 搜索
│   │   ├── video_intro/             # 影视介绍
│   │   ├── video_detail/            # 影视详情
│   │   ├── celebrity_detail/        # 影人详情
│   │   │   ├── bindings/
│   │   │   ├── controllers/
│   │   │   └── views/
│   │   └── ...
│   │
│   ├── services/                    # 服务层
│   │   ├── douban_movie_service.dart      # 豆瓣影视服务
│   │   ├── douban_celebrity_service.dart  # 豆瓣影人服务
│   │   ├── douban_review_service.dart     # 豆瓣短评服务
│   │   ├── douban_photo_service.dart      # 豆瓣图片服务
│   │   └── ...
│   │
│   ├── routes/                      # 路由配置
│   │   ├── app_pages.dart
│   │   └── app_routes.dart
│   │
│   ├── design/                      # 设计系统
│   │   ├── colors/                  # 颜色定义
│   │   ├── typography/              # 字体样式
│   │   └── theme/                   # 主题配置
│   │
│   └── utils/                       # 工具类
│       ├── clear_douban_cache.dart  # 清除豆瓣缓存
│       └── ...
│
├── main.dart                        # 应用入口
└── app_session.dart                 # 全局配置
```

---

## 🔧 配置说明

### iOS 配置

#### 1. 网络权限
在 `ios/Runner/Info.plist` 中添加：
```xml
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSAllowsArbitraryLoads</key>
  <true/>
</dict>
```

#### 2. 画中画权限
在 `ios/Runner/Info.plist` 中添加：
```xml
<key>UIBackgroundModes</key>
<array>
  <string>audio</string>
</array>
```

在 Xcode 中：
1. 打开 `Runner.xcworkspace`
2. 选择 `Runner` Target
3. `Signing & Capabilities` → `+ Capability`
4. 添加 `Background Modes`
5. 勾选 `Audio, AirPlay, and Picture in Picture`

#### 3. 最低版本
在 `ios/Podfile` 中：
```ruby
platform :ios, '13.0'
```

### Android 配置

#### 1. 网络权限
在 `android/app/src/main/AndroidManifest.xml` 中添加：
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
```

#### 2. 画中画权限
在 `AndroidManifest.xml` 的 `<activity>` 标签中添加：
```xml
<activity
    android:name=".MainActivity"
    android:supportsPictureInPicture="true"
    android:resizeableActivity="true">
    <!-- ... -->
</activity>
```

#### 3. 最低版本
在 `android/app/build.gradle` 中：
```gradle
android {
    defaultConfig {
        minSdkVersion 21
        targetSdkVersion 33
    }
}
```

### 弹幕 API 配置

在代码中配置弹幕 API：
```dart
// lib/app/common/video_player/player_controller.dart
final apiUrl = 'https://api.efjhl.cn/api/dm/?key=YOUR_KEY&url=${Uri.encodeComponent(realUrl)}';
```

**注意**：替换 `YOUR_KEY` 为您的 API Key。

---

## 💻 开发指南

### 代码规范

#### 1. 命名规范
- **文件名**：小写下划线分隔 (`douban_movie_service.dart`)
- **类名**：大驼峰 (`DoubanMovieService`)
- **变量名**：小驼峰 (`doubanMovieDetail`)
- **常量**：大写下划线分隔 (`CACHE_DURATION`)

#### 2. 目录规范
- **services/**：业务服务层
- **data/**：数据实体类
- **common/**：公共组件
- **modules/**：功能模块（MVC 结构）

#### 3. 注释规范
```dart
/// 获取豆瓣影视详情
/// 
/// [doubanId] 豆瓣 ID
/// [forceRefresh] 是否强制刷新缓存
/// 
/// 返回 [DoubanMovieDetailEntity] 或 null
Future<DoubanMovieDetailEntity?> fetchMovieDetail(
  String doubanId, {
  bool forceRefresh = false,
}) async {
  // ...
}
```

### 添加新功能

#### 1. 创建模块
```bash
# 使用 GetX CLI（可选）
get create page:my_feature

# 或手动创建目录结构
lib/app/modules/my_feature/
├── bindings/
│   └── my_feature_binding.dart
├── controllers/
│   └── my_feature_controller.dart
└── views/
    └── my_feature_view.dart
```

#### 2. 添加路由
```dart
// lib/app/routes/app_routes.dart
class Routes {
  static const MY_FEATURE = _Paths.MY_FEATURE;
}

class _Paths {
  static const MY_FEATURE = '/my-feature';
}

// lib/app/routes/app_pages.dart
GetPage(
  name: _Paths.MY_FEATURE,
  page: () => MyFeatureView(),
  binding: MyFeatureBinding(),
),
```

#### 3. 创建服务
```dart
// lib/app/services/my_feature_service.dart
class MyFeatureService {
  static final MyFeatureService _instance = MyFeatureService._internal();
  factory MyFeatureService() => _instance;
  MyFeatureService._internal();

  final Logger _logger = Logger();
  
  Future<void> doSomething() async {
    try {
      _logger.i('开始执行...');
      // 业务逻辑
    } catch (e) {
      _logger.e('执行失败: $e');
    }
  }
}
```

### 调试技巧

#### 1. 查看日志
```bash
# 过滤日志
flutter logs | grep "豆瓣"

# 保存日志到文件
flutter logs > app.log
```

#### 2. 清除缓存
```dart
// 清除豆瓣缓存
import 'package:danbo/app/utils/clear_douban_cache.dart';

void main() {
  clearAllDoubanCaches();
  runApp(MyApp());
}
```

#### 3. 性能分析
```bash
# 启用性能覆盖
flutter run --profile

# 使用 DevTools
flutter pub global activate devtools
flutter pub global run devtools
```

### 测试

#### 1. 单元测试
```dart
// test/services/douban_movie_service_test.dart
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DoubanMovieService', () {
    test('should fetch movie detail', () async {
      final service = DoubanMovieService();
      final result = await service.fetchMovieDetail('1292722');
      expect(result, isNotNull);
      expect(result?.title, isNotEmpty);
    });
  });
}
```

#### 2. Widget 测试
```dart
// test/widgets/celebrity_card_test.dart
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CelebrityCard displays correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CelebrityCard(celebrity: mockCelebrity),
      ),
    );
    
    expect(find.text('Tom Hanks'), findsOneWidget);
  });
}
```

---

## ❓ 常见问题

### 1. 弹幕不显示？

**问题**：全屏后点击弹幕按钮，但没有弹幕显示。

**解决方案**：
1. 检查网络连接
2. 查看控制台日志，确认弹幕数据是否加载成功
3. 检查弹幕 API Key 是否正确
4. 尝试删除应用重装，清除缓存

### 2. 豆瓣数据无法加载？

**问题**：影视详情页没有显示豆瓣数据。

**解决方案**：
1. 检查网络连接（需要访问豆瓣网站）
2. 查看控制台日志，确认请求状态
3. 该影视可能没有豆瓣 ID（系统会自动搜索）
4. 豆瓣反爬虫限制（等待一段时间后重试）
5. 清除豆瓣缓存重新加载：
```dart
clearAllDoubanCaches();
```

### 3. 影人头像不显示？

**问题**：演员卡片或影人详情页头像显示失败。

**解决方案**：
1. 图片加载失败，检查网络连接
2. 豆瓣图片 URL 可能失效
3. 系统会自动使用默认头像 URL 格式
4. 删除应用重装，清除图片缓存

### 4. 画中画无法使用？

**问题**：点击 PiP 按钮没有反应。

**解决方案**：
1. **iOS**：确保系统版本 ≥ iOS 15
2. **Android**：确保系统版本 ≥ Android 8.0
3. 检查是否已添加必要的权限配置
4. 部分设备可能不支持 PiP

### 5. 编译错误？

**问题**：运行 `flutter run` 时出现编译错误。

**解决方案**：
```bash
# 清理并重新获取依赖
flutter clean
flutter pub get

# 升级 Flutter
flutter upgrade

# 如果是 iOS，更新 Pods
cd ios
pod install
cd ..

# 如果是 Android，清理 Gradle
cd android
./gradlew clean
cd ..
```

### 6. 豆瓣短评重复？

**问题**：短评列表中每条评论显示两次。

**解决方案**：
- 已修复：JavaScript 和 Flutter 双重去重
- 如果仍然出现，删除应用重装

### 7. 性能问题？

**问题**：应用运行卡顿或崩溃。

**解决方案**：
1. 关闭弹幕功能（弹幕渲染消耗资源）
2. 清除应用缓存
3. 检查设备内存是否充足
4. 使用 Release 模式运行（不要用 Debug 模式）
```bash
flutter run --release
```

---

## 📝 更新日志

### v2.1.0 (最新)
**发布日期**: 2025-01-20

**新功能**:
- ✨ 完善影人详情数据抓取逻辑
- ✨ 修复人物简介和图片提取
- ✨ 优化影人详情页面 UI
- ✨ 添加卡片动画效果

**改进**:
- 🔧 优化豆瓣数据抓取选择器
- 🔧 改进演员卡片布局（限制宽度，防止被撑开）
- 🔧 完善错误处理和日志记录
- 📝 整合所有文档到单个 README.md

**修复**:
- 🐛 修复影人基本信息提取失败问题
- 🐛 修复人物图片 URL 提取问题
- 🐛 修复演员名字过长导致布局问题

### v2.0.0
**发布日期**: 2025-01-15

**新功能**:
- ✨ 集成高性能弹幕系统（`canvas_danmaku`）
- ✨ 添加豆瓣数据集成
- ✨ 实现豆瓣短评功能
- ✨ 添加影人详情页面
- ✨ 实现影人跳转闭环
- ✨ 添加图片放大查看功能

**改进**:
- 🔧 优化播放器性能
- 🔧 改进缓存策略
- 🔧 优化 UI 设计
- 🔧 改进错误处理

**修复**:
- 🐛 修复演员头像加载问题
- 🐛 修复豆瓣短评重复问题
- 🐛 修复弹幕自动重载问题

### v1.0.0
**发布日期**: 2024-12-01

**初始发布**:
- 🎉 基础播放功能
- 🎉 多源支持
- 🎉 画中画模式
- 🎉 播放历史
- 🎉 收藏功能

---

## 🤝 贡献指南

欢迎贡献代码、提出建议或报告问题！

### 贡献流程

1. **Fork 项目**
```bash
# 点击 GitHub 页面右上角的 Fork 按钮
```

2. **克隆到本地**
```bash
git clone https://github.com/your-username/danbo.git
cd danbo
```

3. **创建功能分支**
```bash
git checkout -b feature/amazing-feature
```

4. **提交更改**
```bash
git add .
git commit -m "feat: add amazing feature"
```

5. **推送到 GitHub**
```bash
git push origin feature/amazing-feature
```

6. **创建 Pull Request**
- 访问您的 Fork 仓库
- 点击 "Pull Request" 按钮
- 填写 PR 说明

### Commit 规范

使用 [Conventional Commits](https://www.conventionalcommits.org/) 规范：

- `feat:` 新功能
- `fix:` 修复 Bug
- `docs:` 文档更新
- `style:` 代码格式调整
- `refactor:` 代码重构
- `perf:` 性能优化
- `test:` 测试相关
- `chore:` 构建/工具相关

**示例**:
```bash
git commit -m "feat: add celebrity detail page"
git commit -m "fix: fix danmaku reload issue"
git commit -m "docs: update README with new features"
```

### 代码审查

所有 PR 需要通过以下检查：
- ✅ 代码风格符合规范
- ✅ 通过所有测试
- ✅ 添加必要的注释
- ✅ 更新相关文档

---

## 📄 许可证

本项目采用 [MIT 许可证](LICENSE)。

```
MIT License

Copyright (c) 2025 Zhang Guoliang

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## 🙏 致谢

感谢以下开源项目和服务：

### 开源库
- [Flutter](https://flutter.dev/) - 优秀的跨平台 UI 框架
- [GetX](https://pub.dev/packages/get) - 强大的状态管理解决方案
- [canvas_danmaku](https://pub.dev/packages/canvas_danmaku) - 高性能弹幕渲染库
- [photo_view](https://pub.dev/packages/photo_view) - 图片查看组件
- [dio](https://pub.dev/packages/dio) - 强大的 HTTP 客户端
- [video_player](https://pub.dev/packages/video_player) - 视频播放插件
- [cached_network_image](https://pub.dev/packages/cached_network_image) - 图片缓存加载
- [webview_flutter](https://pub.dev/packages/webview_flutter) - WebView 支持

### 数据来源
- [豆瓣电影](https://movie.douban.com/) - 影视数据、评论、影人信息
- [弹幕 API](https://api.efjhl.cn/) - 弹幕数据来源

### 社区支持
- Flutter 中文社区
- GetX 开发者社区
- GitHub Contributors

---

## 📞 联系方式

### 作者信息
- **作者**: Zhang Guoliang
- **Email**: your.email@example.com
- **GitHub**: [@yourusername](https://github.com/yourusername)

### 获取帮助
- 💬 [GitHub Issues](https://github.com/yourusername/danbo/issues) - 报告问题
- 📖 [GitHub Discussions](https://github.com/yourusername/danbo/discussions) - 讨论交流
- 📧 Email - 发送邮件联系

### 反馈建议
欢迎提供任何形式的反馈：
- 🐛 Bug 报告
- 💡 功能建议
- 📝 文档改进
- 🎨 UI/UX 优化建议

---

## 🌟 支持项目

如果这个项目对您有帮助，请考虑：

1. ⭐ **给项目点个 Star**
2. 🍴 **Fork 并参与开发**
3. 📢 **分享给更多人**
4. ☕ **请作者喝杯咖啡**

---

## 🔮 未来计划

### 短期目标（v2.2）
- [ ] 实现影人作品跳转功能
- [ ] 优化豆瓣数据加载性能
- [ ] 添加弹幕发送功能
- [ ] 支持更多弹幕样式

### 中期目标（v3.0）
- [ ] 支持云端账号系统
- [ ] 跨设备同步观看历史
- [ ] 添加观看推荐功能
- [ ] 支持多语言国际化

### 长期目标
- [ ] 支持社区评论功能
- [ ] 添加视频下载功能
- [ ] 支持字幕管理
- [ ] 实现用户社交功能

---

## 📊 项目统计

- **代码行数**: ~50,000+ 行
- **功能模块**: 15+ 个
- **服务层**: 10+ 个
- **UI 组件**: 100+ 个
- **支持平台**: iOS, Android
- **最低版本**: iOS 13.0, Android 5.0

---

**Made with ❤️ using Flutter**

**Version**: 2.1.0  
**Last Updated**: 2025-01-20

---

<div align="center">

### 感谢使用 Danbo! 🎬

[⬆️ 回到顶部](#-danbo---增强版影视播放应用)

</div>
