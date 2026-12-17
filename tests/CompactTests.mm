#define main rawGoMain
#include "../RawGo.mm"
#undef main
#include <cassert>
@interface CompactProbe:Launcher
@property(nonatomic,copy) NSArray *received;
@end
@implementation CompactProbe
-(void)checkVersion{}
-(void)launchSelection{self.received=selection;[selection removeAllObjects];}
-(void)verify:(NSURL*)dir{
 [self applicationDidFinishLaunching:[NSNotification notificationWithName:NSApplicationDidFinishLaunchingNotification object:NSApp]];
 [self setRelease:@"2.6.23"];
 assert(!browser.availableVersion&&[[browser valueForKey:@"releaseBadge"] isHidden]);
 [self setRelease:@"2.7.0"];
 assert([browser.availableVersion isEqual:@"2.7.0"]&&![[browser valueForKey:@"releaseBadge"] isHidden]);
 [self setRelease:@"2.6.24"];
 assert(!browser.availableVersion&&[[browser valueForKey:@"releaseBadge"] isHidden]);
 [[browser valueForKey:@"compactButton"] performClick:nil];
 assert(compactMode&&!browsing&&win.visible&&!browser.window.visible&&!returnButton.hidden&&history.hidden);
 NSVisualEffectView *galleryGlass=[browser valueForKey:@"material"];
 NSView *galleryWash=[browser valueForKey:@"tint"];
 assert(glass.material==galleryGlass.material&&glass.alphaValue==galleryGlass.alphaValue);
 assert(CGColorEqualToColor(wash.layer.backgroundColor,galleryWash.layer.backgroundColor));
 assert(NSEqualRects(wash.frame,win.contentView.bounds));
 NSView *view=win.contentView;[view displayIfNeeded];
 NSBitmapImageRep *rep=[view bitmapImageRepForCachingDisplayInRect:view.bounds];
 [view cacheDisplayInRect:view.bounds toBitmapImageRep:rep];
 [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@"work/compact-mode.png" atomically:YES];
 [self acceptDrop:@[dir]];
 for(int i=0;i<100&&!self.received.count;i++)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.03]];
 assert(self.received.count==2&&!browser.window.visible&&compactMode);
 [returnButton performClick:nil];
 assert(browsing&&!compactMode&&browser.window.visible&&!win.visible);
 puts("Compact mode OK");
}
@end
int main(int argc,char**argv){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 CompactProbe *p=[CompactProbe new];
 [p verify:[NSURL fileURLWithPath:@(argv[1]) isDirectory:YES]];
}}
