#import "UpdateCoordinator.h"
#import "UpdateBadge.h"
#import "ShardFetch.h"
#import <Security/Security.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include "update_store.h"
#include "logic_bridge.h"
#include "content_overlay.h"
#include "dispatch_guest.h"
#include "core_startup.h"
#include "dispatch_build_id.h"
#import <CommonCrypto/CommonDigest.h>
extern bool USMVerifySignedPackApple(const uint8_t*,size_t,const uint8_t*,size_t,void*);
@interface USMUpdateCoordinator () <UIDocumentPickerDelegate,NSURLSessionDownloadDelegate> {
 USMUpdateStore store; USMUpdateBadge badge; SecKeyRef key; NSTimeInterval titleSince,trialSince; BOOL prestartReady,contentFault,titleConfirmed,rollbackSaved;
}
@property(nonatomic,weak) UIViewController*controller;
@property(nonatomic,strong) USMUpdateButton*button;
@property(nonatomic,strong) UIButton*advanced;
@property(nonatomic,strong) NSString*defaultEndpoint;
@property(nonatomic,strong) NSString*requestedManifest;
@property(nonatomic,strong) NSURL*externalRoot;
@property(nonatomic,strong) NSURL*gameRoot;
@property(nonatomic,strong) UILabel*patchStatus;
@property(nonatomic) BOOL shardPhase;
@property(nonatomic) BOOL importing;
@property(nonatomic,strong) NSURL*downloadFile;
@property(nonatomic) BOOL downloadRejected;
@property(nonatomic,strong) NSURLSession*session;
@end
static USMUpdateCoordinator *runtimeCoreOwner;
@implementation USMUpdateCoordinator
-(instancetype)initWithController:(UIViewController*)c support:(NSURL*)base {
 if(!(self=[super init]))return nil;
 self.controller=c;
 NSURL *stageRoot=[base URLByAppendingPathComponent:@"ResourceStage" isDirectory:YES];
 (void)usm_content_cleanup(stageRoot.fileSystemRepresentation);
 // Release provisioning must put the pinned DER RSA public key in the signed app bundle.
 NSURL *url=[NSBundle.mainBundle URLForResource:@"usm-update-release-key" withExtension:@"der"];
 NSData *der=url?[NSData dataWithContentsOfURL:url]:nil;
 if(!der.length)return self;
 NSDictionary *attrs=@{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeRSA,(__bridge id)kSecAttrKeyClass:(__bridge id)kSecAttrKeyClassPublic,(__bridge id)kSecAttrKeySizeInBits:@2048};
 key=SecKeyCreateWithData((__bridge CFDataRef)der,(__bridge CFDictionaryRef)attrs,NULL);
 if(!key||SecKeyGetBlockSize(key)!=256)return self;
 NSURL *root=[base URLByAppendingPathComponent:@"USMPatches" isDirectory:YES];
 NSURL *identityURL=[[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"game" isDirectory:YES] URLByAppendingPathComponent:@"USM.exe"];
 NSData *identity=[NSData dataWithContentsOfURL:identityURL options:NSDataReadingMappedIfSafe error:nil];
 if(identity.length&&identity.length<=UINT32_MAX){uint8_t digest[CC_SHA256_DIGEST_LENGTH];CC_SHA256(identity.bytes,(CC_LONG)identity.length,digest);usm_dispatch_set_build_id(digest);}
 NSURL *catalogURL=[NSBundle.mainBundle URLForResource:@"usm-original-catalog" withExtension:@"bin"];
 NSData *catalog=catalogURL?[NSData dataWithContentsOfURL:catalogURL]:nil;
 if(catalog.length)(void)usm_catalog_install(catalog.bytes,catalog.length);
 NSURL *externalRoot=[base URLByAppendingPathComponent:@"ExternalShards" isDirectory:YES];
 self.externalRoot=externalRoot;
 if(!usm_update_store_open(&store,root.fileSystemRepresentation,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)key))return self;
 // The original native game has not started: no renderer or resource reader is active here.
 NSURL *game=[NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:@"game" isDirectory:YES];
 self.gameRoot=game;
 usm_update_bind(&store.selected);
 for(unsigned attempt=0;attempt<2;attempt++){
    BOOL contentOK=usm_content_prepare_scripts(&store.selected.content,game.fileSystemRepresentation,stageRoot.fileSystemRepresentation,&store.selected.scripts);
    BOOL externalOK=contentOK&&usm_external_prestart_scripts(&store.selected.shards,game.fileSystemRepresentation,externalRoot.fileSystemRepresentation,&store.selected.scripts);
    BOOL coreOK=externalOK&&(!store.selected.version||core_prepare_verified(&store.selected));
    if(coreOK){prestartReady=YES;break;}
    (void)core_abort_prestart();usm_external_close();usm_content_close();
    if(!store.candidate||!usm_update_store_reject_candidate(&store))break;
 }
 // A damaged old active pack or I/O failure: stock remains available; never commit the bad candidate.
 if(prestartReady)runtimeCoreOwner=self;
 if(!prestartReady){(void)core_abort_prestart();usm_update_bind(NULL);if(store.selected.version>USM_UPDATE_ABI)rollbackSaved=usm_update_store_mark_rollback(&store);}

 self.button=[[USMUpdateButton alloc]initWithFrame:CGRectZero];self.button.hidden=YES;
 [self.button addTarget:self action:@selector(checkDefault:) forControlEvents:UIControlEventTouchUpInside];
 NSURL *endpointURL=[NSBundle.mainBundle URLForResource:@"usm-update-endpoint" withExtension:@"txt"];
 NSString *endpoint=endpointURL?[NSString stringWithContentsOfURL:endpointURL encoding:NSUTF8StringEncoding error:nil]:nil;
 if(endpoint.length<=2048)self.defaultEndpoint=[endpoint stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
 self.advanced=[UIButton buttonWithType:UIButtonTypeSystem];[self.advanced setTitle:@"⋯" forState:UIControlStateNormal];self.advanced.accessibilityLabel=@"Advanced update options";self.advanced.translatesAutoresizingMaskIntoConstraints=NO;self.advanced.hidden=YES;
 self.advanced.backgroundColor=[UIColor colorWithWhite:0 alpha:.55];self.advanced.layer.cornerRadius=22;[self.advanced addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];
 [c.view addSubview:self.button];[c.view addSubview:self.advanced];UILayoutGuide*safe=c.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[[self.button.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[self.button.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8],[self.advanced.trailingAnchor constraintEqualToAnchor:self.button.leadingAnchor constant:-4],[self.advanced.bottomAnchor constraintEqualToAnchor:self.button.bottomAnchor],[self.advanced.widthAnchor constraintEqualToConstant:44],[self.advanced.heightAnchor constraintEqualToConstant:44]]];
 self.patchStatus=[UILabel new];self.patchStatus.hidden=YES;self.patchStatus.textColor=UIColor.whiteColor;self.patchStatus.backgroundColor=[UIColor colorWithWhite:0 alpha:.72];self.patchStatus.textAlignment=NSTextAlignmentCenter;self.patchStatus.font=[UIFont boldSystemFontOfSize:13];self.patchStatus.numberOfLines=2;self.patchStatus.layer.cornerRadius=8;self.patchStatus.clipsToBounds=YES;self.patchStatus.translatesAutoresizingMaskIntoConstraints=NO;self.patchStatus.accessibilityTraits=UIAccessibilityTraitUpdatesFrequently;
 [c.view addSubview:self.patchStatus];[NSLayoutConstraint activateConstraints:@[[self.patchStatus.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[self.patchStatus.bottomAnchor constraintEqualToAnchor:self.button.topAnchor constant:-5],[self.patchStatus.widthAnchor constraintEqualToConstant:220],[self.patchStatus.heightAnchor constraintGreaterThanOrEqualToConstant:36]]];
 // This offline build knows only the locally staged version, not remote availability.
 badge.state=prestartReady?USM_UPDATE_IDLE:USM_UPDATE_FAILED;[self.button refreshFromBadge:badge];self.button.enabled=YES;self.button.accessibilityValue=self.defaultEndpoint.length?@"Check for signed game data updates":@"Import signed update";
 return self;
}
-(void)dealloc{if(!core_running()){(void)core_abort_prestart();usm_external_close();usm_content_close();usm_update_store_close(&store);}if(key)CFRelease(key);}
-(void)syncTitle:(BOOL)visible {
 if(!self.button)return;
 if(self.importing){self.button.hidden=!visible;self.advanced.hidden=!visible;self.patchStatus.hidden=!visible;return;}
 if((usm_external_failed()||usm_content_failed()||usm_logic_failed()||dispatch_guest_failed()||usm_shader_failed())&&!contentFault){
   contentFault=YES;prestartReady=NO;badge.state=USM_UPDATE_FAILED;
   rollbackSaved=usm_update_store_mark_rollback(&store);
   [self.button refreshFromBadge:badge];self.button.accessibilityValue=rollbackSaved?@"Update fault. Restart to restore the previous release.":@"Update fault. Rollback could not be saved.";
   // Selected data is immutable while the real game runs. The interpreter already falls back to native logic.
 }
 self.button.hidden=!visible;self.advanced.hidden=!visible;
 NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
 if(visible){if(!titleSince)titleSince=now;if(now-titleSince>3.0)titleConfirmed=YES;}else titleSince=0;
 // The entire signed pack, its module and all staged resources were checked before the game started.
 // A pack limited to a later mission may not read its new asset at the title screen.
 // Commit the healthy boot, not a claim that every replacement has been exercised. Runtime faults
 // still trigger durable rollback; manual restore handles issues not observable as VM/I/O faults.
 BOOL trialReady=titleConfirmed&&prestartReady&&!contentFault&&usm_shader_ready();
 if(trialReady){if(!trialSince)trialSince=now;}else trialSince=0;
 if(store.candidate&&prestartReady&&!contentFault&&trialReady&&now-trialSince>3.0&&usm_update_store_boot_good(&store)){
  badge.state=USM_UPDATE_CURRENT;[self.button refreshFromBadge:badge];self.button.enabled=YES;self.button.accessibilityValue=@"Installato; importa un aggiornamento nuovo";
 }
}
-(void)checkDefault:(id)sender {
 if(self.button.hidden||store.candidate||self.importing)return;
 if(self.defaultEndpoint.length)[self startRemote:self.defaultEndpoint];else [self pick:sender];
}
-(void)pick:(id)sender {
 (void)sender;if(self.button.hidden||store.candidate||self.importing)return;
 UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Game updates" message:@"Signed game content and compatible gameplay modules. Native platform changes require an app upgrade." preferredStyle:UIAlertControllerStyleAlert];
 [a addAction:[UIAlertAction actionWithTitle:@"Custom HTTPS URL" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self enterLink];}]];
 [a addAction:[UIAlertAction actionWithTitle:@"Import signed patch" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self importFile];}]];
 if(store.selected.version>USM_UPDATE_ABI&&!store.candidate){
  [a addAction:[UIAlertAction actionWithTitle:@"Restore previous verified version" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){
    (void)x;
    BOOL saved=usm_update_store_mark_rollback(&self->store);
    self->badge.state=saved?USM_UPDATE_STAGED:USM_UPDATE_FAILED;
    [self.button refreshFromBadge:self->badge];
    UIAlertController*r=[UIAlertController alertControllerWithTitle:saved?@"Restore scheduled":@"Restore unavailable" message:saved?@"Close and reopen the game to restore the previous verified update.":@"Nothing changed." preferredStyle:UIAlertControllerStyleAlert];
    [r addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [self.controller presentViewController:r animated:YES completion:nil];
  }]];
 }
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [self.controller presentViewController:a animated:YES completion:nil];
}
-(void)importFile{
 UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeData] asCopy:YES];
 picker.delegate=self;picker.allowsMultipleSelection=NO;[self.controller presentViewController:picker animated:YES completion:nil];
}
-(void)enterLink{
 UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Signed patch URL" message:nil preferredStyle:UIAlertControllerStyleAlert];
 [a addTextFieldWithConfigurationHandler:^(UITextField*f){f.placeholder=@"https://…/release.usmpatch";f.keyboardType=UIKeyboardTypeURL;f.autocapitalizationType=UITextAutocapitalizationTypeNone;}];
 [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
 [a addAction:[UIAlertAction actionWithTitle:@"Check" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[self startRemote:a.textFields.firstObject.text];}]];
 [self.controller presentViewController:a animated:YES completion:nil];
}
/* Utility worker only. Scope preflight to actual requested manifest, not an arbitrary redirect.
 * Local document import can consume verified cached blobs but never initiates a remote fetch. */
