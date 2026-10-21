#import <Flutter/Flutter.h>
@interface SPNativeDownload : NSObject
- (instancetype)initWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar;
- (void)detach;
@end
