#define main galleryTestsMain
#import "GalleryTests.m"
#undef main
#include <unistd.h>
int main(int argc,char **argv){@autoreleasepool{
 if(argc==3&&!strcmp(argv[1],"--render-raw")){
  execv(getenv("RG_WORKER"),argv);return 5;
 }
 assert(getenv("RG_TEST_CACHE") && *getenv("RG_TEST_CACHE"));
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.PreviewTests"];
 [prefs removePersistentDomainForName:@"local.rawgo.PreviewTests"];
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 Gallery *g=[Gallery new];g.cameraVersion=NSUUID.UUID.UUIDString;
 [g.window setFrameAutosaveName:@""];
 NSRect available=NSScreen.mainScreen.visibleFrame;
 NSRect gap=available;gap.origin.x+=4;gap.size.width-=4;
 [g.window setFrame:gap display:NO];
 NSURL *u=[NSURL fileURLWithPath:@(argv[1])];
 [g addFolders:@[u.URLByDeletingLastPathComponent]];spin(1);
 NSLog(@"Opened %@ expected %@",NSStringFromRect(g.window.frame),NSStringFromRect(available));
 assert(NSEqualRects(g.window.frame,available));
 for(int n=0;n<150&&![[[g valueForKey:@"tiles"] objectForKey:@0] developed];n++)spin(.1);
 Tile *t=[g valueForKey:@"tiles"][@0];
 NSLog(@"Tile %@ developed %d",NSStringFromSize(t.photo.size),t.developed);
 assert(t.developed&&t.photo.size.width>1000);
 NSString *stamp=rawStamp(u);NSURL *file=previewFile(stamp,g.cameraVersion);
 NSDate *date=[fm attributesOfItemAtPath:file.path error:nil].fileModificationDate;assert(date);
 [g openIndex:0];spin(1);
 PhotoView *photo=[g valueForKey:@"photo"];
 NSLog(@"Photo %@",NSStringFromSize(photo.image.size));
 NSScrollView *scroll=[g valueForKey:@"scroll"];
 int edge=MAX(2048,MAX(scroll.contentSize.width,scroll.contentSize.height)*g.window.backingScaleFactor);
 NSImage *expected=decode(file,edge);
 assert(expected&&NSEqualSizes(photo.image.size,expected.size));
 assert([date isEqual:[fm attributesOfItemAtPath:file.path error:nil].fileModificationDate]);
 NSURL *xmp=[u.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"test.xmp"];
 assert([fm createFileAtPath:xmp.path contents:[NSData data] attributes:nil]);
 assert(![stamp isEqual:rawStamp(u)]);
 [fm removeItemAtURL:file error:nil];
 NSLog(@"RAW preview and cache OK");
 return 0;
}}
