import 'dart:math';

/// 本地随机用户信息生成器
///
/// 彻底摆脱对外部不稳定第三方API的依赖，在本地毫秒级生成用户默认昵称和签名。
/// 适用于新用户注册时的占位资源分配。
class RandomUserInfoGenerator {
  static final _random = Random();

  /// 生成随机且有趣的中式昵称组合
  static String generateRandomNickname() {
    final adjectives = [
      '快乐的',
      '安静的',
      '幸运的',
      '迷路的',
      '贪吃的',
      '努力的',
      '佛系的',
      '神秘的',
      '调皮的',
      '可爱的',
      '暴躁的',
      '慵懒的',
      '勇敢的',
    ];
    final nouns = [
      '橘猫',
      '柴犬',
      '企鹅',
      '考拉',
      '外星人',
      '干饭人',
      '土豆',
      '树懒',
      '熊猫',
      '咸鱼',
      '水蜜桃',
      '魔法师',
      '旅行者',
    ];

    final adj = adjectives[_random.nextInt(adjectives.length)];
    final noun = nouns[_random.nextInt(nouns.length)];

    // 生成加上一点随机数字提高唯一性
    final numberSuffix = _random.nextInt(99) + 1;

    return '$adj$noun$numberSuffix';
  }

  /// 随机提取内置的一句高质量签名
  static String generateRandomSignature() {
    final signatures = [
      '保持热爱，奔赴山海。',
      '永远年轻，永远热泪盈眶。',
      '愿所有的美好都如期而至。',
      '生活明朗，万物可爱。',
      '不忘初心，方得始终。',
      '星光不问赶路人，时光不负有心人。',
      '只要还在跑，多远都不算远。',
      '心里有光，哪里都是家。',
      '与其仰望星空，不如去做发光的星星。',
      '做个热爱生活的人，把日子过得充满希望。',
      '前路浩浩荡荡，万物皆可期待。',
      '半山腰总是最挤的，你得去山顶看看。',
      '各自努力，最高处见。',
      '纵有疾风起，人生不言弃。',
      '慢慢来，比较快。',
    ];

    return signatures[_random.nextInt(signatures.length)];
  }
}
