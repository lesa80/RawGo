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
-(void)checkDock:(NSWindow*)window{
 NSRunLoop *loop=NSRunLoop.currentRunLoop;
 [window makeKeyAndOrderFront:nil];
 for(int attempt=0;attempt<40&&(!NSApp.active||!window.keyWindow||!window.visible);attempt++){
  if(attempt%10==0){[NSApp activateIgnoringOtherApps:YES];[window makeKeyAndOrderFront:nil];}
  [loop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.1]];
 }
 NSLog(@"Dock %@ active %d key %d visible %d",window.title,NSApp.active,window.keyWindow,window.visible);
 assert(NSApp.active&&window.keyWindow&&window.visible);
 assert([self reopenWindow:NSApp]==window);
 [self applicationDidBecomeActive:[NSNotification notificationWithName:NSApplicationDidBecomeActiveNotification object:NSApp]];
 assert(![self applicationShouldHandleReopen:NSApp hasVisibleWindows:YES]);
 assert(!window.miniaturized);
 [loop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.35]];
 assert(![self applicationShouldHandleReopen:NSApp hasVisibleWindows:YES]);
 [loop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.65]];
 assert(window.miniaturized);
 assert(![self applicationShouldHandleReopen:NSApp hasVisibleWindows:NO]);
 [loop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.65]];
 assert(window.visible&&!window.miniaturized);
}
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
 NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
 [defaults setBool:YES forKey:@"DisableGlassBlur"];
 [defaults setInteger:42 forKey:@"GlassBackground"];
 [browser performSelector:@selector(updateGlassPreferences)];
 assert(glass.hidden&&galleryGlass.hidden);
 assert(CGColorEqualToColor(wash.layer.backgroundColor,galleryWash.layer.backgroundColor));
 assert(fabs(CGColorGetAlpha(wash.layer.backgroundColor)-(NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency?1:.58))<.001);
 [defaults removeObjectForKey:@"DisableGlassBlur"];[defaults removeObjectForKey:@"GlassBackground"];
 [browser performSelector:@selector(updateGlassPreferences)];
 assert(glass.hidden==NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency);
 NSView *view=win.contentView;[view displayIfNeeded];
 NSBitmapImageRep *rep=[view bitmapImageRepForCachingDisplayInRect:view.bounds];
 [view cacheDisplayInRect:view.bounds toBitmapImageRep:rep];
 [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[dir.URLByDeletingLastPathComponent.URLByDeletingLastPathComponent.path stringByAppendingPathComponent:@"compact-mode.png"] atomically:YES];
 [self checkDock:win];
 [self acceptDrop:@[dir]];
 for(int i=0;i<100&&!self.received.count;i++)[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.03]];
 assert(self.received.count==2&&!browser.window.visible&&compactMode);
 [returnButton performClick:nil];
 assert(browsing&&!compactMode&&browser.window.visible&&!win.visible);
 [self checkDock:browser.window];
 [browser.window orderOut:nil];editing=YES;
 NSWindow *editor=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,740,480) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskResizable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
 editor.title=@"Camera Raw — test";[editor center];
 assert(!NSApp.dockTile.contentView);
 CameraDockBadge badge(true);
 [self checkDock:editor];
 assert([NSApp.dockTile.contentView isKindOfClass:RGCameraDockView.class]);
 NSRect tile=NSApp.dockTile.contentView.bounds;
 assert(NSWidth(tile)>0&&NSContainsRect(tile,cameraBadgeRect(tile)));
 assert(NSWidth(cameraBadgeRect(tile))<=NSWidth(tile)*.8*2/3);
 editor.releasedWhenClosed=NO;
 [editor close];
 assert(!NSApp.dockTile.contentView);
 editing=NO;
 puts("Compact mode and Dock reopen OK");exit(0);
}
@end
int main(int argc,char**argv){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
 CompactProbe *p=[CompactProbe new];
 NSURL *dir=[NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
 [p performSelector:@selector(verify:) withObject:dir afterDelay:.1];
 [NSApp run];
}}
