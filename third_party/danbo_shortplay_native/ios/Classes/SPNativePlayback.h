#import <Flutter/Flutter.h>
@interface SPNativePlayback : NSObject <FlutterStreamHandler>
- (instancetype)initWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar;
- (void)detach;
@end
