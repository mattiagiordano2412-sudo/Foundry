#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include "native_movie.h"
/* Synthetic 64x64, six HEVC frames and silent 22050Hz mono ALAC. No owner media. */
int main(int argc,char **argv){
 if(argc!=2)return 2;
 assert(usm_native_movie_open(argv[1],32,64,0,0)==NULL);
 USMNativeMovie *src=usm_native_movie_open(argv[1],64,64,22050,1);assert(src);
 uint8_t out[64*64*3/2];int16_t audio[256*2];
 assert(!usm_native_movie_frame(src,out,1));assert(usm_native_movie_audio(src,audio,0)==-1);
 unsigned count=0;while(usm_native_movie_frame(src,out,sizeof out)){count++;assert(count<=6);}assert(count==6);
 unsigned samples=0;int n;while((n=usm_native_movie_audio(src,audio,256))>0){for(int i=0;i<2*n;i++)assert(audio[i]==0);samples+=(unsigned)n;assert(samples<=4410);}assert(n==0&&samples==4410);
 usm_native_movie_close(src);src=usm_native_movie_open(argv[1],64,64,0,0);assert(src);assert(usm_native_movie_audio(src,audio,256)==0);assert(usm_native_movie_frame(src,out,sizeof out));usm_native_movie_close(src);
 puts("Native HEVC/ALAC: six decoded frames and 4410 exact silent PCM frames, disabled audio, wrong-size and buffer guard OK");return 0;
}
