// 来自 jackotom/hongguo-drama app-source.js（PR #133），固定时间、随机数与合成身份。
const hongguoVideoTabGoldenJson = r'''
{
  "url": "https://api5-normal-sinfonlineb.fqnovel.com/reading/bookapi/video_tab/multi_video_model/v1/?ac=wifi&channel=update_64&aid=8662&app_name=novelread&version_code=73932&version_name=7.3.9.32&device_platform=android&os=android&ssmix=a&device_type=25053RT47C&device_brand=Redmi&language=zh&os_api=36&os_version=16&manifest_version_code=73932&resolution=1280*2772&dpi=520&update_version_code=73932&host_abi=arm64-v8a&dragon_device_type=phone&pv_player=73932&compliance_status=0&need_personal_recommend=1&player_so_load=1&is_android_pad_screen=0&device_id=123456&iid=654321&cdid=synthetic&video_id=7700946421087751193&video_id_type=0&device_level=1&need_all_video_definition=1&need_mp4_align=0&use_os_player=0&video_platform=1024&source=0&from_video_id=&ts=1800000000&_rticket=1800000000002",
  "body": null,
  "headers": {
    "User-Agent": "com.phoenix.read/73932 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 QuicVersion:c67e9834 2025-09-08)",
    "Accept": "application/json; charset=utf-8,application/x-protobuf",
    "x-ss-req-ticket": "1800000000002",
    "sdk-version": "2",
    "x-xs-from-web": "0",
    "passport-sdk-version": "50561",
    "x-ss-dp": "8662",
    "x-khronos": "1800000000",
    "x-gorgon": "840400404001327708d46d3ff2d66235404121f548b97cf70471",
    "x-ladon": "a0nSAA==",
    "x-argus": "ANJJaw==",
    "x-helios": "AAAAQHc08bIWYv30mat2Oe+5pTXlYrNwGsGtI+hn8Ro1cDwL",
    "x-medusa": "A9JJa/c6FpHXBZVQ1viBG1cdKHMAAAAB8BUAAABIA1eLOIWbAiKAX5+l+yKOBR5/uDxWAnysDjICeubcojzNaVVaeRTDePErMprCs81/6Wnrh6IVkd+hFm+2UNUp5OXJ22yMbs6lApH3279adCvmZvAXOzsLJsUXjMX4Cd2hQ4qqC51/QbwRBU79N1uRYfH/Z46KyWn42TaGwq/cRYurutjyKbEEhbpqFe/ulgfnFrXUW7GmMpxPxEDNpMi9US4HLD5IYQ0ZieNuGWsF0QMHiBkgXN0cvb0sSUF6MguMNRGaFQLRn6Xpr+Idb3wqW6+tmshQHnbNlbZSJfaJtt04CzWgTZ6dR5UbnBGuDgl2WCCAr14FgxZ5lijDaYfejg8D0cJrT2pnNwflHRC3YdUr+BRVScOt09BzerpjMrhK1i3G8DTbOlakv3/DdWYP7LKBXYyVjz9sn+5ocm8KjYaGYP1Yo5p1+Q05tHugi9AMdWF+Q2t8a3qtFhDm9icvF0SHxfLrUP2aKAw2H3nykT55TWv/P28+LkUpHGrmYxPntOeIF4JG0dpQKcrVs6v0HZm4EQ20SGMWWHKILoLgyAzV+/8Wws/+UfnPMpnZkgsYRPYjBzba5vUkemf44y5gbZafIgdfVCNRstIkWquetUOoBPAmtDr3/dNAVCFphVJ3fSY/tVDNjYv4vvMbPcvCb4mZFmMgJI+TguqV1edbR5WA+X9Nxsl5sSgGFhIeh0/lnwsP97wBU5cALakYHZdAXXuIB6lKbWADcfnl2j4jCgo2L1QD9jJD9LICKgwN/zf0tNv6S3BNsuH/g2vPx5PZRlYIdkzcP4U2gpdWYo9yPmGjPbOHf9km8TiOyxLm9fytdV6ax9AATSXIvLwWrNGpfpQJlQLdJAwNAI3XlUKrDfTuIgalY6UU3CSJwZE51caiFG4Opf336Hr/3skqXXUEmJsYjGrLPQrPwv//v////76/AEA=",
    "x-tt-dt": "",
    "x-tt-store-region": "cn",
    "x-tt-store-region-src": "did",
    "x-tt-request-tag": "t=0;n=0"
  },
  "method": "GET"
}
''';
