#import "SPResourceLoader.h"
#import "SPHttpTransport.h"
#include "crypto_stream.h"
#include <cassert>
#include <iostream>
static dispatch_semaphore_t entered;
static BOOL until(BOOL(^check)(void)) {
 NSDate *end=[NSDate dateWithTimeIntervalSinceNow:5];
 while(end.timeIntervalSinceNow>0) { if(check()) return YES; [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; }
 return check();
}
extern "C" int64_t SPObservedRead(void *stream,char *out,uint64_t size) {
 dispatch_semaphore_signal(entered);
 return sp_stream_read(stream,out,size);
}
@interface DataRequest : NSObject
@property(nonatomic) long long requestedOffset,currentOffset;
@property(nonatomic) NSInteger requestedLength;
@property(nonatomic) BOOL requestsAllDataToEndOfResource;
@property(atomic) NSUInteger responses;
- (void)respondWithData:(NSData *)data;
@end
@implementation DataRequest
- (void)respondWithData:(NSData *)data {self.responses++;self.currentOffset+=data.length;}
@end
@interface LoadingRequest : NSObject
@property(nonatomic,strong) DataRequest *dataRequest;
@property(atomic) BOOL cancelled,finished;
- (id)contentInformationRequest;
- (BOOL)isCancelled;
- (BOOL)isFinished;
- (void)finishLoading;
- (void)finishLoadingWithError:(NSError *)error;
@end
@implementation LoadingRequest
- (id)contentInformationRequest{return nil;}
- (BOOL)isCancelled{return self.cancelled;}
- (BOOL)isFinished{return self.finished;}
- (void)finishLoading{self.finished=YES;}
- (void)finishLoadingWithError:(NSError *)error{self.finished=YES;}
@end
int main(int argc,char **argv){@autoreleasepool{
 assert(argc==4);entered=dispatch_semaphore_create(0);
 NSPort *port=[NSMachPort port];[NSRunLoop.mainRunLoop addPort:port forMode:NSDefaultRunLoopMode];
 SPResourceLoader *loader=[[SPResourceLoader alloc] initWithURL:[NSString stringWithUTF8String:argv[1]] key:@"00000000000000000000000000000000"];
 LoadingRequest *request=[LoadingRequest new];request.dataRequest=[DataRequest new];request.dataRequest.requestedOffset=1024*1024;request.dataRequest.requestedLength=65536;
 AVAssetResourceLoader *asset=[AVURLAsset URLAssetWithURL:[NSURL URLWithString:@"test://fixture"] options:nil].resourceLoader;
 dispatch_sync(loader.queue,^{assert([loader resourceLoader:asset shouldWaitForLoadingOfRequestedResource:(id)request]);});
 assert(until(^BOOL{return dispatch_semaphore_wait(entered,DISPATCH_TIME_NOW)==0;}));
 assert(request.dataRequest.responses==0);
 dispatch_sync(loader.queue,^{request.cancelled=YES;[loader resourceLoader:asset didCancelLoadingRequest:(id)request];});
 __block BOOL stopped=NO,success=NO;
 BOOL seeking = strcmp(argv[3], "seek") == 0;
 LoadingRequest *next = nil;
 if (seeking) {
   next=[LoadingRequest new];next.dataRequest=[DataRequest new];next.dataRequest.requestedLength=8192;
   dispatch_sync(loader.queue,^{assert([loader resourceLoader:asset shouldWaitForLoadingOfRequestedResource:(id)next]);});
 } else {
   [loader close:^(BOOL done){dispatch_async(dispatch_get_main_queue(),^{success=done;stopped=YES;});}];
 }
 // 放行真实HTTP的剩余样本；取消后的交付必须失效，C读取仍应自然返回以安全关闭。
 __block BOOL released=NO;
 NSURLSessionDataTask *release=[NSURLSession.sharedSession dataTaskWithURL:[NSURL URLWithString:[NSString stringWithUTF8String:argv[2]]] completionHandler:^(NSData*,NSURLResponse*,NSError *e){assert(!e);dispatch_async(dispatch_get_main_queue(),^{released=YES;});}];
 [release resume];assert(until(^BOOL{return released;}));
 if (seeking) {
   if(!until(^BOOL{return next.finished;})){std::cout<<"取消后的新请求无法继续读取"<<std::endl;_exit(43);}
   assert(next.dataRequest.responses>0 && next.dataRequest.currentOffset==8192);
   [loader close:^(BOOL done){dispatch_async(dispatch_get_main_queue(),^{success=done;stopped=YES;});}];
 }
 BOOL completed=until(^BOOL{return stopped;});
 if(!completed){std::cout<<"原始C读取未退出，关闭任务无法执行"<<std::endl;_exit(42);}
 assert(success);assert(request.dataRequest.responses==0);
 assert(loader.streamCount==0&&loader.requestCount==0&&loader.loadingCount==0);
 stopped=NO;[loader close:^(BOOL done){dispatch_async(dispatch_get_main_queue(),^{success=done;stopped=YES;});}];
 assert(until(^BOOL{return stopped;}));assert(success);
 [port invalidate];std::cout<<"原始C核心 + 生产HTTP/ResourceLoader取消交付、继续读取及重复关闭通过"<<std::endl;
}}
