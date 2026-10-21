/// 音乐榜单离线兜底数据
/// 当 API (https://node.api.xfabe.com/api/wangyi/musicChart) 请求失败时使用
const kChartFallbackData = {
  'hot': {
    "code": 200,
    "msg": "读取成功",
    "data": {
      "listName": "热歌榜",
      "listImg":
          "https://p1.music.126.net/ZyUjc7K_GDpD8MO1-GQkmA==/109951166952706664.jpg",
      "songs": [
        {
          "id": 2664988775,
          "name": "离别开出花 (花开且弥坚版)",
          "artistsname": "就是南方凯",
          "album": "离别开出花",
          "picurl":
              "https://p2.music.126.net/o07rM6N5XzY0jG-f9fPz5g==/109951170321743621.jpg",
          "url": "https://music.163.com/song/media/outer/url?id=2664988775",
          "duration": 182000,
          "pay": "免费音乐",
        },
        {
          "id": 2611752317,
          "name": "罗生门（Follow）",
          "artistsname": "梨冻紧,Wiz_H张子豪",
          "album": "罗生门（Follow）",
          "picurl":
              "https://p1.music.126.net/Sl1kFwJtVwG-Cg6jZ7gZ6g==/109951168758837136.jpg",
          "url": "https://music.163.com/song/media/outer/url?id=2611752317",
          "duration": 203874,
          "pay": "免费音乐",
        },
        {
          "id": 1334237181,
          "name": "像我这样的人",
          "artistsname": "毛不易",
          "album": "巨星不易 Studio No.1",
          "picurl":
              "https://p1.music.126.net/5_C3sFzLz6Z6Z6Z6Z6Z6Z6==/109951163079973278.jpg",
          "url": "https://music.163.com/song/media/outer/url?id=1334237181",
          "duration": 218000,
          "pay": "免费音乐",
        },
      ],
    },
  },
  'new': {
    "code": 200,
    "msg": "读取成功",
    "data": {
      "listName": "新歌榜",
      "listImg":
          "https://p1.music.126.net/0iO4t8Q8q3q3q3q3q3q3q3==/109951166952706664.jpg",
      "songs": [],
    },
  },
  'soaring': {
    "code": 200,
    "msg": "读取成功",
    "data": {
      "listName": "飙升榜",
      "listImg":
          "https://p1.music.126.net/0iO4t8Q8q3q3q3q3q3q3q3==/109951166952706664.jpg",
      "songs": [],
    },
  },
  'original': {
    "code": 200,
    "msg": "读取成功",
    "data": {
      "listName": "原创榜",
      "listImg":
          "https://p1.music.126.net/0iO4t8Q8q3q3q3q3q3q3q3==/109951166952706664.jpg",
      "songs": [],
    },
  },
};
