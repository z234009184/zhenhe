#import "SPResourceLoader.h"
#import "SPHttpTransport.h"
#include "SPCancellation.hpp"
#include "crypto_stream.h"
#include <atomic>
#include <vector>
// TODO(临时诊断)：定位 -11800/1 后移除。
#if DEBUG
#define SPDiag(...) NSLog(@"[SPDIAG] " __VA_ARGS__)
#else
#define SPDiag(...)
#endif

@interface SPReadTicket : NSObject { @public danbo::RequestGate gate; }
@property(nonatomic, strong) AVAssetResourceLoadingRequest *request;
@end
@implementation SPReadTicket
@end

@interface SPResourceLoader () {
  NSString *_url, *_key;
  dispatch_queue_t _ioQueue;
  NSLock *_lock;
  NSMapTable<AVAssetResourceLoadingRequest *, SPReadTicket *> *_tickets;
  SPReadTicket *_active;
  SPHttpOwner *_owner;
  void *_stream;
  std::atomic<NSUInteger> _streams;
  BOOL _closed;
}
@end
@implementation SPResourceLoader
- (instancetype)initWithURL:(NSString *)url key:(NSString *)key {
  if ((self = [super init])) {
    _url = [url copy]; _key = [key copy]; _lock = [NSLock new];
    _queue = dispatch_queue_create("danbo.shortplay.resource.control", DISPATCH_QUEUE_SERIAL);
    _ioQueue = dispatch_queue_create("danbo.shortplay.resource.io", DISPATCH_QUEUE_SERIAL);
    _tickets = [NSMapTable strongToStrongObjectsMapTable]; _streams = 0;
  }
  return self;
}
- (BOOL)resourceLoader:(AVAssetResourceLoader *)loader shouldWaitForLoadingOfRequestedResource:(AVAssetResourceLoadingRequest *)request {
  [_lock lock];
  if (_closed) { [_lock unlock]; return NO; }
  SPReadTicket *ticket = [SPReadTicket new]; ticket.request = request;
  [_tickets setObject:ticket forKey:request]; [_lock unlock];
  dispatch_async(_ioQueue, ^{ @autoreleasepool { [self process:ticket]; } }); return YES;
}
- (void)resourceLoader:(AVAssetResourceLoader *)loader didCancelLoadingRequest:(AVAssetResourceLoadingRequest *)request {
  [_lock lock]; SPReadTicket *ticket = [_tickets objectForKey:request];
  [_tickets removeObjectForKey:request]; [_lock unlock];
  if (ticket) ticket->gate.cancel();
  // 此二进制没有 interrupt：在 read 中取消 HTTP 会令核心重启到已取消 owner，
  // 可能永不返回。只停止旧请求交付，保留流供后续请求 seek；关闭由 IO 队列收尾。
}
- (BOOL)openFor:(SPReadTicket *)ticket {
  [_lock lock];
  if (_closed || ticket->gate.cancelled()) { [_lock unlock]; return NO; }
  _active = ticket;
  if (!_owner) _owner = SPRegisterHTTP(_url);
  BOOL available = _owner != nil; [_lock unlock];
  if (!available) return NO;
  if (!_stream) {
    SPInstallHTTP(); _stream = sp_stream_open(_url.UTF8String, _key.UTF8String);
    _streams.store(_stream ? 1 : 0);
  }
  return _stream != nullptr;
}
- (void)process:(SPReadTicket *)ticket {
  if (ticket->gate.cancelled()) return;
  BOOL opened = [self openFor:ticket];
  int64_t size = opened ? sp_stream_size(_stream) : 0;
  if (!opened) SPDiag(@"open failed owner=%d stream=%d", self->_owner != nil, self->_stream != nullptr);
  else if (size <= 0) SPDiag(@"size invalid %lld", size);
  __block BOOL dataNeeded = NO, valid = opened && size > 0;
  __block int64_t offset = 0, remaining = 0;
  dispatch_sync(self.queue, ^{
    ticket->gate.deliver(^{
      AVAssetResourceLoadingRequest *request = ticket.request;
      if (request.isCancelled || request.isFinished) { valid = NO; return; }
      AVAssetResourceLoadingContentInformationRequest *info = request.contentInformationRequest;
      info.contentType = @"public.mpeg-4"; info.contentLength = size; info.byteRangeAccessSupported = YES;
      AVAssetResourceLoadingDataRequest *data = request.dataRequest;
      if (!data) return;
      dataNeeded = YES; offset = MAX(data.currentOffset, data.requestedOffset);
      if (offset < 0 || offset > size || data.requestedLength < 0) { valid = NO; return; }
      int64_t already = offset - data.requestedOffset;
      remaining = data.requestsAllDataToEndOfResource ? size - offset : MIN(size - offset, MAX(0, (int64_t)data.requestedLength - already));
    });
  });
  if (valid && dataNeeded && !ticket->gate.cancelled()) {
    int64_t sought = sp_stream_seek(_stream, offset); valid = sought == offset;
    if (!valid) SPDiag(@"seek failed offset=%lld got=%lld size=%lld", offset, sought, size);
  }
  std::vector<char> buffer(64 * 1024);
  while (valid && remaining > 0 && !ticket->gate.cancelled()) {
    int64_t count = sp_stream_read(_stream, buffer.data(), MIN(remaining, (int64_t)buffer.size()));
    if (count <= 0 || count > (int64_t)buffer.size()) { SPDiag(@"read failed count=%lld offset=%lld remaining=%lld size=%lld", count, offset, remaining, size); valid = NO; break; }
    offset += count;
    NSData *chunk = [NSData dataWithBytes:buffer.data() length:(NSUInteger)count];
    __block BOOL sent = NO;
    dispatch_sync(self.queue, ^{
      ticket->gate.deliver(^{
        if (!ticket.request.isCancelled && !ticket.request.isFinished) {
          [ticket.request.dataRequest respondWithData:chunk]; sent = YES;
        }
      });
    });
    if (!sent) break; remaining -= count;
  }
  dispatch_sync(self.queue, ^{
      ticket->gate.finish(^{
        if (!ticket.request.isCancelled && !ticket.request.isFinished) {
          if (valid) [ticket.request finishLoading];
          else [ticket.request finishLoadingWithError:[NSError errorWithDomain:@"DanboShortplay" code:1 userInfo:@{NSLocalizedDescriptionKey:@"解密资源读取失败"}]];
        }
      });
      [self->_lock lock]; if (self->_active == ticket) self->_active = nil;
      [self->_tickets removeObjectForKey:ticket.request]; [self->_lock unlock];
  });
  // 取消只退役交付；当前 C read 已返回后，后续请求可以安全 seek 同一流。
}
- (BOOL)closeStream {
  [_lock lock]; SPHttpOwner *owner = _owner; [_lock unlock]; [owner cancel];
  if (_stream) { sp_stream_close(_stream); _stream = nullptr; _streams.store(0); }
  BOOL done = !owner || [owner awaitClosed];
  if (done && owner) {
    SPUnregisterHTTP(_url, owner); [_lock lock]; if (_owner == owner) _owner = nil; [_lock unlock];
  }
  return done;
}
- (void)close:(void (^)(BOOL))completion {
  dispatch_async(self.queue, ^{
    [self->_lock lock]; self->_closed = YES;
    NSArray<SPReadTicket *> *tickets = self->_tickets.objectEnumerator.allObjects;
    [self->_lock unlock];
    for (SPReadTicket *ticket in tickets) {
      ticket->gate.cancel();
      if (!ticket.request.isCancelled && !ticket.request.isFinished) [ticket.request finishLoadingWithError:[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil]];
    }
    // 等当前读取自然返回，再由 closeStream 取消 HTTP 并 close C，避免重启闭环。
    dispatch_async(self->_ioQueue, ^{
      BOOL done = [self closeStream];
      if (done) { [self->_lock lock]; [self->_tickets removeAllObjects]; self->_key = nil; [self->_lock unlock]; }
      completion(done);
    });
  });
}
- (NSUInteger)streamCount { return _streams.load(); }
- (NSUInteger)requestCount { [_lock lock]; SPHttpOwner *owner = _owner; [_lock unlock]; return [owner requestCount]; }
- (NSUInteger)loadingCount { [_lock lock]; NSUInteger n = _tickets.count; [_lock unlock]; return n; }
@end
