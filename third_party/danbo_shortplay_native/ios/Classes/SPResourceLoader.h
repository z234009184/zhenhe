#import <AVFoundation/AVFoundation.h>
@interface SPResourceLoader : NSObject <AVAssetResourceLoaderDelegate>
@property(nonatomic, strong, readonly) dispatch_queue_t queue;
- (instancetype)initWithURL:(NSString *)url key:(NSString *)key;
- (void)close:(void (^)(BOOL))completion;
- (NSUInteger)streamCount;
- (NSUInteger)requestCount;
- (NSUInteger)loadingCount;
@end
