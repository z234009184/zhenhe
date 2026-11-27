// SPDX-License-Identifier: GPL-3.0-only
// 独立向量：N3urda/hongguoTV 7444bb01 PlayerSignTest.kt，由上游 playback-signature.test.cjs 固定。
// POST 向量另由 jackotom/hongguo-drama b364419c 生成，使用合成身份。
const hongguoPlaybackSignatureGolden = r'''
{
  "rows": [
    {
      "query": "aid=1967&device_id=dev_aaaaaaaa&iid=111",
      "ts": 1700000000,
      "randField": 659662259,
      "want": "8oHyrVYEy1xDCDlx64ko40qC6JC9VYY/ZkjJzEl50iSFDw8Yfph1hupLxfKrA9GswSEz0Yi4goA7OQ4u+H8ECdOaQDL4GduQ3LULSq9Q4iSEGbS3L6G24GXChtnmPr6n46M2PLlKpXvF7uE0lhH4yD+X69FpdM41gQwx5Y5U3NdwXFaxlqYFszyp7dlUE6BEBWqwDsiAH8Jk9TGKr/jfHt4fVmMc9zRyNRdGeV0x6aP//x7aV+8Po8a/9KK3UNG5KEpmIgzRT6NUttkBP9gRNUh3"
    },
    {
      "query": "aid=1967&device_id=dev_bbbbbbbbbbbbbbbb&iid=222",
      "ts": 1700000001,
      "randField": 1315257197,
      "want": "8oGWgilKQHD4eCdd0VB0vBSbTAkv/3xWE2YWJkxic35CgXkxrUlMTz05HJAak5b5Xx9yxohnoAAcEX//MI9t7XBBtnPwOTaJzkJgBLaYOOotfI7YuqhsEbE5BB363bhKz/Qw/+MI5gH6pgdAXfsRj68u7Qwu3gqCY1NYstqNZFFVrph7dWtXDBYM1aoVEyfkYD2haoaOr9D/gl1zdzAAzbW7we6lr9/zFApbuNsbr2dagdUrQc51QNN0HBOtIkpVBVunDwXM8qR271Ei+Pa4EgKy"
    },
    {
      "query": "aid=1967&device_id=X&iid=333",
      "ts": 1234567890,
      "randField": 554000487,
      "want": "8oEOCRTb0LQf+M+MsliYu4M9kBzAlzXvFgL/Ub198hyoBGxYfNXLAENmH+K/10JQ+Rbhm2zRxNtNv5wVd885xcb6C6F10zp/9jVeGHGz8plz8W3UXHHNrFKjJptjQElGDbyaVLSKt56+HfwO7ENYMfjVv/5PNi1upVciiHqyOPDDAtwi/fZkwBoU1kC7RolMOuedn4lCg/s0CjnNvxFT0QpF/K0yoW3Zpu30tkadIET7WbZ3+7KT3c1yAA6RKWI4mmw="
    },
    {
      "query": "aid=1967&device_id=test_device_id&iid=456&version_name=6.5.1.32",
      "ts": 1700000000,
      "randField": 420072733,
      "want": "8oHu8LnZm0OtJJIaSr1427D+yeH70h5aZTVjoSW7MfFi/hk1LhjTqsEEWYpwcHfK4/2SXuJxTtopRcPeHzVpeFpUD4B4yxEG7REejpCZ1OqeAaLsw/lMebwUjUHrUjnAZCKq0QyimnwdiTiYIsH3GfiK/xlPcFcARqwX7RkI1qnnWUgiJVDEacSm8yhBat6MvDVOa7+U2MgcLu7Q26pFzX8VX5F+ryP76ETs1nRGLmlhHkwyiKb6CETstvGQnJgocgZBNNvlHD2/P+4LWjFMvhNK"
    }
  ],
  "post": {
    "query": "aid=8662&device_id=123456&iid=654321&version_name=7.4.3.32",
    "body": "H4sIAAAAAAAAE6tWys2sSE2JL8tMSc2Pz0yJz00sULKqVjI0MDBRsopWMjc3MLA0MTMxMjSwMDc3NTS0NFaKra0FAKfYIb83AAAA",
    "ts": 1800000000,
    "randField": -1,
    "want": {
      "x-ss-req-ticket": "1800000000000",
      "x-khronos": "1800000000",
      "x-ladon": "AQIDBPhgjvKhYEWp2lodHDSBnITF8APHUjBLe2ja98bNrRn+",
      "x-argus": "8oGzD48Lx0I+DCXDwk+l2r54SBRLSexXn2DlWQdGZE1UFZXj1GWup1ztpbF3eGeKcJCn6qo7zu+cPGTkTlhI0vXQ9BJiBj9dGcOZWoYo/MUADVOn6nIoZDUvrAxpZRGi2cF679OdTJmKVrdFaF08Xq+L6g7LMParHqsif2iqdgYIUapnHakfErii6Ip4mZZjsssyJEkWtSU6HVjH0ZZSjmV0v1Mh/xJre99Ex9B4QCRnMntUQyb9i3J+6KvUZipJDXd02ZGCCzwjqPF8iqcOPKcl",
      "x-ss-stub": "50167f8367cc9ac219436e6452899436"
    }
  }
}
''';
