#import "DanboShortplayNativePlugin.h"
#import "SPNativePlayback.h"
#import "SPNativeDownload.h"
#import "SPNativePrewarm.h"
#include <dlfcn.h>
#include <unistd.h>
#include "crypto_stream.h"

// 精确强引用所需 C 符号；不使用全局 -all_load，也不依赖动态导出。
static bool hasLinkedSymbol(const void *symbol) {
    Dl_info info{};
    return dladdr(symbol, &info) != 0;
}

@interface DanboShortplayNativePlugin ()
@property(nonatomic, strong) SPNativePlayback *playback;
@property(nonatomic, strong) SPNativeDownload *download;
@property(nonatomic, strong) SPNativePrewarm *prewarm;
@end
@implementation DanboShortplayNativePlugin
+ (void)registerWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    FlutterMethodChannel *channel = [[FlutterMethodChannel alloc]
        initWithName:@"danbo/shortplay_native" binaryMessenger:registrar.messenger
        codec:FlutterStandardMethodCodec.sharedInstance
        taskQueue:[registrar.messenger makeBackgroundTaskQueue]];
    DanboShortplayNativePlugin *plugin = [self new];
    plugin.playback = [[SPNativePlayback alloc] initWithRegistrar:registrar];
    plugin.download = [[SPNativeDownload alloc] initWithRegistrar:registrar];
    plugin.prewarm = [[SPNativePrewarm alloc] initWithRegistrar:registrar];
    [registrar addMethodCallDelegate:plugin channel:channel];
    [registrar publish:plugin];
    // 注册阶段不调用签名、解密或 HTTP 初始化。
}
- (void)detachFromEngineForRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
    [self.playback detach];
    [self.download detach];
    [self.prewarm detach];
}

- (NSDictionary *)probe {
    const void *symbols[] = {
        (const void *)&sp_crypto_set_http, (const void *)&sp_crypto_set_http_stream,
        (const void *)&sp_stream_open, (const void *)&sp_stream_read,
        (const void *)&sp_stream_seek, (const void *)&sp_stream_size,
        (const void *)&sp_stream_close
    };
    bool crypto = true;
    for (const auto symbol : symbols) crypto = hasLinkedSymbol(symbol) && crypto;
    NSString *reason = crypto ? @"" : @"crypto_unavailable";
    return @{@"platform": @"ios", @"abi": @"arm64", @"pageSize": @(getpagesize()),
        @"cryptoAvailable": @(crypto), @"reason": reason};
}

- (void)handleMethodCall:(FlutterMethodCall *)call result:(FlutterResult)result {
    if ([call.method isEqualToString:@"probe"]) {
        result([self probe]);
        return;
    }
    result(FlutterMethodNotImplemented);
}
@end
