#import <Foundation/Foundation.h>
/// 所有方法由下载桥的串行 IO 队列调用；close 不与 C read 并发。
@interface SPDownloadStream : NSObject
- (instancetype)initWithURL:(NSString *)url key:(NSString *)key identity:(NSString *)identity;
- (int64_t)open;
- (NSData *)readAt:(int64_t)offset length:(NSUInteger)length;
- (BOOL)close;
@end
