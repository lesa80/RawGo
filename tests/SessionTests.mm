#define main rawGoMain
#include "../RawGo.mm"
#undef main
int main(){ @autoreleasepool{
 [NSApplication sharedApplication];
 if(!validAdobe())return 1;
 auto first=loadCamera();
 if(!first||first!=loadCamera())return 1;
 for(int i=0;i<2;i++){
  rec={};rec.signature=profile;rec.sp=&basic;rec.host32=1;rec.pluginOpensFile=1;
  rec.property=&properties;rec.handle=&handles;rec.buffer=&buffers;rec.advance=(void*)advanceImage;
  intptr_t state=0;int16_t result=0;
  first(formatSelectorReadPrepare,&rec,&state,&result);
  fprintf(stderr,"prepare %d: %d\n",i+1,result);if(result)return 2;
 }
 Launcher *l=[Launcher new];
 if(![l applicationShouldTerminateAfterLastWindowClosed:NSApp]||[l applicationShouldTerminate:NSApp]!=NSTerminateNow)return 3;
 [l applicationWillTerminate:[NSNotification notificationWithName:NSApplicationWillTerminateNotification object:NSApp]];return 4;
}}
