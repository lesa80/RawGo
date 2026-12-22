#import "Localization.h"
// RawGo for macOS arm64. Build with build.sh and Adobe Photoshop SDK.
#import <Cocoa/Cocoa.h>
#import <ImageIO/ImageIO.h>
#include <dlfcn.h>
#include <unistd.h>
#include <cstring>
#include <cstdio>
#ifdef RAWGO_TRACE_CAMERA
#define RG_TRACE(...) std::fprintf(stderr, __VA_ARGS__)
#else
#define RG_TRACE(...) ((void)0)
#endif
#include <fcntl.h>
static unsigned char abortCheck(){return 0;}
static void progress(int,int){}

using H=char**;
using Err=int16_t;
struct Storage { char *bytes; int32_t length; };
static H makeH(int32_t n){
 if(n<0||n>268435456)return nullptr;
 auto s=(Storage*)calloc(1,sizeof(Storage));
 if(!s)return nullptr;
 s->bytes=(char*)calloc(n?n:1,1);
 if(!s->bytes){free(s);return nullptr;}
 s->length=n;return &s->bytes;
}
static void freeH(H h){if(h){free(*h);free(h);}}
static int32_t sizeH(H h){return h?((Storage*)h)->length:0;}
static Err resizeH(H h,int32_t n){
 if(!h||n<0||n>268435456)return -108;
 auto p=(char*)realloc(*h,n?n:1);if(!p)return -108;
 *h=p;((Storage*)h)->length=n;return 0;
}
static char* lockH(H h,unsigned char){return h?*h:nullptr;}
static void unlockH(H){}
static void recover(int32_t){}
struct Handles{
 int16_t version=1,count=8;
 decltype(&makeH) create=makeH;
 decltype(&freeH) destroy=freeH;
 decltype(&sizeH) size=sizeH;
 decltype(&resizeH) resize=resizeH;
 decltype(&lockH) lock=lockH;
 decltype(&unlockH) unlock=unlockH;
 decltype(&recover) reclaim=recover;
 decltype(&freeH) regular=freeH;
};
static Handles handles;
static Err getProp(uint32_t sig,uint32_t key,int32_t index,intptr_t *value,H *complexValue){
 RG_TRACE("GetProperty %08x %c%c%c%c [%d]\n",sig,key>>24,key>>16,key>>8,key,index);
 if(sig=='8BIM' && value){
  switch(key){
   case 'vers': *value=26<<16;break;
   case 'UIBR':case 'HLCR':case 'LGTB':case 'SUFZ':*value=0;break;
   case 'zScW':case 'tltp':*value=1;break;
   case 'nuch':*value=3;break;
   default:return -30901;
  }
  RG_TRACE("  simple=%ld\n",(long)*value);
  return 0;
 }

 return -30901;
}
static Err setProp(uint32_t,uint32_t key,int32_t,intptr_t,H){
 RG_TRACE("SetProperty %08x unsupported\n",key);return -30901;
}
struct Properties{
 int16_t version=1,count=2;
 decltype(&getProp) get=getProp;
 decltype(&setProp) set=setProp;
};
static Properties properties;
static Err bufferNew(int32_t n,void**out){
 if(!out||n<=0||n>268435456)return -108;
 *out=malloc(n);return *out?0:-108;
}
static char *bufferLock(void *p,unsigned char){return (char*)p;}
static void bufferUnlock(void*){}
static void bufferFree(void*p){free(p);}
static int32_t space(){return 1<<26;}
struct Buffers{
 int16_t version=2,count=5;
 decltype(&bufferNew) create=bufferNew;
 decltype(&bufferLock) lock=bufferLock;
 decltype(&bufferUnlock) unlock=bufferUnlock;
 decltype(&bufferFree) destroy=bufferFree;
 decltype(&space) available=space;
};
static Buffers buffers;
// Experimental arm64 adapter. Only the observed call shapes are handled.
// The public SDK does not specify the meaning of the four optional arguments.
static int32_t stateBegin(void *ref, uint32_t a,uint32_t b,uint32_t c,void *d){
 RG_TRACE("State[0] ref=%s args=%u,%u,%u,%s\n",ref?"present":"null",a,b,c,d?"present":"null");
 return (a||b||c||d)?-50:0;
}
static int32_t stateEnd(void *ref){
 RG_TRACE("State[1] ref=%s\n",ref?"present":"null");return 0;
}
static const struct {decltype(&stateBegin) first;decltype(&stateEnd) second;} stateApi={stateBegin,stateEnd};
static uint32_t profile='8BIM';
#include "PIFeatureSuite.h"
static SPBoolean featureActive(const char* name){
 RG_TRACE("Feature %s not provided by RawGo\n",name?name:"?");return false;
}
static PSFeatureSuite1 features={featureActive};
static int acquire(const char *name,int version,const void **out){
 if(!name||!out)return -50;
 *out=nullptr;
 if(version==1&&!strcmp(name,kPSFeatureSuite))*out=&features;
 if(version==1 && !strcmp(name,"Photoshop Plugin State Suite for Plug-ins")){
  *out=&stateApi;RG_TRACE("Plugin State v1: experimental adapter\n");return 0;
 }
 if(version==1&&!strcmp(name,"Photoshop Property Suite for Plug-ins"))*out=&properties;
 if(version==1&&!strcmp(name,"Photoshop Handle Suite for Plug-ins"))*out=&handles;
 if(version==2&&!strcmp(name,"Photoshop Buffer Procs for Plug-ins"))*out=&buffers;
 RG_TRACE("AcquireSuite(%s, %d) %s\n",name,version,*out?"OK":"unavailable");
 return *out?0:'S!Fd';
}
static int release(const char*,int){return 0;}
static unsigned char equal(const char*a,const char*b){return a&&b&&!strcmp(a,b);}
static int alloc(size_t n,void**p){*p=malloc(n);return *p?0:-108;}
static int dispose(void*p){free(p);return 0;}
static int resize(void*p,size_t n,void**q){*q=realloc(p,n);return *q?0:-108;}
static int noop(){return 0;}
static struct {decltype(&acquire) a;decltype(&release) r;decltype(&equal) e;decltype(&alloc) m;decltype(&dispose) f;decltype(&resize) b;decltype(&noop) n;} basic={acquire,release,equal,alloc,dispose,resize,noop};
// Partial FormatRecord, native macOS alignment. Unimplemented callbacks remain null.
struct Format {
 int32_t serial;decltype(&abortCheck) abort;decltype(&progress) progressFn;
 int32_t maxData,lo,hi,rl,rh;intptr_t fork,rsrc;void *spec;
 int16_t mode,height,width,depth,planes;int32_t hRes,vRes;
 uint8_t lut[768];void* data;int16_t rect[4],loPlane,hiPlane,colBytes;
 int32_t rowBytes,planeBytes;int16_t map[16];uint8_t transpose,need;
 uint32_t signature;void *host;int16_t modes;H revert;
 decltype(&makeH) newHandle;decltype(&freeH) disposeHandle;
 H imageResources;int32_t resourceSize,monitor[10];void *platform;
 Buffers *buffer;void *resource,*event,*display;Handles *handle;
 uint32_t type;void *color,*advance;Properties *property;void *images;
 int16_t tile[4];void *descriptor;uint8_t *error;int32_t maxValue;
 decltype(&basic) sp;void *ref;int32_t transparent;H icc;
 int32_t iccSize,useICC,lutCount,preferred,convert,size[2],index,alpha,matting;
 void *channels,*document;uint8_t preview;int32_t rotation,host32,plugin32;
 int32_t size32[2],rect32[4];uint32_t requested,value,count;H xmp;
 int32_t skip;uint8_t quick,secondary;uint32_t mask,*flags,presets;
 H names,presetData;uint32_t checksum;void *spec2;uint32_t layer;
 void *layerName,*render,*params;uint8_t smart;void *meta,*finalSpec;
 uint8_t text;void *textDesc;uint8_t divider,group,visible,locked;
 uint32_t blend;uint8_t opacity;H extra;void *specX;
 int16_t hostPosix,pluginPosix;int32_t fd;uint8_t pluginOpensFile,reserve[8191];
};
#ifdef VERIFY_SDK
#include "PIFormat.h"
#define SAME(a,b) static_assert(offsetof(Format,a)==offsetof(FormatRecord,b))
SAME(count,fileCount);SAME(mask,bulkMask);SAME(flags,bulkFlags);SAME(params,bulkParams);SAME(signature,hostSig);SAME(property,propertyProcs);SAME(sp,sSPBasic);
SAME(pluginOpensFile,hostSupportsPluginOpeningFile);SAME(specX,fileSpecX);SAME(fd,posixFileDescriptor);
static_assert(sizeof(Format)>=sizeof(FormatRecord));
#endif
static Format rec{};
#include <vector>
#include <atomic>
static std::atomic<size_t> copiedSamples{0};
static std::vector<unsigned char> raster;
static OSErr advanceImage(){
 auto &r=rec;
 int w=r.plugin32?r.size32[1]:r.width,h=r.plugin32?r.size32[0]:r.height;
 int l=r.plugin32?r.rect32[1]:r.rect[1],t=r.plugin32?r.rect32[0]:r.rect[0];
 int x1=r.plugin32?r.rect32[3]:r.rect[3],y1=r.plugin32?r.rect32[2]:r.rect[2];
 if(x1<=l||y1<=t)return 0;
 if(!r.data||l<0||t<0||x1>w||y1>h||r.loPlane<0||r.hiPlane>=r.planes||r.planes<1||r.planes>8||
    (r.depth!=8&&r.depth!=16&&r.depth!=32)||w>100000||h>100000||r.rowBytes<=0||r.colBytes<=0||r.planeBytes<0)return -50;
 size_t n=r.depth/8,total=size_t(w)*h*r.planes*n;
 if(total>512*1024*1024)return -108;
 if(raster.size()!=total)raster.resize(total);
 copiedSamples+=size_t(x1-l)*(y1-t)*(r.hiPlane-r.loPlane+1);
 for(int y=t;y<y1;y++)for(int x=l;x<x1;x++)for(int p=r.loPlane;p<=r.hiPlane;p++)
 memcpy(raster.data()+((size_t(y)*w+x)*r.planes+p)*n,(char*)r.data+size_t(y-t)*r.rowBytes+size_t(x-l)*r.colBytes+size_t(p-r.loPlane)*r.planeBytes,n);
 return 0;
}

