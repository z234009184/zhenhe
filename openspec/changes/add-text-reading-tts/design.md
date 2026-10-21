# Design

## Context

ReadingReaderView 提供视觉位置和当前正文；ReadingTtsService 持有跨页面状态，ReadingStore 按账号隔离，MediaPlaybackCoordinator 负责媒体互斥。已有独立有声书使用 just_audio，文字朗读使用 flutter_tts。

## Goals / Non-Goals

Goals：默认在线云泽、下一段及下一章预合成、系统模式手动切换、兼容已有听书进度和声音偏好。
Non-Goals：音频导出、自动降级换声、整书下载、服务端部署、Supabase 或书源规则变更。

## Decisions

- 默认 HTTPS 接口 `https://tts.wangwangit.com/v1/audio/speech`，通过构建配置 `READING_TTS_ENDPOINT` 替换。独立 Dio 不安装全局鉴权、Cookie、正文日志或缓存拦截器；JSON 参数为 input、voice、speed、pitch、style，固定云泽、0 音调、general 风格。请求使用站点 Origin、Referer 和兼容浏览器标识；验证音频 Content-Type 及 MP3 文件头。
- 连接和发送超时 15 秒、接收超时 30 秒；连接异常、超时、429、5xx 最多重试一次，间隔 600ms，可取消；403 和无效音频直接报错。向 UI 返回中文分类错误，不输出响应正文。
- ReadingTtsEngine 保留既有接口，增加可选 PreparedReadingTtsEngine 能力（账号会话、准备、释放、销毁）。系统模式继续 flutter_tts，在线模式懒初始化 just_audio；Windows/Linux 使用已有 just_audio_media_kit。中断由媒体协调器统一处理。
- 继续按 180 UTF-16 长度及字素、标点边界切片。当前片段准备好即播放，同时预合成下一片段；章末预取下一章及首片段。前瞻只返回数据或错误，不更新章节、UI 或进度；失败等轮到目标片段才呈现。最多一个合成请求在途，同一片段合并请求。
- 临时目录为 reading_tts/账号散列/session 随机目录，只保留当前与下一段音频。片段播放后删除；暂停、停止、跳段、切章或模式切换先取消任务、停止播放器、等待在途写入，再删除会话目录。服务 generation 与引擎 CancelToken 阻止迟到结果播放。暂停后从当前片段开头恢复。
- speechSettings 新增 mode（online/system，旧数据默认 online）及 onlineRate（默认 1，范围 0.5–2）。保留旧 rate（0.25–0.9）和 voice，不改独立 speechPositions 格式；仅前台同书开启跟随时同步可见页的视觉位置。面板开始前加载并按账号保存设置，避免开始时覆盖用户选择。
- 面板展示正文发送说明、模式选择、正在合成及重试入口；不改变阅读正文排版。Linux 禁用系统模式。AudioHandler 同步缓冲状态，保留后台控制、媒体互斥和定时关闭。

## Risks / Trade-offs

公开站点和微软上游可用性不受客户端控制。一次 HTTP 成功不代表长期稳定或设备听感通过；失败保留位置，用户可手动选择系统朗读。短片段可能产生自然停顿，不承诺无缝音频。退出账号取消所有旧任务，第三方请求不得携带登录身份。

## Migration Plan

新增偏好字段兼容旧 JSON；系统语速与声音原样保留。回滚可切换系统模式，书架、视觉进度和听书位置不受影响。

## Validation

接口、预加载、取消、进度、临时文件及兼容性由注入测试验证；执行面板、媒体协调器及阅读回归测试，Android/iOS/macOS 构建串行验证 Apple 工程。Windows/Linux 对应环境及真机连续两章、锁屏、耳机断开、媒体抢占、快速切章单独验收。

## 文字与语音跟随

- 可选 ReadingTtsProgressEngine 按片段报告 UTF-16 位置。在线模式监听正在播放音频的 positionStream，按 position/duration 在预先计算的字素边界上估算；接口无逐字时间戳，不承诺逐字精确。系统模式使用 flutter_tts 的 setProgressHandler，无进度回调的平台至少按片段起点跟随。
- 服务新增只读消费的 spokenPosition 响应式状态，只有当前有效播放片段可以更新；预加载、过期回调、暂停均不推进。持久化 position 仍记录片段起点，保留从片段开头续听语义。
- 阅读视图持有并释放 GetX Worker，合并到帧后更新。只在前台、当前路由、同账号同书、正在播放且非缓冲时跟随。分页通过 ReadingPagination.pageFor 定位，同页不更新；滚动模式仅在朗读位置超出安全可视范围时移动。自动翻页取消旧手势动画，复用已有字符锚点和版式。
- 章节跟随通过阅读 Controller 的可取消 open 请求及 shouldApply 守卫实现。暂停、手动导航、后台、销毁后取消自动章节请求，迟到结果不能覆盖章节或进度；手动请求不受取消自动跟随影响。排版完成、返回前台或关闭控制弹层后对齐最新朗读位置。
- 默认自动跟随。手动翻页、滚动、目录或书签导航暂停跟随；工具栏“回到朗读”可重新对齐。开始新的朗读主动恢复跟随。后台或关闭阅读器时，听书仍继续且不写视觉位置。
