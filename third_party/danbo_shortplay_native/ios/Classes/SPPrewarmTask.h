#import <Foundation/Foundation.h>
/// 单次阻塞预热，不创建播放器/解密流；cancel 可从控制队列调用。
@interface SPPrewarmTask : NSObject
- (instancetype)initWithURL:(NSString *)url key:(NSString *)key mode:(NSString *)mode;
- (BOOL)run;
- (void)cancel;
- (NSUInteger)requestCount;
@end
