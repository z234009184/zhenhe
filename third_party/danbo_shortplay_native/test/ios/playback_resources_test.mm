#import "../../ios/Classes/SPPlaybackResources.h"
#include <cassert>
#include <iostream>
@interface ObservedValue : NSObject
@property(nonatomic) NSInteger value;
@end
@implementation ObservedValue
@end
int main() { @autoreleasepool {
  ObservedValue *object = [ObservedValue new]; SPObserverBag *bag = [SPObserverBag new];
  __block NSUInteger calls = 0;
  [bag observe:object key:@"value" action:^{ calls++; }];
  NSUInteger initial = calls; object.value = 1; assert(calls == initial + 1);
  assert(bag.count == 1); [bag clear]; [bag clear]; object.value = 2;
  assert(calls == initial + 1 && bag.count == 0);
  __block NSUInteger unregisters = 0;
  SPTextureLease *lease = [[SPTextureLease alloc] initWithId:0 unregister:^(int64_t id) { assert(id == 0); unregisters++; }];
  [lease releaseTexture]; [lease releaseTexture]; assert(unregisters == 1 && lease.textureId == -1);
  __block BOOL fail = YES;
  lease = [[SPTextureLease alloc] initWithId:7 unregister:^(int64_t id) {
    if (fail) @throw [NSException exceptionWithName:@"fixture" reason:nil userInfo:nil];
    unregisters++;
  }];
  @try { [lease releaseTexture]; assert(false); } @catch (NSException *) {}
  assert(lease.textureId == 7); fail = NO; [lease releaseTexture];
  assert(unregisters == 2 && lease.textureId == -1);
  std::cout << "iOS KVO 对称移除、纹理幂等释放与失败重试回归通过\n";
} }
