#import "SPPlaybackResources.h"
@interface SPObservation : NSObject
@property(nonatomic, strong) NSObject *object;
@property(nonatomic, copy) NSString *key;
@property(atomic, copy) void (^action)(void);
@property(atomic) BOOL armed;
- (void)invalidate;
@end
@implementation SPObservation
- (void)observeValueForKeyPath:(NSString *)key ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
  if (context == (__bridge void *)self) { void (^action)(void) = self.action; if (self.armed && action) action(); }
  else [super observeValueForKeyPath:key ofObject:object change:change context:context];
}
- (void)invalidate {
  if (!self.armed) return;
  [self.object removeObserver:self forKeyPath:self.key context:(__bridge void *)self];
  self.armed = NO; self.action = nil; self.object = nil;
}
- (void)dealloc { [self invalidate]; }
@end
@interface SPObserverBag ()
@property(nonatomic, strong) NSMutableArray<SPObservation *> *entries;
@end
@implementation SPObserverBag
- (instancetype)init { if ((self = [super init])) _entries = [NSMutableArray new]; return self; }
- (void)observe:(NSObject *)object key:(NSString *)key action:(void (^)(void))action {
  SPObservation *entry = [SPObservation new]; entry.object = object; entry.key = key;
  entry.action = action; entry.armed = YES;
  [object addObserver:entry forKeyPath:key options:NSKeyValueObservingOptionInitial | NSKeyValueObservingOptionNew context:(__bridge void *)entry];
  [self.entries addObject:entry];
}
- (void)clear {
  for (SPObservation *entry in self.entries.copy) { [entry invalidate]; [self.entries removeObject:entry]; }
}
- (NSUInteger)count { return self.entries.count; }
- (void)dealloc { [self clear]; }
@end
@interface SPTextureLease ()
@property(nonatomic, copy) void (^unregister)(int64_t);
@property(nonatomic, readwrite) int64_t textureId;
@end
@implementation SPTextureLease
- (instancetype)initWithId:(int64_t)textureId unregister:(void (^)(int64_t))unregister {
  if ((self = [super init])) { _textureId = textureId; _unregister = unregister; } return self;
}
- (void)releaseTexture {
  if (!self.unregister) return;
  self.unregister(self.textureId); self.unregister = nil; self.textureId = -1;
}
@end
