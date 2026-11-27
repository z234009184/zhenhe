#!/www/server/panel/pyenv/bin/python
"""仅续期帧盒官网证书；使用宝塔现有 ACME 账户，不输出密钥。"""
import datetime
import os
import shutil
import subprocess
import sys

DOMAIN = 'zhenhewenyin.top'
PANEL = '/www/server/panel'
TARGET = PANEL + '/vhost/cert/' + DOMAIN
NGINX = '/www/server/nginx/sbin/nginx'


def main():
    certificate = TARGET + '/fullchain.pem'
    valid = subprocess.call(
        ['openssl', 'x509', '-checkend', str(30 * 86400), '-noout', '-in', certificate],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    ) == 0
    if valid:
        print('官网证书有效期超过 30 天，无需续期。')
        return
    os.chdir(PANEL)
    sys.path.insert(0, PANEL + '/class')
    from acme_v2 import acme_v2
    client = acme_v2()
    orders = client.read_config().get('orders', {})
    matches = [(key, order) for key, order in orders.items()
               if order.get('domains') == [DOMAIN] and order.get('save_path')]
    if not matches:
        raise RuntimeError('未找到官网的独立证书订单，请检查宝塔 SSL 配置。')
    key, order = max(matches, key=lambda item: item[1].get('cert_timeout', 0))
    stamp = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    backup = '/www/backup/zhenhe-website/certificate-' + stamp
    os.makedirs(backup, mode=0o700)
    for name in ('fullchain.pem', 'privkey.pem'):
        shutil.copy2(TARGET + '/' + name, backup + '/' + name)
    result = client.renew_cert(key, cycle=30)
    if not result or result.get('status') is False:
        raise RuntimeError('官网证书续期失败，请检查宝塔 ACME 日志。')
    source = order['save_path']
    if not os.path.isabs(source):
        source = PANEL + '/' + source
    subprocess.check_call(['openssl', 'x509', '-checkend', '2592000', '-noout', '-in', source + '/fullchain.pem'])
    for name in ('fullchain.pem', 'privkey.pem'):
        shutil.copy2(source + '/' + name, TARGET + '/' + name)
    os.chmod(TARGET + '/privkey.pem', 0o600)
    try:
        subprocess.check_call([NGINX, '-t'])
    except subprocess.CalledProcessError:
        for name in ('fullchain.pem', 'privkey.pem'):
            shutil.copy2(backup + '/' + name, TARGET + '/' + name)
        raise
    subprocess.check_call([NGINX, '-s', 'reload'])
    print('官网证书已续期，Nginx 已平滑重载。')


if __name__ == '__main__':
    main()
