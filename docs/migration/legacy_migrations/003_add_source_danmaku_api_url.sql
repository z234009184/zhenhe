-- ============================================================
-- 源级弹幕解析地址 - 数据库迁移
--
-- 使用方法：在 Supabase Dashboard → SQL Editor 中粘贴执行
--
-- 方案说明：
-- 每个影视源可配置自己的弹幕解析地址。客户端拉取资源时读取
-- danmaku_api_url，并在播放器加载弹幕时追加编码后的剧集播放地址。
-- ============================================================

ALTER TABLE resource
ADD COLUMN IF NOT EXISTS danmaku_api_url TEXT;

ALTER TABLE custom_vod_resource
ADD COLUMN IF NOT EXISTS danmaku_api_url TEXT;

COMMENT ON COLUMN resource.danmaku_api_url IS '源级弹幕解析地址，建议保存为以 url= 结尾的完整前缀';
COMMENT ON COLUMN custom_vod_resource.danmaku_api_url IS '自定义源弹幕解析地址，建议保存为以 url= 结尾的完整前缀';

-- 示例：
-- UPDATE resource
-- SET danmaku_api_url = 'https://api.example.com/api/?key=xxx&dm&url='
-- WHERE name = '示例源';

SELECT '源级弹幕解析地址字段迁移完成' AS status;
