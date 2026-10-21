#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#include <cassert>
#include <iostream>
static bool until(BOOL (^check)(void)) {
  NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:8];
  while (!check() && deadline.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
  return check();
}
int main(int argc, char **argv) { @autoreleasepool {
  NSURL *url = [NSURL fileURLWithPath:argc > 1 ? [NSString stringWithUTF8String:argv[1]] : @"/tmp/danbo-step6-pause-fixture.mp4"];
  [NSFileManager.defaultManager removeItemAtURL:url error:nil];
  NSError *error = nil;
  AVAssetWriter *writer = [[AVAssetWriter alloc] initWithURL:url fileType:AVFileTypeMPEG4 error:&error]; assert(writer && !error);
  AVAssetWriterInput *input = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:@{AVVideoCodecKey:AVVideoCodecTypeH264, AVVideoWidthKey:@64, AVVideoHeightKey:@64}];
  AVAssetWriterInputPixelBufferAdaptor *adapter = [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:input sourcePixelBufferAttributes:@{(id)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(id)kCVPixelBufferWidthKey:@64,(id)kCVPixelBufferHeightKey:@64}];
  [writer addInput:input]; assert([writer startWriting]); [writer startSessionAtSourceTime:kCMTimeZero];
  for (int i=0;i<90;i++) {
    assert(until(^BOOL {return input.readyForMoreMediaData;}));
    CVPixelBufferRef pixel = nullptr; assert(CVPixelBufferPoolCreatePixelBuffer(nullptr,adapter.pixelBufferPool,&pixel)==0);
    CVPixelBufferLockBaseAddress(pixel,0); memset(CVPixelBufferGetBaseAddress(pixel),128,CVPixelBufferGetBytesPerRow(pixel)*64); CVPixelBufferUnlockBaseAddress(pixel,0);
    assert([adapter appendPixelBuffer:pixel withPresentationTime:CMTimeMake(i,30)]); CVPixelBufferRelease(pixel);
  }
  [input markAsFinished]; __block BOOL written = NO; [writer finishWritingWithCompletionHandler:^{written=YES;}]; assert(until(^BOOL{return written;})); assert(writer.status==AVAssetWriterStatusCompleted);
  std::cout << "本地H264测试视频生成成功\n";
} }
