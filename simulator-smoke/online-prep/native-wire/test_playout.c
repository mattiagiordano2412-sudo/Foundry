#include "playout.h"
#include <assert.h>
int main(void){
 static Playout s;
 float root[16]={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1};
 float w[66][16],out[16],bones[66][16];
 for(int i=0;i<66;i++)memcpy(w[i],root,64);
 assert(queue_pose(&s,30000,100,1,root,w));
 root[12]=2;
 for(int i=0;i<66;i++)w[i][12]=2;
 assert(queue_pose(&s,30100,200,3,root,w));
 root[12]=1;
 for(int i=0;i<66;i++)w[i][12]=1;
 assert(queue_pose(&s,30105,150,2,root,w));
 unsigned sample=0;
 assert(present_pose(&s,30175,out,bones,&sample)&&sample==2&&out[12]>1&&out[12]<2);
 assert(fabsf(out[12]-bones[65][12])<.001&&s.reorders==1&&s.blends==1);
 assert(present_pose(&s,30800,out,bones,&sample)&&sample==3&&s.held==1);
 assert(!present_pose(&s,33400,out,bones,&sample)&&s.disconnects==1);
 assert(queue_pose(&s,34000,4100,4,root,w)&&present_pose(&s,34001,out,bones,&sample)&&sample==4);
 puts("Adaptive pose delay, remote clock offset, hold, timeout and resume passed");
}
