/// 豆瓣短评实体
class DoubanReviewEntity {
  final String id;
  final String author;
  final String? authorAvatar;
  final double? rating;
  final String? publishTime;
  final int? usefulCount;
  final String reviewUrl;
  final String content; // 短评内容

  DoubanReviewEntity({
    required this.id,
    required this.author,
    this.authorAvatar,
    this.rating,
    this.publishTime,
    this.usefulCount,
    required this.reviewUrl,
    required this.content,
  });

  factory DoubanReviewEntity.fromJson(Map<String, dynamic> json) {
    return DoubanReviewEntity(
      id: json['id']?.toString() ?? '',
      author: json['author']?.toString() ?? '匿名用户',
      authorAvatar: json['authorAvatar']?.toString(),
      rating: json['rating'] is num ? (json['rating'] as num).toDouble() : null,
      publishTime: json['publishTime']?.toString(),
      usefulCount: json['usefulCount'] is int
          ? json['usefulCount'] as int
          : null,
      reviewUrl: json['reviewUrl']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'author': author,
      'authorAvatar': authorAvatar,
      'rating': rating,
      'publishTime': publishTime,
      'usefulCount': usefulCount,
      'reviewUrl': reviewUrl,
      'content': content,
    };
  }
}