-(int)stageVerifiedFD:(int)fd length:(uint64_t)n requestedManifest:(NSString*)requested{
 if(NSThread.isMainThread||fd<0)return 0;
 USMShardFetchContext*fetch=[[USMShardFetchContext alloc]initWithPinnedManifest:self.defaultEndpoint requestedManifest:requested game:self.gameRoot cache:self.externalRoot];
 if(!fetch)return 0;
 __weak USMUpdateCoordinator*weakSelf=self;
 fetch.progress=^(uint64_t received,uint64_t total,uint32_t chunks,uint32_t count,BOOL verifying){
  dispatch_async(dispatch_get_main_queue(),^{
   USMUpdateCoordinator*owner=weakSelf;if(!owner||!owner.importing)return;
   if(!total){owner->badge=(USMUpdateBadge){.state=USM_UPDATE_CHECKING};
    [owner.button refreshFromBadge:owner->badge];
    owner.patchStatus.text=@"Verifico risorse originali";owner.patchStatus.hidden=owner.button.hidden;owner.button.accessibilityValue=owner.patchStatus.text;return;}
   if(!owner.shardPhase){owner.shardPhase=YES;owner->badge=(USMUpdateBadge){.state=USM_UPDATE_DOWNLOADING};}
   (void)usm_update_badge_progress(&owner->badge,received,total);
   [owner.button refreshFromBadge:owner->badge];
   NSString*detail=[NSString stringWithFormat:@"%u/%u blocchi · %.1f/%.1f MB",chunks,count,(double)received/1000000.0,(double)total/1000000.0];
   owner.patchStatus.text=verifying?[NSString stringWithFormat:@"Verifico risorse originali\n%@",detail]:[NSString stringWithFormat:@"Blocchi verificati\n%@",detail];
   owner.patchStatus.hidden=owner.button.hidden;owner.button.accessibilityValue=owner.patchStatus.text;
  });
 };
 usm_update_store_set_preflight(&store,USMShardPreflightApple,(__bridge void*)fetch);
 int result=0;
 @try {result=usm_update_store_check_stage_fd(&store,fd,n);}
 @finally {usm_update_store_set_preflight(&store,NULL,NULL);[fetch cancel];}
 return result;
}
-(void)startRemote:(NSString*)link{
 if(self.importing||store.candidate)return;
 NSURL*u=[NSURL URLWithString:link];if(![u.scheme.lowercaseString isEqualToString:@"https"]||u.user||u.password||!u.host.length){[self finishRemote:0];return;}
 self.requestedManifest=[link copy];
 self.importing=YES;self.button.enabled=NO;self.advanced.enabled=NO;self.downloadFile=nil;self.downloadRejected=NO;self->badge=(USMUpdateBadge){.state=USM_UPDATE_CHECKING};self.shardPhase=NO;self.patchStatus.text=@"Scarico manifesto";self.patchStatus.hidden=self.button.hidden;[self.button refreshFromBadge:self->badge];NSURLSessionConfiguration*c=[NSURLSessionConfiguration ephemeralSessionConfiguration];c.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;c.timeoutIntervalForRequest=20;c.timeoutIntervalForResource=1800;self.session=[NSURLSession sessionWithConfiguration:c delegate:self delegateQueue:NSOperationQueue.mainQueue];[[self.session downloadTaskWithURL:u] resume];
}
-(void)URLSession:(NSURLSession*)s task:(NSURLSessionTask*)t willPerformHTTPRedirection:(NSHTTPURLResponse*)r newRequest:(NSURLRequest*)q completionHandler:(void (^)(NSURLRequest*))done{done(nil);}
-(void)URLSession:(NSURLSession*)s downloadTask:(NSURLSessionDownloadTask*)t didWriteData:(int64_t)written totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected {
 (void)s;(void)written;
 if(total<0||total>USM_UPDATE_MAX_BYTES||expected>USM_UPDATE_MAX_BYTES){
  self.downloadRejected=YES;[t cancel];return;
 }
 self->badge.state=USM_UPDATE_DOWNLOADING;
 if(expected>0)usm_update_badge_progress(&self->badge,total,expected);
 self.patchStatus.text=expected>0?[NSString stringWithFormat:@"Manifesto: %d%%",(int)(100.0*total/expected)]:@"Scarico manifesto";
 [self.button refreshFromBadge:self->badge];
}
-(void)URLSession:(NSURLSession*)s downloadTask:(NSURLSessionDownloadTask*)t didFinishDownloadingToURL:(NSURL*)location {
 (void)s;
 NSNumber *size=nil;NSError*error=nil;
 if(self.downloadRejected||![(id)t.response isKindOfClass:NSHTTPURLResponse.class]||[(NSHTTPURLResponse*)t.response statusCode]!=200
    ||![location getResourceValue:&size forKey:NSURLFileSizeKey error:&error]
    ||size.unsignedLongLongValue==0||size.unsignedLongLongValue>USM_UPDATE_MAX_BYTES){
  self.downloadRejected=YES;return;
 }
 // NSURLSession owns location only while this callback executes. Move it into app-private
 // temporary storage; never retain an unverified download as the active update.
 NSURL*dst=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"USM-download-%@.tmp",NSUUID.UUID.UUIDString]]];
 if(![NSFileManager.defaultManager moveItemAtURL:location toURL:dst error:&error]){
  self.downloadRejected=YES;return;
 }
 self.downloadFile=dst;
}
-(void)URLSession:(NSURLSession*)s task:(NSURLSessionTask*)t didCompleteWithError:(NSError*)error{
 (void)t;
 NSString*requested=self.requestedManifest;self.requestedManifest=nil;
 NSURL*file=self.downloadFile;self.downloadFile=nil;[s finishTasksAndInvalidate];self.session=nil;
 if(error||self.downloadRejected||!file){
  if(file)[NSFileManager.defaultManager removeItemAtURL:file error:nil];
  [self finishRemote:0];return;
 }
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
  @autoreleasepool {
   NSNumber*length=nil;[file getResourceValue:&length forKey:NSURLFileSizeKey error:nil];
   NSFileHandle*f=[NSFileHandle fileHandleForReadingFromURL:file error:nil];
   uint64_t n=length.unsignedLongLongValue;
   int ok=f&&n>0&&n<=USM_UPDATE_MAX_BYTES?[self stageVerifiedFD:f.fileDescriptor length:n requestedManifest:requested]:0;
   [f closeAndReturnError:nil];
   [NSFileManager.defaultManager removeItemAtURL:file error:nil];
   dispatch_async(dispatch_get_main_queue(),^{[self finishRemote:ok];});
  }
 });
}
-(void)finishRemote:(int)ok{
 self.patchStatus.hidden=YES;self.importing=NO;self->badge.state=ok==1?USM_UPDATE_STAGED:ok==2?USM_UPDATE_CURRENT:USM_UPDATE_FAILED;[self.button refreshFromBadge:self->badge];self.button.enabled=YES;self.advanced.enabled=YES;
 UIAlertController*a=[UIAlertController alertControllerWithTitle:ok==1?@"Update staged":ok==2?@"Up to date":@"Update rejected" message:ok==1?@"Close and reopen the game to apply the verified patch.":ok==2?@"Your game data is already up to date.":@"No valid newer compatible patch. Nothing changed." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self.controller presentViewController:a animated:YES completion:nil];
}
-(void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls {
 (void)controller; NSURL*u=urls.firstObject;if(!u)return;
 if(self.importing)return;self.importing=YES;self.button.enabled=NO;
 self.shardPhase=NO;self.patchStatus.text=@"Verifico manifesto";self.patchStatus.hidden=self.button.hidden;
 badge=(USMUpdateBadge){.state=USM_UPDATE_CHECKING};[self.button refreshFromBadge:badge];
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
  BOOL access=[u startAccessingSecurityScopedResource];NSNumber *size=nil;
  [u getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
  unsigned long long total=size.unsignedLongLongValue;BOOL ok=NO;
  if(total>0&&total<=USM_UPDATE_MAX_BYTES){
   NSFileHandle*f=[NSFileHandle fileHandleForReadingFromURL:u error:nil];
   if(f)ok=[self stageVerifiedFD:f.fileDescriptor length:total requestedManifest:nil]==1;
   [f closeAndReturnError:nil];
  }
  if(access)[u stopAccessingSecurityScopedResource];
  dispatch_async(dispatch_get_main_queue(),^{
   self.patchStatus.hidden=YES;self.importing=NO;self->badge.state=ok?USM_UPDATE_STAGED:USM_UPDATE_FAILED;[self.button refreshFromBadge:self->badge];
   self.button.enabled=YES;self.button.accessibilityValue=ok?@"Pacchetto verificato; riapri il gioco per applicarlo":@"Pacchetto non valido";
  });
 });

}
@end
