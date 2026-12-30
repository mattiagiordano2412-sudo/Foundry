#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include "usm_update.h"
#import <CommonCrypto/CommonDigest.h>
/* key context is immutable, pinned by release build. Do not fetch it with the update. */
bool USMVerifySignedPackApple(const uint8_t*p,size_t n,const uint8_t*s,size_t sn,void *keyContext){
 if(!p||!s||!keyContext||sn!=USM_UPDATE_SIG_BYTES)return false;
 SecKeyRef key=(SecKeyRef)keyContext;
 if(SecKeyGetBlockSize(key)!=USM_UPDATE_SIG_BYTES)return false;
 @autoreleasepool {
  /* Hash with fixed chunks; no full-envelope NSData allocation or Java-style copy. */
  CC_SHA256_CTX hash;uint8_t digest[CC_SHA256_DIGEST_LENGTH];
  if(!CC_SHA256_Init(&hash))return false;
  for(size_t at=0;at<n;){size_t z=n-at;if(z>(1u<<20))z=1u<<20;
   if(!CC_SHA256_Update(&hash,p+at,(CC_LONG)z))return false;at+=z;
  }
  if(!CC_SHA256_Final(digest,&hash))return false;
  NSData*data=[NSData dataWithBytes:digest length:sizeof digest];
  NSData*signature=[NSData dataWithBytesNoCopy:(void*)s length:sn freeWhenDone:NO];
  CFErrorRef error=NULL;
  BOOL ok=SecKeyVerifySignature(key,kSecKeyAlgorithmRSASignatureDigestPKCS1v15SHA256,(__bridge CFDataRef)data,(__bridge CFDataRef)signature,&error);
  if(error)CFRelease(error);
  return ok;
 }
}
