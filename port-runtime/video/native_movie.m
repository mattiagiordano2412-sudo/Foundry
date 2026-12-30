#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <AudioToolbox/AudioToolbox.h>
#include <math.h>
#include <string.h>
#include <stdlib.h>
#include "native_movie.h"

@interface USMNativeMovieState : NSObject
@property(nonatomic,strong) AVAssetReader *videoReader;
@property(nonatomic,strong) AVAssetReaderTrackOutput *videoOutput;
@property(nonatomic,strong) AVAssetReader *audioReader;
@property(nonatomic,strong) AVAssetReaderTrackOutput *audioOutput;
@property(nonatomic,strong) NSData *pending;
@property(nonatomic) NSUInteger pendingFrame;
@property(nonatomic) uint32_t width,height,channels;
@property(nonatomic) BOOL audioEnded;
@property(nonatomic) CMSampleBufferRef firstSample;
@property(nonatomic) uint32_t expectedFrames,decodedFrames;
@end
@implementation USMNativeMovieState
-(void)dealloc{if(_firstSample)CFRelease(_firstSample);}
@end

static USMNativeMovie *open_movie_impl(const char *path,uint32_t w,uint32_t h,uint32_t rate,uint32_t ch,uint32_t frames,uint32_t fpsNum,uint32_t fpsDen) {@autoreleasepool {
 if(!path || !w || !h || (w&1) || (h&1) || w>4096 || h>4096 || ch>2 || (ch && (!rate||rate>192000)))return NULL;
 NSString *filename=[NSString stringWithUTF8String:path]; if(!filename)return NULL;
 AVURLAsset *asset=[AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:filename] options:nil];
 AVAssetTrack *v=[[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];if(!v || (uint32_t)fabs(v.naturalSize.width)!=w || (uint32_t)fabs(v.naturalSize.height)!=h)return NULL;
 if(frames){
  if(!fpsNum||!fpsDen||frames>120000||fpsNum/(double)fpsDen>120.0)return NULL;
  double fps=fpsNum/(double)fpsDen,duration=CMTimeGetSeconds(v.timeRange.duration);
  if(!isfinite(duration)||fabs(duration*fps-frames)>1.01||fabs(v.nominalFrameRate-fps)>0.05)return NULL;
  if(asset.tracks.count!=(ch?2:1)||[asset tracksWithMediaType:AVMediaTypeVideo].count!=1||[asset tracksWithMediaType:AVMediaTypeAudio].count!=(ch?1:0))return NULL;
  if(v.formatDescriptions.count!=1)return NULL;
  FourCharCode codec=CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)v.formatDescriptions.firstObject);
  if(codec!=kCMVideoCodecType_H264&&codec!=kCMVideoCodecType_HEVC)return NULL;
 }
 USMNativeMovieState *s=[USMNativeMovieState new];s.width=w;s.height=h;s.channels=ch;s.expectedFrames=frames;
 NSError *error=nil;s.videoReader=[[AVAssetReader alloc] initWithAsset:asset error:&error];if(!s.videoReader)return NULL;
 s.videoOutput=[[AVAssetReaderTrackOutput alloc] initWithTrack:v outputSettings:@{(__bridge NSString *)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)}];
 s.videoOutput.alwaysCopiesSampleData=NO;
 if(![s.videoReader canAddOutput:s.videoOutput])return NULL;[s.videoReader addOutput:s.videoOutput];
 if(ch){AVAssetTrack *a=[[asset tracksWithMediaType:AVMediaTypeAudio] firstObject];if(!a)return NULL;
  if(frames){if(a.formatDescriptions.count!=1)return NULL;
    CMAudioFormatDescriptionRef d=(__bridge CMAudioFormatDescriptionRef)a.formatDescriptions.firstObject;
    const AudioStreamBasicDescription*desc=CMAudioFormatDescriptionGetStreamBasicDescription(d);
    if(!desc||desc->mSampleRate!=rate||desc->mChannelsPerFrame!=ch||
      (desc->mFormatID!=kAudioFormatAppleLossless&&desc->mFormatID!=kAudioFormatMPEG4AAC&&desc->mFormatID!=kAudioFormatLinearPCM))return NULL;
  }
  s.audioReader=[[AVAssetReader alloc] initWithAsset:asset error:&error];if(!s.audioReader)return NULL;
  s.audioOutput=[[AVAssetReaderTrackOutput alloc] initWithTrack:a outputSettings:@{AVFormatIDKey:@(kAudioFormatLinearPCM), AVSampleRateKey:@(rate), AVNumberOfChannelsKey:@(ch), AVLinearPCMBitDepthKey:@16,AVLinearPCMIsFloatKey:@NO,AVLinearPCMIsBigEndianKey:@NO,AVLinearPCMIsNonInterleaved:@NO}];
  s.audioOutput.alwaysCopiesSampleData=NO;if(![s.audioReader canAddOutput:s.audioOutput])return NULL;[s.audioReader addOutput:s.audioOutput];
  if(![s.audioReader startReading])return NULL;
 }
 if(![s.videoReader startReading]){[s.audioReader cancelReading];return NULL;}
 if(frames){
  CMSampleBufferRef first=[s.videoOutput copyNextSampleBuffer];CVPixelBufferRef pix=first?CMSampleBufferGetImageBuffer(first):NULL;
  if(!pix||CVPixelBufferGetPlaneCount(pix)!=2||CVPixelBufferGetWidth(pix)!=w||CVPixelBufferGetHeight(pix)!=h){if(first)CFRelease(first);[s.videoReader cancelReading];[s.audioReader cancelReading];return NULL;}
  s.firstSample=first;
 }
 return (USMNativeMovie *)CFBridgingRetain(s);
}}
USMNativeMovie *usm_native_movie_open(const char *path,uint32_t w,uint32_t h,uint32_t rate,uint32_t ch){return open_movie_impl(path,w,h,rate,ch,0,0,0);}
USMNativeMovie *usm_native_movie_open_timed(const char *path,uint32_t w,uint32_t h,uint32_t rate,uint32_t ch,uint32_t frames,uint32_t fn,uint32_t fd){if(!frames||!fn||!fd)return NULL;return open_movie_impl(path,w,h,rate,ch,frames,fn,fd);}
bool usm_native_movie_frame(USMNativeMovie *source,uint8_t *dst,size_t cap) {@autoreleasepool {
 if(!source || !dst)return false;USMNativeMovieState *s=(__bridge USMNativeMovieState *)source;
 size_t w=s.width,h=s.height;if(cap<w*h*3/2)return false;
 CMSampleBufferRef sample=s.firstSample;if(sample)s.firstSample=NULL;else sample=[s.videoOutput copyNextSampleBuffer];if(!sample)return false;
 CVPixelBufferRef pix=CMSampleBufferGetImageBuffer(sample);bool ok=false;
 if(pix && CVPixelBufferGetPlaneCount(pix)==2 && CVPixelBufferGetWidth(pix)==w && CVPixelBufferGetHeight(pix)==h && CVPixelBufferLockBaseAddress(pix,kCVPixelBufferLock_ReadOnly)==kCVReturnSuccess){
  const uint8_t *y=CVPixelBufferGetBaseAddressOfPlane(pix,0),*uv=CVPixelBufferGetBaseAddressOfPlane(pix,1);
  size_t ys=CVPixelBufferGetBytesPerRowOfPlane(pix,0),uvs=CVPixelBufferGetBytesPerRowOfPlane(pix,1);
  if(y&&uv&&ys>=w&&uvs>=w){uint8_t *u=dst+w*h,*v=u+w*h/4;for(size_t row=0;row<h;row++)memcpy(dst+row*w,y+row*ys,w);
   for(size_t row=0;row<h/2;row++)for(size_t col=0;col<w/2;col++){u[row*w/2+col]=uv[row*uvs+2*col];v[row*w/2+col]=uv[row*uvs+2*col+1];}ok=true;}
  CVPixelBufferUnlockBaseAddress(pix,kCVPixelBufferLock_ReadOnly);
 }
 CFRelease(sample);
 if(ok&&s.expectedFrames){s.decodedFrames++;if(s.decodedFrames==s.expectedFrames){CMSampleBufferRef extra=[s.videoOutput copyNextSampleBuffer];if(extra){CFRelease(extra);return false;}if(s.videoReader.status==AVAssetReaderStatusFailed)return false;}}
 return ok;
}}
int usm_native_movie_audio(USMNativeMovie *source,int16_t *out,uint32_t max) {@autoreleasepool {
 if(!source || !out || !max || max>16384)return -1;USMNativeMovieState *s=(__bridge USMNativeMovieState *)source;
 if(!s.channels || s.audioEnded)return 0;uint32_t total=0;
 while(total<max){
  if(!s.pending){CMSampleBufferRef sample=[s.audioOutput copyNextSampleBuffer];if(!sample){s.audioEnded=YES;if(s.expectedFrames&&s.audioReader.status==AVAssetReaderStatusFailed)return -1;break;}
   CMBlockBufferRef block=CMSampleBufferGetDataBuffer(sample);size_t frames=CMSampleBufferGetNumSamples(sample);size_t bytes=frames*s.channels*sizeof(int16_t);
   if(!block||!frames||frames>65536||CMBlockBufferGetDataLength(block)!=bytes){CFRelease(sample);return -1;}
   NSMutableData *data=[NSMutableData dataWithLength:bytes];OSStatus status=CMBlockBufferCopyDataBytes(block,0,bytes,data.mutableBytes);CFRelease(sample);if(status!=0)return -1;
   s.pending=data;s.pendingFrame=0;
  }
  NSUInteger frames=s.pending.length/(s.channels*sizeof(int16_t));if(s.pendingFrame>=frames)return -1;
  NSUInteger remain=frames-s.pendingFrame,n=MIN(remain,max-total);const int16_t *in=(const int16_t *)s.pending.bytes+s.pendingFrame*s.channels;
  for(NSUInteger i=0;i<n;i++){out[2*(total+i)]=in[i*s.channels];out[2*(total+i)+1]=s.channels==2?in[i*2+1]:in[i];}
  total+=(uint32_t)n;s.pendingFrame+=n;if(s.pendingFrame==frames){s.pending=nil;s.pendingFrame=0;}
 }
 return (int)total;
}}
void usm_native_movie_close(USMNativeMovie *source){if(!source)return;@autoreleasepool{USMNativeMovieState *s=CFBridgingRelease((CFTypeRef)source);[s.videoReader cancelReading];[s.audioReader cancelReading];}}

