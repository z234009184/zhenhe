package com.danbo.danbo;

import java.net.URI;
import java.util.Map;

/** 仅拥有原生展示代次；播放和身份校验仍由 Dart 的持久化记录负责。 */
public final class ShortplayResumeCardState {
    public static final long MAX_LIFETIME_MS = 8 * 60 * 60 * 1000L;

    public static final class Content {
        public final String token, title, coverUrl, subtitle;
        public final int episodeNumber;
        public final long expiresAtMs;

        public String displaySubtitle() {
            return subtitle == null ? "观看至第 " + episodeNumber + " 集" : subtitle;
        }

        private Content(String token, String title, String coverUrl, String subtitle, int episodeNumber, long expiresAtMs) {
            this.token = token;
            this.title = title;
            this.coverUrl = coverUrl;
            this.subtitle = subtitle;
            this.episodeNumber = episodeNumber;
            this.expiresAtMs = expiresAtMs;
        }
    }

    public static Content parse(Map<?, ?> arguments, long now) {
        if (arguments == null) return null;
        Object token = arguments.get("token"), title = arguments.get("title");
        Object episode = arguments.get("episodeNumber"), expiry = arguments.get("expiresAtMs");
        if (!(token instanceof String) || !validToken((String) token)
                || !(title instanceof String) || ((String) title).trim().isEmpty()
                || ((String) title).length() > 300 || !(episode instanceof Number)
                || !(expiry instanceof Number)) return null;
        double episodeValue = ((Number) episode).doubleValue();
        double expiryValue = ((Number) expiry).doubleValue();
        long expiryMs = ((Number) expiry).longValue();
        if (episodeValue < 1 || episodeValue > Integer.MAX_VALUE
                || episodeValue != Math.floor(episodeValue) || expiryValue != expiryMs
                || expiryMs <= now || expiryMs - now > MAX_LIFETIME_MS) return null;
        Object subtitleValue = arguments.get("subtitle");
        if (subtitleValue != null && (!(subtitleValue instanceof String) || ((String) subtitleValue).length() > 300)) return null;
        String subtitle = subtitleValue == null ? null : ((String) subtitleValue).trim();
        if (subtitle != null && subtitle.isEmpty()) subtitle = null;
        Object cover = arguments.get("coverUrl");
        String coverUrl = cover instanceof String && allowedCoverUrl((String) cover) ? (String) cover : null;
        return new Content((String) token, ((String) title).trim(), coverUrl, subtitle, (int) episodeValue, expiryMs);
    }

    public static boolean validToken(String token) {
        return token != null && token.matches("[A-Za-z0-9_-]{1,128}");
    }

    public static boolean allowedCoverUrl(String value) {
        if (value == null || value.length() > 8192) return false;
        try {
            URI uri = new URI(value);
            return ("https".equalsIgnoreCase(uri.getScheme()) || "http".equalsIgnoreCase(uri.getScheme()))
                    && uri.getHost() != null && uri.getRawUserInfo() == null;
        } catch (Exception ignored) { return false; }
    }

    public static boolean shouldRequestPermission(int sdk, boolean available, boolean foreground,
            boolean alreadyRequested, boolean requestInFlight) {
        return sdk >= 33 && !available && foreground && !alreadyRequested && !requestInFlight;
    }

    private long generation;
    private Content content;
    private String removedToken;
    private String pendingToken;

    public long prepare(Content value) {
        content = value;
        return ++generation;
    }

    public void refresh(Content value) {
        if (content != null && content.token.equals(value.token)) content = value;
    }

    public boolean canPublish(long expected, long now) {
        return expected == generation && content != null && content.expiresAtMs > now
                && !content.token.equals(removedToken);
    }

    public void swipedAway(String token) {
        if (content != null && content.token.equals(token)) removedToken = token;
    }

    public void dismiss() {
        generation++;
        content = null;
        removedToken = null;
    }

    public void invalidate() {
        dismiss();
        pendingToken = null;
    }

    public boolean acceptClick(String token, String issuedToken, long expires, long now) {
        if (!validToken(token) || !token.equals(issuedToken) || expires <= now) return false;
        pendingToken = token;
        return true;
    }

    public String takePendingClick() {
        String value = pendingToken;
        pendingToken = null;
        return value;
    }
}
