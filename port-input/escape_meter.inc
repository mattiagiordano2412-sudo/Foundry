/* Only exact original alternate-input consumer plus original visible meter
   enable this touch gesture. No artificial success/progress is generated. */
static struct {uint32_t reader,meter;bool read,draw,right;uint64_t epoch,serial,stamp,taps[8];unsigned count;float needle;} ft;
static void ft_clear_locked(void){uint64_t serial=ft.serial;memset(&ft,0,sizeof ft);ft.serial=serial;}
static void ft_publish_locked(void){if(ft.read&&ft.draw&&!ft.epoch){ft.epoch=++ft.serial;ft.stamp=clock_ns();}}
void usm_pad_escape_reader(uint32_t actor,unsigned previous){pthread_mutex_lock(&lock);if(actor&&previous<=2&&touch_mode==USM_TOUCH_WORLD&&!menu_open){if(ft.reader&&ft.reader!=actor)ft_clear_locked();if(!ft.reader)ft.right=previous==1;ft.reader=actor;ft.read=true;ft_publish_locked();}else ft_clear_locked();pthread_mutex_unlock(&lock);}
void usm_pad_escape_draw(uint32_t meter,float value){pthread_mutex_lock(&lock);if(meter&&isfinite(value)&&value>=0&&value<=1&&touch_mode==USM_TOUCH_WORLD&&!menu_open){if(ft.meter&&ft.meter!=meter)ft_clear_locked();ft.meter=meter;ft.draw=true;ft.needle=value;ft_publish_locked();}else ft_clear_locked();pthread_mutex_unlock(&lock);}
static void ft_frame_locked(void){if(!ft.read||!ft.draw)ft_clear_locked();else{ft.stamp=clock_ns();ft.read=ft.draw=false;}}
static uint64_t ft_live_locked(void){uint64_t now=clock_ns();if(ft.epoch&&(!now||now<ft.stamp||now-ft.stamp>EDGE_AGE_NS))ft_clear_locked();return ft.epoch;}
uint64_t usm_pad_escape_target(float *needle){pthread_mutex_lock(&lock);uint64_t tag=ft_live_locked();if(needle)*needle=ft.needle;pthread_mutex_unlock(&lock);return tag;}
bool usm_pad_escape_tap(uint64_t tag){pthread_mutex_lock(&lock);bool ok=tag&&tag==ft_live_locked()&&ft.count<8&&!(held_locked()&(BIT(USM_ZIP)|BIT(USM_SWING)));if(ok)ft.taps[ft.count++]=clock_ns();pthread_mutex_unlock(&lock);return ok;}
static uint64_t ft_sample_locked(uint64_t bits,bool observe){if(!ft_live_locked())return bits;if(bits&(BIT(USM_ZIP)|BIT(USM_SWING))){if(observe){ft.count=0;ft.right=(bits&BIT(USM_ZIP))!=0;}return bits;}if(!ft.count)return bits;if(clock_ns()-ft.taps[0]>EDGE_AGE_NS){ft.count=0;return bits;}uint64_t key=ft.right?BIT(USM_SWING):BIT(USM_ZIP);if(prior_bits&key)return bits;if(observe){ft.right=!ft.right;--ft.count;memmove(ft.taps,ft.taps+1,ft.count*sizeof(uint64_t));}return bits|key;}
