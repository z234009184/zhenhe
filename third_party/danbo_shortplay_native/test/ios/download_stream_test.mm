#import <Foundation/Foundation.h>
#import "SPDownloadStream.h"
#import "SPHttpTransport.h"
#include "crypto_stream.h"
#include <cassert>
#include <vector>
int main(int argc, char **argv) { @autoreleasepool {
  assert(argc == 2);
  NSString *url = [NSString stringWithUTF8String:argv[1]];
  // 同地址播放所有权已登记，下载仍须独立打开和关闭。
  SPHttpOwner *playing = SPRegisterHTTP(url); assert(playing);
  SPInstallHTTP();
  void *playingStream = sp_stream_open(url.UTF8String, "00000000000000000000000000000000"); assert(playingStream);
  std::vector<char> playingBytes(65536);
  assert(sp_stream_read(playingStream, playingBytes.data(), playingBytes.size()) == 65536);
  SPDownloadStream *first = [[SPDownloadStream alloc] initWithURL:url key:@"00000000000000000000000000000000" identity:@"one"];
  assert([first open] > 0);
  NSData *prefix = [first readAt:0 length:65536]; assert(prefix.length == 65536);
  NSData *next = [first readAt:65536 length:65536]; assert(next.length == 65536);
  assert([first close]); assert([first close]);
  assert(sp_stream_seek(playingStream, 65536) == 65536);
  assert(sp_stream_read(playingStream, playingBytes.data(), playingBytes.size()) == 65536);
  assert([next isEqual:[NSData dataWithBytes:playingBytes.data() length:playingBytes.size()]]);
  // 关闭下载不能取消播放所有者，仍可从同地址发起 HTTP range。
  uint8_t bytes[16]; assert(SPHTTPRange(nullptr, url.UTF8String, 0, 15, bytes, sizeof(bytes)) == 16);
  SPDownloadStream *resumed = [[SPDownloadStream alloc] initWithURL:url key:@"00000000000000000000000000000000" identity:@"two"];
  assert([resumed open] > 0);
  assert([[resumed readAt:0 length:65536] isEqual:prefix]);
  assert([[resumed readAt:65536 length:65536] isEqual:next]);
  assert([resumed close]); [playing cancel]; sp_stream_close(playingStream); assert([playing awaitClosed]); SPUnregisterHTTP(url, playing);
  puts("download: 原始解密流读取、定位恢复、同地址播放取消隔离通过");
} }
