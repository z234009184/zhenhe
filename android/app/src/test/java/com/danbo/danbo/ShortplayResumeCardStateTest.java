package com.danbo.danbo;

import java.util.HashMap;
import java.util.Map;

/** 无 Android 运行时依赖；直接执行 main 可验证桥接边界和生命周期竞态。 */
public final class ShortplayResumeCardStateTest {
    private static int checks;
    public static void main(String[] args) {
        Map<String, Object> payload = payload("round-1", 10_000L);
        ShortplayResumeCardState.Content content = ShortplayResumeCardState.parse(payload, 1_000L);
        check(content != null && content.episodeNumber == 3, "合法集数解析");
        check("观看至第 3 集".equals(content.displaySubtitle()), "旧短剧载荷缺副标题时保持原展示");
        payload.put("subtitle", null);
        check("观看至第 3 集".equals(ShortplayResumeCardState.parse(payload, 1_000L).displaySubtitle()), "显式空副标题兼容旧调用");
        payload.put("subtitle", "  正片 · 已观看 05:20  ");
        check("正片 · 已观看 05:20".equals(ShortplayResumeCardState.parse(payload, 1_000L).displaySubtitle()), "电影显示真实条目和原片进度");
        payload.put("subtitle", "第 03 集 重逢 · 已观看 05:20");
        check("第 03 集 重逢 · 已观看 05:20".equals(ShortplayResumeCardState.parse(payload, 1_000L).displaySubtitle()), "电视剧显示真实集名与进度");
        payload.put("subtitle", "  ");
        check("观看至第 3 集".equals(ShortplayResumeCardState.parse(payload, 1_000L).displaySubtitle()), "纯空白副标题回退旧集数");
        payload.put("subtitle", 42);
        check(ShortplayResumeCardState.parse(payload, 1_000L) == null, "非字符串副标题拒绝整条载荷");
        payload.put("subtitle", repeated('剧', 300));
        check(ShortplayResumeCardState.parse(payload, 1_000L) != null, "最长300字符副标题可展示");
        payload.put("subtitle", repeated('剧', 301));
        check(ShortplayResumeCardState.parse(payload, 1_000L) == null, "副标题超限不发布");
        payload.remove("subtitle");
        payload.put("kind", "unrecognized-future-kind");
        check(ShortplayResumeCardState.parse(payload, 1_000L) != null, "原生只展示受控内容且不以kind导航");
        payload.put("episodeNumber", 0);
        check(ShortplayResumeCardState.parse(payload, 1_000L) == null, "拒绝第零集");
        payload.put("episodeNumber", 1.5);
        check(ShortplayResumeCardState.parse(payload, 1_000L) == null, "拒绝非整数集数");
        payload = payload("round-1", 10_000L);
        check(ShortplayResumeCardState.parse(payload, 10_000L) == null, "过期不得发布");
        payload.put("expiresAtMs", 30_000_001L);
        check(ShortplayResumeCardState.parse(payload, 1_000L) == null, "有效期最多八小时");
        payload = payload("../spoof", 10_000L);
        check(ShortplayResumeCardState.parse(payload, 1_000L) == null, "拒绝非受控token");
        payload = payload("round-1", 10_000L);
        payload.put("coverUrl", "file:///private/image.jpg");
        check(ShortplayResumeCardState.parse(payload, 1_000L).coverUrl == null, "封面协议降级占位");
        check(ShortplayResumeCardState.allowedCoverUrl("https://example.com/poster.jpg"), "接受HTTPS封面");
        check(!ShortplayResumeCardState.allowedCoverUrl("https://name:secret@example.com/a"), "拒绝封面凭据");
        ShortplayResumeCardState state = new ShortplayResumeCardState();
        long first = state.prepare(content);
        check(state.canPublish(first, 2_000L), "有效准备可发布");
        state.swipedAway("different-token");
        check(state.canPublish(first, 2_000L), "旧滑走广播不得抑制新卡片");
        state.swipedAway("round-1");
        check(!state.canPublish(first, 2_000L), "本轮滑走不重发");
        long update = state.prepare(content);
        check(!state.canPublish(update, 2_000L), "本轮更新不绕过滑走");
        ShortplayResumeCardState expiryState = new ShortplayResumeCardState();
        long expiryGeneration = expiryState.prepare(content);
        expiryState.refresh(ShortplayResumeCardState.parse(payload("round-1", 3_000L), 1_000L));
        check(!expiryState.canPublish(expiryGeneration, 4_000L), "后台快照缩短期限后不得沿用旧到期时间");
        state.dismiss();
        check(!state.canPublish(update, 2_000L), "前台清除后迟到海报不得复活");
        long next = state.prepare(content);
        check(state.canPublish(next, 2_000L), "下轮可以重新准备");
        check(!state.canPublish(first, 2_000L), "旧异步结果不得覆盖新一轮");
        check(!state.canPublish(next, 10_000L), "异步下载结束必须再次检查有效期");
        check(state.acceptClick("round-1", "round-1", 10_000L, 2_000L), "接受已发布token");
        state.dismiss();
        check("round-1".equals(state.takePendingClick()), "前台清除保留已点击token");
        check(state.takePendingClick() == null, "token只消费一次");
        check(!state.acceptClick("forged", "round-1", 10_000L, 2_000L), "伪造token不得写待恢复");
        check(!state.acceptClick("round-1", "round-1", 10_000L, 10_000L), "过期点击不得恢复");
        state.acceptClick("round-1", "round-1", 10_000L, 2_000L);
        state.invalidate();
        check(state.takePendingClick() == null, "显式失效清除点击");
        check(ShortplayResumeCardState.shouldRequestPermission(33, false, true, false, false), "前台首次缺权限允许申请");
        check(!ShortplayResumeCardState.shouldRequestPermission(33, false, false, false, false), "后台不得申请权限");
        check(!ShortplayResumeCardState.shouldRequestPermission(33, false, true, true, false), "拒绝后不重复申请");
        check(!ShortplayResumeCardState.shouldRequestPermission(33, false, true, false, true), "并发请求不再次申请");
        check(!ShortplayResumeCardState.shouldRequestPermission(32, false, true, false, false), "旧系统不申请运行时通知权限");
        check(!ShortplayResumeCardState.shouldRequestPermission(33, true, true, false, false), "已有权限不重复申请");
        System.out.println("ShortplayResumeCardStateTest: " + checks + " checks passed");
    }
    private static Map<String, Object> payload(String token, long expiry) {
        Map<String, Object> value = new HashMap<>();
        value.put("token", token);
        value.put("title", "测试短剧");
        value.put("episodeNumber", 3);
        value.put("expiresAtMs", expiry);
        return value;
    }
    private static String repeated(char value, int count) {
        char[] characters = new char[count];
        java.util.Arrays.fill(characters, value);
        return new String(characters);
    }
    private static void check(boolean value, String description) {
        checks++;
        if (!value) throw new AssertionError(description);
    }
}
