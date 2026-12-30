#import <Foundation/Foundation.h>
#include "update_store.h"
/* Worker-thread-only scoped preflight. Pass nil requestedManifest for offline cached import.
 * The pinned manifest endpoint is read exclusively from the initial signed bundle. */
typedef void (^USMShardProgressApple)(uint64_t verified,uint64_t total,uint32_t chunks,uint32_t totalChunks,BOOL verifying);
@interface USMShardFetchContext : NSObject
-(instancetype)initWithPinnedManifest:(NSString*)pinned requestedManifest:(NSString*)requested game:(NSURL*)game cache:(NSURL*)cache;
@property(nonatomic,copy) USMShardProgressApple progress;
-(void)cancel;
@end
bool USMShardPreflightApple(const USMUpdateView*,void*);
