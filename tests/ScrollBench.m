#define main galleryTestsMain
#import "GalleryTests.m"
#undef main
// Measure AppKit layout and display work with a warm cache, excluding GPU presentation.
int main(int argc,char **argv){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.ScrollBench"];
 [prefs removePersistentDomainForName:@"local.rawgo.ScrollBench"];
 Gallery *g=[Gallery new];[g.window setFrameAutosaveName:@""];
 [g.window setContentSize:NSMakeSize(1440,900)];[g start];spin(.1);
 NSImage *sample=decode([NSURL fileURLWithPath:@(argv[1])],960);assert(sample);
 NSMutableArray *photos=[NSMutableArray array];NSCache *cache=[g valueForKey:@"cache"];
 for(int i=0;i<500;i++){
  RGPhoto *p=[RGPhoto new];p.stamp=@(i).stringValue;p.ratio=sample.size.width/sample.size.height;
  p.url=[NSURL fileURLWithPath:[NSString stringWithFormat:@"/sample/%d.jpg",i]];
  [cache setObject:sample forKey:p.stamp];[photos addObject:p];
 }
 Board *canvas=[g valueForKey:@"board"];
 for(int mode=0;mode<3;mode++){
  [g clearTiles];[g setValue:photos forKey:@"items"];[g setValue:@(mode) forKey:@"mode"];
  [g setValue:@160 forKey:@"scale"];[g arrange];[canvas scrollPoint:NSZeroPoint];spin(.1);
  NSMutableArray *times=[NSMutableArray array];double total=0;
  for(int i=1;i<=150;i++)@autoreleasepool{
   double t=CACurrentMediaTime();
   [canvas scrollPoint:mode==2?NSMakePoint(i*18,0):NSMakePoint(0,i*18)];
   [g.window displayIfNeeded];[CATransaction flush];
   double ms=(CACurrentMediaTime()-t)*1000;
   if(i>10){[times addObject:@(ms)];total+=ms;}
   if(i%25==0){
    NSArray *frames=[g valueForKey:@"frames"];NSDictionary *tiles=[g valueForKey:@"tiles"];
    for(int j=0;j<frames.count;j++)if(NSIntersectsRect(canvas.visibleRect,[frames[j] rectValue])){
     Tile *tile=tiles[@(j)];assert(tile&&tile.tag==j&&tile.photo&&tile.layer.contents);
    }
   }
  }
  [times sortUsingSelector:@selector(compare:)];
  NSLog(@"%@ mean %.2f ms median %.2f p95 %.2f",@[@"rows",@"grid",@"strip"][mode],total/times.count,[times[70] doubleValue],[times[133] doubleValue]);
 }
}}
