#import "SPDownloadStream.h"
#import "SPHttpTransport.h"
#include "crypto_stream.h"
#include <vector>
@implementation SPDownloadStream {
  NSString *_url, *_key;
  SPHttpOwner *_owner;
  void *_stream;
  int64_t _size, _position;
  BOOL _closed;
}
- (instancetype)initWithURL:(NSString *)url key:(NSString *)key identity:(NSString *)identity {
  if ((self = [super init])) {
    // fragment 不参与 HTTP 请求与签名，独立标识 C 缓存和 HTTP 取消所有权。
    NSURLComponents *parts = [NSURLComponents componentsWithString:url];
    parts.fragment = [@"danbo-download-" stringByAppendingString:identity];
    _url = parts.string; _key = [key copy];
  } return self;
}
- (int64_t)open {
  if (_closed) return -1;
  if (_stream) return _size;
  _owner = SPRegisterHTTP(_url); if (!_owner) return -1;
  SPInstallHTTP(); _stream = sp_stream_open(_url.UTF8String, _key.UTF8String); _key = nil;
  _size = _stream ? sp_stream_size(_stream) : -1;
  return _size;
}
- (NSData *)readAt:(int64_t)offset length:(NSUInteger)length {
  if (_closed || !_stream || offset < 0 || offset > _size || length == 0 || length > 262144) return nil;
  if (offset != _position && sp_stream_seek(_stream, offset) != offset) return nil;
  std::vector<char> buffer(MIN((int64_t)length, _size - offset));
  if (buffer.empty()) return [NSData data];
  int64_t count = sp_stream_read(_stream, buffer.data(), buffer.size());
  if (count <= 0 || count > (int64_t)buffer.size()) return nil;
  _position = offset + count;
  return [NSData dataWithBytes:buffer.data() length:(NSUInteger)count];
}
- (BOOL)close {
  _closed = YES; _key = nil;
  // 与播放器相同：当前 read 返回后才能取消网络并销毁底层流。
  [_owner cancel];
  if (_stream) { sp_stream_close(_stream); _stream = nullptr; }
  BOOL done = !_owner || [_owner awaitClosed];
  if (done && _owner) { SPUnregisterHTTP(_url, _owner); _owner = nil; }
  return done;
}
@end
