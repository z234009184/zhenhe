#import "SPNativeDownload.h"
#import "SPDownloadStream.h"
@implementation SPNativeDownload {
  FlutterMethodChannel *_channel;
  dispatch_queue_t _queue;
  SPDownloadStream *_stream;
  NSString *_identity;
  BOOL _detached;
}
- (instancetype)initWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
  if ((self = [super init])) {
    _queue = dispatch_queue_create("danbo.shortplay.download.io", DISPATCH_QUEUE_SERIAL);
    _channel = [FlutterMethodChannel methodChannelWithName:@"danbo/shortplay_download" binaryMessenger:registrar.messenger];
    __weak SPNativeDownload *weakSelf = self;
    [_channel setMethodCallHandler:^(FlutterMethodCall *call, FlutterResult result) {
      SPNativeDownload *s = weakSelf; if (!s) return;
      dispatch_async(s->_queue, ^{ @autoreleasepool {
        id value;
        @try { value = [s handle:call]; }
        @catch (NSException *) { value = [FlutterError errorWithCode:@"download_failed" message:@"缓存数据读取失败，请重试" details:nil]; }
        dispatch_async(dispatch_get_main_queue(), ^{ if (!s->_detached) result(value); });
      } });
    }];
  } return self;
}
- (id)handle:(FlutterMethodCall *)call {
  if ([call.method isEqual:@"availableBytes"]) {
    NSError *error;
    NSDictionary *attributes = [NSFileManager.defaultManager attributesOfFileSystemForPath:NSHomeDirectory() error:&error];
    NSNumber *bytes = attributes[NSFileSystemFreeSize];
    if (error || ![bytes isKindOfClass:NSNumber.class] || bytes.longLongValue < 0) @throw [NSException exceptionWithName:@"capacity" reason:nil userInfo:nil];
    return bytes;
  }
  NSDictionary *args = [call.arguments isKindOfClass:NSDictionary.class] ? call.arguments : @{};
  NSString *identity = args[@"requestId"];
  if (![identity isKindOfClass:NSString.class] || !identity.length || identity.length > 128) @throw [NSException exceptionWithName:@"arguments" reason:nil userInfo:nil];
  if ([call.method isEqual:@"open"]) {
    NSString *url = args[@"url"], *key = args[@"keyHex"];
    if (_stream || ![url isKindOfClass:NSString.class] || ![@[@"http", @"https"] containsObject:[NSURL URLWithString:url].scheme.lowercaseString] || ![key isKindOfClass:NSString.class] || key.length != 32 || [key rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"].invertedSet].location != NSNotFound) @throw [NSException exceptionWithName:@"arguments" reason:nil userInfo:nil];
    _identity = identity; _stream = [[SPDownloadStream alloc] initWithURL:url key:key identity:identity];
    int64_t size = [_stream open];
    if (size <= 0) @throw [NSException exceptionWithName:@"open" reason:nil userInfo:nil];
    return @(size);
  }
  if ([call.method isEqual:@"close"]) {
    if (_stream && ![_identity isEqual:identity]) @throw [NSException exceptionWithName:@"identity" reason:nil userInfo:nil];
    if (_stream && ![_stream close]) @throw [NSException exceptionWithName:@"cleanup" reason:nil userInfo:nil];
    _stream = nil; _identity = nil; return nil;
  }
  if ([call.method isEqual:@"read"] && [_identity isEqual:identity]) {
    NSNumber *offset = args[@"offset"], *length = args[@"length"];
    if (![offset isKindOfClass:NSNumber.class] || ![length isKindOfClass:NSNumber.class]) @throw [NSException exceptionWithName:@"arguments" reason:nil userInfo:nil];
    NSData *data = [_stream readAt:offset.longLongValue length:length.unsignedIntegerValue];
    if (!data) @throw [NSException exceptionWithName:@"read" reason:nil userInfo:nil];
    return [FlutterStandardTypedData typedDataWithBytes:data];
  }
  return FlutterMethodNotImplemented;
}
- (void)detach {
  _detached = YES; [_channel setMethodCallHandler:nil];
  dispatch_async(_queue, ^{ [self->_stream close]; self->_stream = nil; self->_identity = nil; });
}
@end
