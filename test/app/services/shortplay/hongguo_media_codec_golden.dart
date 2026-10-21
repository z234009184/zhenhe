// 本文件由 Node 参考实现 `app-source.js` 生成，仅用于固定向量回归。
// SPDX-License-Identifier: GPL-3.0-only

const hongguoMediaGoldenJson = r'''
{
  "hashCases": [
    {
      "khronos": 1700000000,
      "branch": 2,
      "value": "e40b03e44fca98b8182bba5124ca9406b5ca81cb"
    },
    {
      "khronos": 1700000001,
      "branch": 0,
      "value": "b23383c41b751a1ca24d3b1c90017887e61c52c2"
    },
    {
      "khronos": 1700000002,
      "branch": 2,
      "value": "5047378e83211b98b874bf6567a4bad92fca9fbe"
    },
    {
      "khronos": 1700000003,
      "branch": 1,
      "value": "c8fa2584dd6e42ad08e3d61b037a5afd83f9a30b10a4a1f91f3ed10037ae5ef604ea7229"
    },
    {
      "khronos": 1700000004,
      "branch": 2,
      "value": "23c09bc4b3919ccacab0f6dccc3d880317877199"
    },
    {
      "khronos": 1700000005,
      "branch": 2,
      "value": "bc5de2201c88a9da4c8e2a003596a9666d6bd7bf"
    },
    {
      "khronos": 1700000006,
      "branch": 0,
      "value": "317f9824ada514abcf16a57063fc778387817188"
    },
    {
      "khronos": 1700000007,
      "branch": 0,
      "value": "166143731584298839b7f1b0fe1d33f15d10ef50"
    },
    {
      "khronos": 1700000008,
      "branch": 0,
      "value": "c12d2092bba9dc33bd60d231283bbbec6d5762a8"
    },
    {
      "khronos": 1700000009,
      "branch": 1,
      "value": "c8fa2584dd6e42ad08e3d61b037a5afd83f9a30b10a4a1f91f3ed10037ae5ef604ea7229"
    },
    {
      "khronos": 1700000010,
      "branch": 2,
      "value": "7fcdca7812896bedda5f6e68adc9b48b45f025c6"
    },
    {
      "khronos": 1700000011,
      "branch": 1,
      "value": "c8fa2584dd6e42ad08e3d61b037a5afd83f9a30b10a4a1f91f3ed10037ae5ef604ea7229"
    },
    {
      "khronos": 1700000012,
      "branch": 1,
      "value": "c8fa2584dd6e42ad08e3d61b037a5afd83f9a30b10a4a1f91f3ed10037ae5ef604ea7229"
    },
    {
      "khronos": 1700000013,
      "branch": 1,
      "value": "c8fa2584dd6e42ad08e3d61b037a5afd83f9a30b10a4a1f91f3ed10037ae5ef604ea7229"
    },
    {
      "khronos": 1700000014,
      "branch": 0,
      "value": "c08354b4c75759b7326fa9e694a786f2dc898c68"
    },
    {
      "khronos": 1700000015,
      "branch": 0,
      "value": "f4562d6cbfd4c3a8ab0201d4f7647d18aeb1c5f5"
    }
  ],
  "fixedNow": 1700000000000,
  "processNonce": "dc0lS4Ti6vKmgSBnQzSybkvi",
  "processStarted": 1700000000000,
  "body": "{\"biz_param\":{\"detail_page_version\":0,\"device_level\":3,\"disable_digg_stat\":false,\"need_all_video_definition\":true,\"need_mp4_align\":false,\"use_os_player\":false,\"use_server_dns\":false,\"video_platform\":1024},\"mixed_video_id_map\":{\"1004\":[\"7679385057957514264\"]}}",
  "query": "ac=wifi&channel=update_64&aid=8662&app_name=novelread&version_code=71332&version_name=7.1.3.32&device_platform=android&os=android&ssmix=a&device_type=25053RT47C&device_brand=Redmi&language=zh&os_api=36&os_version=16&manifest_version_code=71332&resolution=1280*2772&dpi=520&update_version_code=71332&host_abi=arm64-v8a&dragon_device_type=phone&pv_player=71332&compliance_status=0&need_personal_recommend=1&player_so_load=1&is_android_pad_screen=0&iid=1129523954451682&device_id=1258327896465511&ts=1700000000&_rticket=1700000000000",
  "khronos": 1700000000,
  "signed": {
    "url": "https://api5-normal-sinfonlineb.fqnovel.com/novel/player/multi_video_model/v1/?ac=wifi&channel=update_64&aid=8662&app_name=novelread&version_code=71332&version_name=7.1.3.32&device_platform=android&os=android&ssmix=a&device_type=25053RT47C&device_brand=Redmi&language=zh&os_api=36&os_version=16&manifest_version_code=71332&resolution=1280*2772&dpi=520&update_version_code=71332&host_abi=arm64-v8a&dragon_device_type=phone&pv_player=71332&compliance_status=0&need_personal_recommend=1&player_so_load=1&is_android_pad_screen=0&iid=1129523954451682&device_id=1258327896465511&ts=1700000000&_rticket=1700000000000",
    "headers": {
      "User-Agent": "com.phoenix.read/71332 (Linux; U; Android 16; zh_CN; 25053RT47C; Build/BP2A.250605.031.A3; Cronet/TTNetVersion:04657795 2026-01-23 QuicVersion:c67e9834 2025-09-08)",
      "Accept": "application/json; charset=utf-8,application/x-protobuf",
      "Content-Type": "application/json; charset=UTF-8",
      "x-xs-from-web": "0",
      "x-ss-req-ticket": "1700000000000",
      "x-tt-request-tag": "t=0;n=0",
      "sdk-version": "2",
      "passport-sdk-version": "50561",
      "x-vc-bdturing-sdk-version": "3.7.2.cn",
      "x-ss-stub": "83F9A30B10A4A1F91F3ED10037AE5EF6",
      "x-gorgon": "84046c43400107e8601b2cf455e246f22a97f1c0a86b09daf8de",
      "x-khronos": "1700000000",
      "x-ladon": "ZVPxAA==",
      "x-argus": "APFTZQ==",
      "x-helios": "pjoANKBTQ0HxDcWbakkN8I5fUzw3Y7joZLao2xXi/CFgZ/Gl",
      "x-medusa": "A/FTZfcZDJ/XJo9e1tubFVc+Mn06VQABWjURZ16RASUCOLLoqLhgkjKoDIdYS4YEGcnBzNSLiSba+J9dEz2SE4DT11FOQO17o27Zgnh0fswkm5nKFVOVTc754sfKMsu0LdW7yUir5EimJClHWOSrFHnaOfV3ycqvijkSfqp8awruo8BqWe2f1wkzh+oGFx+Hjeo0+NkSxAHEdA1Is7lAW1EkSWzRcZ5+Zl/GPvcfv09rVmXZ+tBQQx6PzQhbkjdYx8OTiWnjxqWRkrBekqj+/L6kfmsWg/kjUUzrfyNENH76DEW7vMkWtrVTmfq38beaXXCdRNi7P8Hb5KATpAoKw0COZnmnGOYW2JMztDjObhWbCvFqOPQxyNl98DT7+jh0sy7scmkandnaN7LIRZboKuxFB1HL+iCaSorp1PlXve/aZhSpuBQ6RDuRExfPOmbD44GJWjCc+wBCTwLM84yvq015IFbkDimWr7gW1ZVN0/znpnup59Gvr/f9paBfxJg8vKhf35Zmzq3Px9mOR5F0K3zQpKq5hUAB1Rj9J4Ei0VwHWMwFRU8cCjsGPNwTCewPl6VHHFGYXTcc6fUBNw/yRIuUMZJ3CQo0d2vqETx3BKbV7hxh9UF28np5t6NMf4Sl7pHYeLJUC81oWowZ5OZdTAZQmqu/otwMj9Qviis/xLcWpyUx9GaxszGSo5vh1hXkPovVrySPnHCdgMl+BzGi3q4oXIL0UIPPhO2TsXqARFrhgytzf57oOgGpAduSFHyrJTgGHLcuzNLMFhZanQFnXjdtjk6dluedcwJHqg/B5CCBECzJdMZKdITzThOnKOs5DJj3rmUbW2cnZQMdnNYmWBeTq5SQvnvVgsqJ+N2PHXhf1OqBNN4k/wvcl19fvG/cxUia6tP41tb0013Pzyco/32Rvur9W7G1h5KCpwksXTf9UiJkPcOlkhBe44WjrMTOZLzNasptXVHyL+wNXZKohxd3DI08nnoRO0ld/B9i//wfY7984g==",
      "x-tt-dt": ""
    }
  },
  "signedDraws": {
    "doubles": [
      0.2633706114720553,
      0.20312849571928382,
      0.6954051137436181,
      0.4330220688134432,
      0.2951596693601459,
      0.8847096697427332,
      0.5990964958909899
    ],
    "bytes": [
      117,
      205,
      37,
      75,
      132,
      226,
      234,
      242,
      166,
      129,
      32,
      103
    ]
  },
  "branch": 2,
  "pythonEncode": "a=x%20y%21*%27%28%29~&b=%E4%B8%AD%E6%96%87&c=100%25",
  "xGorgon": "8404cdab4001b09e461910a452e764089c4ad1b6eb657473e01e",
  "helios": {
    "value": "dydDdcAyZWqaTXuuiqJSj39zJfn+V3Rd9VnVBnZ/08LNDa7y",
    "draws": {
      "doubles": [
        0.45805594115518034
      ]
    }
  },
  "hashF13": {
    "querySm3": "c8fa2584dd6e42ad08e3d61b037a5afdfeb3476a1ad2d6e8c4168d130605c120",
    "bodyMd5": "83f9a30b10a4a1f91f3ed10037ae5ef6",
    "ts": "00f15365",
    "value": "e40b03e44fca98b8182bba5124ca9406b5ca81cb"
  },
  "medusa": {
    "value": "A/FTZfcZDJ/XJo9e1tubFVc+Mn0slQAB1BWbCt6EAyWCOFs9tIChtQ+cEgZpyXRB5C+YjeEWfw+lqQeMTg0Xc1yRNCc1Sgs+Lr53MaVEAz2OeVHnQYUmfrlR5ri+AIU5ve1WVzLxh/2Vixhgl8yeoatCxG0xcMpoZfFsQ4Btjhi+/3lnPc4t4CB94pQL0kR0Q4drw0aqNiHhUfeadgPznneAa2sTYc/6PeCuAu2M+VL+cjZyL54Qf3pQvBn93Q2x0rh3yKr9FCst2BLk9ocQXvJvuQqA7FqbBWJqhT+5T6docaI7vEqO/XKKe/zOsgfj+a1Bq9S8TmFCSNv2+XuBeLY/2FWDTSeBJ62uyu21L4UYV+azXktptwOGJ14G9A4Dmf32DA+HLqQnv90CEWX+rKgctY7mvUzHN+G9UcU4vHz/5mSY3NyOxGXpWOT0rbIldtvMLugbPA6oiizRv+AQUG5+3IFxwMSeJs/iUMGRTHnpavOYneWdD/3mnwF4G9u690tp4boHYvyJNV6NB8wvYRk02MMBUmIA4ZnnyrTz9/Ih6q9WBhxHZxBr9qq29i8fOK1K8YfHkFR6zGBFZ/rhUqfxxI1FYMKGqk0s7WaazaC8dl8elHCgChxMptOtQ0v2AHQfjYeQOy16myoJkXkCZ4VKJ+5Z1g9QRbeAmLuH897h8AZpVj9TO6KHMh4/5vOqCvGe9g4iLJXZzl3p1yXACPXC7uCuL7VEMMacLLnEszD5lKUqUF1gCGNvLc1hlmWksU7XJHoIM4JRb3Ysk2dbVPccv6jG5exAHt3imMiKmCBtZp8vwdVa4K5BYQbFbHqoFr14r8lMRBuXz1LzaSWxQqRHYF/mVbHfUjVSqavdOKYojA0+h4+0fXeC+xCUTMKUWsZ/3golYs04FpOuqxY8s+89nUG6Dd/FjIXTZotkHKgEeJTeQamzFc/a8uBCHKN8Jk9yb97I7zIB43csMgWlr6urwEZJVGjuzTAy/R/q//0f679cSw==",
    "draws": {
      "doubles": [
        0.45805594115518034,
        0.8015192993916571,
        0.14788787090219557,
        0.29438144993036985,
        0.5190133217256516
      ]
    },
    "deviceId": "1000000000000007"
  },
  "aes": {
    "key": "f1593376766ea98d34f31b057a9d5be4",
    "iv": "1fe109a4125283f418de9e051a969e12",
    "data": "030a11181f262d343b424950575e656c737a81888f969da4abb2b9c0c7ced5dce3eaf1f8ff060d141b222930373e454c535a61686f767d848b9299a0a7aeb5bcc3cad1d8dfe6edf4fb020910171e252c333a41484f565d646b727980878e959ca3aab1b8bfc6cdd4dbe2e9f0f7fe050c131a21282f363d444b525960676e757c838a91989fa6adb4bbc2c9d0d7dee5ecf3fa01080f161d242b323940474e555c636a71787f868d949ba2a9b0b7bec5ccd3dae1e8eff6fd040b121920272e353c434a51585f666d747b828990979ea5acb3bac1c8cfd6dde4ebf2f900070e151c232a31383f464d545b626970777e858c939aa1a8afb6bdc4cbd2d9e0e7eef5fc",
    "value": "a6234a11081f242db41b424d40575c64ec537a859887969da48bf2bdd0c7ced5dce3aaf1f8ff040c141b6229203f3c444c735a65686f767d848b9299b0afacb53ce38ad5c8d7e6ecf4db4209101f1c25ac337a45584f545ce44b727d90878c949ca3eab5b8bfc6cc54dbe2edf0fffc058c135a21382f363d444b5259606f6e74fc83ca91989fa6ad349bc2cdc0dfdce5ecd3ba05180f161c242b323d50474e555c436a75787f868c94bbe2adb0b7bec4ccf39ae5f8eff6fc040b121d202f2c353c430a51485f646df45b828980979ea42c93fac1d8cfd4dd64ebf2f9100f0c141c232a313837464cd45b226970777c850cb39aa5b8afb4bdc4cbd2d9e0e7eef5fc"
  },
  "xmxor": {
    "data": "05101b26313c47525d68737e89949faab5c0cbd6e1ecf7020d18232e39444f5a65707b86919ca7b2bdc8d3dee9f4ff0a15202b36414c57626d78838e99a4afba",
    "key": "010e1b2835424f5c697683909daab7c4d1deebf805121f2c394653606d7a8794",
    "value": "a885c855eb111afaf2d3625e99fceb2871e1b8462b6ea00c17a2b89545b2b5bc3327a404f8a9bc856fb0381fd9506d70bdb7a27ce4bab0b0920208a82bb7ab46"
  },
  "derive": {
    "spade": "EgkTTloHEUtfBhBWaS8SU2wvK2dhLS1gYi4yf0gFNHhLBPD3/gUMExoAAAAA",
    "key": "0123456789abcdef0123456789abcdef"
  },
  "decrypt": {
    "cipher": "qH8BACj2fUYa1I6qMk7iSs6bCbjyV+0Q+bFGnaLoUikKmwKXmT//ju6UwjbDf5k60iEqiQ==",
    "seed": "0123456789abcdef0123456789abcdef",
    "plaintext": "https://v5.qznovelvod.com/abc/def.mp4?x=1&y=2"
  }
}
''';
