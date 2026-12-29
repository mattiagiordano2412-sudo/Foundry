#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "native_movie.h"
int main(int argc,char **argv){@autoreleasepool{
 if(argc!=2)return 2;NSString *path=[NSString stringWithUTF8String:argv[1]];NSURL *url=[NSURL fileURLWithPath:path];[[NSFileManager defaultManager] removeItemAtURL:url error:nil];
 NSError *error=nil;AVAssetWriter *writer=[[AVAssetWriter alloc]initWithURL:url fileType:AVFileTypeMPEG4 error:&error];assert(writer);
 AVAssetWriterInput *input=[AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo outputSettings:@{AVVideoCodecKey:AVVideoCodecTypeH264,AVVideoWidthKey:@64,AVVideoHeightKey:@64}];
 AVAssetWriterInputPixelBufferAdaptor *adapter=[AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:input sourcePixelBufferAttributes:@{(__bridge NSString *)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),(__bridge NSString *)kCVPixelBufferWidthKey:@64,(__bridge NSString *)kCVPixelBufferHeightKey:@64}];
 assert([writer canAddInput:input]);[writer addInput:input];assert([writer startWriting]);[writer startSessionAtSourceTime:kCMTimeZero];
 for(int frame=0;frame<6;frame++){
  int retry=0;while(!input.readyForMoreMediaData && retry++<1000)[NSThread sleepForTimeInterval:.01];assert(input.readyForMoreMediaData);
  CVPixelBufferRef pix=NULL;assert(CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault,adapter.pixelBufferPool,&pix)==kCVReturnSuccess);assert(pix);
  CVPixelBufferLockBaseAddress(pix,0);uint8_t *base=CVPixelBufferGetBaseAddress(pix);size_t stride=CVPixelBufferGetBytesPerRow(pix);
  for(int y=0;y<64;y++)for(int x=0;x<64;x++){uint8_t *q=base+y*stride+4*x;q[0]=frame*25;q[1]=80;q[2]=180;q[3]=255;}
  CVPixelBufferUnlockBaseAddress(pix,0);assert([adapter appendPixelBuffer:pix withPresentationTime:CMTimeMake(frame,30)]);CVPixelBufferRelease(pix);
 }
 [input markAsFinished];dispatch_semaphore_t sem=dispatch_semaphore_create(0);[writer finishWritingWithCompletionHandler:^{dispatch_semaphore_signal(sem);}];assert(dispatch_semaphore_wait(sem,dispatch_time(DISPATCH_TIME_NOW,30*NSEC_PER_SEC))==0);assert(writer.status==AVAssetWriterStatusCompleted);
 assert(usm_native_movie_open(path.UTF8String,32,64,0,0)==NULL);
 USMNativeMovie *src=usm_native_movie_open(path.UTF8String,64,64,0,0);assert(src);uint8_t out[64*64*3/2];int16_t audio[2];
 assert(usm_native_movie_audio(src,audio,1)==0);assert(!usm_native_movie_frame(src,out,1));
 unsigned count=0;while(usm_native_movie_frame(src,out,sizeof out)){assert(out[0]>16);count++;assert(count<=6);}assert(count==6);usm_native_movie_close(src);puts("native movie bridge: six decoded frames, no audio, wrong-size and buffer guard OK");return 0;
}}
