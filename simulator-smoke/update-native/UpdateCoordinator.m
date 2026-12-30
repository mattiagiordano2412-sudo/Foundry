#import "UpdateCoordinator.h"
#import "UpdateBadge.h"
#import <Security/Security.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include "update_store.h"
extern bool USMVerifySignedPackApple(const uint8_t*,size_t,const uint8_t*,size_t,void*);
@interface USMUpdateCoordinator () <UIDocumentPickerDelegate> {
 USMUpdateStore store; USMUpdateBadge badge; SecKeyRef key; NSTimeInterval titleSince;
}
@property(nonatomic,weak) UIViewController*controller;
@property(nonatomic,strong) USMUpdateButton*button;
@property(nonatomic) BOOL importing;
@end
@implementation USMUpdateCoordinator
-(instancetype)initWithController:(UIViewController*)c support:(NSURL*)base {
 if(!(self=[super init]))return nil;
 self.controller=c;
 // Release provisioning must put the pinned DER RSA public key in the signed app bundle.
 NSURL *url=[NSBundle.mainBundle URLForResource:@"usm-update-release-key" withExtension:@"der"];
 NSData *der=url?[NSData dataWithContentsOfURL:url]:nil;
 if(!der.length)return self;
 NSDictionary *attrs=@{(__bridge id)kSecAttrKeyType:(__bridge id)kSecAttrKeyTypeRSA,(__bridge id)kSecAttrKeyClass:(__bridge id)kSecAttrKeyClassPublic,(__bridge id)kSecAttrKeySizeInBits:@2048};
 key=SecKeyCreateWithData((__bridge CFDataRef)der,(__bridge CFDictionaryRef)attrs,NULL);
 if(!key||SecKeyGetBlockSize(key)!=256)return self;
 NSURL *root=[base URLByAppendingPathComponent:@"USMUpdates" isDirectory:YES];
 if(!usm_update_store_open(&store,root.fileSystemRepresentation,USM_UPDATE_ABI,USMVerifySignedPackApple,(void*)key))return self;
 usm_update_bind(&store.selected);
 self.button=[[USMUpdateButton alloc]initWithFrame:CGRectZero];self.button.hidden=YES;
 [self.button addTarget:self action:@selector(pick:) forControlEvents:UIControlEventTouchUpInside];
 [c.view addSubview:self.button];UILayoutGuide*safe=c.view.safeAreaLayoutGuide;
 [NSLayoutConstraint activateConstraints:@[[self.button.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],[self.button.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-8]]];
 // This offline build knows only the locally staged version, not remote availability.
 badge.state=USM_UPDATE_IDLE;[self.button refreshFromBadge:badge];self.button.enabled=YES;self.button.accessibilityValue=@"Importa aggiornamento firmato (servizio remoto non configurato)";
 return self;
}
-(void)dealloc{usm_update_store_close(&store);if(key)CFRelease(key);}
-(void)syncTitle:(BOOL)visible {
 if(!self.button)return;
 self.button.hidden=!visible;
 if(!visible){titleSince=0;return;}
 NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
 if(!titleSince)titleSince=now;
 // Keep candidate uncommitted until stable confirmed title rendered continuously.
 if(store.candidate&&now-titleSince>3.0&&usm_update_store_boot_good(&store)){
  badge.state=USM_UPDATE_CURRENT;[self.button refreshFromBadge:badge];self.button.enabled=YES;self.button.accessibilityValue=@"Installato; importa un aggiornamento nuovo";
 }
}
-(void)pick:(id)sender {
 (void)sender;if(self.button.hidden||store.candidate||self.importing)return;
 UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeData] asCopy:YES];
 picker.delegate=self;picker.allowsMultipleSelection=NO;[self.controller presentViewController:picker animated:YES completion:nil];
}
-(void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls {
 (void)controller; NSURL*u=urls.firstObject;if(!u)return;
 if(self.importing)return;self.importing=YES;self.button.enabled=NO;
 badge=(USMUpdateBadge){.state=USM_UPDATE_CHECKING};[self.button refreshFromBadge:badge];
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
  BOOL access=[u startAccessingSecurityScopedResource];NSNumber *size=nil;
  [u getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
  unsigned long long total=size.unsignedLongLongValue;BOOL ok=NO;
  if(total>0&&total<=USM_UPDATE_MAX_BYTES){
   NSFileHandle*f=[NSFileHandle fileHandleForReadingFromURL:u error:nil];
   NSMutableData*d=[NSMutableData dataWithCapacity:(NSUInteger)MIN(total,1u<<20)];
   if(f){
    NSError*error=nil;
    while(d.length<total){
     NSUInteger want=(NSUInteger)MIN((unsigned long long)(64u<<10),total-d.length);
     NSData*chunk=[f readDataUpToLength:want error:&error];
     if(!chunk.length||error||chunk.length>want)break;
     [d appendData:chunk];
     NSUInteger loaded=d.length;
     dispatch_async(dispatch_get_main_queue(),^{self->badge.state=USM_UPDATE_DOWNLOADING;usm_update_badge_progress(&self->badge,loaded,total);[self.button refreshFromBadge:self->badge];});
    }
    NSData*trailer=[f readDataUpToLength:1 error:&error];
    [f closeAndReturnError:nil];
    if(!error&&d.length==total&&trailer.length==0)ok=usm_update_store_stage(&self->store,d.bytes,d.length);
   }
  }
  if(access)[u stopAccessingSecurityScopedResource];
  dispatch_async(dispatch_get_main_queue(),^{
   self.importing=NO;self->badge.state=ok?USM_UPDATE_STAGED:USM_UPDATE_FAILED;[self.button refreshFromBadge:self->badge];
   self.button.enabled=YES;self.button.accessibilityValue=ok?@"Pacchetto verificato; riapri il gioco per applicarlo":@"Pacchetto non valido";
  });
 });

}
@end
