#!/bin/sh
# 仅发布官网静态文件，不执行 Flutter 打包，不更改其他站点。
set -eu
site_source=$(CDPATH= cd -- "$(dirname -- "$0")/../dist" && pwd)
site_archive=$(mktemp /tmp/zhenhe-website.XXXXXX)
trap 'rm -f "$site_archive"' EXIT
test -f "$site_source/invite/index.html"
test -f "$site_source/invite/public-config.js"
node --check "$site_source/invite/registration.js"
node --check "$site_source/invite/page.js"
COPYFILE_DISABLE=1 tar -czf "$site_archive" -C "$site_source" index.html styles.css app.js robots.txt sitemap.xml assets invite
scp -q "$site_archive" zhenhe-server:/tmp/zhenhe-website-release.tar.gz
ssh -o BatchMode=yes zhenhe-server 'bash -s' <<'REMOTE'
set -eu
site_root=/www/wwwroot/zhenhewenyin.top
site_backup=/www/backup/zhenhe-website/$(date +%Y%m%d-%H%M%S)
test -d "$site_root"
mkdir -p "$site_backup"
tar -czf "$site_backup/site.tar.gz" -C "$site_root" .
cp /www/server/panel/vhost/nginx/zhenhewenyin.top.conf "$site_backup/nginx.conf"
tar --no-same-owner -xzf /tmp/zhenhe-website-release.tar.gz -C "$site_root"
chmod 644 "$site_root/index.html" "$site_root/styles.css" "$site_root/app.js" "$site_root/robots.txt" "$site_root/sitemap.xml"
chmod 755 "$site_root/assets"
chmod 644 "$site_root/assets/"*.png
chmod 755 "$site_root/invite"
chmod 644 "$site_root/invite/"*.html "$site_root/invite/"*.css "$site_root/invite/"*.js
/www/server/nginx/sbin/nginx -t
printf '官网已发布，备份：%s\n' "$site_backup"
REMOTE
curl --fail --silent --show-error --output /dev/null --write-out 'HTTPS 状态：%{http_code}\n' https://zhenhewenyin.top/
curl --fail --silent --show-error --output /dev/null --write-out '邀请页 HTTPS 状态：%{http_code}\n' https://zhenhewenyin.top/invite/
