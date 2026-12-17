#define main galleryTestsMain
#import "GalleryTests.m"
#undef main
// No installed app bundle: measure discovery and embedded previews without Adobe rendering.
int main(int argc,char **argv){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.ColdBench"];
 [prefs removePersistentDomainForName:@"local.rawgo.ColdBench"];
 Gallery *g=[Gallery new];[g.window setFrameAutosaveName:@""];
 [g.window setContentSize:NSMakeSize(1440,900)];[g start];spin(.1);
 Board *canvas=[g valueForKey:@"board"];
 double start=CACurrentMediaTime(),first=0,screen=0,ready=0,last=start,worst=0;
 int steps=0,missing=0,visible=0;Tile *initial=nil;
 [g addFolders:@[[NSURL fileURLWithPath:@(argv[1])]]];
 while(CACurrentMediaTime()-start<30)@autoreleasepool{
  spin(.002);
  double now=CACurrentMediaTime(),ms=1000*(now-start);
  NSDictionary *tiles=[g valueForKey:@"tiles"];
  if(!first&&[tiles[@0] photo]){initial=tiles[@0];first=ms;}
  if(first&&!screen){
   BOOL complete=YES;
   for(Tile *tile in tiles.allValues)if(NSIntersectsRect(tile.frame,canvas.visibleRect)&&!tile.photo)complete=NO;
   if(complete)screen=ms;
  }
  if(!ready&&[[g valueForKey:@"items"] count]==600)ready=ms;
  if(screen&&ready&&steps<80&&now-last>=.0083){
   if(steps)worst=MAX(worst,1000*(now-last));
   last=now;steps++;
   [canvas scrollPoint:NSMakePoint(0,steps*320)];
   [g.window displayIfNeeded];[CATransaction flush];
   for(Tile *t in tiles.allValues)if(NSIntersectsRect(t.frame,canvas.visibleRect)){visible++;if(!t.photo)missing++;}
  }
  if(ready&&steps==80)break;
 }
 assert(initial&&ready&&screen&&visible);
 spin(.4);
 for(Tile *t in [[g valueForKey:@"tiles"] allValues])if(NSIntersectsRect(t.frame,canvas.visibleRect))assert(t.photo);
 if(getenv("RG_MIXED")){
  [canvas scrollPoint:NSZeroPoint];spin(.6);
  NSArray *list=[g valueForKey:@"items"];assert([list[0] ratio]<1&&[list[1] ratio]>1);
  assert(NSEqualPoints(canvas.visibleRect.origin,NSZeroPoint));
  NSLog(@"Portrait and landscape OK");
 }
 NSLog(@"first %.1f ms, screen %.1f ms, 600 listed %.1f ms, longest tick %.1f ms, missing %d/%d",first,screen,ready,worst,missing,visible);
}}
