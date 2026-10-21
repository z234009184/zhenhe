// iOS CADisplayLink在Mac不可创建，测试替代刷新时钟；不替代AVPlayer解码。
#import <Foundation/Foundation.h>
#import <QuartzCore/CoreAnimation.h>
@interface TestDisplayLink : NSObject
@property(nonatomic) NSInteger preferredFramesPerSecond;
@property(nonatomic, readonly) CFTimeInterval timestamp;
@property(nonatomic, strong) id target;
+ (instancetype)displayLinkWithTarget:(id)target selector:(SEL)selector;
- (void)addToRunLoop:(NSRunLoop *)loop forMode:(NSRunLoopMode)mode;
- (void)invalidate;
@end
#define CADisplayLink TestDisplayLink
