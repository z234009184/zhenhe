#import <Flutter/Flutter.h>
@interface SPNativePrewarm : NSObject<FlutterStreamHandler>
- (instancetype)initWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar;
- (void)detach;
@end
