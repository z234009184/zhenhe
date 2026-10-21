#import <Foundation/Foundation.h>
@interface SPObserverBag : NSObject
- (void)observe:(NSObject *)object key:(NSString *)key action:(void (^)(void))action;
- (void)clear;
- (NSUInteger)count;
@end
@interface SPTextureLease : NSObject
@property(nonatomic, readonly) int64_t textureId;
- (instancetype)initWithId:(int64_t)textureId unregister:(void (^)(int64_t))unregister;
- (void)releaseTexture;
@end
