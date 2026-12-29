#import <AudioToolbox/AudioToolbox.h>
#import <AVFAudio/AVFAudio.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>
#include "USMAudio.h"
#include "pcm_ring.h"
#define OUT_BUFFERS 3
struct USMAudio { USMPcmRing ring; AudioQueueRef queue; AudioQueueBufferRef buffers[OUT_BUFFERS]; atomic_bool running; atomic_bool failed; };
static void played(void*ref,AudioQueueRef q,AudioQueueBufferRef b){USMAudio*a=ref;if(!atomic_load_explicit(&a->running,memory_order_acquire))return;
 usm_pcm_read(&a->ring,b->mAudioData);b->mAudioDataByteSize=USM_GRAIN*2*sizeof(int16_t);
 if(AudioQueueEnqueueBuffer(q,b,0,NULL)!=noErr)atomic_store(&a->failed,true);
}
USMAudio*usm_audio_open(void){@autoreleasepool{
 USMAudio*a=calloc(1,sizeof *a);if(!a)return NULL;atomic_init(&a->running,false);atomic_init(&a->failed,false);if(usm_pcm_init(&a->ring)){free(a);return NULL;}
 NSError*error=nil;AVAudioSession*s=AVAudioSession.sharedInstance;if(![s setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault options:0 error:&error]||![s setActive:YES error:&error])goto fail;
 AudioStreamBasicDescription fmt={0};fmt.mSampleRate=48000;fmt.mFormatID=kAudioFormatLinearPCM;fmt.mFormatFlags=kAudioFormatFlagIsSignedInteger|kAudioFormatFlagIsPacked;fmt.mFramesPerPacket=1;fmt.mChannelsPerFrame=2;fmt.mBitsPerChannel=16;fmt.mBytesPerPacket=fmt.mBytesPerFrame=4;
 if(AudioQueueNewOutput(&fmt,played,a,NULL,NULL,0,&a->queue)!=noErr)goto fail;
 for(int i=0;i<OUT_BUFFERS;i++)if(AudioQueueAllocateBuffer(a->queue,USM_GRAIN*2*sizeof(int16_t),&a->buffers[i])!=noErr)goto fail;
 return a;
 fail:if(a->queue)AudioQueueDispose(a->queue,true);usm_pcm_destroy(&a->ring);free(a);return NULL;
}}
bool usm_audio_start(USMAudio*a){if(!a||atomic_load(&a->failed))return false;if(atomic_load(&a->running))return true;
 usm_pcm_set_active(&a->ring,true);atomic_store_explicit(&a->running,true,memory_order_release);
 for(int i=0;i<OUT_BUFFERS;i++){AudioQueueBufferRef b=a->buffers[i];memset(b->mAudioData,0,USM_GRAIN*2*sizeof(int16_t));b->mAudioDataByteSize=USM_GRAIN*2*sizeof(int16_t);if(AudioQueueEnqueueBuffer(a->queue,b,0,NULL)!=noErr)goto fail;}
 if(AudioQueueStart(a->queue,NULL)==noErr)return true;
 fail:atomic_store(&a->running,false);atomic_store(&a->failed,true);AudioQueueStop(a->queue,true);usm_pcm_set_active(&a->ring,false);return false;
}
void usm_audio_pause(USMAudio*a){if(!a)return;atomic_store_explicit(&a->running,false,memory_order_release);usm_pcm_set_active(&a->ring,false);if(AudioQueueStop(a->queue,true)!=noErr)atomic_store(&a->failed,true);}
bool usm_audio_write(USMAudio*a,const int16_t*s,int64_t ns){return a&&atomic_load(&a->running)&&!atomic_load(&a->failed)&&usm_pcm_write(&a->ring,s,ns);}
void usm_audio_close(USMAudio*a){if(!a)return;usm_audio_pause(a);usm_pcm_close(&a->ring);AudioQueueDispose(a->queue,true);usm_pcm_destroy(&a->ring);free(a);}