static uint8_t errorText[256];
#include "PIFilter.h"
static ResourceProcs resources={kCurrentResourceProcsVersion,4,
 [](ResType)->int16{return 0;},[](ResType,int16)->Handle{return nullptr;},
 [](ResType,int16){},[](ResType,Handle)->OSErr{return -4;}};
static PIDescriptorParameters params={kCurrentDescriptorParametersVersion,plugInDialogDisplay,plugInDialogRequired,nullptr,nullptr,nullptr};
static PlatformData platform{};
static void notice(NSString* text){
 NSAlert* a=[NSAlert new];a.messageText=@"RawGo";a.informativeText=text;[a runModal];
}
static bool editorShown=false, cameraLoaded=false;
using Entry=void(*)(int16_t,void*,intptr_t*,int16_t*);
// Keep exactly one resource map and one module reference for the app lifetime.
static Entry loadCamera(){
 static Entry entry=nullptr;
 if(entry)return entry;
 NSBundle *bundle=[NSBundle bundleWithPath:@"/Library/Application Support/Adobe/Plug-Ins/CC/File Formats/Camera Raw.plugin"];
 if(!bundle || ![bundle load])return nullptr;
 CFBundleRef cf=CFBundleCreate(NULL,(__bridge CFURLRef)bundle.bundleURL);
 if(!cf)return nullptr;
 auto map=CFBundleOpenBundleResourceMap(cf);
 if(map==-1){CFRelease(cf);return nullptr;}
 auto h=dlopen(bundle.executablePath.fileSystemRepresentation,RTLD_NOW|RTLD_LOCAL);
 if(h)entry=(Entry)dlsym(h,"EntryFM");
 if(!entry){
  if(h)dlclose(h);
  CFBundleCloseBundleResourceMap(cf,map);CFRelease(cf);
 }
 cameraLoaded=entry!=nullptr;return entry;
}
// The editor restores its own saved frame while entering the modal loop.
// Resize only its main panel once, after it has appeared, never Adobe alerts.
static BOOL isCameraEditor(NSWindow *w){
 return [w.title hasPrefix:@"Camera Raw"]&&(w.styleMask&NSWindowStyleMaskResizable)&&
        !w.sheetParent&&(w.visible||w.miniaturized);
}
// The icon artwork occupies about 80% of the Dock tile including its margins.
static NSRect cameraBadgeRect(NSRect tile){
 CGFloat side=MIN(NSWidth(tile),NSHeight(tile));
 return NSMakeRect(NSMaxX(tile)-side*.54,NSMaxY(tile)-side*.24,side*.52,side*.21);
}
@interface RGCameraDockView : NSView
@end
@implementation RGCameraDockView
-(void)drawRect:(NSRect)dirty{
 [NSApp.applicationIconImage drawInRect:self.bounds];
 NSRect badge=cameraBadgeRect(self.bounds);
 CGFloat radius=NSHeight(badge)/2;
 [[NSColor colorWithSRGBRed:1 green:.23 blue:.19 alpha:1]setFill];
 [[NSBezierPath bezierPathWithRoundedRect:badge xRadius:radius yRadius:radius]fill];
 NSString *text=@"PLUG IN";
 NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:NSWidth(badge)*.215 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:NSColor.whiteColor};
 NSSize size=[text sizeWithAttributes:attrs];
 [text drawAtPoint:NSMakePoint(NSMidX(badge)-size.width/2,NSMidY(badge)-size.height/2) withAttributes:attrs];
}
@end
static void showCameraBadge(BOOL visible){
 NSDockTile *tile=NSApp.dockTile;
 if([tile.contentView isKindOfClass:RGCameraDockView.class]==visible)return;
 tile.contentView=visible?[[[RGCameraDockView alloc]initWithFrame:(NSRect){NSZeroPoint,tile.size}]autorelease]:nil;
 [tile display];
}
// Track only interactive editor windows, including while minimized in the Dock.
class CameraDockBadge {
 id opened=nil,closed=nil;
public:
 explicit CameraDockBadge(bool interactive){
  if(!interactive)return;
  __block NSWindow *editor=nil;
  NSNotificationCenter *center=NSNotificationCenter.defaultCenter;
  opened=[center addObserverForName:NSWindowDidBecomeKeyNotification object:nil queue:nil usingBlock:^(NSNotification *note){
   if(isCameraEditor(note.object)){
    editor=note.object;
    showCameraBadge(YES);
   }
  }];
  closed=[center addObserverForName:NSWindowWillCloseNotification object:nil queue:nil usingBlock:^(NSNotification *note){
   if(note.object==editor)showCameraBadge(NO);
  }];
 }
 ~CameraDockBadge(){
  if(!opened)return;
  [NSNotificationCenter.defaultCenter removeObserver:opened];
  [NSNotificationCenter.defaultCenter removeObserver:closed];
  showCameraBadge(NO);
 }
};
static NSTimer *maximizeEditorOnOpen(NSScreen *source){
 NSTimer *timer=[NSTimer timerWithTimeInterval:.10 repeats:YES block:^(NSTimer *timer){
  for(NSWindow *w in NSApp.windows){
   if(!isCameraEditor(w))continue;
   if(w.attachedSheet||(NSApp.modalWindow&&NSApp.modalWindow!=w))continue;
   [timer invalidate];
   if(w.miniaturized)[w deminiaturize:nil];
   NSScreen *screen=[NSScreen.screens containsObject:source]?source:(w.screen?:NSScreen.mainScreen);
   if(screen&&!(w.styleMask&NSWindowStyleMaskFullScreen))
    [w setFrame:screen.visibleFrame display:YES animate:NO];
   [NSApp activateIgnoringOtherApps:YES];
   [w makeKeyAndOrderFront:nil];
   break;
  }
 }];
 [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
 return timer;
}
// Private worker process. Keep the plug-in's ICC profile with the rendered pixels.
static bool writePreview(){
 int w=rec.plugin32?rec.size32[1]:rec.width,h=rec.plugin32?rec.size32[0]:rec.height;
 if(w<=0||h<=0||rec.planes!=3||rec.mode!=3||(rec.depth!=8&&rec.depth!=16)||
    copiedSamples!=size_t(w)*h*3||raster.size()!=size_t(w)*h*3*(rec.depth/8))return false;
 if(rec.depth==16){
  for(size_t i=0;i<raster.size()/2;i++){
   uint16_t value;memcpy(&value,raster.data()+2*i,2);
   raster[i]=MIN(255,(int(value)*255+16384)/32768);
  }
 }
 CGColorSpaceRef cs=nullptr;
 if(rec.icc&&rec.iccSize>0&&rec.iccSize<=sizeH(rec.icc))
  cs=CGColorSpaceCreateWithICCData((CFDataRef)[NSData dataWithBytes:*rec.icc length:rec.iccSize]);
 if(!cs)cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
 auto provider=CGDataProviderCreateWithData(NULL,raster.data(),size_t(w)*h*3,NULL);
 auto image=CGImageCreate(w,h,8,24,w*3,cs,kCGImageAlphaNone,provider,NULL,false,kCGRenderingIntentDefault);
 CGDataProviderRelease(provider);CGColorSpaceRelease(cs);
 if(!image)return false;
 NSMutableData *data=[NSMutableData data];
 auto dest=CGImageDestinationCreateWithData((CFMutableDataRef)data,CFSTR("public.jpeg"),1,NULL);
 bool ok=false;
 if(dest){
  CGImageDestinationAddImage(dest,image,(CFDictionaryRef)@{(id)kCGImageDestinationLossyCompressionQuality:@0.95});
  ok=CGImageDestinationFinalize(dest);CFRelease(dest);
 }
 CGImageRelease(image);
 return ok&&fwrite(data.bytes,1,data.length,stdout)==data.length&&fflush(stdout)==0;
}
static int invoke(NSArray<NSURL*> *inputs,NSScreen *source,bool silent=false){@autoreleasepool{
 copiedSamples=0;editorShown=false;
 auto entry=loadCamera();
 if(!entry)return 3;
 NSURL *input=inputs.firstObject;
 rec={};platform={};memset(errorText,0,sizeof errorText);
 params={kCurrentDescriptorParametersVersion,plugInDialogDisplay,plugInDialogRequired,nullptr,nullptr,nullptr};
 if(silent)params.playInfo=plugInDialogSilent;
 void *block=&rec;
 rec.advance=(void*)advanceImage;rec.platform=&platform;rec.resource=&resources;rec.descriptor=&params;rec.fd=-1;rec.fork=-1;rec.rsrc=-1;rec.abort=abortCheck;rec.progressFn=progress;
 rec.maxData=space();rec.signature=profile;rec.type='TIFF';rec.pluginOpensFile=1;rec.hostPosix=1;rec.host32=1;
 rec.newHandle=makeH;rec.disposeHandle=freeH;rec.buffer=&buffers;rec.handle=&handles;
 rec.property=&properties;rec.sp=&basic;rec.error=errorText;rec.transparent=-1;
 rec.alpha=-1;rec.useICC=1;rec.modes=1<<3;
 RG_TRACE("FormatRecord: SPBasic=%zu POSIX=%zu\n",offsetof(Format,sp),offsetof(Format,fd));
 rec.fd=open(input.fileSystemRepresentation,O_RDONLY);
 if(rec.fd<0)return 9;
 rec.fork=rec.fd;
 NSString *ext=input.pathExtension.lowercaseString;
 rec.type=[ext isEqual:@"dng"]?'DNG ':[ext hasPrefix:@"jp"]?'JPEG':[ext hasPrefix:@"tif"]?'TIFF':0;
 XPlatFileSpec fs={kXPlatFileSpecVersion,(__bridge CFURLRef)input};
 rec.specX=&fs;


 if(!silent)[NSApp activateIgnoringOtherApps:YES];
 id observer=[[NSNotificationCenter defaultCenter] addObserverForName:NSWindowDidBecomeKeyNotification object:nil queue:nil usingBlock:^(NSNotification *n){
 NSWindow *w=n.object; if([w.title containsString:@"Camera Raw"])editorShown=true;
 }];
 CameraDockBadge badge(!silent);
 intptr_t state=0;int16_t result=0;
 NSTimer *maximize=silent?nil:maximizeEditorOnOpen(source);
 if(inputs.count>1){
  std::vector<XPlatFileSpec> specs;
  for(NSURL *url in inputs)specs.push_back({kXPlatFileSpecVersion,(__bridge CFURLRef)url});
  std::vector<uint32_t> flags(inputs.count,0);
  std::vector<Handle> parameters(inputs.count,nullptr);
  rec.specX=specs.data();rec.count=(uint32_t)inputs.count;
  rec.flags=flags.data();rec.params=parameters.data();
  rec.mask=PIFmtBulkInvalPreviewMask|PIFmtBulkInvalMetaMask;
  RG_TRACE("Camera Raw BulkSettings count=%u\n",rec.count);
  entry(formatSelectorBulkSettings,block,&state,&result);
  for(auto handle:parameters)if(handle)freeH((H)handle);
 }else{
 entry(formatSelectorReadPrepare,block,&state,&result);
 if(!result){
  entry(formatSelectorReadStart,block,&state,&result);
  if(!result){
   // ACR may start delivering tiles only inside the first Continue callback.
   if(silent&&!rec.data){
    int w=rec.plugin32?rec.size32[1]:rec.width,h=rec.plugin32?rec.size32[0]:rec.height;
    if(w<=0||h<=0||w>100000||h>100000||rec.planes!=3||(rec.depth!=8&&rec.depth!=16)||
       size_t(w)*h*3*(rec.depth/8)>512*1024*1024)result=-108;
    else{
     raster.resize(size_t(w)*h*3*(rec.depth/8));
     entry(formatSelectorReadContinue,block,&state,&result);
    }
   }
   for(int k=0;!result && k<4096 && rec.data;k++){
    result=advanceImage();if(result)break;
    entry(formatSelectorReadContinue,block,&state,&result);
    if(result)break;
   }
   if(silent&&!result&&(rec.data||!writePreview()))result=-50;
   int16_t finalError=0;
   entry(formatSelectorReadFinish,block,&state,&finalError);
   if(!result)result=finalError;
   if(!silent&&!result)notice(RGText(@"Команда «Открыть» завершила обработку. Передача в Photoshop не поддерживается. Для экспорта используйте «Сохранить изображение» в Camera Raw."));
  }
 }
 }
 [maximize invalidate];
 [[NSNotificationCenter defaultCenter] removeObserver:observer];
 close(rec.fd);
 rec={};
 std::vector<unsigned char>().swap(raster);
 RG_TRACE("Camera Raw result=%d\n",result);
 return result;
}}

#undef RG_TRACE
