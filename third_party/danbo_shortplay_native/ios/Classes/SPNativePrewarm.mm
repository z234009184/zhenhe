#import "SPNativePrewarm.h"
#import "SPPrewarmTask.h"
#import <Network/Network.h>
@implementation SPNativePrewarm {
  FlutterMethodChannel *_channel;
  FlutterEventChannel *_events;
  FlutterEventSink _sink;
  nw_path_monitor_t _monitor;
  dispatch_queue_t _worker;
  SPPrewarmTask *_task;
  NSString *_identity;
  BOOL _detached;
  NSUInteger _monitorRevision;
}
- (instancetype)initWithRegistrar:(NSObject<FlutterPluginRegistrar> *)registrar {
  if((self=[super init])) {
    _worker=dispatch_queue_create("danbo.shortplay.prewarm",DISPATCH_QUEUE_SERIAL);
    _channel=[[FlutterMethodChannel alloc] initWithName:@"danbo/shortplay_prewarm" binaryMessenger:registrar.messenger codec:FlutterStandardMethodCodec.sharedInstance taskQueue:[registrar.messenger makeBackgroundTaskQueue]];
    _events=[FlutterEventChannel eventChannelWithName:@"danbo/shortplay_prewarm/network" binaryMessenger:registrar.messenger];
    [_events setStreamHandler:self];
    __weak SPNativePrewarm *weakSelf=self;
    [_channel setMethodCallHandler:^(FlutterMethodCall *call,FlutterResult result){[weakSelf handle:call result:result];}];
  } return self;
}
- (void)handle:(FlutterMethodCall *)call result:(FlutterResult)result {
  @synchronized(self) {
    if(_detached) {result([FlutterError errorWithCode:@"detached" message:@"预热已关闭" details:nil]);return;}
    if([call.method isEqual:@"stats"]) {result(@{@"activeTasks":@(_task!=nil),@"activeRequests":@([_task requestCount])});return;}
    NSString *identity=[call.arguments isKindOfClass:NSDictionary.class]?call.arguments[@"requestId"]:nil;
    if(![identity isKindOfClass:NSString.class] || identity.length==0 || identity.length>128) {result([FlutterError errorWithCode:@"invalid_arguments" message:@"预热参数无效" details:nil]);return;}
    if([call.method isEqual:@"cancel"]) {if([_identity isEqual:identity])[_task cancel];result(nil);return;}
    if(![call.method isEqual:@"warm"]) {result(FlutterMethodNotImplemented);return;}
    if(_task) {result(@NO);return;}
    NSString *url=call.arguments[@"url"],*key=call.arguments[@"keyHex"],*mode=call.arguments[@"mode"];
    if(![url isKindOfClass:NSString.class] || ![key isKindOfClass:NSString.class] || ![mode isKindOfClass:NSString.class]) {result(@NO);return;}
    NSURLComponents *parts=[NSURLComponents componentsWithString:url];
    NSCharacterSet *hex=[[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"] invertedSet];
    if(![@[@"http",@"https"] containsObject:parts.scheme] || !parts.host.length || ![parts.fragment hasPrefix:@"danbo-prewarm-"] || key.length!=32 || [key rangeOfCharacterFromSet:hex].location!=NSNotFound || ![@[@"data",@"header",@"seed"] containsObject:mode]) {result(@NO);return;}
    _identity=[identity copy]; SPPrewarmTask *task=_task=[[SPPrewarmTask alloc] initWithURL:url key:key mode:mode];
    dispatch_async(_worker,^{
      BOOL success=[task run];
      @synchronized(self) {if(self->_task==task){self->_task=nil;self->_identity=nil;}}
      dispatch_async(dispatch_get_main_queue(),^{if(!self->_detached)result(@(success));});
    });
  }
}
- (FlutterError *)onListenWithArguments:(id)arguments eventSink:(FlutterEventSink)sink {
  if(_monitor)nw_path_monitor_cancel(_monitor);
  _sink=[sink copy];_monitor=nw_path_monitor_create();nw_path_monitor_t monitor=_monitor;NSUInteger revision=++_monitorRevision;
  __weak SPNativePrewarm *weakSelf=self;
  nw_path_monitor_set_update_handler(monitor,^(nw_path_t path){
    SPNativePrewarm *self=weakSelf;if(!self || self->_monitorRevision!=revision || !self->_sink)return;
    NSString *kind=@"other";
    if(nw_path_get_status(path)!=nw_path_status_satisfied)kind=@"none";
    else if(nw_path_is_constrained(path))kind=@"other";
    else if(nw_path_is_expensive(path))kind=@"cellular";
    else if(nw_path_uses_interface_type(path,nw_interface_type_wifi))kind=@"wifi";
    else if(nw_path_uses_interface_type(path,nw_interface_type_cellular))kind=@"cellular";
    self->_sink(kind);
  });
  nw_path_monitor_set_queue(monitor,dispatch_get_main_queue());nw_path_monitor_start(monitor);return nil;
}
- (FlutterError *)onCancelWithArguments:(id)arguments {
  _sink=nil;_monitorRevision++;if(_monitor){nw_path_monitor_cancel(_monitor);_monitor=nil;}return nil;
}
- (void)detach {
  @synchronized(self){_detached=YES;[_task cancel];}
  [self onCancelWithArguments:nil];[_channel setMethodCallHandler:nil];[_events setStreamHandler:nil];
}
@end
