#include <cmath>
#import "SPNativePlayback.h"
#import "SPResourceLoader.h"
#import "SPPlaybackResources.h"
#import <QuartzCore/QuartzCore.h>
#include <mutex>
#include <cmath>

static FlutterError *SPError(NSString *code) {
  return [FlutterError errorWithCode:code message:@"原生播放操作失败" details:nil];
}
static int64_t milliseconds(CMTime time) {
  double value = CMTimeGetSeconds(time);
  return std::isfinite(value) && value > 0 ? (int64_t)(value * 1000) : 0;
}
@class SPPlayerSession;
@interface SPNativePlayback ()
@property(nonatomic, strong) NSObject<FlutterTextureRegistry> *registry;
@property(nonatomic, strong) FlutterMethodChannel *methods;
@property(nonatomic, strong) FlutterEventChannel *events;
@property(nonatomic, copy) FlutterEventSink sink;
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, SPPlayerSession *> *sessions;
@property(nonatomic, strong) NSMutableArray<NSString *> *cancelled;
@property(nonatomic) int64_t nextId;
@property(nonatomic) BOOL detached;
- (void)emit:(SPPlayerSession *)session type:(NSString *)type value:(id)value;
- (void)dispose:(SPPlayerSession *)session result:(FlutterResult)result;
@end

@interface SPPlayerSession : NSObject <FlutterTexture> {
  std::mutex _pixelMutex;
  CVPixelBufferRef _pixel;
}
@property(nonatomic, weak) SPNativePlayback *owner;
@property(nonatomic) int64_t playerId, generation;
@property(nonatomic, copy) NSString *requestId;
@property(nonatomic, copy) FlutterResult createResult;
@property(nonatomic, strong) NSMutableArray *waiters;
@property(nonatomic, strong) AVPlayer *player;
@property(nonatomic, strong) AVPlayerItem *item;
@property(nonatomic, strong) AVURLAsset *asset;
@property(nonatomic, strong) AVPlayerItemVideoOutput *output;
@property(nonatomic, strong) SPResourceLoader *source;
@property(nonatomic, strong) SPTextureLease *texture;
@property(nonatomic, strong) SPObserverBag *observations;
@property(nonatomic, strong) CADisplayLink *displayLink;
@property(nonatomic, strong) id progressObserver, endObserver;
@property(nonatomic, strong) NSTimer *cleanupTimer;
@property(nonatomic) NSUInteger cleanupAttempt;
@property(nonatomic) BOOL closing, cleaning, preparedForCleanup, firstFrame, wantsToPlay, seeking;
@property(nonatomic) size_t width, height;
@property(nonatomic) float speed;
- (void)setupURL:(NSString *)url key:(NSString *)key;
- (void)prepareCleanup;
- (void)releasePixel;
- (void)sendProgress;
@end

