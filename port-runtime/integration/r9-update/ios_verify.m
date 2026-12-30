#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include "usm_update.h"
/* key context is immutable, pinned by release build. Do not fetch it with the update. */
bool USMVerifySignedPackApple(const uint8_t*p,size_t n,const uint8_t*s,size_t sn,void *keyContext){
 if(!p||!s||!keyContext||sn!=USM_UPDATE_SIG_BYTES)return false;
 SecKeyRef key=(SecKeyRef)keyContext;
 if(SecKeyGetBlockSize(key)!=USM_UPDATE_SIG_BYTES)return false;
 @autoreleasepool {
  NSData*data=[NSData dataWithBytesNoCopy:(void*)p length:n freeWhenDone:NO];
  NSData*signature=[NSData dataWithBytesNoCopy:(void*)s length:sn freeWhenDone:NO];
  CFErrorRef error=NULL;
  BOOL ok=SecKeyVerifySignature(key,kSecKeyAlgorithmRSASignatureMessagePKCS1v15SHA256,(__bridge CFDataRef)data,(__bridge CFDataRef)signature,&error);
  if(error)CFRelease(error);
  return ok;
 }
}
