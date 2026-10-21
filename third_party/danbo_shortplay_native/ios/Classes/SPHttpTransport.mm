#import "SPHttpTransport.h"
#include "SPCancellation.hpp"
#include "crypto_stream.h"
#include <mutex>
#include <atomic>
// TODO(临时诊断)：定位 -11800/1 后移除。
#if DEBUG
#define SPDiag(...) NSLog(@"[SPDIAG] " __VA_ARGS__)
#else
#define SPDiag(...)
#endif

@class SPHttpContext;
static void cancelHTTPStreams(SPHttpOwner *owner);
@interface SPHttpOwner () {
  NSCondition *_condition;
  NSMutableSet<SPHttpContext *> *_requests;
  BOOL _cancelled;
}
- (BOOL)add:(SPHttpContext *)request;
- (void)finished:(SPHttpContext *)request;
- (BOOL)isCancelled;
@end
@interface SPHttpContext : NSObject <NSURLSessionDataDelegate> {
  danbo::BytePipe _pipe;
}
@property(nonatomic, strong) SPHttpOwner *owner;
@property(nonatomic, strong) NSURLSession *session;
@property(nonatomic, strong) NSURLSessionDataTask *task;
@property(nonatomic) uint64_t start;
- (void)cancel;
- (long)read:(uint8_t *)out capacity:(size_t)capacity;
@end

@implementation SPHttpOwner
- (instancetype)init { if ((self = [super init])) { _condition = [NSCondition new]; _requests = [NSMutableSet new]; } return self; }
- (BOOL)add:(SPHttpContext *)request {
  [_condition lock]; BOOL accepted = !_cancelled;
  if (accepted) [_requests addObject:request]; [_condition unlock]; return accepted;
}
- (void)finished:(SPHttpContext *)request {
  [_condition lock]; [_requests removeObject:request]; [_condition broadcast]; [_condition unlock];
}
- (void)cancel {
  [_condition lock]; _cancelled = YES; NSArray *pending = _requests.allObjects; [_condition unlock];
  for (SPHttpContext *context in pending) [context cancel];
  cancelHTTPStreams(self);
}
- (BOOL)isCancelled { [_condition lock]; BOOL value = _cancelled; [_condition unlock]; return value; }
- (NSUInteger)requestCount { [_condition lock]; NSUInteger n = _requests.count; [_condition unlock]; return n; }
- (BOOL)awaitClosed {
  NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:30]; [_condition lock];
  while (_requests.count && [_condition waitUntilDate:deadline]) {}
  BOOL done = _requests.count == 0; [_condition unlock]; return done;
}
@end