@implementation SPPlayerSession
- (instancetype)init { if ((self = [super init])) { _speed = 1; _waiters = [NSMutableArray new]; _observations = [SPObserverBag new]; } return self; }
- (void)emit:(NSString *)type value:(id)value { [self.owner emit:self type:type value:value]; }
- (void)setupURL:(NSString *)url key:(NSString *)key {
  int64_t textureId = [self.owner.registry registerTexture:self];
  if (textureId < 0) @throw [NSException exceptionWithName:@"texture_failed" reason:nil userInfo:nil];
  NSObject<FlutterTextureRegistry> *registry = self.owner.registry;
  self.texture = [[SPTextureLease alloc] initWithId:textureId unregister:^(int64_t id) { [registry unregisterTexture:id]; }];
  if (key) {
    self.source = [[SPResourceLoader alloc] initWithURL:url key:key];
    self.asset = [AVURLAsset URLAssetWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"spcrypto://session/%lld.mp4", self.playerId]] options:nil];
    [self.asset.resourceLoader setDelegate:self.source queue:self.source.queue];
  } else {
    self.asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:url] options:nil];
  }
  self.item = [AVPlayerItem playerItemWithAsset:self.asset];
  self.item.audioTimePitchAlgorithm = AVAudioTimePitchAlgorithmTimeDomain;
  self.output = [[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:@{(id)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA)}];
  [self.item addOutput:self.output]; self.player = [AVPlayer playerWithPlayerItem:self.item];
  // 自定义 ResourceLoader 自行供给媒体数据，不采用系统网络流的自动等待策略。
  self.player.automaticallyWaitsToMinimizeStalling = NO;
  self.player.allowsExternalPlayback = NO;
  __weak SPPlayerSession *weakSelf = self;
  for (NSString *key in @[@"status", @"duration", @"playbackBufferEmpty", @"playbackLikelyToKeepUp", @"loadedTimeRanges"]) {
    [self.observations observe:self.item key:key action:^{
      dispatch_async(dispatch_get_main_queue(), ^{
        SPPlayerSession *s = weakSelf; if (!s || s.closing) return;
        if (s.item.status == AVPlayerItemStatusFailed) {
          NSError *error = s.item.error;
          NSError *cause = error.userInfo[NSUnderlyingErrorKey];
          NSMutableDictionary *value = [NSMutableDictionary new];
          if (error) value[@"code"] = @(error.code);
          if ([cause isKindOfClass:NSError.class]) value[@"causeCode"] = @(cause.code);
          // 只传数值代码，不传 NSError.userInfo 中的原始地址或其他参数。
          [s emit:@"error" value:value];
        }
        else [s emit:@"buffering" value:@(s.item.playbackBufferEmpty || s.item.status != AVPlayerItemStatusReadyToPlay)];
        [s sendProgress];
      });
    }];
  }
  [self.observations observe:self.player key:@"rate" action:^{
    dispatch_async(dispatch_get_main_queue(), ^{
      SPPlayerSession *s = weakSelf; if (!s || s.closing) return;
      // rate 意外归零后进度时钟也可能停止，不能等待下一次进度通知才恢复。
      // 复用已有意图、可读区间、定位和结束边界检查；用户暂停不会被重启。
      [s sendProgress];
      [s emit:@"playing" value:@(s.player.rate != 0)];
    });
  }];
  self.progressObserver = [self.player addPeriodicTimeObserverForInterval:CMTimeMake(1, 4) queue:dispatch_get_main_queue() usingBlock:^(CMTime time) {
    SPPlayerSession *s = weakSelf; if (!s || s.closing) return;
    [s sendProgress];
  }];
  self.endObserver = [NSNotificationCenter.defaultCenter addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:self.item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
    SPPlayerSession *s = weakSelf; if (s && !s.closing) { s.wantsToPlay = NO; [s emit:@"completed" value:@YES]; }
  }];
  self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
  self.displayLink.preferredFramesPerSecond = 30;
  [self.displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)tick:(CADisplayLink *)link {
  if (self.closing || !self.output) return;
  CMTime time = [self.output itemTimeForHostTime:link.timestamp];
  if (![self.output hasNewPixelBufferForItemTime:time]) return;
  CVPixelBufferRef frame = [self.output copyPixelBufferForItemTime:time itemTimeForDisplay:nullptr];
  if (!frame) return;
  size_t width = CVPixelBufferGetWidth(frame), height = CVPixelBufferGetHeight(frame);
  { std::lock_guard<std::mutex> lock(_pixelMutex); if (_pixel) CVPixelBufferRelease(_pixel); _pixel = frame; }
  [self.owner.registry textureFrameAvailable:self.texture.textureId];
  if (!self.firstFrame) { self.firstFrame = YES; [self sendProgress]; [self emit:@"firstFrame" value:@YES]; }
  if (width != self.width || height != self.height) {
    self.width = width; self.height = height;
    [self emit:@"videoSize" value:@{@"width":@(width), @"height":@(height), @"rotation":@0}];
  }
}
- (void)sendProgress {
  if (self.closing) return;
  CMTime buffered = kCMTimeZero;
  if (self.item.loadedTimeRanges.count) { CMTimeRange range = self.item.loadedTimeRanges.lastObject.CMTimeRangeValue; buffered = CMTimeRangeGetEnd(range); }
  // rate 降为零可能是数据暂时耗尽；仅在仍想播放且当前位置已有数据时恢复。
  // 用户暂停、后台、拖拽及自然结束不能被缓冲回调重新启动。
  double position = CMTimeGetSeconds(self.player.currentTime);
  double duration = CMTimeGetSeconds(self.item.duration);
  BOOL readable = self.item.playbackLikelyToKeepUp;
  for (NSValue *value in self.item.loadedTimeRanges) {
    CMTimeRange range = value.CMTimeRangeValue;
    if (CMTimeRangeContainsTime(range, self.player.currentTime) &&
        CMTimeGetSeconds(CMTimeRangeGetEnd(range)) - position > 0.1) readable = YES;
  }
  if (self.wantsToPlay && !self.seeking && self.player.rate == 0 &&
      self.item.status == AVPlayerItemStatusReadyToPlay && readable &&
      std::isfinite(position) && (!std::isfinite(duration) || position < duration - 0.01)) {
    self.player.rate = self.speed;
  }
  [self emit:@"progress" value:@{@"positionMs":@(milliseconds(self.player.currentTime)), @"durationMs":@(milliseconds(self.item.duration)), @"bufferedMs":@(milliseconds(buffered))}];
}
- (CVPixelBufferRef)copyPixelBuffer {
  std::lock_guard<std::mutex> lock(_pixelMutex); return _pixel ? CVPixelBufferRetain(_pixel) : nullptr;
}
- (void)releasePixel {
  std::lock_guard<std::mutex> lock(_pixelMutex); if (_pixel) CVPixelBufferRelease(_pixel); _pixel = nullptr;
}
- (void)prepareCleanup {
  if (self.preparedForCleanup) return;
  self.wantsToPlay = NO;
  [self.player pause]; [self.observations clear];
  if (self.progressObserver) { [self.player removeTimeObserver:self.progressObserver]; self.progressObserver = nil; }
  if (self.endObserver) { [NSNotificationCenter.defaultCenter removeObserver:self.endObserver]; self.endObserver = nil; }
  [self.displayLink invalidate]; self.displayLink = nil;
  if (self.output) [self.item removeOutput:self.output]; self.output = nil;
  [self.player replaceCurrentItemWithPlayerItem:nil]; self.player = nil;
  if (self.source) [self.asset.resourceLoader setDelegate:nil queue:self.source.queue];
  [self.asset cancelLoading];
  self.item = nil; self.asset = nil; self.preparedForCleanup = YES;
}
- (void)dealloc { [self releasePixel]; }
@end

