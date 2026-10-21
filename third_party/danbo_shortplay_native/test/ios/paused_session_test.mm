#import "../../ios/Classes/SPNativePlayback.h"
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include "crypto_stream.h"
#include <cassert>
#include <cstdio>
#include <iostream>
#ifdef SP_LOCAL_HOME
NSString *SPTestHomeDirectory(void) { return [NSString stringWithUTF8String:getenv("DANBO_TEST_HOME")]; }
#endif
@implementation TestDisplayLink
+ (instancetype)displayLinkWithTarget:(id)target selector:(SEL)selector { TestDisplayLink *link=[self new];link.target=target;return link; }
- (CFTimeInterval)timestamp { return CACurrentMediaTime(); }
- (void)addToRunLoop:(NSRunLoop *)loop forMode:(NSRunLoopMode)mode {}
- (void)invalidate { self.target=nil; }
@end
@implementation FlutterError
+ (instancetype)errorWithCode:(NSString *)code message:(NSString *)message details:(id)details { FlutterError *e=[self new];e.code=code;return e; }
@end
@implementation FlutterMethodCall
@end
@implementation FlutterMethodChannel
+ (instancetype)methodChannelWithName:(NSString *)name binaryMessenger:(NSObject *)messenger { return [self new]; }
- (void)setMethodCallHandler:(void (^)(FlutterMethodCall *, FlutterResult))handler {}
@end
@implementation FlutterEventChannel
+ (instancetype)eventChannelWithName:(NSString *)name binaryMessenger:(NSObject *)messenger { return [self new]; }
- (void)setStreamHandler:(NSObject<FlutterStreamHandler> *)handler {}
@end
@interface Registry : NSObject <FlutterTextureRegistry>
@property(nonatomic, strong) NSMutableDictionary *textures;
@property(nonatomic) int64_t nextId;
@end
@implementation Registry
- (instancetype)init { if ((self=[super init])) _textures=[NSMutableDictionary new];return self; }
- (int64_t)registerTexture:(NSObject<FlutterTexture> *)texture { int64_t key=++self.nextId;self.textures[@(key)]=texture;return key; }
- (void)unregisterTexture:(int64_t)texture { [self.textures removeObjectForKey:@(texture)]; }
- (void)textureFrameAvailable:(int64_t)texture { assert(self.textures[@(texture)]); }
@end
@interface Registrar : NSObject <FlutterPluginRegistrar>
@property(nonatomic, strong) Registry *registry;
@end
@implementation Registrar
- (NSObject *)messenger { return self; }
- (NSObject<FlutterTextureRegistry> *)textures { return self.registry; }
@end
@interface SPNativePlayback (TestBoundary)
- (void)handle:(FlutterMethodCall *)call result:(FlutterResult)result;
@end
struct ClearStream { FILE *file; int64_t size; };
extern "C" {
void sp_crypto_set_http(sp_http_range_fn, void *) {}
void sp_crypto_set_http_stream(sp_http_stream_open_fn, sp_http_stream_read_fn, sp_http_stream_close_fn) {}
static int cryptoOpens=0;
void *sp_stream_open(const char *,const char *) { cryptoOpens++; FILE *file=fopen("/tmp/danbo-step6-pause-fixture.mp4","rb");assert(file);fseek(file,0,SEEK_END);auto *s=new ClearStream{file,ftell(file)};rewind(file);return s; }
int64_t sp_stream_read(void *p,char *out,uint64_t size) { assert(!NSThread.isMainThread);return fread(out,1,size,((ClearStream *)p)->file); }
int64_t sp_stream_seek(void *p,int64_t offset) { assert(!NSThread.isMainThread);return fseek(((ClearStream *)p)->file,offset,SEEK_SET)==0 ? offset : -1; }
int64_t sp_stream_size(void *p) { return ((ClearStream *)p)->size; }
void sp_stream_close(void *p) { assert(!NSThread.isMainThread);fclose(((ClearStream *)p)->file);delete (ClearStream *)p; }
}
static BOOL until(BOOL (^check)(void)) {
 NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:8];
 while (!check() && deadline.timeIntervalSinceNow>0) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
 return check();
}
static void call(SPNativePlayback *bridge, NSString *method, NSDictionary *args, FlutterResult result) {
 FlutterMethodCall *c=[FlutterMethodCall new];c.method=method;c.arguments=args;[bridge handle:c result:result];
}
int main(int argc, char **argv) { @autoreleasepool {
 Registrar *registrar=[Registrar new];registrar.registry=[Registry new];
 SPNativePlayback *bridge=[[SPNativePlayback alloc] initWithRegistrar:registrar];
 __block BOOL frame=NO,played=NO,created=NO,ended=NO;
 [bridge onListenWithArguments:nil eventSink:^(id event) {
   if ([event[@"type"] isEqual:@"completed"]) ended=YES;
   if ([event[@"type"] isEqual:@"firstFrame"]) frame=YES;
   if ([event[@"type"] isEqual:@"playing"] && [event[@"value"] boolValue]) played=YES;
 }];
 if (argc > 1) call(bridge,@"createLocal",@{@"requestId":@"local-fixture",@"generation":@1,@"path":[NSString stringWithUTF8String:argv[1]]},^(id result){ assert([result isKindOfClass:NSDictionary.class]);created=YES; });
 else call(bridge,@"create",@{@"requestId":@"paused-fixture",@"generation":@1,@"url":@"https://fixture.invalid/video",@"keyHex":@"0123456789abcdef0123456789abcdef"},^(id result){ assert([result isKindOfClass:NSDictionary.class]);created=YES; });
 assert(until(^BOOL {return created;}));
 NSObject *session=[[bridge valueForKey:@"sessions"] objectForKey:@1];
 AVPlayer *player=[session valueForKey:@"player"];
 assert(until(^BOOL {return player.status!=AVPlayerStatusUnknown;}));
 assert(player.status==AVPlayerStatusReadyToPlay);
 // Mac命令行无系统刷新表面；直接驱动生产tick，真实解码和像素输出保持不变。
 NSObject *link=[session valueForKey:@"displayLink"];
 assert(until(^BOOL { [session performSelector:NSSelectorFromString(@"tick:") withObject:link]; return frame; }));
 CVPixelBufferRef pixel=[(NSObject<FlutterTexture> *)session copyPixelBuffer]; assert(pixel);CVPixelBufferRelease(pixel);
 assert(player.rate==0 && !played);
 // 当前与预备共存，第三个会话必须拒绝，静音不得改变播放状态。
 __block BOOL second=NO;
 NSDictionary *nextArgs=argc>1 ? @{@"requestId":@"next",@"generation":@1,@"path":[NSString stringWithUTF8String:argv[1]]} : @{@"requestId":@"next",@"generation":@1,@"url":@"https://fixture.invalid/next",@"keyHex":@"0123456789abcdef0123456789abcdef"};
 call(bridge,argc>1?@"createLocal":@"create",nextArgs,^(id result){assert([result isKindOfClass:NSDictionary.class]);second=YES;});
 assert(until(^BOOL{return second;}));
 NSObject *nextSession=[[bridge valueForKey:@"sessions"] objectForKey:@2];
 AVPlayer *nextPlayer=[nextSession valueForKey:@"player"];
 call(bridge,@"setMuted",@{@"playerId":@2,@"muted":@YES},^(id result){assert(!result);});
 assert(nextPlayer.muted && nextPlayer.rate==0 && player.rate==0);
 NSMutableDictionary *third=nextArgs.mutableCopy;third[@"requestId"]=@"third";
 __block BOOL rejected=NO;
 call(bridge,argc>1?@"createLocal":@"create",third,^(id result){rejected=[result isKindOfClass:FlutterError.class];});assert(rejected);
 __block BOOL nextStopped=NO;
 call(bridge,@"dispose",@{@"playerId":@2},^(id result){assert(!result);nextStopped=YES;});
 assert(until(^BOOL{return nextStopped;}));

 if (argc > 1) {
   __block BOOL sought=NO;
   call(bridge,@"seek",@{@"playerId":@1,@"positionMs":@1200},^(id result){assert(!result);sought=YES;});
   assert(until(^BOOL {return sought;}));
   assert(CMTimeGetSeconds(player.currentTime)>1.1 && player.rate==0);
 }
 // 改倍速不应启动暂停中的视频，恢复播放须使用保存的倍速。
 call(bridge,@"setSpeed",@{@"playerId":@1,@"speed":@1.5},^(id result){assert(!result);});
 assert(player.rate==0);
 call(bridge,@"play",@{@"playerId":@1},^(id result){assert(!result);});
 assert(until(^BOOL {return player.rate==1.5;}));
 // 模拟本次真机现场：媒体已就绪且有数据，rate 意外为0，暂停时没有后续进度回调。
 // 不能由测试手工调用 sendProgress，否则会掩盖生产恢复逻辑缺少触发入口的问题。
 assert(until(^BOOL {return player.currentItem.playbackLikelyToKeepUp;}));
 [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
 id progressObserver=[session valueForKey:@"progressObserver"];
 [player removeTimeObserver:progressObserver];
 [session setValue:nil forKey:@"progressObserver"];
 player.rate=0;
 assert(until(^BOOL {return player.rate==1.5;}));
 call(bridge,@"pause",@{@"playerId":@1},^(id result){assert(!result);});
 [session performSelector:NSSelectorFromString(@"sendProgress")];
 assert(player.rate==0);
 call(bridge,@"setSpeed",@{@"playerId":@1,@"speed":@2.0},^(id result){assert(!result);});
 assert(player.rate==0);
 __block BOOL invalid=NO;
 call(bridge,@"setSpeed",@{@"playerId":@1,@"speed":@0},^(id result){invalid=[result isKindOfClass:FlutterError.class];});
 assert(invalid);
 // 自然结束后，即使收到更多进度/缓冲回调也不能重新播放。
 __block BOOL endSeek=NO;
 int64_t nearEnd=(int64_t)(CMTimeGetSeconds(player.currentItem.duration)*1000)-150;
 call(bridge,@"seek",@{@"playerId":@1,@"positionMs":@(nearEnd)},^(id result){assert(!result);endSeek=YES;});
 assert(until(^BOOL{return endSeek;}));
 call(bridge,@"play",@{@"playerId":@1},^(id result){assert(!result);});
 assert(until(^BOOL{return ended;}));
 [session performSelector:NSSelectorFromString(@"sendProgress")];
 assert(player.rate==0);


 __block BOOL stopped=NO; call(bridge,@"dispose",@{@"playerId":@1},^(id result){assert(!result);stopped=YES;});
 assert(until(^BOOL {return stopped;}));
 call(bridge,@"debugResourceStats",@{},^(id stats){for(NSNumber *n in [stats allValues])assert(n.intValue==0);});
 assert(registrar.registry.textures.count==0); if (argc > 1) assert(cryptoOpens==0); [bridge detach];
 std::cout << "生产iOS会话暂停首帧、无自动播放及资源计数回归通过\n";
} }