@implementation SPHttpContext
- (long)read:(uint8_t *)out capacity:(size_t)capacity {
  long count = _pipe.read(out, capacity); if (count < 0) [self cancel]; return count;
}
- (void)cancel { _pipe.cancel(); [self.task cancel]; [self.session invalidateAndCancel]; }
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task
 didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completion {
  NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
  NSString *range = [http isKindOfClass:NSHTTPURLResponse.class] ? [http valueForHTTPHeaderField:@"Content-Range"] : nil;
  BOOL valid = [http isKindOfClass:NSHTTPURLResponse.class] && http.statusCode == 206 && [range hasPrefix:[NSString stringWithFormat:@"bytes %llu-", self.start]];
  if (!valid) SPDiag(@"http invalid response status=%ld start=%llu", (long)http.statusCode, self.start);
  if (!valid) _pipe.cancel(); completion(valid ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
  if (!_pipe.append((const unsigned char *)data.bytes, data.length)) [self cancel];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
  if (error) SPDiag(@"http failed start=%llu domain=%@ code=%ld", self.start, error.domain, (long)error.code);
  if (error) _pipe.cancel(); else _pipe.finish();
  [self.owner finished:self]; [session finishTasksAndInvalidate];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completion { completion(nil); }
@end

static std::mutex registryMutex;
static NSMutableDictionary<NSString *, SPHttpOwner *> *owners;
static NSMutableDictionary<NSNumber *, SPHttpContext *> *streams;
static std::atomic<uint64_t> nextStream{0};
static void cancelHTTPStreams(SPHttpOwner *owner) {
  NSMutableArray<NSNumber *> *ids = [NSMutableArray new];
  { std::lock_guard<std::mutex> lock(registryMutex); for (NSNumber *id in streams) if (streams[id].owner == owner) [ids addObject:id]; }
  for (NSNumber *id in ids) SPHTTPStreamClose(nullptr, reinterpret_cast<void *>(id.unsignedLongLongValue));
}
SPHttpOwner *SPRegisterHTTP(NSString *url) {
  std::lock_guard<std::mutex> lock(registryMutex);
  if (!owners) owners = [NSMutableDictionary new]; if (owners[url]) return nil;
  SPHttpOwner *owner = [SPHttpOwner new]; owners[url] = owner; return owner;
}
void SPUnregisterHTTP(NSString *url, SPHttpOwner *owner) {
  std::lock_guard<std::mutex> lock(registryMutex); if (owners[url] == owner) [owners removeObjectForKey:url];
}
static SPHttpContext *openHTTP(const char *url, uint64_t start, NSString *end) {
  NSString *address = url ? [NSString stringWithUTF8String:url] : nil;
  SPHttpOwner *owner;
  { std::lock_guard<std::mutex> lock(registryMutex); owner = address ? owners[address] : nil; }
  NSURL *parsed = address ? [NSURL URLWithString:address] : nil;
  if (!owner || ![@[@"http", @"https"] containsObject:parsed.scheme.lowercaseString]) return nil;
  SPHttpContext *context = [SPHttpContext new]; context.owner = owner; context.start = start;
  NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
  config.URLCache = nil; config.HTTPCookieStorage = nil; config.URLCredentialStorage = nil;
  config.timeoutIntervalForRequest = 15; config.timeoutIntervalForResource = 60;
  NSOperationQueue *queue = [NSOperationQueue new]; queue.maxConcurrentOperationCount = 1;
  context.session = [NSURLSession sessionWithConfiguration:config delegate:context delegateQueue:queue];
  NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:parsed];
  [request setValue:[NSString stringWithFormat:@"bytes=%llu-%@", start, end ?: @""] forHTTPHeaderField:@"Range"];
  context.task = [context.session dataTaskWithRequest:request];
  if (![owner add:context]) { [context cancel]; return nil; }
  [context.task resume]; return context;
}
long SPHTTPRange(void *, const char *url, uint64_t start, uint64_t end, uint8_t *out, size_t capacity) {
  @autoreleasepool {
    if (end < start || end - start >= capacity || end - start >= 16 * 1024 * 1024) return -1;
    SPHttpContext *context = openHTTP(url, start, [NSString stringWithFormat:@"%llu", end]);
    if (!context) return -1;
    size_t used = 0, expected = (size_t)(end - start + 1);
    while (used < expected) { long n = [context read:out + used capacity:expected - used]; if (n <= 0) { [context cancel]; return -1; } used += n; }
    [context cancel]; return (long)used;
  }
}
void *SPHTTPStreamOpen(void *, const char *url, uint64_t start) {
  @autoreleasepool {
    SPHttpContext *context = openHTTP(url, start, nil); if (!context) return nullptr;
    uint64_t id = ++nextStream;
    { std::lock_guard<std::mutex> lock(registryMutex);
      if (!streams) streams = [NSMutableDictionary new]; streams[@(id)] = context;
    }
    if (context.owner.isCancelled) { SPHTTPStreamClose(nullptr, reinterpret_cast<void *>(id)); return nullptr; }
    return reinterpret_cast<void *>(id);
  }
}
long SPHTTPStreamRead(void *, void *stream, uint8_t *out, size_t capacity) {
  @autoreleasepool {
    SPHttpContext *context;
    { std::lock_guard<std::mutex> lock(registryMutex); context = streams[@(reinterpret_cast<uint64_t>(stream))]; }
    return context ? [context read:out capacity:capacity] : -1;
  }
}
void SPHTTPStreamClose(void *, void *stream) {
  @autoreleasepool {
    SPHttpContext *context;
    { std::lock_guard<std::mutex> lock(registryMutex); NSNumber *key = @(reinterpret_cast<uint64_t>(stream)); context = streams[key]; [streams removeObjectForKey:key]; }
    [context cancel];
  }
}
void SPInstallHTTP(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{ sp_crypto_set_http(SPHTTPRange, nullptr); sp_crypto_set_http_stream(SPHTTPStreamOpen, SPHTTPStreamRead, SPHTTPStreamClose); });
}
