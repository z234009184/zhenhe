#import "SPPrewarmTask.h"
#import "SPHttpTransport.h"
#include "crypto_stream.h"
@implementation SPPrewarmTask {
  NSString *_url, *_key, *_mode;
  SPHttpOwner *_owner;
  BOOL _cancelled, _started;
}
- (instancetype)initWithURL:(NSString *)url key:(NSString *)key mode:(NSString *)mode {
  if ((self = [super init])) { _url=[url copy]; _key=[key copy]; _mode=[mode copy]; } return self;
}
- (BOOL)run {
  @synchronized(self) {
    if (_cancelled || _started) return NO;
    _started=YES; _owner=SPRegisterHTTP(_url); if (!_owner) return NO;
  }
  SPInstallHTTP();
  int status = [_mode isEqual:@"header"] ? sp_prewarm_header_only(_url.UTF8String,_key.UTF8String) :
    [_mode isEqual:@"seed"] ? sp_prewarm_seed_mdat(_url.UTF8String) : sp_prewarm(_url.UTF8String,_key.UTF8String);
  SPHttpOwner *owner; @synchronized(self) { owner=_owner; _key=nil; }
  [owner cancel]; BOOL closed=[owner awaitClosed];
  if (closed) SPUnregisterHTTP(_url,owner);
  @synchronized(self) { if (closed) _owner=nil; return status==0 && closed && !_cancelled; }
}
- (void)cancel { @synchronized(self) { _cancelled=YES; [_owner cancel]; } }
- (NSUInteger)requestCount { @synchronized(self) { return [_owner requestCount]; } }
@end
