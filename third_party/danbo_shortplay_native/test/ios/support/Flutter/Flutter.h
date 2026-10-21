// 测试用 Flutter 边界；实际 AVPlayer、ResourceLoader 和像素输出不替代。
#import <Foundation/Foundation.h>
#import <CoreVideo/CoreVideo.h>
typedef void (^FlutterResult)(id);
typedef void (^FlutterEventSink)(id);
@protocol FlutterTexture <NSObject>
- (CVPixelBufferRef)copyPixelBuffer;
@end
@protocol FlutterTextureRegistry <NSObject>
- (int64_t)registerTexture:(NSObject<FlutterTexture> *)texture;
- (void)unregisterTexture:(int64_t)texture;
- (void)textureFrameAvailable:(int64_t)texture;
@end
@protocol FlutterPluginRegistrar <NSObject>
- (NSObject *)messenger;
- (NSObject<FlutterTextureRegistry> *)textures;
@end
@interface FlutterError : NSObject
@property(nonatomic, copy) NSString *code;
+ (instancetype)errorWithCode:(NSString *)code message:(NSString *)message details:(id)details;
@end
@protocol FlutterStreamHandler <NSObject>
- (FlutterError *)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)events;
- (FlutterError *)onCancelWithArguments:(id)arguments;
@end
@interface FlutterMethodCall : NSObject
@property(nonatomic, copy) NSString *method;
@property(nonatomic, strong) id arguments;
@end
@interface FlutterMethodChannel : NSObject
+ (instancetype)methodChannelWithName:(NSString *)name binaryMessenger:(NSObject *)messenger;
- (void)setMethodCallHandler:(void (^)(FlutterMethodCall *, FlutterResult))handler;
@end
@interface FlutterEventChannel : NSObject
+ (instancetype)eventChannelWithName:(NSString *)name binaryMessenger:(NSObject *)messenger;
- (void)setStreamHandler:(NSObject<FlutterStreamHandler> *)handler;
@end
#define FlutterMethodNotImplemented [NSNull null]
