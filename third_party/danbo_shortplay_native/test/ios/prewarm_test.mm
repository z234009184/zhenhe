#import <Foundation/Foundation.h>
#import "SPPrewarmTask.h"
#import "SPHttpTransport.h"
#import "SPDownloadStream.h"
#include "crypto_stream.h"
#include <cassert>
#include <atomic>
#include <thread>
#include <chrono>
#include <unistd.h>
static std::atomic<int> ranges(0);
static long countedRange(void *u,const char *url,uint64_t s,uint64_t e,uint8_t *out,size_t cap) {
  ranges++;return SPHTTPRange(u,url,s,e,out,cap);
}
int main(int argc, char **argv) { @autoreleasepool {
  assert(argc == 2);
  NSString *base = [NSString stringWithUTF8String:argv[1]];
  NSString *key = @"00000000000000000000000000000000";
  NSString *warm = [base stringByAppendingString:@"#danbo-prewarm-ready"];
  SPInstallHTTP();sp_crypto_set_http(countedRange,nullptr);
  NSString *cold=[base stringByAppendingString:@"#cold"];
  SPHttpOwner *coldOwner=SPRegisterHTTP(cold); assert(coldOwner);
  auto coldStart=std::chrono::steady_clock::now();
  void *coldStream=sp_stream_open(cold.UTF8String,key.UTF8String); assert(coldStream);
  auto coldMs=std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-coldStart).count();
  assert(ranges>0);[coldOwner cancel];sp_stream_close(coldStream);assert([coldOwner awaitClosed]);SPUnregisterHTTP(cold,coldOwner);
  SPPrewarmTask *header = [[SPPrewarmTask alloc] initWithURL:warm key:key mode:@"header"];
  assert([header run]);
  SPPrewarmTask *seed = [[SPPrewarmTask alloc] initWithURL:warm key:key mode:@"seed"];
  assert([seed run]);
  // 已完成的预热交出网络所有权，播放器以完全相同的缓存 key 打开。
  SPHttpOwner *playing = SPRegisterHTTP(warm); assert(playing);
  auto start = std::chrono::steady_clock::now();
  int before=ranges;
  void *stream = sp_stream_open(warm.UTF8String, key.UTF8String); assert(stream);
  assert(ranges==before); // 已预热的 open 不再发头部 Range。
  auto elapsed = std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-start).count();
  char bytes[1024]; assert(sp_stream_read(stream, bytes, sizeof(bytes)) == sizeof(bytes));
  // 预热取消不能伤害同源正在播放与独立下载。
  NSString *slow = [base stringByReplacingOccurrencesOfString:@"/fixture" withString:@"/slow"];
  SPPrewarmTask *pending = [[SPPrewarmTask alloc] initWithURL:[slow stringByAppendingString:@"#danbo-prewarm-cancel"] key:key mode:@"data"];
  std::atomic<bool> finished(false);
  std::thread worker([&]{ @autoreleasepool { assert(![pending run]); finished = true; }});
  usleep(150000); [pending cancel];
  for(int i=0; i<100 && !finished; i++) usleep(10000);
  assert(finished); worker.join();
  uint8_t raw[16]; assert(SPHTTPRange(nullptr, warm.UTF8String, 0, 15, raw, 16) == 16);
  SPDownloadStream *download = [[SPDownloadStream alloc] initWithURL:base key:key identity:@"prewarm-isolation"];
  assert([download open]>0); assert([download readAt:0 length:1024].length==1024); assert([download close]);
  [playing cancel]; sp_stream_close(stream); assert([playing awaitClosed]); SPUnregisterHTTP(warm,playing);
  SPPrewarmTask *cancelled = [[SPPrewarmTask alloc] initWithURL:[base stringByAppendingString:@"#cancel-before"] key:key mode:@"data"];
  [cancelled cancel]; assert(![cancelled run]);
  // 当前库内建5个槽；第6个头部结果淘汰最旧条目，不会无限累积。
  for(int i=0;i<6;i++) {
    NSString *address=[base stringByAppendingFormat:@"#bounded-%d",i];
    assert([[[SPPrewarmTask alloc] initWithURL:address key:key mode:@"header"] run]);
  }
  NSString *evicted=[base stringByAppendingString:@"#bounded-0"];
  SPHttpOwner *evictedOwner=SPRegisterHTTP(evicted);assert(evictedOwner);
  before=ranges;void *evictedStream=sp_stream_open(evicted.UTF8String,key.UTF8String);assert(evictedStream);assert(ranges>before);
  [evictedOwner cancel];sp_stream_close(evictedStream);assert([evictedOwner awaitClosed]);SPUnregisterHTTP(evicted,evictedOwner);
  printf("prewarm: 真实头部/数据复用，普通打开 %lldms / 缓存打开 %lldms；取消隔离与提前取消通过\n", (long long)coldMs, (long long)elapsed);
} }