@implementation SPNativePlayback
- (instancetype)initWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
  if ((self = [super init])) {
    _registry = registrar.textures; _sessions = [NSMutableDictionary new]; _cancelled = [NSMutableArray new];
    _methods = [FlutterMethodChannel methodChannelWithName:@"danbo/shortplay_playback" binaryMessenger:registrar.messenger];
    _events = [FlutterEventChannel eventChannelWithName:@"danbo/shortplay_playback/events" binaryMessenger:registrar.messenger];
    [_events setStreamHandler:self]; __weak SPNativePlayback *weakSelf = self;
    [_methods setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) { [weakSelf handle:call result:result]; }];
  }
  return self;
}
- (FlutterError *)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)events { self.sink = events; return nil; }
- (FlutterError *)onCancelWithArguments:(id)arguments { self.sink = nil; return nil; }
- (void)emit:(SPPlayerSession *)session type:(NSString *)type value:(id)value {
  if (self.detached || session.closing || !self.sink) return;
  self.sink(@{@"requestId":session.requestId, @"generation":@(session.generation), @"playerId":@(session.playerId), @"type":type, @"value":value ?: NSNull.null});
}
- (NSDictionary *)stats {
  NSUInteger players = 0, textures = 0, pending = 0, streams = 0, requests = 0, observers = 0, loads = 0;
  for (SPPlayerSession *s in self.sessions.allValues) {
    players += s.player != nil; textures += s.texture && s.texture.textureId >= 0; pending += s.createResult != nil;
    streams += s.source.streamCount; requests += s.source.requestCount; loads += s.source.loadingCount;
    observers += s.observations.count + (s.progressObserver != nil) + (s.endObserver != nil) + (s.displayLink != nil) + s.cleanupTimer.isValid;
  }
  return @{@"activePlayers":@(players), @"activeTextures":@(textures), @"pendingCreates":@(pending), @"openStreams":@(streams), @"activeRequests":@(requests), @"activeObservers":@(observers), @"activeLoadRequests":@(loads)};
}
- (void)rememberCancel:(NSString *)id {
  if (![self.cancelled containsObject:id]) [self.cancelled addObject:id];
  if (self.cancelled.count > 64) [self.cancelled removeObjectAtIndex:0];
}
- (void)handle:(FlutterMethodCall *)call result:(FlutterResult)result {
  @try {
    NSDictionary *args = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments : @{};
    if ([call.method isEqualToString:@"debugResourceStats"]) { result([self stats]); return; }
    if ([call.method isEqualToString:@"create"] || [call.method isEqualToString:@"createLocal"]) {
      NSMutableDictionary *creation = args.mutableCopy;
      creation[@"local"] = @([call.method isEqualToString:@"createLocal"]);
      [self create:creation result:result]; return;
    }
    if ([call.method isEqualToString:@"cancelCreate"]) {
      NSString *id = args[@"requestId"]; if (![id isKindOfClass:NSString.class]) { result(SPError(@"invalid_request")); return; }
      [self rememberCancel:id];
      SPPlayerSession *found; for (SPPlayerSession *s in self.sessions.allValues) if ([s.requestId isEqual:id]) { found = s; break; }
      if (found) [self dispose:found result:result]; else result(nil); return;
    }
    NSNumber *id = args[@"playerId"]; SPPlayerSession *session = [id isKindOfClass:NSNumber.class] ? self.sessions[id] : nil;
    if ([call.method isEqualToString:@"dispose"]) { if (session) [self dispose:session result:result]; else result(nil); return; }
    if (!session || session.closing || !session.player) { result(SPError(@"player_unavailable")); return; }
    if ([call.method isEqualToString:@"play"]) { session.wantsToPlay = YES; session.player.rate = session.speed; result(nil); }
    else if ([call.method isEqualToString:@"pause"]) { session.wantsToPlay = NO; [session.player pause]; result(nil); }
    else if ([call.method isEqualToString:@"setMuted"]) { session.player.muted = [args[@"muted"] boolValue]; result(nil); }
    else if ([call.method isEqualToString:@"setSpeed"]) {
      NSNumber *rate = args[@"speed"];
      if (![rate isKindOfClass:NSNumber.class] || !std::isfinite(rate.doubleValue) || rate.doubleValue < 0.5 || rate.doubleValue > 2) { result(SPError(@"invalid_speed")); return; }
      session.speed = rate.floatValue;
      if (session.player.rate != 0) session.player.rate = session.speed;
      result(nil);
    }
    else if ([call.method isEqualToString:@"seek"]) {
      NSNumber *position = args[@"positionMs"]; if (![position isKindOfClass:NSNumber.class]) { result(SPError(@"invalid_seek")); return; }
      session.seeking = YES;
      [session.player seekToTime:CMTimeMake(MAX(0, position.longLongValue), 1000) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished) {
        dispatch_async(dispatch_get_main_queue(), ^{ session.seeking = NO; [session sendProgress]; result(finished && !session.closing ? nil : SPError(@"seek_cancelled")); });
      }];
    } else result(FlutterMethodNotImplemented);
  } @catch (NSException *) { result(SPError(@"native_failure")); }
}
- (void)create:(NSDictionary *)args result:(FlutterResult)result {
  NSString *id = args[@"requestId"], *url = args[@"url"], *key = args[@"keyHex"]; NSNumber *generation = args[@"generation"];
  BOOL local = [args[@"local"] boolValue], valid = NO;
  if (local && [args[@"path"] isKindOfClass:NSString.class]) {
    url = [args[@"path"] stringByResolvingSymlinksInPath]; key = nil;
    NSString *home = [NSHomeDirectory() stringByResolvingSymlinksInPath];
    valid = [url hasPrefix:[home stringByAppendingString:@"/"]] && [url containsString:@"/shortplay_cache_v1/"] && [url.pathExtension isEqual:@"mp4"] && [NSFileManager.defaultManager isReadableFileAtPath:url];
  } else if (!local && [url isKindOfClass:NSString.class] && [key isKindOfClass:NSString.class]) {
    valid = [@[@"http", @"https"] containsObject:[NSURL URLWithString:url].scheme.lowercaseString] && key.length == 32 && [key rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"].invertedSet].location == NSNotFound;
  }
  if (self.detached || ![id isKindOfClass:NSString.class] || !id.length || ![generation isKindOfClass:NSNumber.class] || !valid) {
    result(SPError(@"invalid_create")); return;
  }
  BOOL duplicate = NO; for (SPPlayerSession *existing in self.sessions.allValues) if ([existing.requestId isEqualToString:id]) duplicate = YES;
  if (self.sessions.count >= 2 || duplicate || [self.cancelled containsObject:id]) { [self.cancelled removeObject:id]; result(SPError(@"create_cancelled_or_busy")); return; }
  SPPlayerSession *session = [SPPlayerSession new]; session.owner = self; session.playerId = ++self.nextId;
  session.requestId = id; session.generation = generation.longLongValue; session.createResult = result;
  self.sessions[@(session.playerId)] = session;
  dispatch_async(dispatch_get_main_queue(), ^{
    if (session.closing || self.detached) return;
    @try {
      [session setupURL:url key:key]; [self emit:session type:@"created" value:@(session.texture.textureId)];
      FlutterResult completion = session.createResult; session.createResult = nil;
      if (completion) completion(@{@"playerId":@(session.playerId), @"textureId":@(session.texture.textureId)});
    } @catch (NSException *) { [self dispose:session result:nil]; }
  });
}
- (void)finish:(SPPlayerSession *)session success:(BOOL)success {
  NSArray *waiters = session.waiters.copy; [session.waiters removeAllObjects];
  for (FlutterResult waiter in waiters) waiter(success ? nil : SPError(@"cleanup_failed"));
}
- (void)dispose:(SPPlayerSession *)session result:(FlutterResult)result {
  if (result) [session.waiters addObject:[result copy]]; if (session.cleaning) return;
  session.cleaning = YES; session.closing = YES; [self rememberCancel:session.requestId];
  NSUInteger attempt = ++session.cleanupAttempt;
  if (session.createResult) { session.createResult(SPError(@"create_failed_or_cancelled")); session.createResult = nil; }
  @try { [session prepareCleanup]; } @catch (NSException *) { session.cleaning = NO; [self finish:session success:NO]; return; }
  __weak SPNativePlayback *weakSelf = self; __weak SPPlayerSession *weakSession = session;
  // closeStream 会先等当前解密读取（最多30秒）返回，再等HTTP请求收尾（最多30秒）。
  // 清理总时限留出调度余量，避免较短的外层计时器提前报清理失败。
  session.cleanupTimer = [NSTimer scheduledTimerWithTimeInterval:75 repeats:NO block:^(NSTimer *timer) {
    SPNativePlayback *owner = weakSelf; SPPlayerSession *s = weakSession;
    if (s && owner.sessions[@(s.playerId)] == s && s.cleaning && s.cleanupAttempt == attempt) {
      s.cleaning = NO; s.cleanupTimer = nil; [owner finish:s success:NO];
    }
  }];
  void (^completed)(BOOL) = ^(BOOL done) {
    dispatch_async(dispatch_get_main_queue(), ^{
      if (self.sessions[@(session.playerId)] != session || (!done && session.cleanupAttempt != attempt)) return;
      BOOL success = done;
      @try {
        if (success) { [session.texture releaseTexture]; [session releasePixel]; session.source = nil; [self.sessions removeObjectForKey:@(session.playerId)]; }
      } @catch (NSException *) { success = NO; }
      [session.cleanupTimer invalidate]; session.cleanupTimer = nil;
      session.cleaning = NO; [self finish:session success:success];
    });
  };
  if (session.source) [session.source close:completed]; else completed(YES);
}
- (void)detach {
  self.detached = YES; [self.methods setMethodCallHandler:nil]; [self.events setStreamHandler:nil]; self.sink = nil;
  for (SPPlayerSession *session in self.sessions.allValues) [self dispose:session result:nil];
}
@end
