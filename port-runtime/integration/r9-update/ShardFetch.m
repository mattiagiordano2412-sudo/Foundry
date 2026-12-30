#import "ShardFetch.h"
#include "shard_url.h"
#include <dispatch/dispatch.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <string.h>
@interface USMShardDownload : NSObject <NSURLSessionDownloadDelegate>
@property(nonatomic,strong) dispatch_semaphore_t done;
@property(nonatomic,strong) NSURL *expectedURL;
@property(nonatomic) uint32_t expectedBytes;
@property(nonatomic) int fd;
@property(nonatomic) BOOL failed;
@property(nonatomic) BOOL abandoned;
@end
@implementation USMShardDownload
-(void)URLSession:(NSURLSession*)s task:(NSURLSessionTask*)t willPerformHTTPRedirection:(NSHTTPURLResponse*)r newRequest:(NSURLRequest*)q completionHandler:(void (^)(NSURLRequest*))done{
 (void)s;(void)t;(void)r;(void)q;@synchronized(self){self.failed=YES;}done(nil);
}
-(void)URLSession:(NSURLSession*)s task:(NSURLSessionTask*)t didReceiveChallenge:(NSURLAuthenticationChallenge*)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential*))done{
 (void)s;(void)t;
 if([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust])done(NSURLSessionAuthChallengePerformDefaultHandling,nil);
 else {@synchronized(self){self.failed=YES;}done(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);}
}
-(void)URLSession:(NSURLSession*)s didReceiveChallenge:(NSURLAuthenticationChallenge*)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential*))done{
 (void)s;
 if([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust])done(NSURLSessionAuthChallengePerformDefaultHandling,nil);
 else {@synchronized(self){self.failed=YES;}done(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);}
}
-(void)URLSession:(NSURLSession*)s downloadTask:(NSURLSessionDownloadTask*)t didWriteData:(int64_t)written totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected{
 (void)s;(void)written;
 if(total<0||total>self.expectedBytes||(expected>=0&&expected!=self.expectedBytes)){
  @synchronized(self){self.failed=YES;}[t cancel];
 }
}
-(void)URLSession:(NSURLSession*)s downloadTask:(NSURLSessionDownloadTask*)t didFinishDownloadingToURL:(NSURL*)location{
 (void)s;
 @synchronized(self){
  if(self.abandoned||self.failed||self.fd>=0){self.failed=YES;return;}
  if(![t.response isKindOfClass:NSHTTPURLResponse.class]||((NSHTTPURLResponse*)t.response).statusCode!=200||
     ![t.response.URL.absoluteString isEqualToString:self.expectedURL.absoluteString]){self.failed=YES;return;}
  int f=open(location.fileSystemRepresentation,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);
  struct stat st;if(f<0||fstat(f,&st)||!S_ISREG(st.st_mode)||st.st_nlink!=1||(uint64_t)st.st_size!=self.expectedBytes){
   if(f>=0)close(f);self.failed=YES;return;
  }
  self.fd=f; // delegate temp pathname may be unlinked after return; FD remains valid.
 }
}
-(void)URLSession:(NSURLSession*)s task:(NSURLSessionTask*)t didCompleteWithError:(NSError*)error{
 (void)s;(void)t;@synchronized(self){if(error)self.failed=YES;if((self.failed||self.abandoned)&&self.fd>=0){close(self.fd);self.fd=-1;}}dispatch_semaphore_signal(self.done);
}
@end
@interface USMShardFetchContext () {
 atomic_bool cancelled;
}
@property(nonatomic,strong) NSString *manifest;
@property(nonatomic,strong) NSURL *game;
@property(nonatomic,strong) NSURL *cache;
@property(nonatomic) NSTimeInterval deadline;
@property(nonatomic) NSTimeInterval lastProgressTime;
@property(nonatomic) BOOL remoteAllowed;
@property(nonatomic) BOOL requestAllowed;
@property(nonatomic,strong) NSURLSessionTask *activeTask;
-(BOOL)fetchDigest:(const char*)digest length:(uint32_t)size fd:(int*)fd;
-(BOOL)report:(uint64_t)verified total:(uint64_t)total chunks:(uint32_t)chunks of:(uint32_t)count verifying:(BOOL)verifying;
@end
@implementation USMShardFetchContext
-(instancetype)initWithPinnedManifest:(NSString*)pinned requestedManifest:(NSString*)requested game:(NSURL*)game cache:(NSURL*)cache{
 if(!(self=[super init]))return nil;
 self.manifest=pinned;self.game=game;self.cache=cache;
 self.remoteAllowed=pinned.length&&requested.length&&[pinned isEqualToString:requested]&&[pinned lengthOfBytesUsingEncoding:NSUTF8StringEncoding]==strlen(pinned.UTF8String)&&[requested lengthOfBytesUsingEncoding:NSUTF8StringEncoding]==strlen(requested.UTF8String)&&usm_shard_endpoint_matches(pinned.UTF8String,requested.UTF8String);
 self.requestAllowed=requested==nil||self.remoteAllowed;
 atomic_init(&cancelled,false);
 self.deadline=NSProcessInfo.processInfo.systemUptime+1800.0;
 return self;
}
-(void)cancel{atomic_store(&cancelled,true);@synchronized(self){[self.activeTask cancel];}}
-(BOOL)report:(uint64_t)verified total:(uint64_t)total chunks:(uint32_t)chunks of:(uint32_t)count verifying:(BOOL)verifying{
 NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
 if(atomic_load(&cancelled)||now>=self.deadline)return NO;
 if(chunks==0||chunks==count||verifying||now-self.lastProgressTime>=0.1){self.lastProgressTime=now;USMShardProgressApple progress=self.progress;if(progress)progress(verified,total,chunks,count,verifying);}return YES;
}
-(BOOL)fetchDigest:(const char*)digest length:(uint32_t)size fd:(int*)fd{
 *fd=-1;if(NSThread.isMainThread||!self.remoteAllowed||atomic_load(&cancelled)||!size||size>USM_RELEASE_MAX_SHARD)return NO;
 char url[2200];if(!usm_shard_url(self.manifest.UTF8String,digest,url,sizeof url))return NO;
 NSURL*u=[NSURL URLWithString:[NSString stringWithUTF8String:url]];
 if(!u||![u.absoluteString isEqualToString:[NSString stringWithUTF8String:url]])return NO;
 for(unsigned retry=0;retry<2;retry++){
  NSTimeInterval left=self.deadline-NSProcessInfo.processInfo.systemUptime;
  if(left<=0||atomic_load(&cancelled))return NO;
  NSTimeInterval limit=MIN(left,90.0);
  USMShardDownload*d=[USMShardDownload new];d.fd=-1;d.done=dispatch_semaphore_create(0);d.expectedURL=u;d.expectedBytes=size;
  NSURLSessionConfiguration*c=[NSURLSessionConfiguration ephemeralSessionConfiguration];
  c.timeoutIntervalForRequest=20;c.timeoutIntervalForResource=limit;c.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;
  c.URLCache=nil;c.HTTPCookieStorage=nil;c.URLCredentialStorage=nil;c.HTTPShouldSetCookies=NO;
  NSOperationQueue*q=[NSOperationQueue new];q.maxConcurrentOperationCount=1;q.qualityOfService=NSQualityOfServiceUtility;
  NSURLSession*s=[NSURLSession sessionWithConfiguration:c delegate:d delegateQueue:q];
  NSMutableURLRequest*r=[NSMutableURLRequest requestWithURL:u];r.HTTPMethod=@"GET";[r setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
  NSURLSessionDownloadTask*t=[s downloadTaskWithRequest:r];
  @synchronized(self){self.activeTask=t;if(atomic_load(&cancelled))[t cancel];else [t resume];}
  long wait=dispatch_semaphore_wait(d.done,dispatch_time(DISPATCH_TIME_NOW,(int64_t)(limit*NSEC_PER_SEC)));
  @synchronized(d){
   if(wait||atomic_load(&cancelled)){d.abandoned=YES;d.failed=YES;}
   if(!d.failed&&d.fd>=0){*fd=d.fd;d.fd=-1;}
   else if(d.fd>=0){close(d.fd);d.fd=-1;}
  }
  if(wait)[t cancel];
  [s invalidateAndCancel];
  @synchronized(self){self.activeTask=nil;}
  if(*fd>=0)return YES;
 }
 return NO;
}
@end
static bool fetch(void*ctx,const char digest[65],uint32_t n,int*fd){
 USMShardFetchContext*c=(__bridge USMShardFetchContext*)ctx;return [c fetchDigest:digest length:n fd:fd];
}
static bool progress(void*ctx,uint64_t verified,uint64_t total,uint32_t chunks,uint32_t count){
 USMShardFetchContext*c=(__bridge USMShardFetchContext*)ctx;return [c report:verified total:total chunks:chunks of:count verifying:NO];
}
bool USMShardPreflightApple(const USMUpdateView*v,void*ctx){
 if(!v)return false;
 if(!v->shards.version&&!v->content.count&&!v->scripts.count)return true;
 if(NSThread.isMainThread||!ctx)return false;
 USMShardFetchContext*c=(__bridge USMShardFetchContext*)ctx;
 if(v->content.count){
  NSURL*resources=[[c.cache URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"ResourceStage" isDirectory:YES];
  if(![c report:0 total:0 chunks:0 of:0 verifying:YES]||!usm_content_preflight_scripts(&v->content,c.game.fileSystemRepresentation,resources.fileSystemRepresentation,&v->scripts))return false;
 }
 if(!v->shards.version)return true;
 if(!c.requestAllowed)return false;
 if(!usm_external_fetch_ex(&v->shards,c.cache.fileSystemRepresentation,fetch,progress,ctx))return false;
 if(![c report:v->shards.total_shards total:v->shards.total_shards chunks:v->shards.blob_count of:v->shards.blob_count verifying:YES])return false;
 return usm_external_ready_scripts(&v->shards,c.game.fileSystemRepresentation,c.cache.fileSystemRepresentation,&v->scripts);
}
