#define RAWGO_GALLERY_TEST 1
#import "../Gallery.m"
#include <assert.h>
@interface QuitProbe:NSObject<NSApplicationDelegate>
@property NSInteger attempts;
@end
@implementation QuitProbe
-(NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)sender{
 self.attempts++;return NSTerminateCancel;
}
@end
static void spin(double sec){[NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:sec]];}
static void snap(NSView *v,NSString *name){
 [v displayIfNeeded];NSBitmapImageRep *rep=[v bitmapImageRepForCachingDisplayInRect:v.bounds];[v cacheDisplayInRect:v.bounds toBitmapImageRep:rep];
 [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]writeToFile:name atomically:YES];
}
int main(int argc,char **argv){@autoreleasepool{
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.GalleryTests"];
 [prefs removePersistentDomainForName:@"local.rawgo.GalleryTests"];
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 [prefs setBool:NO forKey:@"Separate"];[prefs setBool:NO forKey:@"JPEG"];[prefs setBool:NO forKey:@"SendRaw"];[prefs removeObjectForKey:@"Positions"];[prefs removeObjectForKey:@"Hearts"];
 NSRect workArea=NSMakeRect(-1000,40,1000,800);
 assert(!shouldExpandGallery(NSMakeRect(-1000,40,800,800),workArea));
 assert(shouldExpandGallery(NSMakeRect(-1000,40,801,800),workArea));
 assert(!shouldExpandGallery(NSMakeRect(-1000,40,890,710),workArea));
 assert(!shouldExpandGallery(NSMakeRect(-500,40,1000,800),workArea));
 RGWindow *probe=[[RGWindow alloc]initWithContentRect:NSMakeRect(0,0,780,540) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
 NSRect available=NSScreen.mainScreen.visibleFrame;
 NSRect original=NSInsetRect(available,NSWidth(available)*.04,NSHeight(available)*.04);
 [probe setFrame:original display:NO];original=probe.frame;[probe expandOnOpen];
 assert(NSEqualRects(probe.frame,available)&&NSEqualRects(probe.previousFrame,original));
 NSLog(@"Window opening threshold OK");
 Gallery *g=[Gallery new];
 g.cameraVersion=@"19.0 (2794)";[g.window setFrameAutosaveName:@"GalleryTestWindow"];[g.window setContentSize:NSMakeSize(1296,674)];__block NSArray *out=nil;g.sendFiles=^(NSArray *a){out=a;};
 [g start];spin(.2);assert([[g valueForKey:@"panel"] boolValue]);snap(g.window.contentView.superview,@"empty.png");
 [g addFolders:@[[NSURL fileURLWithPath:@(argv[1])]]];spin(1.4);
 NSView *v=g.window.contentView;
 NSArray *list=[g valueForKey:@"items"];NSLog(@"%lu кадр.",list.count);
 NSView *bar=[g valueForKey:@"top"];
 Board *galleryBoard=[g valueForKey:@"board"];
 NSScrollView *galleryScroll=[g valueForKey:@"scroll"];
 assert([[g valueForKey:@"tally"] isHidden]&&[bar isKindOfClass:RGGlassPanel.class]&&[((RGGlassPanel*)bar).blur isKindOfClass:NSVisualEffectView.class]);
 assert(NSMaxY(galleryScroll.frame)==NSHeight(v.bounds));
 NSButton *pin=[g valueForKey:@"pinButton"];
 assert(pin.image&&![[g valueForKey:@"barPinned"] boolValue]);
 assert(fabs(NSMidX(bar.frame)-NSMidX(galleryScroll.frame))<1);
 for(NSNumber *style in @[@1,@2,@0]){
  NSMenuItem *choice=[NSMenuItem new];choice.tag=style.intValue;[g command:choice];
  assert(NSMinY([[[g valueForKey:@"frames"] firstObject] rectValue])==0);
  assert(NSMaxY(galleryScroll.frame)==NSHeight(v.bounds));
 }
 [g revealBar];spin(.25);
 snap(v,@"floating.png");
 [[g valueForKey:@"barTimer"] fire];spin(.3);
 if(!NSPointInRect([bar convertPoint:g.window.mouseLocationOutsideOfEventStream fromView:nil],bar.bounds))assert(bar.alphaValue==0);
 [g revealBar];spin(.3);assert(bar.alphaValue==1);
 [pin performClick:nil];assert([prefs boolForKey:@"GalleryBarPinned"]);
 NSRect firstRect=[[[g valueForKey:@"frames"] firstObject] rectValue];
 assert(NSMaxY([galleryBoard convertRect:firstRect toView:v])<NSMinY(bar.frame));
 NSRect originalBar=bar.frame;
 [galleryBoard scrollPoint:NSMakePoint(0,140)];spin(.15);
 assert(NSMaxY([galleryBoard convertRect:firstRect toView:v])>NSMaxY(bar.frame)&&NSEqualRects(bar.frame,originalBar));
 snap(v,@"underbar.png");
 [galleryBoard scrollPoint:NSZeroPoint];spin(.15);
 assert(NSMaxY([galleryBoard convertRect:firstRect toView:v])<NSMinY(bar.frame));
 snap(v,@"rows.png");snap(v.superview,@"full.png");
 for(NSString *key in @[@"side",@"captionButton",@"pinButton",@"preferences",@"sortButton",@"starFilter",@"compactButton",@"railAdd",@"exifFilter",@"layout",@"pick",@"more"]){
  NSView *button=[g valueForKey:key];NSPoint center=[button convertPoint:NSMakePoint(NSMidX(button.bounds),NSMidY(button.bounds)) toView:v.superview];assert([v.superview hitTest:center]==button);assert(![(RGWindow*)g.window canDragAt:center]);
 }
 [[g valueForKey:@"preferences"] performClick:nil];spin(.15);
 NSPanel *settingsWindow=[g valueForKey:@"settingsPanel"];
 assert(settingsWindow.visible&&settingsWindow.parentWindow==g.window);
 snap(settingsWindow.contentView,@"prefs.png");
 NSEvent *outside=[NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:NSMakePoint(302,200) modifierFlags:0 timestamp:0 windowNumber:g.window.windowNumber context:nil eventNumber:5 clickCount:1 pressure:1];
 [NSApp sendEvent:outside];spin(.1);
 assert(!settingsWindow.visible&&![g valueForKey:@"settingsPanel"]&&![[g valueForKey:@"single"] boolValue]);
 assert(list.count==12);
 RGPhoto *first=list[0];assert(first.others.count==1&&kind(first.url)==1);
 assert(first.bytes&&first.others.firstObject.bytes);
 Tile *pairTile=[g valueForKey:@"tiles"][@0];
 assert([pairTile.toolTip containsString:first.url.lastPathComponent]&&[pairTile.toolTip containsString:first.others.firstObject.url.lastPathComponent]);
 NSButton *captions=[g valueForKey:@"captionButton"];
 assert(captions.image&&pairTile.caption.mode==RGFormats);
 [captions performClick:nil];spin(.2);
 assert(captions.image&&pairTile.caption.mode==RGFiles);
 snap(v,@"files.png");
 NSRect fullLabel=pairTile.caption.frame;
 [pairTile.caption setFrameSize:NSMakeSize(150,45)];
 snap(pairTile.caption,@"two-files.png");
 pairTile.caption.frame=fullLabel;
 [captions performClick:nil];assert(pairTile.caption.mode==RGOnlyPhotos&&pairTile.caption.hidden);
 snap(v,@"only-photos.png");
 [captions performClick:nil];assert(pairTile.caption.mode==RGFormats&&!pairTile.caption.hidden);
 NSLog(@"Thumbnail captions OK");
 NSRect before=g.window.frame;
 assert(g.window.titleVisibility==NSWindowTitleHidden);
 assert([[v registeredDraggedTypes] containsObject:NSPasteboardTypeFileURL]);
 assert([[[g valueForKey:@"cameraLabel"] stringValue] containsString:@"19.0"]);
 assert([(RGWindow*)g.window canDragAt:NSMakePoint(48,NSHeight(g.window.frame)-74)]);
 for(NSView *row in [[g valueForKey:@"folders"] subviews])if([row isKindOfClass:NSButton.class]){
  NSPoint point=[row convertPoint:NSMakePoint(50,20) toView:nil];assert(![(RGWindow*)g.window canDragAt:point]);
 }

 assert(![(NSScrollView*)[g valueForKey:@"scroll"] drawsBackground]);
 for(NSNumber *inset in @[@2,@8,@15]){
  CGFloat d=inset.doubleValue;
  for(CGFloat x=d;x<NSWidth(before);x+=NSWidth(before)-2*d)
   for(CGFloat y=d;y<NSHeight(before);y+=NSHeight(before)-2*d)
    assert(![(RGWindow*)g.window canDragAt:NSMakePoint(x,y)]);
 }
 assert([(RGWindow*)g.window canDragAt:NSMakePoint(100,200)]);
 assert(![(RGWindow*)g.window canDragAt:NSMakePoint(500,200)]);
 assert(![(RGWindow*)g.window canDragAt:NSMakePoint(265,200)]);
 for(int i=0;i<2;i++){
  NSEvent *dbl=[NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:i?NSMakePoint(94,195):NSMakePoint(260,NSHeight(g.window.frame)-12) modifierFlags:0 timestamp:0 windowNumber:g.window.windowNumber context:nil eventNumber:10 clickCount:2 pressure:1];
  [g.window sendEvent:dbl];spin(.4);
  assert(i?NSEqualRects(before,g.window.frame):NSEqualRects(g.window.screen.visibleFrame,g.window.frame));
 }
 NSButton *pick=[g valueForKey:@"pick"];assert(pick.image);
 NSButton *starsButton=[g valueForKey:@"starFilter"];
 assert(starsButton.image&&[[g valueForKey:@"sortButton"] image]);
 [starsButton performClick:nil];assert([[g valueForKey:@"filter"] boolValue]);
 [starsButton performClick:nil];assert(![[g valueForKey:@"filter"] boolValue]);
 assert([[g valueForKey:@"folderTitle"] isHidden]);
[g resizeRail:190];spin(.1);snap(v.superview,@"min.png");[g resizeRail:320];assert(fabs(NSMidX(bar.frame)-NSMidX(galleryScroll.frame))<1);
 NSButton *side=[g valueForKey:@"side"],*settings=[g valueForKey:@"preferences"];
 assert(side.superview==bar&&settings.superview==bar&&NSMidY(side.frame)==NSMidY(settings.frame));
 NSButton *compact=[g valueForKey:@"compactButton"];assert(compact.image&&compact.superview==bar);
 __block BOOL didCompact=NO;g.compactMode=^{didCompact=YES;};
 [compact performClick:nil];assert(didCompact&&!g.window.visible);[g resume];spin(.5);
 [side performClick:nil];assert(!settings.hidden&&!side.hidden&&settings.superview==bar);spin(.2);snap(v.superview,@"collapsed.png");assert(fabs(NSMidX(bar.frame)-NSMidX(galleryScroll.frame))<1);assert(![[g valueForKey:@"tally"] isHidden]);
 NSTextField *folderTitle=[g valueForKey:@"folderTitle"];
 assert(!folderTitle.hidden&&[folderTitle.stringValue isEqual:@"Alps"]);
 NSString *originalRoot=[g valueForKey:@"root"];
 NSString *longPath=@"/tmp/2026 — Зимняя поездка в Альпы — финальный отбор";
 [g setValue:longPath forKey:@"root"];[g.window setContentSize:NSMakeSize(700,465)];[g arrange];
 assert([folderTitle.toolTip isEqual:longPath]&&NSMaxX(folderTitle.frame)<NSMinX([(NSView*)[g valueForKey:@"layout"] frame]));
 assert(NSMinX(bar.frame)>90&&NSMaxX(bar.frame)<=700);
 assert(NSWidth([(NSView*)[g valueForKey:@"slider"] frame])>35);
 snap(v.superview,@"long-folder.png");
 [g setValue:originalRoot forKey:@"root"];[g.window setFrame:before display:YES];[g arrange];
 [side performClick:nil];[g resizeRail:244];
 [g selectMode:nil];[g selectMode:nil];assert([g outgoing].count==12);[g selectMode:nil];assert(![g outgoing].count);
 Tile *held=[g valueForKey:@"tiles"][@0];assert(held);NSEvent *down=[NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:NSMakePoint(388,417) modifierFlags:0 timestamp:0 windowNumber:g.window.windowNumber context:nil eventNumber:20 clickCount:1 pressure:1];
 [held mouseDown:down];assert([g outgoing].count==1);
 [g clicked:held];assert(![[g valueForKey:@"selecting"] boolValue]&&![g valueForKey:@"anchor"]);
 [g clicked:held];assert([[g valueForKey:@"single"] boolValue]);spin(.3);
 NSPoint middle=NSMakePoint(NSMidX(v.bounds),NSMidY(v.bounds));
 NSEvent *right=[NSEvent mouseEventWithType:NSEventTypeRightMouseDown location:middle modifierFlags:0 timestamp:0 windowNumber:g.window.windowNumber context:nil eventNumber:21 clickCount:1 pressure:1];
 [g.window sendEvent:right];assert(![[g valueForKey:@"single"] boolValue]);
 assert(!((RGWindow*)g.window).secondaryClick(middle));
 assert([[[g valueForKey:@"tiles"][@0] menuForEvent:right] numberOfItems]>0);
 NSLog(@"Secondary click and gallery menu OK");
 [g selectMode:nil];Tile *t=[Tile new];t.tag=0;[g clicked:t];t.tag=2;[g clicked:t];[g send:nil];
 assert(out.count==2&&kind(out[0])==1);spin(.2);snap(v,@"selected.png");
 [g openIndex:0];spin(.8);assert(![(NSScrollView*)[g valueForKey:@"scroll"] drawsBackground]);[g exif:nil];spin(.2);snap(v,@"brief.png");
 NSButton *fillButton=[g valueForKey:@"fillButton"];
 assert(!fillButton.hidden&&fillButton.image&&![prefs boolForKey:@"AutoFillPhoto"]);
 assert(viewerScale(NSMakeSize(1600,900),NSMakeSize(1500,1000),YES)>1);
 assert(viewerScale(NSMakeSize(1600,900),NSMakeSize(1000,1500),YES)==.6);
 assert(viewerScale(NSMakeSize(900,1600),NSMakeSize(1000,1500),YES)>1);
 assert(viewerScale(NSMakeSize(1600,900),NSMakeSize(1500,1000),NO)==.9);
 NSImageView *testPhoto=[g valueForKey:@"photo"];
 NSImage *savedImage=testPhoto.image;
 NSSize viewport=galleryScroll.contentSize;
 testPhoto.image=[[NSImage alloc]initWithSize:NSMakeSize(viewport.width*.9,viewport.height)];
 [fillButton performClick:nil];
 assert([prefs boolForKey:@"AutoFillPhoto"]&&fabs(NSWidth(testPhoto.frame)-viewport.width)<1);
 assert(NSMinY(testPhoto.frame)<0&&fabs(NSMidY(testPhoto.frame)-viewport.height/2)<1);
 assert(NSEqualSizes(galleryBoard.frame.size,viewport));
 testPhoto.image=[[NSImage alloc]initWithSize:NSMakeSize(viewport.width*.4,viewport.height)];
 [g fit];assert(NSMinX(testPhoto.frame)>0&&fabs(NSHeight(testPhoto.frame)-viewport.height)<1);
 testPhoto.image=savedImage;
 [fillButton performClick:nil];assert(![prefs boolForKey:@"AutoFillPhoto"]);
 NSButton *scaleButton=[g valueForKey:@"zoomButton"];
 assert([prefs boolForKey:@"ShowExif"]&&[[[g valueForKey:@"info"] title] isEqual:@"EXIF"]);
 assert([scaleButton.title isEqual:@"100%"]);
 [scaleButton performClick:nil];spin(.25);
 assert([scaleButton.title isEqual:@"FIT"]);
 NSView *shownPhoto=[g valueForKey:@"photo"];
 assert(fabs(MAX(NSWidth(shownPhoto.frame),NSHeight(shownPhoto.frame))*g.window.backingScaleFactor-[[g valueForKey:@"sourceEdge"] doubleValue])<1);
 [g magnify:.25 at:NSMakePoint(400,300)];
 assert([scaleButton.title isEqual:@"125%"]);
 RGPill *scalePill=(id)scaleButton;
 scalePill.hovered=YES;assert([scalePill.displayTitle isEqual:@"FIT"]);
 scalePill.hovered=NO;assert([scalePill.displayTitle isEqual:@"125%"]);
 NSEvent *escapeKey=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:g.window.windowNumber context:nil characters:@"\e" charactersIgnoringModifiers:@"\e" isARepeat:NO keyCode:53];
 [g handle:escapeKey];assert([scaleButton.title isEqual:@"100%"]&&[[g valueForKey:@"single"] boolValue]);
 RGInspector *details=[g valueForKey:@"details"];assert(details.rows.count>=3);
 [details togglePlot:nil];spin(.2);snap(v,@"details.png");
 assert(details.autoCompact.image&&details.fieldsButton.image);
 [details.fieldsButton performClick:nil];
 assert(details.choosingFields);snap(v,@"fields.png");
 for(NSView *field in details.body.subviews)if([field.identifier isEqual:@"name"])[(NSButton*)field performClick:nil];
 [g handle:escapeKey];assert(!details.choosingFields);
 assert([compactFields() containsObject:@"name"]);
 NSArray *originalRows=details.rows;
 details.rows=[@[@[@"",@"",@"400",@"iso"],@[@"",@"",@"50 мм",@"focal"],@[@"",@"",@"1/250 с",@"exposure"],@[@"",@"",@"Nikon Z 6",@"camera"]] arrayByAddingObjectsFromArray:originalRows];
 [details render];
 NSMutableArray *labels=[NSMutableArray array];
 for(NSView *part in details.summary.subviews)if([part isKindOfClass:NSTextField.class]){
  NSTextField *label=(NSTextField*)part;
  BOOL heading=labels.count%2==0;
  assert(label.alignment==(heading?NSTextAlignmentLeft:NSTextAlignmentRight));
  assert(label.alphaValue<=.61&&label.alphaValue>.45);
  assert([label.font isEqual:[NSFont systemFontOfSize:heading?10:11 weight:NSFontWeightRegular]]);
  [labels addObject:label.stringValue];
 }
 NSArray *expected=@[RGText(@"Файл"),@"0.dng",RGText(@"Камера"),@"Nikon Z 6",RGText(@"Объектив"),@"50 мм",RGText(@"Экспозиция"),@"1/250 с  ·  ISO 400"];
 assert([labels isEqual:expected]&&details.summary.subviews.count==labels.count+4);
 NSEvent *(^trackingEvent)(NSEventType)=^NSEvent *(NSEventType type){
  return [NSEvent enterExitEventWithType:type location:NSZeroPoint modifierFlags:0 timestamp:0
                             windowNumber:g.window.windowNumber context:nil eventNumber:1 trackingNumber:1 userData:NULL];
 };
 NSRect expanded=details.frame;
 [details.autoCompact performClick:nil];[details mouseExited:trackingEvent(NSEventTypeMouseExited)];
 assert([prefs boolForKey:@"KeepExifExpanded"]);assert(!details.collapseTimer.valid);assert(!details.compact);
 [details.autoCompact performClick:nil];assert(![prefs boolForKey:@"KeepExifExpanded"]);
 [details showCompact:YES];spin(.2);
 assert(details.autoCompact.hidden&&details.fieldsButton.hidden&&details.scroll.hidden&&!details.summary.hidden);
 assert(NSMaxX(details.frame)==NSMaxX(expanded)&&NSHeight(details.frame)<NSHeight(expanded));
 snap(v,@"compact.png");details.rows=originalRows;[details render];
 RGPill *formatsButton=[g valueForKey:@"swap"];
 assert([formatsButton.title isEqual:@"DNG  JPG"]&&[formatsButton.activeFormat isEqual:@"DNG"]);
 [formatsButton performClick:nil];spin(.6);
 assert([formatsButton.title isEqual:@"DNG  JPG"]&&[formatsButton.activeFormat isEqual:@"JPG"]);
 [g send:nil];assert(out.count==1&&kind(out[0])==2);
 [prefs setBool:YES forKey:@"SendRaw"];[g send:nil];assert(kind(out[0])==1);
 assert([details.rows[0][2] isEqual:@"0.jpg"]);
 [details mouseEntered:trackingEvent(NSEventTypeMouseEntered)];assert(!details.autoCompact.hidden&&!details.fieldsButton.hidden&&NSEqualRects(details.frame,expanded));
 [g exif:nil];assert(![prefs boolForKey:@"ShowExif"]);spin(.2);snap(v,@"one.png");NSScrollView *pages=[g valueForKey:@"scroll"];
 [prefs setInteger:0 forKey:@"PageEffect"];
 [g move:1];spin(.3);
 if(!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
  [g transitionPage:-1];
  assert([[(CATransition*)[pages.layer animationForKey:kCATransition] subtype] isEqual:kCATransitionFromLeft]);
  [g transitionPage:1];
  assert([[(CATransition*)[pages.layer animationForKey:kCATransition] subtype] isEqual:kCATransitionFromRight]);
  [prefs setInteger:1 forKey:@"PageEffect"];[g transitionPage:1];
  assert([[(CATransition*)[pages.layer animationForKey:kCATransition] type] isEqual:kCATransitionFade]);
 }
 [prefs setInteger:2 forKey:@"PageEffect"];[g move:-1];[g move:1];spin(.05);
 assert(![pages.layer animationForKey:kCATransition]);[prefs removeObjectForKey:@"PageEffect"];
 NSLog(@"Page effects OK");[g handle:escapeKey];assert(![[g valueForKey:@"single"] boolValue]);[g send:nil];assert(out.count==2);
 [prefs setInteger:1 forKey:@"Theme"];[g theme];[g reset:nil];NSMenuItem *m=[NSMenuItem new];m.tag=1;[g command:m];spin(.6);snap(v,@"grid.png");[g.window setContentSize:NSMakeSize(700,465)];spin(.3);snap(v.superview,@"small.png");[g.window setContentSize:NSMakeSize(1296,674)];
 [g sidebar:nil];[prefs setInteger:0 forKey:@"Theme"];[g theme];m.tag=2;[g command:m];spin(.6);snap(v,@"strip.png");
 NSArray<NSValue*> *columns=[g valueForKey:@"frames"];
 Board *strip=[g valueForKey:@"board"];
 assert(strip.horizontal&&NSWidth(strip.frame)>NSWidth(strip.visibleRect));
 assert(NSMinX(columns[0].rectValue)==NSMinX(columns[1].rectValue));
 assert(NSMinY(columns[1].rectValue)>NSMaxY(columns[0].rectValue));
 assert(NSMinX(columns[2].rectValue)>NSMaxX(columns[0].rectValue));
 assert(fabs(NSMaxY(columns[1].rectValue)+6-NSHeight(strip.visibleRect))<1);
 assert([g indexAt:NSMakePoint(NSMinX(columns[2].rectValue)+1,0)]==2);
 for(int shape=0;shape<3;shape++){
  m.tag=shape;[g command:m];
  NSSlider *control=[g valueForKey:@"slider"];
  [strip scrollPoint:NSZeroPoint];
  control.doubleValue=control.maxValue;[control sendAction:control.action to:control.target];
  NSButton *plus=[g valueForKey:@"larger"];
  [plus sendAction:plus.action to:plus.target];
  assert(control.doubleValue==control.maxValue);
  int previous=1;
  for(NSNumber *n in @[@2,@3,@2,@1]){
   NSButton *button=[g valueForKey:(n.intValue>previous)?@"smaller":@"larger"];
   [button sendAction:button.action to:button.target];
   if(!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
    BOOL animated=NO;
    for(Tile *tile in [[g valueForKey:@"tiles"] allValues])
     if([[tile.layer animationForKey:@"Reflow"] isKindOfClass:CAAnimationGroup.class])animated=YES;
    assert(animated);[CATransaction flush];spin(.04);
   }
   previous=n.intValue;
   NSRect first=columns[0].rectValue;
   for(int j=1;j<=n.intValue;j++){
    NSRect r=columns[j].rectValue;
    BOOL same=shape==2?NSMinX(first)==NSMinX(r):NSMinY(first)==NSMinY(r);
    assert(same==(j<n.intValue));
   }
  }
  spin(.40);[CATransaction flush];
  for(Tile *tile in [[g valueForKey:@"tiles"] allValues])assert(![tile.layer animationForKey:@"Reflow"]);
  control.doubleValue=control.minValue;[control sendAction:control.action to:control.target];
  NSButton *minus=[g valueForKey:@"smaller"];
  [minus sendAction:minus.action to:minus.target];
  assert(control.doubleValue==control.minValue);
  control.doubleValue=165;[control sendAction:control.action to:control.target];
  spin(.26);
  control.doubleValue=174;[control sendAction:control.action to:control.target];
  assert([[g valueForKey:@"fitFraction"] doubleValue]==0);
  spin(.52);
  assert([[g valueForKey:@"fitFraction"] doubleValue]==1);
  if(shape==2)assert(fabs(NSMinY(columns[0].rectValue)-6)<.1);
  else assert(fabs(NSMinX(columns[0].rectValue)-6)<.1);
 }
 [prefs setBool:YES forKey:@"DisableAutoFit"];
 NSSlider *control=[g valueForKey:@"slider"];
 control.doubleValue=185;[control sendAction:control.action to:control.target];
 spin(.5);
 assert([[g valueForKey:@"fitFraction"] doubleValue]==0);
 assert(fabs(NSWidth(columns[0].rectValue)-185)<.01);
 [prefs removeObjectForKey:@"DisableAutoFit"];
 NSLog(@"Horizontal columns, interrupted fit and manual sizing OK");
 // Free size, fixed column count and maximum height must survive switching and reopening.
 m.tag=0;[g command:m];control.doubleValue=232;[g resize:control];
 m.tag=1;[g command:m];control.doubleValue=control.maxValue;[g resize:control];
 [g adjustScale:[g valueForKey:@"smaller"]];
 assert([[g valueForKey:@"stepCount"] intValue]==2);
 m.tag=2;[g command:m];control.doubleValue=control.maxValue;[g resize:control];
 m.tag=0;[g command:m];assert(control.doubleValue==232&& ![[g valueForKey:@"maximumZoom"] boolValue]);
 m.tag=1;[g command:m];assert([[g valueForKey:@"stepCount"] intValue]==2);
 m.tag=2;[g command:m];assert(control.doubleValue==control.maxValue);
 m.tag=4;[g command:m];spin(.6);assert([[g valueForKey:@"items"] count]==13);
 [prefs setBool:YES forKey:@"Separate"];[g scan:YES];spin(.5);assert([[g valueForKey:@"items"] count]==14);
 [g heart:nil];m.tag=3;[g command:m];assert([[g valueForKey:@"items"] count]==1);
 [g save];[g.window orderOut:nil];
 Gallery *reopened=[Gallery new];assert([[reopened valueForKey:@"barPinned"] boolValue]);[reopened start];spin(.6);
 assert([reopened.window.title isEqual:@"Alps"]&&[[reopened valueForKey:@"panel"] boolValue]);
 assert([[reopened valueForKey:@"railWidth"] intValue]==244);
 NSSlider *restored=[reopened valueForKey:@"slider"];
 assert(restored.doubleValue==restored.maxValue);
 m.tag=0;[reopened command:m];assert(restored.doubleValue==232);
 m.tag=1;[reopened command:m];assert([[reopened valueForKey:@"stepCount"] intValue]==2);
 NSLog(@"Independent layout zoom OK");
 NSURL *dir=[NSURL fileURLWithPath:@(argv[1])];
 NSURL *jpg=[dir URLByAppendingPathComponent:@"0.jpg"];
 NSURL *dng=[dir URLByAppendingPathComponent:@"0.dng"];
 [prefs setBool:NO forKey:@"Separate"];[prefs setBool:YES forKey:@"JPEG"];
 NSString *error=nil;
 NSArray *batch=[Gallery expandSelection:@[dir,dng] forEditor:YES error:&error];
 assert(!error&&batch.count==12&&kind(batch[0])==1);
 assert([Gallery expandSelection:@[jpg] forEditor:YES error:&error].count==1);
 [reopened previewFiles:@[dng.URLByResolvingSymlinksInPath]];spin(.8);
 assert([[reopened valueForKey:@"single"] boolValue]&&kind([reopened visibleFile])==1);
 [reopened previewFiles:@[jpg,dng]];spin(.6);
 assert(![[reopened valueForKey:@"single"] boolValue]&&[[reopened valueForKey:@"items"] count]==2);
 // With only two files, the centre of a large window is below the last row.
 [reopened.window setContentSize:NSMakeSize(1250,800)];
 NSSlider *size=[reopened valueForKey:@"slider"];
 Board *canvas=[reopened valueForKey:@"board"];
 NSMenuItem *layoutItem=[NSMenuItem new];
 for(int layout=0;layout<3;layout++){
  layoutItem.tag=layout;[reopened command:layoutItem];
  NSArray<NSValue*> *rects=[reopened valueForKey:@"frames"];
  for(NSNumber *target in @[@120,@420,@120]){
   size.doubleValue=target.doubleValue;[size sendAction:size.action to:size.target];
   assert(fabs([[reopened valueForKey:@"scale"] doubleValue]-target.doubleValue)<.01);
  }
  if(layout!=2){
   assert(size.maxValue>480);
   CGFloat h=NSHeight(rects.firstObject.rectValue);
   size.doubleValue=121;[size sendAction:size.action to:size.target];
   assert(NSHeight(rects.firstObject.rectValue)>h);
   size.doubleValue=size.maxValue;[size sendAction:size.action to:size.target];
   assert(NSMinY(rects[1].rectValue)>NSMaxY(rects[0].rectValue));
   assert(fabs(NSWidth(rects[0].rectValue)+12-NSWidth(canvas.visibleRect))<1);
   [reopened.window setContentSize:NSMakeSize(1450,850)];spin(.05);
   assert(size.doubleValue==size.maxValue);
   assert(fabs(NSWidth(rects[0].rectValue)+12-NSWidth(canvas.visibleRect))<1);
   [reopened.window setContentSize:NSMakeSize(1250,800)];spin(.05);
   size.doubleValue=120;[size sendAction:size.action to:size.target];
  }
  NSRect visible=canvas.visibleRect;
  NSPoint blank=NSMakePoint(NSMaxX(visible)-2,NSMaxY(visible)-2);
  for(NSValue *r in rects)assert(!NSPointInRect(blank,r.rectValue));
  NSPoint point=[canvas convertPoint:blank toView:nil];
  CGFloat original=NSHeight(rects.firstObject.rectValue);
  canvas.pinch(1,point);
  assert(NSHeight(rects.firstObject.rectValue)>original);
  canvas.pinch(-.5,point);
  assert(fabs(NSHeight(rects.firstObject.rectValue)-original)<.1);
 }
 NSLog(@"Slider and empty-space zoom OK");
 NSLog(@"Preview and camera selection OK");
 QuitProbe *quit=[QuitProbe new];NSApp.delegate=quit;
 [g reset:nil];[prefs setBool:YES forKey:@"DisableEscQuit"];
 [g handle:escapeKey];assert(quit.attempts==0);
 [prefs setBool:NO forKey:@"DisableEscQuit"];
 [g setValue:@YES forKey:@"selecting"];[g handle:escapeKey];
 assert(![[g valueForKey:@"selecting"] boolValue]&&quit.attempts==0);
 [g handle:escapeKey];assert(quit.attempts==1);NSApp.delegate=nil;
 NSLog(@"Esc OK");
 NSLog(@"OK");return 0;
}}
