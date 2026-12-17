#include "Version.h"
#include <cassert>
int main(int argc,char**argv){@autoreleasepool{
 assert(shouldOffer(nil,nil));
 assert(!shouldOffer(@"19.0 (2794)",nil));
 assert(!shouldOffer(@"19.0 (2794)",@"19.0"));
 assert(!shouldOffer(@"19.0f2794",@"19.0.0"));
 assert(!shouldOffer(@"19.0.1",@"19.0"));
 assert(shouldOffer(@"18.9",@"18.10"));
 assert(shouldOffer(@"19.0 (2794)",@"19.0.1"));
 assert(!shouldOffer(@"19.10",@"19.9"));
 assert(!shouldOffer(@"unknown",@"19.0"));
 assert(!releaseFromURL([NSURL URLWithString:@"https://other.com/CameraRaw_19_0.dmg"]));
 assert([releaseFromURL([NSURL URLWithString:@"https://download.adobe.com/CameraRaw_19_0_1.dmg"]) isEqual:@"19.0.1"]);
 puts("Version tests OK");
 if(argc>1){
 checkAdobe(^(NSString *v){fprintf(stderr,"Adobe: %s, offer=%d\n",v.UTF8String,shouldOffer(@"19.0 (2794)",v));exit(v?0:1);});
 dispatch_main();
 }
}}
