#import <Foundation/Foundation.h>
#include <stdint.h>
#include <stddef.h>
@interface SPHttpOwner : NSObject
- (void)cancel;
- (BOOL)awaitClosed;
- (NSUInteger)requestCount;
@end
FOUNDATION_EXPORT SPHttpOwner *SPRegisterHTTP(NSString *url);
FOUNDATION_EXPORT void SPUnregisterHTTP(NSString *url, SPHttpOwner *owner);
FOUNDATION_EXPORT void SPInstallHTTP(void);
long SPHTTPRange(void *, const char *, uint64_t, uint64_t, uint8_t *, size_t);
void *SPHTTPStreamOpen(void *, const char *, uint64_t);
long SPHTTPStreamRead(void *, void *, uint8_t *, size_t);
void SPHTTPStreamClose(void *, void *);
