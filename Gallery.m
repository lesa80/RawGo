#import "Localization.h"
#import "Gallery.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>
#ifdef RAWGO_GALLERY_TEST
static NSUserDefaults *prefs;
#else
#define prefs NSUserDefaults.standardUserDefaults
#endif
static NSArray<NSString*> *languageCodes(void){
 return @[@"",@"ru",@"en",@"de",@"fr",@"es",@"it",@"sr",@"zh-Hans"];
}
static NSString *resolveLanguage(NSString *choice,NSArray<NSString*> *preferred){
 if(choice.length&&[languageCodes() containsObject:choice])return choice;
 for(NSString *identifier in preferred){
  NSString *base=[NSLocale componentsFromLocaleIdentifier:identifier][NSLocaleLanguageCode];
  if([base isEqual:@"zh"])return @"zh-Hans";
  if(base.length&&[languageCodes() containsObject:base])return base;
 }
 return @"en";
}
static NSString *currentLanguage;
static NSDictionary *translations;
static void loadLanguage(void){
 NSString *code=resolveLanguage([prefs stringForKey:@"RawGoLanguage"],NSLocale.preferredLanguages);
 NSString *path=[NSBundle.mainBundle pathForResource:@"Localizable" ofType:@"strings" inDirectory:[code stringByAppendingString:@".lproj"]];
 NSDictionary *strings=path?[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil].propertyListFromStringsFileFormat:nil;
 @synchronized(Gallery.class){
  translations=strings?:@{};
  currentLanguage=strings?code:@"ru";
 }
}
NSString *RGText(NSString *key){
 static dispatch_once_t once;
 dispatch_once(&once,^{loadLanguage();});
 @synchronized(Gallery.class){return translations[key]?:key;}
}
static NSString *photoCount(NSUInteger n){
 NSString *language;@synchronized(Gallery.class){language=currentLanguage;}
 BOOL slavic=[language isEqual:@"ru"]||[language isEqual:@"sr"];
 BOOL one=slavic?n%10==1&&n%100!=11:n==1||(!n&&[language isEqual:@"fr"]);
 BOOL few=slavic&&n%10>=2&&n%10<=4&&(n%100<12||n%100>14);
 NSString *unit=one?RGText(@"кадр"):few?RGText(@"кадра"):RGText(@"кадров");
 return [NSString stringWithFormat:[language isEqual:@"zh-Hans"]?@"%lu%@":@"%lu %@",n,unit];
}

#define fm NSFileManager.defaultManager
#define R NSMakeRect
static NSString *const rawTypes=@"dng cr2 cr3 crw nef nrw arw sr2 srf raf orf rw2 raw pef srw rwl 3fr iiq mos mef mrw dcr kdc erf fff x3f gpr bay cap r3d";
static int kind(NSURL *u){
 NSString *ext=u.pathExtension.lowercaseString;
 if(!ext.length)return 0;
 if([@[@"jpg",@"jpeg",@"jpe"] containsObject:ext])return 2;
 if([@[@"heic",@"heif",@"png",@"tiff",@"tif"] containsObject:ext])return 3;
 static NSSet *raw;
 static dispatch_once_t once;
 dispatch_once(&once,^{raw=[NSSet setWithArray:[rawTypes componentsSeparatedByString:@" "]];});
 return [raw containsObject:ext]||[[UTType typeWithFilenameExtension:ext] conformsToType:UTTypeRAWImage]?1:0;
}
@interface RGPhoto:NSObject
@property NSURL *url;
@property unsigned long long bytes;
@property(copy) NSArray<RGPhoto*> *others;
-(NSArray<RGPhoto*>*)versions;
-(NSUInteger)indexOfPath:(NSString*)path;
-(BOOL)matchesPaths:(NSSet*)paths;
@property NSDate *modified;
@property double ratio,taken;
@property NSString *stamp;
@end
@implementation RGPhoto
-(NSArray<RGPhoto*>*)versions{return _others.count?[@[self] arrayByAddingObjectsFromArray:_others]:@[self];}
-(NSUInteger)indexOfPath:(NSString*)path{
 if([_url.path isEqual:path])return 0;
 for(NSUInteger i=0;i<_others.count;i++)if([_others[i].url.path isEqual:path])return i+1;
 return NSNotFound;
}
-(BOOL)matchesPaths:(NSSet*)paths{
 if(!paths.count)return NO;
 if([paths containsObject:_url.path])return YES;
 for(RGPhoto *other in _others)if([paths containsObject:other.url.path])return YES;
 return NO;
}
@end
static NSDictionary *properties(NSURL *url){
 CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
 if(!src)return @{};
 NSDictionary *p=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src,0,(__bridge CFDictionaryRef)@{(id)kCGImageSourceShouldCache:@NO}));
 CFRelease(src);return p?:@{};
}
static BOOL hasCameraExif(NSDictionary *meta){
 NSDictionary *exif=meta[(id)kCGImagePropertyExifDictionary];
 NSDictionary *tiff=meta[(id)kCGImagePropertyTIFFDictionary];
 if(![exif isKindOfClass:NSDictionary.class]||!exif.count)return NO;
 for(id value in @[tiff[@"Model"]?:@"",exif[@"LensModel"]?:@""]){
  if([value isKindOfClass:NSString.class]&&[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)return YES;
 }
 // Date, software, GPS and image dimensions alone also occur in screenshots.
 int signals=0;
 for(NSString *key in @[@"ExposureTime",@"FNumber",@"FocalLength",@"ISOSpeedRatings"]){
  id value=exif[key];
  if([value isKindOfClass:NSArray.class])value=[value firstObject];
  if([value respondsToSelector:@selector(doubleValue)]&&[value doubleValue]>0)signals++;
 }
 return signals>=2;
}
static void readDimensions(RGPhoto *p,NSDateFormatter *formatter,NSDictionary *meta){
 double w=[meta[(id)kCGImagePropertyPixelWidth] doubleValue],h=[meta[(id)kCGImagePropertyPixelHeight] doubleValue];
 p.ratio=(w*h>0)?([meta[(id)kCGImagePropertyOrientation] intValue]>=5?h/w:w/h):1.5;
 NSString *date=meta[(id)kCGImagePropertyExifDictionary][(id)kCGImagePropertyExifDateTimeOriginal];
 p.taken=((date?[formatter dateFromString:date]:nil)?:p.modified).timeIntervalSince1970;
}
static void dimensions(RGPhoto *p,NSDateFormatter *formatter){
 readDimensions(p,formatter,properties(p.url));
}
static NSImage *decode(NSURL *url,int limit){
 CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)url,NULL);
 if(!src)return nil;
 NSDictionary *options=@{(id)kCGImageSourceThumbnailMaxPixelSize:@(limit),(id)kCGImageSourceCreateThumbnailWithTransform:@YES,(id)kCGImageSourceCreateThumbnailFromImageIfAbsent:@YES,(id)kCGImageSourceShouldCacheImmediately:@YES};
 CGImageRef img=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)options);
 // Prefer the embedded camera preview. Some DNG variants render black via the system RAW converter.
 if(kind(url)!=1&&(!img||MAX(CGImageGetWidth(img),CGImageGetHeight(img))<limit*.7)){
  NSMutableDictionary *full=options.mutableCopy;
  [full removeObjectForKey:(id)kCGImageSourceCreateThumbnailFromImageIfAbsent];
  full[(id)kCGImageSourceCreateThumbnailFromImageAlways]=@YES;
  CGImageRef large=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)full);
  if(large){if(img)CGImageRelease(img);img=large;}
 }
 CFRelease(src);
 if(!img)return nil;
 NSImage *image=[[NSImage alloc]initWithCGImage:img size:NSMakeSize(CGImageGetWidth(img),CGImageGetHeight(img))];
 CGImageRelease(img);return image;
}
#import "RawPreview.h"
#import "EmbeddedPreview.h"
static NSImage *listPreview(NSURL *url){
 if(kind(url)==1){
  NSImage *quick=quickPreview(url,960);
  if(quick)return quick;
 }
 return decode(url,960);
}
static int formatPriority(NSURL *url,BOOL jpeg){
 int k=kind(url);
 if(k==2)return jpeg?0:2;
 if(k==1)return jpeg+([url.pathExtension.lowercaseString isEqual:@"dng"]?1:0);
 return 3;
}
static NSArray *grouped(NSArray<RGPhoto*> *files,BOOL merge,BOOL jpeg){
 NSMutableDictionary *groups=[NSMutableDictionary dictionary];
 for(RGPhoto *p in files){
  p.others=nil;
  if(!merge)continue;
  NSString *key=p.url.path.stringByDeletingPathExtension;
  if(!groups[key])groups[key]=[NSMutableArray array];
  [groups[key] addObject:p];
 }
 if(!merge)return files;
 NSMutableArray *out=[NSMutableArray arrayWithCapacity:groups.count];
 NSMutableSet *seen=[NSMutableSet set];
 for(RGPhoto *file in files){
  NSString *key=file.url.path.stringByDeletingPathExtension;
  if([seen containsObject:key])continue;
  [seen addObject:key];
  NSMutableArray<RGPhoto*> *versions=groups[key];
  if(versions.count>1){
   [versions sortUsingComparator:^NSComparisonResult(RGPhoto *a,RGPhoto *b){
    int diff=formatPriority(a.url,jpeg)-formatPriority(b.url,jpeg);
    if(diff)return diff<0?NSOrderedAscending:NSOrderedDescending;
    return [a.url.lastPathComponent compare:b.url.lastPathComponent];
   }];
   versions.firstObject.others=[versions subarrayWithRange:NSMakeRange(1,versions.count-1)];
  }
  [out addObject:versions.firstObject];
 }
 return out;
}
static BOOL sameVersions(RGPhoto *a,RGPhoto *b){
 if(![a.stamp isEqual:b.stamp]||a.others.count!=b.others.count)return NO;
 for(NSUInteger i=0;i<a.others.count;i++){
  RGPhoto *x=a.others[i],*y=b.others[i];
  if(x.bytes!=y.bytes||![x.stamp isEqual:y.stamp])return NO;
 }
 return YES;
}
@interface RGPrimary:NSButton
@end
@implementation RGPrimary
-(void)drawRect:(NSRect)r{
 [(self.highlighted?NSColor.whiteColor:NSColor.controlAccentColor) setFill];
 [[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,1,1) xRadius:20 yRadius:20]fill];
 NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:self.highlighted?NSColor.blackColor:RGAccentText()};
 NSSize sz=[self.title sizeWithAttributes:attrs];
 [self.title drawAtPoint:NSMakePoint((NSWidth(self.bounds)-sz.width)/2,(NSHeight(self.bounds)-sz.height)/2) withAttributes:attrs];
}
@end
static NSColor *ink(int value){
 return [NSColor colorWithSRGBRed:(value>>16)/255. green:((value>>8)&255)/255. blue:(value&255)/255. alpha:1];
}
static BOOL dark(NSView *v){
 return [[v.effectiveAppearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua];
}
@interface RGSettingsSwitch:NSButton
@end
@implementation RGSettingsSwitch
-(instancetype)initWithFrame:(NSRect)frame{
 if(!(self=[super initWithFrame:frame]))return nil;
 [self setButtonType:NSButtonTypeSwitch];self.title=@"";self.bordered=NO;
 self.accessibilitySubrole=NSAccessibilitySwitchSubrole;
 return self;
}
-(void)drawRect:(NSRect)dirty{
 BOOL on=self.state==NSControlStateValueOn;
 NSRect track=NSInsetRect(self.bounds,0,2);
 NSColor *fill=on?NSColor.controlAccentColor:[NSColor colorWithWhite:dark(self)?1:0 alpha:.2];
 [(self.highlighted?[fill blendedColorWithFraction:.14 ofColor:NSColor.blackColor]:fill) setFill];
 [[NSBezierPath bezierPathWithRoundedRect:track xRadius:12 yRadius:12]fill];
 CGFloat x=on?NSMaxX(track)-23:NSMinX(track)+3;
 NSBezierPath *thumb=[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x,NSMidY(track)-10,20,20)];
 [NSColor.whiteColor setFill];[thumb fill];
 [[NSColor colorWithWhite:0 alpha:.12]setStroke];[thumb stroke];
}
@end
@interface RGSizeSlider:NSSlider
@end
@implementation RGSizeSlider
-(void)drawRect:(NSRect)r{
 CGFloat y=NSMidY(self.bounds),x=9+(NSWidth(self.bounds)-18)*(self.doubleValue-self.minValue)/(self.maxValue-self.minValue);
 [[NSColor colorWithWhite:.55 alpha:.42]setFill];
 [[NSBezierPath bezierPathWithRoundedRect:R(8,y-2,NSWidth(self.bounds)-16,4) xRadius:2 yRadius:2]fill];
 [NSColor.controlAccentColor setFill];[[NSBezierPath bezierPathWithRoundedRect:R(8,y-2,x-8,4) xRadius:2 yRadius:2]fill];
 [[NSColor colorWithWhite:0 alpha:.15]setFill];[[NSBezierPath bezierPathWithOvalInRect:R(x-9,y-10,18,18)]fill];
 [NSColor.whiteColor setFill];[[NSBezierPath bezierPathWithOvalInRect:R(x-8,y-8,16,16)]fill];
}
@end
// A single material under the entire gallery avoids seams between the two bars.
@interface RGSurface:NSView
@property(copy) void (^drop)(NSArray*);
@end
@implementation RGSurface
-(NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender{return NSDragOperationCopy;}
-(BOOL)performDragOperation:(id<NSDraggingInfo>)sender{
 NSArray *urls=[sender.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
 if(!urls.count||!self.drop)return NO;
 self.drop(urls);return YES;
}
@end
@interface RGWindow:NSWindow
@property NSRect previousFrame;
@property NSRect toolbarArea,sidebarArea;
@property(weak) NSView *resizeHandle;
@property(copy) BOOL (^secondaryClick)(NSPoint);
@end
static BOOL shouldExpandGallery(NSRect frame,NSRect available){
 NSRect occupied=NSIntersectionRect(frame,available);
 return !NSIsEmptyRect(available)&&!NSEqualRects(frame,available)&&
        NSWidth(occupied)*NSHeight(occupied)*5>NSWidth(available)*NSHeight(available)*4;
}
@implementation RGWindow
-(void)expandOnOpen{
 NSRect available=(self.screen?:NSScreen.mainScreen).visibleFrame;
 if(!self.inLiveResize&&!(self.styleMask&NSWindowStyleMaskFullScreen)&&shouldExpandGallery(self.frame,available)){
  _previousFrame=self.frame;
  [self setFrame:available display:NO];
 }
}
-(BOOL)canDragAt:(NSPoint)p{
 // Let AppKit track native edge and corner resizing before panel dragging.
 NSRect bounds=self.contentView.superview.bounds;
 if(!NSPointInRect(p,NSInsetRect(bounds,10,10)))return NO;
 if(!NSPointInRect(p,NSInsetRect(bounds,20,0))&&!NSPointInRect(p,NSInsetRect(bounds,0,20)))return NO;
 if(!NSPointInRect(p,_toolbarArea)&&!NSPointInRect(p,_sidebarArea))return NO;
 NSView *frame=self.contentView.superview;
 NSView *hit=[frame hitTest:[frame convertPoint:p fromView:nil]];
 // Keep all real controls, the traffic lights, scrollbars and the splitter interactive.
 for(NSView *v=hit;v;v=v.superview){
  if(v==_resizeHandle||[v isKindOfClass:NSScroller.class])return NO;
  if([v isKindOfClass:NSControl.class]&&![v isKindOfClass:NSTextField.class]&&![v isKindOfClass:NSImageView.class])return NO;
 }
 return YES;
}
-(void)sendEvent:(NSEvent*)event{
 if(event.type==NSEventTypeRightMouseDown&&self.secondaryClick&&self.secondaryClick(event.locationInWindow))return;
 if(event.type==NSEventTypeLeftMouseDown&&!(self.styleMask&NSWindowStyleMaskFullScreen)&&[self canDragAt:event.locationInWindow]){
  if(event.clickCount==2){
   NSRect target=self.screen.visibleFrame;
   if(NSEqualRects(self.frame,target)&&!NSIsEmptyRect(_previousFrame))target=_previousFrame;
   else _previousFrame=self.frame;
   [self setFrame:target display:YES animate:YES];
  }else [self performWindowDragWithEvent:event];
  return;
 }
 [super sendEvent:event];
}
@end
@interface RGDivider:NSView
@property(copy) void (^resize)(CGFloat width);
@end
@implementation RGDivider
-(void)resetCursorRects{[self addCursorRect:self.bounds cursor:NSCursor.resizeLeftRightCursor];}
-(void)mouseDown:(NSEvent*)event{}
-(void)mouseDragged:(NSEvent*)event{self.resize(event.locationInWindow.x);}

@end
#import "Glass.h"
static const CGFloat galleryTopSpace=78;
static const CGFloat pinnedFirstRow=galleryTopSpace+6;
@interface RGGalleryBar:RGGlassPanel
@property(weak) NSView *canvas;
@end
@implementation RGGalleryBar
-(void)scrollWheel:(NSEvent*)event{[self.canvas scrollWheel:event];}
@end
@interface RGPreferencesPanel:NSPanel
@end
@implementation RGPreferencesPanel
-(void)cancelOperation:(id)sender{[self close];}
@end
@interface RGPill:NSButton
@property NSRange formatRange;
@property(copy) NSString *hoverTitle,*countText,*activeFormat;
@property BOOL hovered,plain,row,active;
@property NSTrackingArea *tracking;
@end
@implementation RGPill
-(void)updateTrackingAreas{
 [super updateTrackingAreas];if(_tracking)[self removeTrackingArea:_tracking];
 _tracking=[[NSTrackingArea alloc]initWithRect:NSZeroRect options:NSTrackingActiveInKeyWindow|NSTrackingMouseEnteredAndExited|NSTrackingInVisibleRect owner:self userInfo:nil];[self addTrackingArea:_tracking];
}
-(NSString*)displayTitle{return _hovered&&_hoverTitle?_hoverTitle:self.title;}
-(void)mouseEntered:(NSEvent*)e{_hovered=YES;self.needsDisplay=YES;}
-(void)mouseExited:(NSEvent*)e{_hovered=NO;self.needsDisplay=YES;}
-(void)drawRect:(NSRect)dirty{
 BOOL night=dark(self);
 CGFloat h=NSHeight(self.bounds),w=NSWidth(self.bounds),radius=_row?11:h/2;
 NSBezierPath *path=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,.5,.5) xRadius:radius yRadius:radius];
 if(_active||(!_plain&&!_row)||_hovered||self.highlighted){
  if(_active){
   NSColor *accent=NSColor.controlAccentColor;
   NSGradient *wash=[[NSGradient alloc]initWithStartingColor:[accent colorWithAlphaComponent:night?.25:.18] endingColor:[accent colorWithAlphaComponent:night?.15:.10]];
   [wash drawInBezierPath:path angle:0];
   [[accent colorWithAlphaComponent:.22]setStroke];[path stroke];
  }else{
   [[NSColor colorWithWhite:night?1:0 alpha:self.highlighted?.22:_hovered?.14:night?.085:.056]setFill];[path fill];
  }
  if(!_row&&!_plain){[[NSColor colorWithWhite:night?1:0 alpha:.08] setStroke];[path stroke];}
 }
 NSColor *fg=self.contentTintColor?:(_active?NSColor.labelColor:(night?ink(0xf2f5fa):ink(0x233140)));
 if(!self.enabled)fg=NSColor.disabledControlTextColor;
 NSString *title=self.imagePosition==NSImageOnly||(self.image&&w<60)?@"":[self displayTitle];
 NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];style.lineBreakMode=NSLineBreakByTruncatingMiddle;
 NSDictionary *attrs=@{NSFontAttributeName:self.font,NSForegroundColorAttributeName:fg,NSParagraphStyleAttributeName:style};
 NSSize size=[title sizeWithAttributes:attrs];
 CGFloat iw=self.image?21:0,gap=iw&&title.length?9:0;
 CGFloat x=_row?13:MAX(6,round((w-iw-gap-size.width)/2));
 if(iw){
  NSImage *icon=[self.image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithHierarchicalColor:fg]];
  CGFloat f=MIN(21/icon.size.width,19/icon.size.height);
  [icon drawInRect:R(x+(21-icon.size.width*f)/2,(h-icon.size.height*f)/2,icon.size.width*f,icon.size.height*f) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
  x+=iw+gap;
 }
 if(_countText.length){
  NSFont *font=[NSFont monospacedDigitSystemFontOfSize:w<190?11:12 weight:NSFontWeightMedium];
  NSDictionary *numbers=@{NSFontAttributeName:font,NSForegroundColorAttributeName:[fg colorWithAlphaComponent:.8]};
  NSSize n=[_countText sizeWithAttributes:numbers];
  [_countText drawAtPoint:NSMakePoint(w-12-n.width,round((h-n.height)/2)) withAttributes:numbers];
  w-=n.width+16;
 }
 NSRect textRect=R(x,round((h-size.height)/2),MAX(0,w-x-4),size.height+1);
 if(_activeFormat.length&&NSMaxRange(_formatRange)<=title.length){
  NSMutableAttributedString *formats=[[NSMutableAttributedString alloc]initWithString:title attributes:attrs];
  [formats addAttribute:NSForegroundColorAttributeName value:NSColor.controlAccentColor range:_formatRange];
  // Keep the full ordered list. Pan only if the selected format would be clipped.
  CGFloat end=[[title substringToIndex:NSMaxRange(_formatRange)] sizeWithAttributes:attrs].width;
  [NSGraphicsContext saveGraphicsState];NSRectClip(textRect);
  [formats drawAtPoint:NSMakePoint(x-MAX(0,ceil(end)-textRect.size.width),textRect.origin.y)];
  [NSGraphicsContext restoreGraphicsState];
 }else [title drawInRect:textRect withAttributes:attrs];
}
@end
@interface RGFolderRow:RGPill
@property BOOL pinned;
@property(copy) void (^moveRow)(NSString*,NSString*,BOOL);
@end
@implementation RGFolderRow
-(void)mouseDown:(NSEvent*)down{
 if(down.modifierFlags&NSEventModifierFlagControl){[super mouseDown:down];return;}
 NSView *list=self.superview;
 NSView *line=[NSView new];line.wantsLayer=YES;line.layer.backgroundColor=NSColor.controlAccentColor.CGColor;
 BOOL dragging=NO,after=NO;
 RGFolderRow *target=nil;
 self.highlighted=YES;
 while(YES){
  NSEvent *e=[self.window nextEventMatchingMask:NSEventMaskLeftMouseUp|NSEventMaskLeftMouseDragged];
  if(!e)break;
  NSPoint point=[list convertPoint:e.locationInWindow fromView:nil];
  if(e.type==NSEventTypeLeftMouseUp){
   self.highlighted=NO;[line removeFromSuperview];
   if(!dragging&&NSPointInRect(point,self.frame))[self performClick:nil];
   else if(dragging&&target&&target!=self&&NSPointInRect(point,list.visibleRect))self.moveRow(self.toolTip,target.toolTip,after);
   return;
  }
  if(!dragging&&fabs(e.locationInWindow.y-down.locationInWindow.y)<4)continue;
  dragging=YES;[list autoscroll:e];
  point=[list convertPoint:e.locationInWindow fromView:nil];
  target=nil;
  for(RGFolderRow *row in list.subviews){
   if(![row isKindOfClass:RGFolderRow.class]||row.pinned!=_pinned)continue;
   target=row;after=point.y>=NSMidY(row.frame);if(!after)break;
  }
  if(!target)continue;
  line.frame=R(15,after?NSMaxY(target.frame):NSMinY(target.frame)-2,NSWidth(target.frame),2);
  if(!line.superview)[list addSubview:line];
 }
 self.highlighted=NO;[line removeFromSuperview];
}
@end
static NSButton *btn(NSView *v,NSString *name,id target,SEL action){
 RGPill *b=[RGPill new];b.title=name;b.target=target;b.action=action;b.bordered=NO;
 b.font=[NSFont systemFontOfSize:15 weight:NSFontWeightMedium];[v addSubview:b];return b;
}
static void symbol(NSButton *b,NSString *sym,NSString *help){
 b.image=[NSImage imageWithSystemSymbolName:sym accessibilityDescription:help];
 b.imagePosition=NSImageOnly;b.toolTip=help;b.accessibilityLabel=help;
}
static NSTextField *text(NSView *v,NSString *str,int size){
 NSTextField *t=[NSTextField labelWithString:str];t.font=[NSFont systemFontOfSize:size weight:NSFontWeightMedium];
 t.lineBreakMode=NSLineBreakByTruncatingMiddle;[v addSubview:t];return t;
}
@interface Board:NSView
@property(copy) void (^drop)(NSArray*);
@property(copy) void (^pinch)(CGFloat,NSPoint);
@property(copy) BOOL (^key)(NSEvent*);
@property(copy) void (^swiped)(int);
@property(copy) void (^moved)(void);
@property BOOL horizontal,single;
@property double delta;
@end
@implementation Board
-(BOOL)isFlipped{return YES;}
-(BOOL)acceptsFirstResponder{return YES;}
-(void)keyDown:(NSEvent*)e{if(!self.key||!self.key(e))[super keyDown:e];}
-(void)magnifyWithEvent:(NSEvent*)e{if(self.pinch)self.pinch(e.magnification,e.locationInWindow);}
-(void)swipeWithEvent:(NSEvent*)e{if(e.deltaX&&self.swiped)self.swiped(e.deltaX<0?1:-1);}
-(void)scrollWheel:(NSEvent*)e{
 if(self.single && fabs(e.scrollingDeltaX)>fabs(e.scrollingDeltaY)){
  if(e.momentumPhase)return;
  if(e.phase&NSEventPhaseBegan)_delta=0;
  if(fabs(_delta)<48){_delta+=e.scrollingDeltaX;if(fabs(_delta)>=48)self.swiped(_delta<0?1:-1);}
  return;
 }
 if(self.horizontal && fabs(e.scrollingDeltaY)>fabs(e.scrollingDeltaX)){
  NSPoint p=self.visibleRect.origin;p.x-=e.scrollingDeltaY*(e.hasPreciseScrollingDeltas?1:30);[self scrollPoint:p];return;
 }
 [super scrollWheel:e];
}
-(void)mouseMoved:(NSEvent*)e{if(self.moved)self.moved();}
-(NSDragOperation)draggingEntered:(id<NSDraggingInfo>)s{return NSDragOperationCopy;}
-(BOOL)performDragOperation:(id<NSDraggingInfo>)s{
 NSArray *a=[s.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
 if(a.count)self.drop(a);return a.count>0;
}
@end
typedef NS_ENUM(NSInteger, RGCaptionMode){RGFormats,RGFiles,RGOnlyPhotos};
static NSString *formatName(NSURL *url){
 return url.pathExtension.uppercaseString;
}
static NSString *megabytes(unsigned long long bytes){
 double mb=bytes/1e6;
 NSString *number=mb>0&&mb<.01?@"<0.01":[NSString stringWithFormat:mb<1?@"%.2f":@"%.1f",mb];
 return [NSString stringWithFormat:@"%@ %@",number,RGText(@"МБ")];
}
// Only the small caption area is redrawn. The image stays on its own layer.
@interface RGTileCaption:NSView
@property RGPhoto *item;
@property RGCaptionMode mode;
@property BOOL starred,hidePair;
@end
@implementation RGTileCaption
-(BOOL)isFlipped{return YES;}
-(NSView*)hitTest:(NSPoint)p{return nil;}
-(void)drawRect:(NSRect)dirty{
 CGFloat w=NSWidth(self.bounds),h=NSHeight(self.bounds);
 NSFont *font=[NSFont systemFontOfSize:w<210?11:12 weight:NSFontWeightMedium];
 NSColor *background=[NSColor colorWithWhite:.035 alpha:.69];
 NSString *heart=_starred?@"♥  ":@"";
 if(_mode==RGOnlyPhotos)return;
 if(_mode==RGFormats){
  NSString *active=formatName(_item.url);
  NSMutableArray *parts=[NSMutableArray array];
  if(!_hidePair||!_item.others.count)for(RGPhoto *p in _item.versions)[parts addObject:formatName(p.url)];
  NSString *formats=[parts componentsJoinedByString:@" "];
  while(parts.count>1&&[[heart stringByAppendingString:formats] sizeWithAttributes:@{NSFontAttributeName:font}].width>w-30){
   [parts removeLastObject];formats=[[parts componentsJoinedByString:@" "] stringByAppendingString:@" …"];
  }
  NSString *value=[[heart stringByAppendingString:formats] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
  if(!value.length)return;
  NSMutableAttributedString *badge=[[NSMutableAttributedString alloc]initWithString:value attributes:@{NSFontAttributeName:[NSFont systemFontOfSize:w<110?10:12 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:NSColor.whiteColor}];
  NSRange range=[value rangeOfString:active];
  if(range.location!=NSNotFound)[badge addAttribute:NSForegroundColorAttributeName value:NSColor.controlAccentColor range:range];
  NSSize size=badge.size;
  CGFloat x=MIN(10,MAX(0,(w-size.width-14)/2));
  NSRect box=R(x,h-32,ceil(size.width)+14,23);
  [background setFill];[[NSBezierPath bezierPathWithRoundedRect:box xRadius:6 yRadius:6]fill];
  [badge drawAtPoint:NSMakePoint(NSMidX(box)-size.width/2,NSMidY(box)-size.height/2)];
  return;
 }
 NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];style.lineBreakMode=NSLineBreakByTruncatingMiddle;
 NSDictionary *base=@{NSFontAttributeName:font,NSForegroundColorAttributeName:NSColor.whiteColor,NSParagraphStyleAttributeName:style};
 NSArray<RGPhoto*> *versions=_item.versions;
 NSString *name=[heart stringByAppendingString:versions.count>1?_item.url.lastPathComponent.stringByDeletingPathExtension:_item.url.lastPathComponent];
 CGFloat width=MAX(1,w-16);
 NSMutableArray<NSString*> *parts=[NSMutableArray array];
 for(RGPhoto *file in versions){
  NSString *size=megabytes(file.bytes);
  [parts addObject:versions.count>1?[NSString stringWithFormat:@"%@ %@",formatName(file.url),size]:size];
 }
 NSString *separator=@"  ·  ";
 CGFloat sep=ceil([separator sizeWithAttributes:base].width);
 CGFloat nameWidth=ceil([name sizeWithAttributes:base].width);
 // Keep the active format with the name when it fits. Never split a format from its size.
 BOOL inlineFirst=versions.count==1||nameWidth+10+ceil([parts.firstObject sizeWithAttributes:base].width)<=width;
 CGFloat line=17,x=inlineFirst?nameWidth+10:0;
 NSInteger row=inlineFirst?0:1,maxRows=MAX(1,floor((h-9)/line));
 NSMutableArray<NSValue*> *positions=[NSMutableArray array];
 for(NSString *part in parts){
  CGFloat length=ceil([part sizeWithAttributes:base].width);
  if(versions.count==1)x=MAX(0,width-length);
  else if(x>0&&x+length>width){row++;x=0;}
  [positions addObject:[NSValue valueWithPoint:NSMakePoint(x,row)]];
  x+=length+sep;
 }
 CGFloat bar=MIN(h,MIN(maxRows,row+1)*line+9),y=h-bar+5;
 [background setFill];NSRectFill(R(0,h-bar,w,bar));
 CGFloat titleWidth=inlineFirst?positions.firstObject.pointValue.x-6:width;
 [name drawInRect:R(8,y,MAX(1,titleWidth),line) withAttributes:base];
 for(NSUInteger i=0;i<parts.count;i++){
  NSPoint pos=positions[i].pointValue;
  if(pos.y>=maxRows)break;
  CGFloat top=y+line*pos.y;
  if(i&&pos.x>0)[separator drawAtPoint:NSMakePoint(8+pos.x-sep,top) withAttributes:base];
  NSMutableDictionary *attrs=base.mutableCopy;
  attrs[NSForegroundColorAttributeName]=!i&&versions.count>1?NSColor.controlAccentColor:[NSColor colorWithWhite:1 alpha:.83];
  [parts[i] drawInRect:R(8+pos.x,top,MAX(1,width-pos.x),line) withAttributes:attrs];
 }

}
@end
@interface Tile:NSButton
@property(copy) void (^held)(Tile*);
@property NSImage *photo;
@property NSOperation *renderJob;
@property BOOL developed;
@property BOOL chosen,square,focused;
@property NSString *failure;
@property RGTileCaption *caption;
@property(copy) NSMenu *(^context)(NSInteger);
@end
@implementation Tile {
 CATextLayer *checkLayer,*errorLayer;
 __weak NSImage *displayed;
}
-(BOOL)wantsUpdateLayer{return YES;}
-(CATextLayer*)labelLayer:(CGFloat)size{
 CATextLayer *label=[CATextLayer layer];
 label.alignmentMode=kCAAlignmentCenter;
 label.font=(__bridge CFTypeRef)[NSFont systemFontOfSize:size weight:NSFontWeightSemibold];
 label.fontSize=size;
 label.foregroundColor=NSColor.whiteColor.CGColor;
 label.backgroundColor=[NSColor colorWithWhite:.06 alpha:.72].CGColor;
 label.cornerRadius=7;label.masksToBounds=YES;
 [self.layer addSublayer:label];
 return label;
}
-(void)updateLayer{
 // The image is already decoded by the loader. Let Core Animation scale and
 // crop it without drawing a second full-resolution bitmap on the main thread.
 CALayer *layer=self.layer;
 layer.cornerRadius=7;layer.masksToBounds=YES;
 layer.backgroundColor=NSColor.quaternaryLabelColor.CGColor;
 layer.contentsGravity=_square?kCAGravityResizeAspectFill:kCAGravityResizeAspect;
 if(displayed!=_photo||(!layer.contents&&_photo)){
  displayed=_photo;
  layer.contents=(__bridge id)[_photo CGImageForProposedRect:NULL context:nil hints:nil];
 }
 layer.borderWidth=_chosen?4:_focused?3:0;
 if(layer.borderWidth)layer.borderColor=NSColor.controlAccentColor.CGColor;
 CGFloat w=NSWidth(self.bounds),h=NSHeight(self.bounds),density=self.window.backingScaleFactor?:1;
 if(_chosen){
  if(!checkLayer){
   checkLayer=[self labelLayer:17];checkLayer.string=@"✓";
   checkLayer.cornerRadius=13;
  }
  checkLayer.backgroundColor=NSColor.controlAccentColor.CGColor;
  checkLayer.foregroundColor=RGAccentText().CGColor;
  checkLayer.contentsScale=density;checkLayer.frame=R(w-37,10,26,26);
 }
 checkLayer.hidden=!_chosen;
 if(_failure){
  if(!errorLayer)errorLayer=[self labelLayer:12];
  errorLayer.contentsScale=density;errorLayer.frame=R(8,10,MAX(1,w-16),21);
  errorLayer.string=_failure;
 }
 errorLayer.hidden=!_failure;
}
-(void)mouseDown:(NSEvent*)event{
 if(!self.held||event.modifierFlags&(NSEventModifierFlagCommand|NSEventModifierFlagShift|NSEventModifierFlagControl)){[super mouseDown:event];return;}
 NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:.46];
 while(YES){
  NSEvent *next=[self.window nextEventMatchingMask:NSEventMaskLeftMouseUp|NSEventMaskLeftMouseDragged untilDate:deadline inMode:NSEventTrackingRunLoopMode dequeue:YES];
  if(!next){if(self.window&&self.superview)self.held(self);return;}
  if(next.type==NSEventTypeLeftMouseUp){
   if(NSPointInRect([self convertPoint:next.locationInWindow fromView:nil],self.bounds))[self sendAction:self.action to:self.target];
   return;
  }
  if(hypot(next.locationInWindow.x-event.locationInWindow.x,next.locationInWindow.y-event.locationInWindow.y)>7)return;
 }
}
-(BOOL)isFlipped{return YES;}
-(NSMenu*)menuForEvent:(NSEvent*)e{return self.context(self.tag);}
// AppKit also requests a drawing fallback for offscreen snapshots.
-(void)drawRect:(NSRect)dirty{
 NSRect r=self.bounds;
 NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:r xRadius:7 yRadius:7];
 [shape addClip];[[NSColor quaternaryLabelColor]setFill];[shape fill];
 if(self.photo){
  NSSize d=self.photo.size;
  double x=r.size.width/d.width,y=r.size.height/d.height,f=self.square?MAX(x,y):MIN(x,y);
  NSRect dst=NSInsetRect(r,(r.size.width-d.width*f)/2,(r.size.height-d.height*f)/2);
  [self.photo drawInRect:dst fromRect:NSZeroRect operation:NSCompositingOperationCopy fraction:1 respectFlipped:YES hints:nil];
 }
 if(self.failure)[self.failure drawInRect:NSInsetRect(r,10,18) withAttributes:@{NSForegroundColorAttributeName:NSColor.labelColor}];
 if(self.focused&&!self.chosen){[NSColor.controlAccentColor setStroke];shape.lineWidth=6;[shape stroke];}
 if(self.chosen){
  [NSColor.controlAccentColor setStroke];shape.lineWidth=8;[shape stroke];[NSColor.controlAccentColor setFill];
  [[NSBezierPath bezierPathWithOvalInRect:R(NSMaxX(r)-37,10,26,26)]fill];
  [@"✓" drawAtPoint:NSMakePoint(NSMaxX(r)-31,13) withAttributes:@{NSFontAttributeName:[NSFont boldSystemFontOfSize:16],NSForegroundColorAttributeName:RGAccentText()}];
 }
}
@end
// Uniform scale. Keep at least 84% of each dimension visible.
static CGFloat viewerScale(NSSize area,NSSize image,BOOL fill){
 if(area.width<=0||area.height<=0||image.width<=0||image.height<=0)return 0;
 CGFloat sx=area.width/image.width,sy=area.height/image.height;
 CGFloat fit=MIN(sx,sy),cover=MAX(sx,sy);
 return fill&&fit>=.84*cover?cover:fit;
}
@interface PhotoView:NSImageView
@property(copy) void (^toggle)(void);
@property NSPoint start,origin;
@end
@implementation PhotoView
-(BOOL)isFlipped{return YES;}
-(void)mouseDown:(NSEvent*)e{
 if(e.clickCount==2){self.toggle();return;}
 self.start=e.locationInWindow;self.origin=self.superview.visibleRect.origin;
}
-(void)mouseDragged:(NSEvent*)e{
 [self.superview scrollPoint:NSMakePoint(_origin.x+_start.x-e.locationInWindow.x,_origin.y+e.locationInWindow.y-_start.y)];
}
@end
#import "Inspector.h"
@interface Gallery()<NSWindowDelegate>
@property NSWindow *window;
@end
#import "GalleryLayout.h"
@implementation Gallery {
 NSArray<NSURL*> *externalFiles;NSString *previewTarget;
 NSScrollView *scroll,*rail;
 Board *board,*folders;
 RGPreferencesPanel *settingsPanel;
 __weak NSVisualEffectView *settingsBlur;
 __weak NSView *settingsWash;
 BOOL showingGlass;
 id settingsClicks,otherClicks;
 RGGalleryBar *top;RGGlassPanel *bottom;NSView *afterNav,*afterZoom;RGDivider *divider;CGFloat railWidth;NSButton *addFirst;
 RGSurface *surface;NSView *brand;NSButton *releaseBadge;__weak NSButton *updateButton;NSVisualEffectView *material;NSView *tint;NSButton *preferences,*compactButton;NSTextField *folderHeading;NSTextField *nameLabel,*versionLabel,*cameraLabel;NSButton *smaller,*larger,*railAdd;NSTextField *tally;
 NSButton *side,*layout,*pick,*more,*edit,*clear,*fav,*swap,*zoomButton,*fillButton,*back,*info,*prev,*next;
 NSSlider *slider;
 NSTextField *caption,*count,*empty;RGInspector *details;
 PhotoView *photo;
 NSOperationQueue *reader,*loader,*viewer,*renderer;
 NSOperation *purgeJob;
 NSCache *cache,*exifMatches;
 RGPill *exifFilter,*sortButton,*starFilter,*pinButton,*captionButton;
 RGCaptionMode captionMode;
 BOOL barPinned;
 NSTimer *barTimer;
 NSTextField *folderTitle;
 NSArray<NSView*> *barRules;
 BOOL cameraOnly;
 NSMutableDictionary *countVersions;
 NSUInteger alternate,totalFrames;
 NSOperationQueue *counter;
 NSMutableDictionary<NSString*,NSString*> *counts;
 NSMutableDictionary<NSNumber*,Tile*> *tiles;
 NSMutableDictionary<NSNumber*,NSOperation*> *tasks;
 NSArray<RGPhoto*> *items,*all;
 NSMutableArray<NSValue*> *frames;
 NSMutableSet *chosen,*stars;
 NSString *root,*focus,*restore,*anchor,*watchStamp;
 NSArray *paths;
 int mode,sort;
 CGFloat scale,zoom,sourceEdge,offset;
 NSMutableDictionary<NSString*,NSDictionary*> *layoutZoom;
 BOOL autoFill,manualZoom,maximumZoom,keyboardFocus,panel,recursive,reverse,filter,selecting,single,showInfo,busy,failed;
 NSInteger current;
 NSUInteger epoch,serial,reflowGeneration;
 NSTimer *hide,*poll,*snapTimer,*scrollIdle,*ratioTimer;
 BOOL ratiosChanged;
 CGFloat fitFraction;
 NSInteger stepCount;

 id monitor; NSDate *lastChange; NSUInteger checks;
}
-(void)windowDidChangeScreen:(NSNotification*)n{if(board)[self arrange];}
-(void)theme{
 NSInteger choice=[prefs integerForKey:@"Theme"];
 _window.appearance=choice==2?nil:[NSAppearance appearanceNamed:choice==1?NSAppearanceNameAqua:NSAppearanceNameDarkAqua];
 if(surface)[self refreshGlass:nil];
}
-(void)adjustScale:(NSButton*)b{
 if(single||!frames.count)return;
 BOOL horizontal=mode==2;
 NSRect visible=board.visibleRect;
 CGFloat extent=horizontal?scroll.contentSize.height:scroll.contentSize.width;
 NSInteger first=MIN((NSInteger)frames.count-1,[self indexAt:visible.origin]);
 NSRect line=frames[first].rectValue;
 NSInteger lineCount=stepCount;
 if(!lineCount){
  // Count neighbours in the leading visible row or column, including a partially visible line.
  for(NSInteger i=first;i<frames.count;i++){
   NSRect r=frames[i].rectValue;
   if(horizontal?NSMinX(r)!=NSMinX(line):NSMinY(r)!=NSMinY(line))break;
   lineCount++;
  }
 }
 NSInteger nextCount=MAX(1,lineCount-b.tag);
 if(nextCount==lineCount||nextCount>items.count||nextCount*6>=extent-6)return;
 CGFloat sum=0;
 NSInteger start=MIN(first,(NSInteger)items.count-nextCount);
 for(NSInteger i=start;i<start+nextCount;i++){
  CGFloat ratio=items[i].ratio;
  sum+=mode==1?1:horizontal?1/ratio:ratio;
 }
 CGFloat fitted=(extent-6*(nextCount+1)+(horizontal&&!barPinned?6:0))/sum;
 if(nextCount>lineCount&&fitted<slider.minValue)return;
 [snapTimer invalidate];snapTimer=nil;
 stepCount=nextCount;
 maximumZoom=nextCount==1;
 scale=nextCount==1?slider.maxValue:MAX(slider.minValue,MIN(slider.maxValue-1,fitted));
 // Capture displayed positions relative to the viewport, including an interrupted step.
 BOOL animate=!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
 NSMutableDictionary<NSNumber*,NSValue*> *origins=[NSMutableDictionary dictionary];
 if(animate)for(NSNumber *key in tiles){
  Tile *tile=tiles[key];
  CALayer *layer=tile.layer;
  NSRect r=[layer animationForKey:@"Reflow"]&&layer.presentationLayer?layer.presentationLayer.frame:tile.frame;
  origins[key]=[NSValue valueWithRect:NSOffsetRect(r,-visible.origin.x,-visible.origin.y)];
 }
 [self relayoutAround:NSMakePoint(NSMidX(visible),NSMidY(visible))];
 if(!animate)return;
 [self fill];
 NSPoint viewportOrigin=board.visibleRect.origin;
 for(NSNumber *key in tiles){
  Tile *tile=tiles[key];
  CALayer *layer=tile.layer;
  if(!origins[key]){
   CABasicAnimation *fade=[CABasicAnimation animationWithKeyPath:@"opacity"];
   fade.fromValue=@0;fade.toValue=@1;fade.duration=.20;
   [layer addAnimation:fade forKey:@"Reflow"];continue;
  }
  NSRect from=NSOffsetRect(origins[key].rectValue,viewportOrigin.x,viewportOrigin.y),to=tile.frame;
  if(NSIsEmptyRect(from)||NSIsEmptyRect(to))continue;
  CGPoint pivot=layer.anchorPoint;
  CGPoint startPoint=CGPointMake(NSMinX(from)+pivot.x*NSWidth(from),NSMinY(from)+pivot.y*NSHeight(from));
  CABasicAnimation *move=[CABasicAnimation animationWithKeyPath:@"position"];
  move.fromValue=[NSValue valueWithPoint:startPoint];move.toValue=[NSValue valueWithPoint:layer.position];
  CABasicAnimation *resize=[CABasicAnimation animationWithKeyPath:@"transform.scale"];
  resize.fromValue=@(NSWidth(from)/NSWidth(to));resize.toValue=@1;
  CAAnimationGroup *group=[CAAnimationGroup animation];
  group.duration=move.duration=resize.duration=.23;
  group.timingFunction=[CAMediaTimingFunction functionWithControlPoints:.22 :.75 :.25 :1];
  group.animations=@[move,resize];
  [layer addAnimation:group forKey:@"Reflow"];
 }
 // Offscreen layers may retain a completed animation until the next display pass.
 NSUInteger generation=++reflowGeneration;
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,280*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
  if(generation!=self->reflowGeneration)return;
  for(Tile *tile in self->tiles.allValues)[tile.layer removeAnimationForKey:@"Reflow"];
 });
}
-(instancetype)init{
 if(!(self=[super init]))return nil;
 // Both the old EXIF mode (2) and old photo-only mode (3) now show plain photos.
 NSInteger savedCaption=[prefs integerForKey:@"CaptionMode"];
 captionMode=savedCaption==1?RGFiles:savedCaption>=2?RGOnlyPhotos:RGFormats;
 barPinned=[prefs boolForKey:@"GalleryBarPinned"];
 countVersions=[NSMutableDictionary dictionary];counts=[NSMutableDictionary dictionary];
 counter=[NSOperationQueue new];counter.maxConcurrentOperationCount=1;counter.qualityOfService=NSQualityOfServiceBackground;
 reader=[NSOperationQueue new];reader.maxConcurrentOperationCount=1;reader.qualityOfService=NSQualityOfServiceUtility;
 loader=[NSOperationQueue new];loader.maxConcurrentOperationCount=3;viewer=[NSOperationQueue new];viewer.maxConcurrentOperationCount=2;
 renderer=[NSOperationQueue new];renderer.maxConcurrentOperationCount=1;renderer.qualityOfService=NSQualityOfServiceUtility;
 exifMatches=[NSCache new];exifMatches.countLimit=50000;
 cache=[NSCache new];cache.totalCostLimit=240*1024*1024;
 tasks=[NSMutableDictionary dictionary];tiles=[NSMutableDictionary dictionary];frames=[NSMutableArray array];
 stars=[NSMutableSet setWithArray:[prefs arrayForKey:@"Hearts"]?:@[]];chosen=[NSMutableSet set];
 paths=[prefs arrayForKey:@"Folders"]?:@[];
 showInfo=[prefs boolForKey:@"ShowExif"];
 autoFill=[prefs boolForKey:@"AutoFillPhoto"];
 panel=YES;railWidth=[prefs doubleForKey:@"FolderWidth"]?:265;scale=285;
 _window=[[RGWindow alloc]initWithContentRect:R(0,0,1180,760) styleMask:NSWindowStyleMaskFullSizeContentView|NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskResizable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
 _window.titleVisibility=NSWindowTitleHidden;_window.titlebarAppearsTransparent=YES;_window.titlebarSeparatorStyle=NSTitlebarSeparatorStyleNone;
 [self theme];
 _window.releasedWhenClosed=NO;_window.minSize=NSMakeSize(700,460);_window.acceptsMouseMovedEvents=YES;
 [_window center];[_window setFrameAutosaveName:@"RawGoGallery"];
 _window.restorable=NO;_window.delegate=self;
 _window.opaque=NO;_window.backgroundColor=NSColor.clearColor;
 surface=[[RGSurface alloc]initWithFrame:_window.contentView.bounds];
 material=[[NSVisualEffectView alloc]initWithFrame:surface.bounds];
 material.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
 [surface addSubview:material];
 tint=[[NSView alloc]initWithFrame:surface.bounds];tint.wantsLayer=YES;
 tint.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;[surface addSubview:tint];
 [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(refreshGlass:) name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification object:nil];
 _window.contentView=surface;
 NSView *v=surface;
 [v registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
 scroll=[NSScrollView new];scroll.automaticallyAdjustsContentInsets=NO;scroll.contentInsets=NSEdgeInsetsZero;scroll.drawsBackground=NO;scroll.autohidesScrollers=YES;
 board=[Board new];scroll.documentView=board;[v addSubview:scroll];
 [board registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
 brand=[NSView new];[v addSubview:brand];
 nameLabel=text(brand,@"RawGo",22);nameLabel.font=[NSFont systemFontOfSize:22 weight:NSFontWeightBold];
 NSString *version=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
 versionLabel=text(brand,version.length?[@"v" stringByAppendingString:version]:@"",13);
 versionLabel.textColor=NSColor.secondaryLabelColor;
 releaseBadge=btn(brand,@"",self,@selector(checkRawGoUpdate:));
 releaseBadge.hidden=YES;releaseBadge.contentTintColor=NSColor.controlAccentColor;
 cameraLabel=text(brand,@"",13);
 [self setCameraVersion:nil];
 rail=[NSScrollView new];rail.drawsBackground=NO;rail.automaticallyAdjustsContentInsets=NO;rail.hasVerticalScroller=YES;rail.autohidesScrollers=YES;
 folders=[Board new];rail.documentView=folders;[v addSubview:rail];
 empty=text(v,@"",17);empty.alignment=NSTextAlignmentCenter;empty.textColor=NSColor.secondaryLabelColor;
 photo=[PhotoView new];photo.imageScaling=NSImageScaleAxesIndependently;[board addSubview:photo];
 top=[RGGalleryBar new];top.canvas=board;top.layer.cornerRadius=28;bottom=[RGGlassPanel new];bottom.layer.cornerRadius=30;
 afterNav=[NSView new];afterZoom=[NSView new];
 for(NSView *line in @[afterNav,afterZoom]){
  [bottom addSubview:line];line.wantsLayer=YES;
  line.layer.backgroundColor=[NSColor colorWithWhite:1 alpha:.20].CGColor;
 }
 bottom.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
 [v addSubview:top];[v addSubview:bottom];
 folderHeading=text(v,RGText(@"Папки"),13);folderHeading.font=[NSFont systemFontOfSize:13 weight:NSFontWeightSemibold];
 railAdd=btn(v,@"",self,@selector(add:));symbol(railAdd,@"plus",RGText(@"Добавить папку…"));
 ((RGPill*)railAdd).plain=YES;
 preferences=btn(top,@"",self,@selector(settings:));
 symbol(preferences,@"gearshape",RGText(@"Настройки просмотра (⌘,)"));
 compactButton=btn(top,@"",self,@selector(enterCompact:));
 symbol(compactButton,@"pip.enter",RGText(@"Компактный режим"));
 smaller=btn(top,@"−",self,@selector(adjustScale:));smaller.tag=-1;larger=btn(top,@"＋",self,@selector(adjustScale:));larger.tag=1;
 folderTitle=text(top,@"",14);folderTitle.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
 folderTitle.textColor=NSColor.whiteColor;folderTitle.lineBreakMode=NSLineBreakByTruncatingMiddle;
 tally=text(top,@"",12);tally.textColor=NSColor.secondaryLabelColor;
 captionButton=(RGPill*)btn(top,@"",self,@selector(cycleCaption:));
 pinButton=(RGPill*)btn(top,@"",self,@selector(toggleBarPin:));
 sortButton=(RGPill*)btn(top,@"",self,@selector(sortMenu:));
 starFilter=(RGPill*)btn(top,@"",self,@selector(command:));starFilter.tag=3;
 barRules=@[[NSView new],[NSView new],[NSView new]];
 for(NSView *rule in barRules){
  rule.wantsLayer=YES;rule.layer.backgroundColor=[NSColor colorWithWhite:1 alpha:.21].CGColor;[top addSubview:rule];
 }
 side=btn(top,@"",self,@selector(sidebar:));symbol(side,@"sidebar.left",RGText(@"Папки"));

 back=btn(bottom,@"",self,@selector(goBack:));symbol(back,@"square.grid.2x2",RGText(@"Вернуться в галерею"));
 caption=text(bottom,@"",15);
 exifFilter=(RGPill*)btn(top,@"EXIF",self,@selector(toggleExifFilter:));
 layout=btn(top,RGText(@"Ряды"),self,@selector(modes:));
 slider=[RGSizeSlider new];slider.minValue=120;slider.maxValue=480;slider.target=self;slider.action=@selector(resize:);slider.continuous=YES;slider.accessibilityLabel=RGText(@"Размер снимков");[top addSubview:slider];
 pick=btn(top,RGText(@"Выбрать"),self,@selector(selectMode:));more=btn(top,@"",self,@selector(menu:));symbol(more,@"ellipsis",RGText(@"Вид и настройки"));
 for(RGPill *b in @[smaller,larger,side])b.plain=YES;slider.trackFillColor=NSColor.controlAccentColor;
 edit=[RGPrimary new];edit.bordered=NO;edit.target=self;edit.action=@selector(send:);[bottom addSubview:edit];
 count=text(bottom,@"",13);count.textColor=NSColor.labelColor;
 clear=btn(bottom,RGText(@"Снять выбор"),self,@selector(reset:));
 prev=btn(bottom,@"‹",self,@selector(step:));next=btn(bottom,@"›",self,@selector(step:));prev.tag=-1;next.tag=1;
 symbol(prev,@"chevron.left",RGText(@"Назад"));symbol(next,@"chevron.right",RGText(@"Вперёд"));
 fav=btn(bottom,@"",self,@selector(heart:));swap=btn(bottom,@"",self,@selector(change:));
 fillButton=btn(bottom,@"",self,@selector(togglePhotoFill:));
 zoomButton=btn(bottom,@"FIT",self,@selector(actual:));
 zoomButton.font=[NSFont monospacedDigitSystemFontOfSize:14 weight:NSFontWeightMedium];
 info=btn(bottom,@"EXIF",self,@selector(exif:));info.toolTip=RGText(@"Информация");
 details=[[RGInspector alloc]initWithFrame:R(0,0,346,450)];details.closeButton.target=self;details.closeButton.action=@selector(exif:);[v addSubview:details];
 __weak Gallery *weak=self;
 addFirst=btn(v,RGText(@"＋  Добавить папку…"),self,@selector(add:));
 divider=[RGDivider new];[v addSubview:divider];
 divider.resize=^(CGFloat x){[weak resizeRail:x];};
 board.key=^BOOL(NSEvent *e){return [weak handle:e];};
 board.drop=^(NSArray *urls){weak.sendFiles(urls);};surface.drop=board.drop;
 ((RGWindow*)_window).resizeHandle=divider;
 ((RGWindow*)_window).secondaryClick=^BOOL(NSPoint point){
  Gallery *g=weak;
  if(!g||!g->single||NSApp.modalWindow)return NO;
  NSView *frame=g.window.contentView.superview;
  NSView *hit=[frame hitTest:[frame convertPoint:point fromView:nil]];
  if(![hit isDescendantOf:g->scroll])return NO;
  [g goBack:nil];return YES;
 };
 board.pinch=^(CGFloat x,NSPoint p){[weak magnify:x at:p];};
 board.swiped=^(int d){[weak move:d];};
 board.moved=^{[weak reveal];};
 photo.toggle=^{[weak actual:nil];};
 scroll.contentView.postsBoundsChangedNotifications=YES;
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(scrolled:) name:NSViewBoundsDidChangeNotification object:scroll.contentView];
 monitor=[NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMouseMoved|NSEventMaskKeyDown handler:^NSEvent*(NSEvent *event){
  Gallery *g=weak;
  if(!g||event.window!=g.window||NSApp.modalWindow)return event;
  if(event.type==NSEventTypeKeyDown&&event.keyCode==53&&!(event.modifierFlags&NSEventModifierFlagCommand)&&[g handle:event])return nil;
  if(event.type==NSEventTypeKeyDown&&g->single&&!(event.modifierFlags&NSEventModifierFlagCommand)&&
    (event.keyCode==123||event.keyCode==124||event.keyCode==34||event.keyCode==49)&&[g handle:event])return nil;
  if(event.type==NSEventTypeKeyDown&&[g.window.firstResponder isKindOfClass:NSTextView.class]){
   if(event.modifierFlags&NSEventModifierFlagCommand&&event.keyCode==8){[(NSTextView*)g.window.firstResponder copy:nil];return nil;}
   if(!(event.modifierFlags&NSEventModifierFlagCommand)&&[g handle:event])return nil;
   return event;
  }
  if(event.type==NSEventTypeMouseMoved){if(g->single)[g reveal];else [g revealBar];}
  else if((event.modifierFlags&NSEventModifierFlagCommand)&&[g handle:event])return nil;
  return event;
 }];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshGlass:) name:NSSystemColorsDidChangeNotification object:nil];
 [self refreshGlass:nil];
 poll=[NSTimer scheduledTimerWithTimeInterval:5 repeats:YES block:^(NSTimer*t){[weak check];}];
 return self;
}
-(void)setCameraVersion:(NSString*)version{
 _cameraVersion=[version copy];
 NSString *shortVersion=[version componentsSeparatedByString:@" ("].firstObject;
 cameraLabel.stringValue=version.length?[@"Camera Raw " stringByAppendingString:shortVersion]:RGText(@"Camera Raw — нет");
 cameraLabel.toolTip=version.length?[@"Camera Raw " stringByAppendingString:version]:RGText(@"Camera Raw не установлен");
}
+(void)styleBackground:(NSVisualEffectView*)blur overlay:(NSView*)overlay{
 blur.blendingMode=NSVisualEffectBlendingModeBehindWindow;
 blur.material=NSVisualEffectMaterialSidebar;blur.state=NSVisualEffectStateActive;
 applyGlass(blur,overlay,NO);
}
-(void)refreshGlass:(NSNotification*)note{
 if([note.name isEqual:NSSystemColorsDidChangeNotification]){
  for(Tile *tile in tiles.allValues)tile.needsDisplay=YES;
  [_window.contentView setNeedsDisplay:YES];
 }
 [Gallery styleBackground:material overlay:tint];
 [top refreshMaterial];[bottom refreshMaterial];[details.backdrop refreshMaterial];
 details.backdrop.alphaValue=details.compact&&!reduceGlass()?.55:1;
 if(settingsWash)applyGlass(settingsBlur,settingsWash,NO);
 if(note&&showingGlass&&settingsPanel)[self buildSettings:settingsPanel];
 BOOL night=dark(surface);
 NSColor *muted=[ink(night?0xe2edff:0x293c51) colorWithAlphaComponent:night?.83:.82];
 versionLabel.textColor=cameraLabel.textColor=folderHeading.textColor=muted;
}
-(void)resizeRail:(CGFloat)x{
 [self save];railWidth=MIN(MIN(540,NSWidth(_window.frame)-360),MAX(190,x));
 [prefs setDouble:railWidth forKey:@"FolderWidth"];[self arrange];[self restorePosition];
}
static NSURL *canonicalURL(NSURL *input){
 char resolved[PATH_MAX];
 if(!realpath(input.fileSystemRepresentation,resolved))return input;
 return [NSURL fileURLWithFileSystemRepresentation:resolved isDirectory:input.hasDirectoryPath relativeToURL:nil];
}
// Explicit files retain their identity. Pair preferences apply only to folder contents.
+(NSArray<NSURL*>*)expandSelection:(NSArray<NSURL*>*)urls forEditor:(BOOL)editor error:(NSString**)error{
 NSMutableOrderedSet *result=[NSMutableOrderedSet orderedSet];
 for(NSURL *input in urls){
  NSURL *url=canonicalURL(input);
  BOOL folder=NO;
  if(![fm fileExistsAtPath:url.path isDirectory:&folder]||![fm isReadableFileAtPath:url.path]){
   if(error)*error=[NSString stringWithFormat:RGText(@"Нет доступа к «%@»."),url.lastPathComponent];return nil;
  }
  if(!folder){
   if(!kind(url)){if(error)*error=RGText(@"Выберите фотографии поддерживаемых форматов.");return nil;}
   [result addObject:url];continue;
  }
  NSError *problem=nil;
  NSArray *children=[fm contentsOfDirectoryAtURL:url includingPropertiesForKeys:@[NSURLIsRegularFileKey] options:NSDirectoryEnumerationSkipsHiddenFiles error:&problem];
  if(!children){if(error)*error=problem.localizedDescription;return nil;}
  NSMutableArray *files=[NSMutableArray array];
  for(NSURL *child in children)@autoreleasepool{
   NSNumber *regular=nil;
   if(!kind(child)||![child getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil]||!regular.boolValue)continue;
   RGPhoto *p=[RGPhoto new];p.url=child;[files addObject:p];
  }
  [files sortUsingComparator:^NSComparisonResult(RGPhoto *a,RGPhoto *b){return [a.url.lastPathComponent localizedStandardCompare:b.url.lastPathComponent];}];
  BOOL jpeg=[prefs boolForKey:@"JPEG"]&&!(editor&&[prefs boolForKey:@"SendRaw"]);
  for(RGPhoto *p in grouped(files,![prefs boolForKey:@"Separate"],jpeg))[result addObject:p.url];
 }
 if(!result.count&&error)*error=RGText(@"В выбранных папках нет поддерживаемых фотографий.");
 return result.array;
}
-(void)previewFiles:(NSArray<NSURL*>*)files{
 if(!files.count)return;
 if(files.count==1){
  NSURL *file=canonicalURL(files.firstObject);
  [self addFolders:@[file.URLByDeletingLastPathComponent]];
  previewTarget=file.path;return;
 }
 [self save];externalFiles=files.copy;previewTarget=nil;
 root=files.firstObject.URLByDeletingLastPathComponent.path;
 [chosen removeAllObjects];focus=anchor=restore=nil;offset=0;alternate=0;single=selecting=cameraOnly=filter=recursive=failed=NO;
 current=0;mode=sort=0;reverse=NO;items=all=@[];
 layoutZoom=[[prefs dictionaryForKey:@"SelectionZoom"] mutableCopy]?:[NSMutableDictionary dictionary];
 [self restoreZoom];
 _window.representedURL=nil;_window.title=RGText(@"Выбранные снимки");
 [self clearTiles];[self buildRail];[self resume];[self arrange];[board scrollPoint:NSZeroPoint];
}
-(void)start{
 if(externalFiles){[self save];root=nil;}
 externalFiles=nil;previewTarget=nil;panel=YES;
 NSString *last=[prefs stringForKey:@"LastFolder"];
 if(paths.count){[self addFolders:@[[NSURL fileURLWithPath:last&&[paths containsObject:last]?last:paths.firstObject]]];return;}
 ++epoch;[reader cancelAllOperations];[self clearTiles];
 root=nil;items=all=@[];busy=single=selecting=failed=cameraOnly=filter=NO;[chosen removeAllObjects];
 _window.representedURL=nil;_window.title=@"RawGo";[self buildRail];[self arrange];[self resume];
}
-(void)check{
 if(!root||!_window.visible||busy||NSApp.modalWindow)return;
 if(single){
  NSURL *url=[self visibleFile];NSUInteger token=serial;
  if(kind(url)==1)[reader addOperationWithBlock:^{
   NSString *stamp=rawStamp(url);
   dispatch_async(dispatch_get_main_queue(),^{
    if(token!=self->serial||!self->single||!self.window.visible)return;
    if(self->watchStamp&&![stamp isEqual:self->watchStamp])[self scan:YES];
    self->watchStamp=stamp;
   });
  }];
  return;
 }
 if(externalFiles)return;
 NSString *path=root;NSUInteger token=epoch;
 [reader addOperationWithBlock:^{
  NSDate *date=[fm attributesOfItemAtPath:path error:nil].fileModificationDate;
  dispatch_async(dispatch_get_main_queue(),^{
   if(token!=self->epoch||self->single||!self.window.visible)return;
   if(self->recursive||![date isEqual:self->lastChange]||++self->checks>=6){
    self->lastChange=date;self->checks=0;[self scan:NO];
   }
  });
 }];
}
-(void)windowDidResize:(NSNotification*)n{if(n.object==_window&&board)[self arrange];}
-(void)windowDidBecomeKey:(NSNotification*)n{if(n.object!=_window)return;[_window makeFirstResponder:board];[self revealBar];}
-(void)revealBar{
 if(single)return;
 if(top.alphaValue<1)[self fadeBar:top to:1];
 if(barPinned)return;
 if(barTimer.valid){barTimer.fireDate=[NSDate dateWithTimeIntervalSinceNow:2.7];return;}
 __weak Gallery *weak=self;
 barTimer=[NSTimer scheduledTimerWithTimeInterval:2.7 repeats:NO block:^(NSTimer *timer){
  Gallery *g=weak;if(!g||g->single||g->barPinned)return;
  NSPoint p=[g->top convertPoint:g.window.mouseLocationOutsideOfEventStream fromView:nil];
  if(g.window.keyWindow&&NSPointInRect(p,g->top.bounds)){[g revealBar];return;}
  [g fadeBar:g->top to:0];
 }];
}
-(void)toggleBarPin:(id)sender{
 NSPoint origin=board.visibleRect.origin;
 barPinned=!barPinned;[prefs setBool:barPinned forKey:@"GalleryBarPinned"];
 [barTimer invalidate];barTimer=nil;
 [self arrange];
 if(mode!=2&&origin.y>0){
  origin.y=MAX(0,origin.y+(barPinned?pinnedFirstRow:-pinnedFirstRow));
  [board scrollPoint:origin];
 }
 [self revealBar];
}

-(void)resume{
 [cache removeAllObjects];[self revealBar];
 BOOL opening=!_window.visible&&!_window.miniaturized;
 [_window makeKeyAndOrderFront:nil];[_window makeFirstResponder:board];
 if(opening){
  RGWindow *w=(RGWindow*)_window;
  [w expandOnOpen];
 }
 [self scan:YES];
}
static NSString *zoomKey(int layout){
 return @[@"rows",@"grid",@"strip"][layout];
}
-(void)restoreZoom{
 NSDictionary *entry=layoutZoom[zoomKey(mode)];
 stepCount=[entry[@"count"] integerValue];
 maximumZoom=[entry[@"maximum"] boolValue];
 scale=[entry[@"size"] doubleValue];
 if(scale<=0)scale=mode==2?MAX(120,(NSHeight(_window.contentView.bounds)-99)/2.5):[self initialScale];
}
-(void)loadZoom:(NSDictionary*)state{
 layoutZoom=[state[@"layoutZoom"] mutableCopy]?:[NSMutableDictionary dictionary];
 if(!layoutZoom.count&&state[@"scale"]){
  // Before 2.6.1 rows and grid shared a size. Only the active layout had a count.
  for(int indexMode=0;indexMode<3;indexMode++){
   NSString *legacy=indexMode==mode?@"scale":indexMode==2?@"filmSize":mode==2?@"gridSize":@"scale";
   layoutZoom[zoomKey(indexMode)]=@{@"size":state[legacy]?:@0,
     @"count":indexMode==mode?(state[@"stepCount"]?:@0):@0,
     @"maximum":state[indexMode==2?@"fullHeight":@"fullWidth"]?:@NO};
  }
 }
 [self restoreZoom];
}
-(void)save{
 if(!root)return;
 layoutZoom[zoomKey(mode)]=@{@"size":@(scale),@"count":@(stepCount),@"maximum":@(maximumZoom)};
 if(externalFiles){[prefs setObject:layoutZoom.copy forKey:@"SelectionZoom"];return;}
 NSPoint point=board.visibleRect.origin;if(mode==2)point.x+=NSWidth(board.visibleRect)/2;
 NSInteger i=[self indexAt:point];
 if(!single&&i>=0&&i<items.count&&i<frames.count){restore=items[i].url.path;offset=mode==2?NSMinX(board.visibleRect)-NSMinX(frames[i].rectValue):NSMinY(board.visibleRect)-NSMinY(frames[i].rectValue);}
 NSMutableDictionary *states=([prefs dictionaryForKey:@"Positions"]?:@{}).mutableCopy;
 states[root]=@{@"layoutZoom":layoutZoom.copy,@"mode":@(mode),@"sort":@(sort),@"reverse":@(reverse),@"recursive":@(recursive),@"file":restore?:@"",@"offset":@(offset)};
 [prefs setObject:states forKey:@"Positions"];
}
-(CGFloat)initialScale{
 CGFloat width=NSWidth(_window.contentView.bounds);
 CGFloat galleryWidth=width-(panel?MIN(railWidth,width-360):0);
 return MIN(470,MAX(120,(galleryWidth-25)/4.5));
}
-(BOOL)savedExifFilter{
 switch([prefs integerForKey:@"ExifFilterScope"]){
  case 1:return [prefs boolForKey:@"GlobalExifFilter"];
  case 2:return root&&[[prefs dictionaryForKey:@"FolderExifFilters"][root] boolValue];
  default:return NO;
 }
}
-(void)rememberExifFilter{
 if(!root||externalFiles)return;
 NSInteger scope=[prefs integerForKey:@"ExifFilterScope"];
 if(scope==1)[prefs setBool:cameraOnly forKey:@"GlobalExifFilter"];
 if(scope==2){
  NSMutableDictionary *states=[[prefs dictionaryForKey:@"FolderExifFilters"] mutableCopy]?:[NSMutableDictionary dictionary];
  states[root]=@(cameraOnly);
  [prefs setObject:states forKey:@"FolderExifFilters"];
 }
}
-(void)setExifFilterScope:(NSInteger)scope{
 [prefs setInteger:scope forKey:@"ExifFilterScope"];
 if(!scope){
  [prefs removeObjectForKey:@"GlobalExifFilter"];
  [prefs removeObjectForKey:@"FolderExifFilters"];
 }else [self rememberExifFilter];
 [self refreshCounts];
}
-(void)addFolders:(NSArray<NSURL*>*)urls{
 if(!urls.count)return;
 [self save];externalFiles=nil;previewTarget=nil;
 NSMutableOrderedSet *list=[NSMutableOrderedSet orderedSetWithArray:paths];
 for(NSURL *url in urls)[list addObject:url.URLByResolvingSymlinksInPath.path];
 paths=list.array;[prefs setObject:paths forKey:@"Folders"];
 root=urls.firstObject.URLByResolvingSymlinksInPath.path;
 [prefs setObject:root forKey:@"LastFolder"];
 NSMutableOrderedSet *recent=[NSMutableOrderedSet orderedSetWithObject:root];
 [recent addObjectsFromArray:[prefs arrayForKey:@"RecentFolders"]?:@[]];
 [recent addObjectsFromArray:paths];
 [prefs setObject:recent.array forKey:@"RecentFolders"];
 totalFrames=0;
 NSDictionary *state=[prefs dictionaryForKey:@"Positions"][root];
 mode=[state[@"mode"] intValue];if(mode<0||mode>2)mode=0;
 [self loadZoom:state];
 sort=[state[@"sort"] intValue];reverse=[state[@"reverse"] boolValue];recursive=[state[@"recursive"] boolValue];restore=state[@"file"];offset=[state[@"offset"] doubleValue];
 keyboardFocus=NO;[chosen removeAllObjects];focus=anchor=nil;alternate=0;single=selecting=filter=failed=NO;cameraOnly=[self savedExifFilter];items=all=@[];current=0;
 _window.title=root.lastPathComponent;_window.representedURL=[NSURL fileURLWithPath:root];
 [self clearTiles];[self buildRail];[self resume];[self arrange];[board scrollPoint:NSZeroPoint];
 for(RGFolderRow *row in folders.subviews)if([row isKindOfClass:RGFolderRow.class]&&row.active){[row scrollRectToVisible:row.bounds];break;}
}
-(void)add:(id)sender{
 NSOpenPanel *p=NSOpenPanel.openPanel;p.canChooseDirectories=YES;p.canChooseFiles=NO;p.allowsMultipleSelection=YES;p.prompt=RGText(@"Добавить");
 if([p runModal]==NSModalResponseOK)[self addFolders:p.URLs];
}
-(void)moveFolder:(NSString*)source relativeTo:(NSString*)target after:(BOOL)after{
 if([source isEqual:target]||![paths containsObject:source]||![paths containsObject:target])return;
 NSMutableArray *list=paths.mutableCopy;[list removeObject:source];
 [list insertObject:source atIndex:[list indexOfObject:target]+after];
 paths=list.copy;[prefs setObject:paths forKey:@"Folders"];
 [self buildRail];
}
-(void)buildRail{
 for(NSView *v in folders.subviews.copy)[v removeFromSuperview];
 int y=0;
 NSArray *pins=[prefs arrayForKey:@"Pinned"]?:@[];
 for(int pass=0;pass<2;pass++){
  if(!pass&&!pins.count)continue;
  if(pins.count){
   NSTextField *section=text(folders,pass?RGText(@"Остальные"):RGText(@"Закреплённые"),12);
   section.frame=R(26,y+3,145,20);section.textColor=NSColor.secondaryLabelColor;y+=27;
  }
  for(NSString *path in paths){
   if([pins containsObject:path]==pass)continue;
   RGFolderRow *b=[RGFolderRow new];b.title=path.lastPathComponent;b.bordered=NO;
   b.target=self;b.action=@selector(openPath:);b.font=[NSFont systemFontOfSize:15 weight:NSFontWeightMedium];
   b.pinned=!pass;__weak Gallery *weak=self;
   b.moveRow=^(NSString *from,NSString *to,BOOL after){[weak moveFolder:from relativeTo:to after:after];};
   [folders addSubview:b];b.tag=[paths indexOfObject:path];b.toolTip=path;
   b.frame=R(15,y,220,44);((RGPill*)b).row=YES;((RGPill*)b).active=!externalFiles&&[path isEqual:root];b.alignment=NSTextAlignmentLeft;
   b.image=[NSImage imageWithSystemSymbolName:@"folder" accessibilityDescription:nil];b.imagePosition=NSImageLeading;b.cell.lineBreakMode=NSLineBreakByTruncatingMiddle;
   NSMenu *m=[NSMenu new];
   for(NSString *name in @[pass?RGText(@"Закрепить"):RGText(@"Открепить"),RGText(@"Показать в Finder"),RGText(@"Убрать из списка"),RGText(@"Открыть в Camera Raw")]){
    NSMenuItem *it=[m addItemWithTitle:name action:@selector(pathAction:) keyEquivalent:@""];it.target=self;it.representedObject=path;it.tag=m.numberOfItems-1;
   }
   b.menu=m;y+=47;
  }
  y+=10;
 }
 folders.frame=R(0,0,NSWidth(folders.frame)?:244,y+10);if(_window.visible)[self arrange];
 [self refreshCounts];
}
-(void)openPath:(NSButton*)b{[self addFolders:@[[NSURL fileURLWithPath:paths[b.tag]]]];}
-(void)pathAction:(NSMenuItem*)it{
 NSString *path=it.representedObject;
 if(it.tag==3){if(self.editFolder)self.editFolder([NSURL fileURLWithPath:path]);return;}
 if(it.tag==1){[NSWorkspace.sharedWorkspace selectFile:path inFileViewerRootedAtPath:@""];return;}
 NSMutableArray *pins=([prefs arrayForKey:@"Pinned"]?:@[]).mutableCopy;
 if(it.tag==2||[pins containsObject:path])[pins removeObject:path];else [pins addObject:path];
 [prefs setObject:pins forKey:@"Pinned"];
 if(it.tag==2){
  NSMutableArray *recent=([prefs arrayForKey:@"RecentFolders"]?:paths).mutableCopy;
  [recent removeObject:path];[prefs setObject:recent forKey:@"RecentFolders"];
  [counts removeObjectForKey:path];@synchronized(countVersions){[countVersions removeObjectForKey:path];}
  NSMutableArray *list=paths.mutableCopy;[list removeObject:path];paths=list.copy;[prefs setObject:paths forKey:@"Folders"];
  if([path isEqual:root]){if(paths.count)[self addFolders:@[[NSURL fileURLWithPath:paths.firstObject]]];else [self start];}
 }
 [self buildRail];
}
-(void)toggleExifFilter:(id)sender{
 if(!root||single)return;
 cameraOnly=!cameraOnly;[self rememberExifFilter];
 if([prefs integerForKey:@"ExifFilterScope"]==1)[self refreshCounts];
 [self scan:YES];[self arrange];
}
-(NSArray*)photosAt:(NSString*)path explicit:(NSArray*)explicitFiles deep:(BOOL)deep merge:(BOOL)merge jpeg:(BOOL)jpeg exif:(BOOL)checkExif formatter:(NSDateFormatter*)fmt job:(NSOperation*)job total:(NSUInteger*)total failed:(BOOL*)failedOut{
  NSURL *url=[NSURL fileURLWithPath:path];
  NSArray *keys=@[NSURLIsRegularFileKey,NSURLContentModificationDateKey,NSURLFileSizeKey];
  __block BOOL error=![fm isReadableFileAtPath:path];
  NSDirectoryEnumerator *dir=explicitFiles?nil:[fm enumeratorAtURL:url includingPropertiesForKeys:keys options:NSDirectoryEnumerationSkipsHiddenFiles|NSDirectoryEnumerationSkipsPackageDescendants|(deep?0:NSDirectoryEnumerationSkipsSubdirectoryDescendants) errorHandler:^BOOL(NSURL *u,NSError *e){if([u.path isEqual:path])error=YES;return YES;}];
  NSMutableArray *files=[NSMutableArray array];
  id<NSFastEnumeration> candidates=explicitFiles?(id)explicitFiles:(id)dir;
  for(NSURL *u in candidates)@autoreleasepool{
   if(job.cancelled)return nil;
   if(!kind(u))continue;
   NSDictionary *values=[u resourceValuesForKeys:keys error:nil];
   if(![values[NSURLIsRegularFileKey] boolValue])continue;
   RGPhoto *p=[RGPhoto new];p.url=u;p.bytes=[values[NSURLFileSizeKey] unsignedLongLongValue];p.modified=values[NSURLContentModificationDateKey];
   if(fmt||checkExif)p.stamp=kind(u)==1?rawStamp(u):[NSString stringWithFormat:@"%@:%f:%@",u.path,p.modified.timeIntervalSince1970,values[NSURLFileSizeKey]];
   p.ratio=1.5;[files addObject:p];
  }

  // Filter originals before pairing so a missing EXIF record cannot be
  // masked by the metadata of the companion file.
  if(checkExif){
   *total=files.count;
   if(merge&&!explicitFiles){
    NSMutableSet *keys=[NSMutableSet set];
    for(RGPhoto *file in files)[keys addObject:file.url.path.stringByDeletingPathExtension];
    *total=keys.count;
   }
   NSMutableArray *matches=[NSMutableArray array];
   for(RGPhoto *p in files)@autoreleasepool{
    if(job.cancelled)return nil;
    NSNumber *match=[self->exifMatches objectForKey:p.stamp];
    if(!match){
     NSDictionary *meta=properties(p.url);
     match=@(hasCameraExif(meta));
     if(meta.count)[self->exifMatches setObject:match forKey:p.stamp];
     if(fmt&&match.boolValue)readDimensions(p,fmt,meta);
    }
    if(match.boolValue)[matches addObject:p];
   }
   files=matches;
  }
  NSArray *group=grouped(files,merge&&!explicitFiles,jpeg);
  if(!checkExif)*total=group.count;
  *failedOut=error;
  return group;
}
-(void)showCounts{
 for(RGFolderRow *row in folders.subviews){
  if(![row isKindOfClass:RGFolderRow.class])continue;
  NSString *number=counts[row.toolTip]?:@"…";
  if(![number isEqual:row.countText]){
   row.countText=number;row.needsDisplay=YES;
   row.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",row.title,number];
  }
 }
}
-(void)updateCurrentCount{
 if(!root||externalFiles)return;
 @synchronized(countVersions){[countVersions removeObjectForKey:root];}
 counts[root]=failed?@"—":(cameraOnly||filter)?[NSString stringWithFormat:@"%lu/%lu",items.count,totalFrames]:@(items.count).stringValue;
 [self showCounts];
}
-(void)refreshCounts{
 [counter cancelAllOperations];
 [self showCounts];
 BOOL merge=![prefs boolForKey:@"Separate"];
 NSInteger scope=[prefs integerForKey:@"ExifFilterScope"];
 NSDictionary *positions=[prefs dictionaryForKey:@"Positions"],*saved=[prefs dictionaryForKey:@"FolderExifFilters"];
 for(NSString *path in paths){
  if(!externalFiles&&[root isEqual:path])continue;
  BOOL deep=[positions[path][@"recursive"] boolValue];
  BOOL check=scope==1?[prefs boolForKey:@"GlobalExifFilter"]:scope==2&&[saved[path] boolValue];
  NSBlockOperation *op=[NSBlockOperation new];__weak NSOperation *weak=op;
  [op addExecutionBlock:^{@autoreleasepool{
   NSOperation *job=weak;if(!job||job.cancelled)return;
   NSDate *date=[fm attributesOfItemAtPath:path error:nil].fileModificationDate;
   NSArray *version=@[date?:NSNull.null,@(deep),@(merge),@(check)];
   @synchronized(self->countVersions){
    if(!deep&&date&&[self->countVersions[path] isEqual:version])return;
   }
   NSUInteger total=0;BOOL error=NO;
   NSArray *photos=[self photosAt:path explicit:nil deep:deep merge:merge jpeg:NO exif:check formatter:nil job:job total:&total failed:&error];
   if(job.cancelled)return;
   NSString *value=error?@"—":check?[NSString stringWithFormat:@"%lu/%lu",photos.count,total]:@(total).stringValue;
   dispatch_async(dispatch_get_main_queue(),^{
    if(job.cancelled||(!self->externalFiles&&[path isEqual:self->root])||![self->paths containsObject:path])return;
    @synchronized(self->countVersions){if(!error)self->countVersions[path]=version;else [self->countVersions removeObjectForKey:path];}
    self->counts[path]=value;[self showCounts];
   });
  }}];
  [counter addOperation:op];
 }
}
-(void)scan:(BOOL)force{
 if(!root){[self arrange];return;}
 NSUInteger token=++epoch;busy=YES;
 [reader cancelAllOperations];
 NSArray *explicitFiles=externalFiles;
 NSString *path=root;BOOL deep=recursive,merge=![prefs boolForKey:@"Separate"],jpeg=[prefs boolForKey:@"JPEG"];
 int order=sort;BOOL descending=reverse,checkExif=cameraOnly;
 NSArray *previous=all;
 NSBlockOperation *op=[NSBlockOperation new];__weak NSOperation *weak=op;
 [op addExecutionBlock:^{
  NSDateFormatter *fmt=[NSDateFormatter new];fmt.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];fmt.dateFormat=@"yyyy:MM:dd HH:mm:ss";
  NSUInteger total=0;BOOL error=NO;
  NSArray *group=[self photosAt:path explicit:explicitFiles deep:deep merge:merge jpeg:jpeg exif:checkExif formatter:fmt job:weak total:&total failed:&error];
  if(!group||weak.cancelled)return;
  NSMutableDictionary *known=[NSMutableDictionary dictionary];
  for(RGPhoto *p in previous)known[p.stamp]=p;
  for(RGPhoto *p in group)@autoreleasepool{
   if(weak.cancelled)return;
   RGPhoto *old=known[p.stamp];
   if(old&&!p.taken){p.ratio=old.ratio;p.taken=old.taken;}
   if(order==1&&!p.taken)dimensions(p,fmt);
  }
  NSArray *ordered=[group sortedArrayUsingComparator:^NSComparisonResult(RGPhoto *a,RGPhoto *b){
   NSComparisonResult r=order==1?[@(a.taken) compare:@(b.taken)]:order==2?[a.modified compare:b.modified]:NSOrderedSame;
   if(!r)r=[a.url.lastPathComponent localizedStandardCompare:b.url.lastPathComponent];
   if(!r)r=[a.url.path compare:b.url.path];return descending?(NSComparisonResult)-r:r;
  }];
  BOOL changed=force||ordered.count!=previous.count;
  if(!changed)for(NSUInteger i=0;i<ordered.count;i++){
   RGPhoto *a=ordered[i],*b=previous[i];
   if(!sameVersions(a,b)){changed=YES;break;}
  }
  if(!changed){
   dispatch_async(dispatch_get_main_queue(),^{if(token==self->epoch){self->busy=NO;self->totalFrames=total;BOOL refresh=error!=self->failed||!self->items.count;self->failed=error;[self updateCurrentCount];if(refresh)[self arrange];}});return;
  }
  // Large RAW sets can be navigated before opening every original. The visible
  // previews supply the aspect ratios. Date sorting still needs all EXIF dates.
  for(RGPhoto *p in ordered)@autoreleasepool{
   if(weak.cancelled)return;
   if(!p.taken&&ordered.count<40)dimensions(p,fmt);
  }
  dispatch_async(dispatch_get_main_queue(),^{if(token==self->epoch){self->busy=NO;self->failed=error;self->totalFrames=total;[self apply:ordered];}});
 }];
 [reader addOperation:op];
}
-(NSInteger)find:(NSString*)path{
 if(path)for(NSInteger i=0;i<items.count;i++)if([items[i] indexOfPath:path]!=NSNotFound)return i;
 return -1;
}
-(BOOL)starred:(RGPhoto*)p{return [p matchesPaths:stars];}
-(void)apply:(NSArray*)pictures{
 if(items.count&&!single)[self save];
 all=pictures;
 NSMutableArray *list=[NSMutableArray array];NSMutableSet *keep=[NSMutableSet set];
 for(RGPhoto *p in all){
  if(filter&&![self starred:p])continue;
  [list addObject:p];
  if([p matchesPaths:chosen])[keep addObject:p.url.path];
 }
 if(chosen.count&&!keep.count){selecting=NO;anchor=nil;}
 chosen=keep;items=list;[self updateCurrentCount];
 NSInteger found=[self find:focus];
 if(single&&found<0){single=NO;alternate=NO;[hide invalidate];empty.textColor=NSColor.secondaryLabelColor;}
 current=MAX(0,found);
 if(single&&found>=0)alternate=[items[current] indexOfPath:focus];
 [self clearTiles];
 if(previewTarget&&!busy){
  NSInteger index=[self find:previewTarget];NSString *requested=previewTarget;previewTarget=nil;
  if(index>=0){
   current=index;alternate=[items[index] indexOfPath:requested];single=YES;
   restore=items[index].url.path;offset=0;[self displayPhoto];return;
  }
 }
 if(single)[self displayPhoto];else{[self arrange];[self restorePosition];}
}
-(void)restorePosition{
 NSInteger i=[self find:restore];if(i<=0&&offset<=0){[board scrollPoint:NSZeroPoint];[self fill];return;}if(i<0)i=0;
 if(i>=frames.count)return;
 NSRect r=frames[i].rectValue;
 [board scrollPoint:mode==2?NSMakePoint(NSMinX(r)+offset,0):NSMakePoint(0,NSMinY(r)+offset)];
 [self fill];
}
-(NSInteger)indexAt:(NSPoint)p{
 NSInteger lo=0,hi=frames.count;
 while(lo<hi){NSInteger m=(lo+hi)/2;NSRect r=frames[m].rectValue;
  if(mode==2?NSMaxX(r)<=p.x:NSMaxY(r)<=p.y)lo=m+1;else hi=m;
 }
 if(mode!=2)while(lo+1<frames.count&&NSMaxX(frames[lo].rectValue)<p.x&&NSMinY(frames[lo+1].rectValue)<=p.y)lo++;
 return lo;
}
-(void)arrange{
 NSRect bounds=_window.contentView.bounds;
 CGFloat w=NSWidth(bounds),h=NSHeight(bounds);
 CGFloat left=panel&&!single?MIN(railWidth,w-360):0;
 CGFloat body=h-(barPinned?galleryTopSpace:0);

 ((RGWindow*)_window).sidebarArea=R(0,0,left,h);
 rail.hidden=brand.hidden=railAdd.hidden=folderHeading.hidden=divider.hidden=!left;
 if(left){
  BOOL slim=left<225;
  brand.frame=R(0,h-120,left,62);
  CGFloat tx=25;
  nameLabel.font=[NSFont systemFontOfSize:slim?18:22 weight:NSFontWeightBold];
  CGFloat nameWidth=ceil([nameLabel.stringValue sizeWithAttributes:@{NSFontAttributeName:nameLabel.font}].width)+5;
  nameLabel.frame=R(tx,28,nameWidth,29);
  versionLabel.frame=R(tx+nameWidth+4,29,left-tx-nameWidth-8,20);
  releaseBadge.frame=R(left-37,26,30,30);
  if(!releaseBadge.hidden)versionLabel.frame=R(tx+nameWidth+4,29,MAX(0,left-tx-nameWidth-43),20);
  cameraLabel.frame=R(tx,6,left-tx-5,20);
  folderHeading.frame=R(25,h-161,left-80,21);
  railAdd.frame=R(left-52,h-168,36,36);
  rail.frame=R(0,10,left,h-183);
  divider.frame=R(left-4,0,9,body);
  [folders setFrameSize:NSMakeSize(left,NSHeight(folders.frame))];
  for(NSView *row in folders.subviews)if([row isKindOfClass:NSButton.class])[row setFrameSize:NSMakeSize(left-30,44)];
 }
 BOOL returning=top.hidden&&!single;
 top.hidden=single;
 if(single){[barTimer invalidate];barTimer=nil;}
 else if(returning)[self revealBar];
 symbol(pinButton,barPinned?@"pin.fill":@"pin",barPinned?RGText(@"Открепить панель"):RGText(@"Закрепить панель"));
 pinButton.active=barPinned;pinButton.needsDisplay=YES;
 ((RGPill*)side).active=left>0;side.needsDisplay=YES;
 side.toolTip=left?RGText(@"Скрыть панель папок"):RGText(@"Показать панель папок");side.accessibilityLabel=side.toolTip;
 tally.stringValue=[photoCount(items.count) stringByAppendingString:busy?@"…":@""];
 folderTitle.stringValue=externalFiles?RGText(@"Выбранные снимки"):(root.lastPathComponent?:@"RawGo");
 folderTitle.toolTip=externalFiles?folderTitle.stringValue:root;
 tally.hidden=folderTitle.hidden=left>0;
 tally.textColor=[NSColor colorWithWhite:1 alpha:.72];
 pick.enabled=items.count>0;
 BOOL every=items.count&&chosen.count==items.count;
 symbol(pick,!selecting?@"checkmark.rectangle.stack":every?@"minus.square.fill":@"checkmark.square.fill",
  !selecting?RGText(@"Войти в режим выбора"):every?RGText(@"Снять всё"):RGText(@"Выбрать всё"));
 pick.contentTintColor=selecting?NSColor.controlAccentColor:nil;
 ((RGPill*)pick).active=selecting;pick.needsDisplay=YES;
 // Sections: navigation, layout and zoom, filtering and selection, app actions.
 // Keep the bar centered on the canvas, reserving equal margins for the traffic lights.
 CGFloat room=left?w-left-28:w-192;
 CGFloat titleSpace=0;
 if(!folderTitle.hidden){
  CGFloat desired=MAX(folderTitle.intrinsicContentSize.width,tally.intrinsicContentSize.width)+20;
  titleSpace=MIN(MAX(116,ceil(desired)),MIN(260,room*.26));
 }
 CGFloat usable=room-titleSpace;
 CGFloat step=usable<370?25:usable<420?28:usable<535?32:usable<670?36:40;
 CGFloat zoomStep=step-8,gap=usable<370?6:usable<420?8:usable<670?12:18;
 sortButton.hidden=usable<545;starFilter.hidden=usable<480;
 CGFloat fixed=16+3*gap+(7+!sortButton.hidden+!starFilter.hidden)*step+2*zoomStep;
 CGFloat lw=usable>=810?140:step,filterWidth=usable>=655?92:step;
 CGFloat track=MIN(104+MAX(0,w-900)*.15,MIN(202,usable-fixed-lw-filterWidth));
 CGFloat barWidth=titleSpace+filterWidth+lw+track+fixed;
 top.frame=R(left+(w-left-barWidth)/2,h-68,barWidth,56);
 ((RGWindow*)_window).toolbarArea=single?NSZeroRect:barPinned?R(0,body,w,galleryTopSpace):top.frame;
 CGFloat x=8;
 side.frame=R(x,9,step,38);x+=step;
 if(!folderTitle.hidden){
  folderTitle.frame=R(x+8,27,titleSpace-14,19);
  tally.frame=R(x+8,10,titleSpace-14,16);x+=titleSpace;
 }
 barRules[0].frame=R(floor(x+gap/2),16,1,24);x+=gap;
 layout.frame=R(x,9,lw,38);x+=lw;
 captionButton.frame=R(x,9,step,38);x+=step;
 symbol(captionButton,@[@"tag",@"doc.text",@"photo"][captionMode],@[RGText(@"Значки форматов"),RGText(@"Имена и размеры файлов"),RGText(@"Только фото")][captionMode]);
 if(!sortButton.hidden){sortButton.frame=R(x,9,step,38);x+=step;}
 smaller.frame=R(x,9,zoomStep,38);x+=zoomStep;
 slider.frame=R(x,16,track,24);x+=track;
 larger.frame=R(x,9,zoomStep,38);x+=zoomStep;
 barRules[1].frame=R(floor(x+gap/2),16,1,24);x+=gap;
 exifFilter.frame=R(x,9,filterWidth,38);x+=filterWidth;
 if(!starFilter.hidden){starFilter.frame=R(x,9,step,38);x+=step;}
 pick.frame=R(x,9,step,38);x+=step;
 barRules[2].frame=R(floor(x+gap/2),16,1,24);x+=gap;
 compactButton.frame=R(x,9,step,38);x+=step;
 preferences.frame=R(x,9,step,38);x+=step;
 more.frame=R(x,9,step,38);x+=step;
 pinButton.frame=R(x,9,step,38);
 for(RGPill *button in @[side,exifFilter,layout,pick,compactButton,preferences,more,sortButton,starFilter,pinButton,captionButton])button.plain=YES;
 symbol(sortButton,@"arrow.up.arrow.down",RGText(@"Сортировка"));
 sortButton.enabled=root!=nil;sortButton.active=sort!=0||reverse;sortButton.needsDisplay=YES;
 symbol(starFilter,filter?@"heart.fill":@"heart",RGText(@"Только отмеченные"));
 starFilter.enabled=root!=nil;starFilter.active=filter;starFilter.needsDisplay=YES;
 exifFilter.active=cameraOnly;exifFilter.enabled=root!=nil;
 symbol(exifFilter,cameraOnly?@"line.3.horizontal.decrease.circle.fill":@"line.3.horizontal.decrease.circle",
        cameraOnly?RGText(@"Снять фильтр EXIF"):RGText(@"Только фотографии с данными камеры EXIF"));
 exifFilter.imagePosition=NSImageLeading;
 exifFilter.title=busy&&cameraOnly?@"EXIF…":@"EXIF";exifFilter.needsDisplay=YES;
 layout.image=[NSImage imageWithSystemSymbolName:@[@"rectangle.split.2x1",@"square.grid.2x2",@"rectangle.split.1x2"][mode] accessibilityDescription:nil];
 layout.imagePosition=NSImageLeading;
 layout.title=[@[RGText(@"Ряды"),RGText(@"Сетка"),RGText(@"Лента")][mode] stringByAppendingString:@"   ⌄"];layout.toolTip=layout.title;
 slider.toolTip=RGText(@"Размер снимков · ⌘− / ⌘+");
 scroll.wantsLayer=YES;scroll.layer.masksToBounds=YES;
 scroll.layer.maskedCorners=kCALayerMinXMaxYCorner;scroll.layer.cornerRadius=left?15:0;
 // In vertical layouts the clearance belongs to the document and scrolls away.
 scroll.frame=R(left,0,w-left,!single&&mode==2?body:h);
 scroll.hasHorizontalScroller=!single&&mode==2;scroll.hasVerticalScroller=!single&&mode!=2;
 board.horizontal=!single&&mode==2;photo.hidden=!single;
 addFirst.hidden=root!=nil;addFirst.frame=R(left+(w-left)/2-105,h/2-60,210,42);
 empty.frame=R(left+10,h/2,w-left-20,26);empty.hidden=items.count>0;
 empty.stringValue=!root?RGText(@"Перетащите папку или снимки сюда"):busy?RGText(@"Загружаем снимки…"):failed?RGText(@"Папка недоступна. Подключите диск или выберите другую папку."):cameraOnly?RGText(@"Нет совпадений. Отключите фильтр EXIF."):filter?RGText(@"Нет отмеченных снимков. Отключите фильтр избранного."):RGText(@"Нет снимков. Выберите другую папку или включите подпапки в меню •••.");
 [details place:R(w-364,96,346,MIN(650,h-136)) visible:single&&showInfo];
 [self controls];
 if(single){[self fit];return;}
 [scroll.layer removeAnimationForKey:kCATransition];photo.image=nil;details.image=nil;if(details.rows){details.rows=nil;[details render];}board.single=NO;
 [self layoutPhotos];
}
-(void)layoutPhotos{
 [frames removeAllObjects];
 CGFloat width=scroll.contentSize.width,height=scroll.contentSize.height;
 CGFloat inset=barPinned?pinnedFirstRow:0;
 BOOL horizontal=mode==2;
 CGFloat extent=horizontal?height:width,available=MAX(1,extent-(horizontal&&!barPinned?6:12));
 if(stepCount<0||stepCount*6>=extent-6)stepCount=0;
 CGFloat maximum=MAX(121,available/(horizontal?2.0/3:mode==0?1.5:1));
 if(slider.maxValue!=maximum)slider.maxValue=maximum;
 if(maximumZoom)scale=maximum;
 CGFloat size=MIN(maximum,MAX(120,scale));
 slider.doubleValue=size;
 NSSize content=layoutFrames(items,frames,mode,stepCount,barPinned,inset,fitFraction,
                             width,height,size,maximum,available);
 board.frame=R(0,0,MAX(width,content.width),MAX(height,content.height+(chosen.count&&mode!=2?80:0)));[self fill];
}
-(NSURL*)visibleFile{
 RGPhoto *p=items[current];return alternate&&alternate<=p.others.count?p.others[alternate-1].url:p.url;
}
-(NSURL*)output:(RGPhoto*)p{
 if(p.others.count&&[prefs boolForKey:@"SendRaw"]){
  if(single&&kind([self visibleFile])==1)return [self visibleFile];
  for(RGPhoto *version in p.versions)if(kind(version.url)==1)return version.url;
 }
 return single?[self visibleFile]:p.url;
}
-(void)controls{
 CGFloat w=NSWidth(scroll.frame),available=NSWidth(_window.contentView.bounds)-24;
 BOOL compact=w<940;
 CGFloat baseWidth=compact?622:786,formatWidth=0;
 if(single&&items[current].others.count){
  NSArray<RGPhoto*> *versions=items[current].versions;
  NSMutableArray *names=[NSMutableArray arrayWithCapacity:versions.count];
  for(NSUInteger i=0;i<versions.count;i++)
   [names addObject:formatName(versions[i].url)];
  NSString *active=names[alternate];
  NSUInteger formatOffset=0;
  for(NSUInteger i=0;i<alternate;i++)formatOffset+=[names[i] length]+2;
  ((RGPill*)swap).formatRange=NSMakeRange(formatOffset,active.length);
  swap.font=[NSFont systemFontOfSize:compact?12:14 weight:NSFontWeightSemibold];
  NSDictionary *attrs=@{NSFontAttributeName:swap.font};
  NSString *title=[names componentsJoinedByString:@"  "];
  CGFloat limit=MIN(available-baseWidth,compact?190:300);
  swap.toolTip=[NSString stringWithFormat:@"%@ · %@\n%@",RGText(@"Сменить версию"),versions[(alternate+1)%versions.count].url.lastPathComponent,title];
  formatWidth=MIN(limit,MAX(compact?72:94,ceil([title sizeWithAttributes:attrs].width)+18));
  swap.title=title;swap.contentTintColor=[NSColor colorWithWhite:1 alpha:.8];
  ((RGPill*)swap).activeFormat=active;swap.needsDisplay=YES;
  swap.accessibilityLabel=[NSString stringWithFormat:@"%@ (%@) · %@",active,RGText(@"отображается"),swap.toolTip];
 }
 CGFloat b=single?MIN(available,baseWidth+formatWidth):MIN(660,available);
 if(more.superview!=(single?bottom:top))[(single?bottom:top) addSubview:more];
 bottom.frame=R(MIN(available+12-b,NSMinX(scroll.frame)+(w-b)/2),18,b,60);
 bottom.hidden=!single&&!chosen.count;
 if(!single)bottom.alphaValue=1;
 afterNav.hidden=afterZoom.hidden=!single;
 count.hidden=clear.hidden=single;
 for(NSView *v in @[back,caption,prev,next,swap,fav,info,zoomButton,fillButton])v.hidden=!single;
 edit.frame=R(b-217,10,205,40);
 if(single){
  RGPhoto *p=items[current];
  CGFloat step=compact?34:46,x=10,gutter=compact?14:24;
  back.frame=R(x,10,step,40);x+=step+6;
  prev.frame=R(x,10,step,40);x+=step;
  CGFloat n=compact?72:106;
  caption.frame=R(x,20,n,22);caption.alignment=NSTextAlignmentCenter;
  caption.font=[NSFont monospacedDigitSystemFontOfSize:compact?12:14 weight:NSFontWeightMedium];
  caption.stringValue=[NSString stringWithFormat:compact?@"%ld/%lu":RGText(@"%ld из %lu"),current+1,items.count];x+=n;
  next.frame=R(x,10,step,40);x+=step;
  afterNav.frame=R(x+gutter/2,19,1,22);x+=gutter;
  prev.enabled=current>0;next.enabled=current+1<items.count;
  swap.hidden=!p.others.count;
  if(p.others.count){
   swap.frame=R(x,10,formatWidth,40);x+=formatWidth;
  }
  zoomButton.frame=R(x,10,compact?73:77,40);x+=NSWidth(zoomButton.frame);
  zoomButton.title=!zoom?@"100%":manualZoom?[NSString stringWithFormat:@"%.0f%%",zoom*100]:@"FIT";
  RGPill *zoomPill=(RGPill*)zoomButton;
  zoomPill.hoverTitle=manualZoom&&zoom?@"FIT":nil;
  zoomPill.needsDisplay=YES;
  zoomButton.contentTintColor=NSColor.controlAccentColor;
  zoomButton.toolTip=zoom?RGText(@"Вписать"):RGText(@"100% оригинала");
  fillButton.frame=R(x,10,step,40);x+=step;
  symbol(fillButton,@"arrow.up.left.and.arrow.down.right",RGText(@"Автозаполнение при близких пропорциях"));
  fillButton.contentTintColor=autoFill?NSColor.controlAccentColor:nil;
  ((RGPill*)fillButton).active=autoFill;
  fillButton.accessibilityValue=autoFill?@YES:@NO;
  fillButton.needsDisplay=YES;
  afterZoom.frame=R(x+gutter/2,19,1,22);x+=gutter;
  fav.frame=R(x,10,step,40);x+=step;symbol(fav,[self starred:p]?@"heart.fill":@"heart",RGText(@"Отметить"));
  info.frame=R(x,10,compact?53:56,40);x+=NSWidth(info.frame);info.contentTintColor=showInfo?NSColor.controlAccentColor:nil;
  more.frame=R(x,10,step,40);x+=step+6;
  for(RGPill *button in @[back,prev,next,swap,fav,zoomButton,fillButton,info])button.plain=YES;
  edit.frame=R(x,10,b-x-10,40);
  NSURL *url=[self output:p];edit.title=[@"Camera Raw · " stringByAppendingString:formatName(url)];
 }else if(chosen.count){
  int raw=0,jpg=0;for(RGPhoto *p in items)if([chosen containsObject:p.url.path]){int k=kind([self output:p]);raw+=k==1;jpg+=k==2;}
  count.frame=R(21,19,b-386,22);count.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];count.stringValue=[NSString stringWithFormat:b<610?@"%lu  ·  %d RAW  ·  %d JPG%@":RGText(@"Выбрано %lu     %d RAW  ·  %d JPG%@"),chosen.count,raw,jpg,chosen.count>raw+jpg?RGText(@"  + др."):@""];
  clear.frame=R(b-357,10,130,40);edit.title=RGText(@"Открыть в Camera Raw  ↗");
 }
}
-(void)cancelRenders{
 if(!purgeJob||purgeJob.finished){[renderer cancelAllOperations];return;}
 for(NSOperation *op in renderer.operations)if(op!=purgeJob)[op cancel];
}
-(NSOperation*)develop:(NSURL*)url limit:(int)limit priority:(BOOL)priority ready:(void (^)(NSImage*))ready{
 NSString *version=self.cameraVersion;
 if(!version.length||kind(url)!=1||![NSBundle.mainBundle.bundleIdentifier isEqual:@"local.lesa.RawGo"])return nil;
 NSBlockOperation *job=[NSBlockOperation new];__weak NSOperation *weak=job;
 job.queuePriority=priority?NSOperationQueuePriorityVeryHigh:NSOperationQueuePriorityNormal;
 [job addExecutionBlock:^{@autoreleasepool{
  NSOperation *operation=weak;if(!operation||operation.cancelled)return;
  NSImage *image=renderRaw(url,version,limit,operation);
  if(image&&!operation.cancelled)dispatch_async(dispatch_get_main_queue(),^{if(!operation.cancelled)ready(image);});
 }}];
 if(purgeJob&&!purgeJob.finished)[job addDependency:purgeJob];
 [renderer addOperation:job];return job;
}
-(void)resetAutoFit{
 [snapTimer invalidate];snapTimer=nil;
 fitFraction=[prefs boolForKey:@"DisableAutoFit"]?0:1;
}
-(void)clearTiles{

 [self resetAutoFit];
 [scrollIdle invalidate];scrollIdle=nil;[ratioTimer invalidate];ratioTimer=nil;ratiosChanged=NO;
 [self cancelRenders];
 [loader cancelAllOperations];[tasks removeAllObjects];
 for(Tile *t in tiles.allValues)[t removeFromSuperview];[tiles removeAllObjects];
}
-(void)applyRatios{
 [ratioTimer invalidate];ratioTimer=nil;
 if(!ratiosChanged||single||scrollIdle||snapTimer||!_window.visible)return;
 ratiosChanged=NO;
 if(mode==1||!frames.count||items.count!=frames.count)return;
 NSRect visible=board.visibleRect;
 if(NSEqualPoints(visible.origin,NSZeroPoint))[self layoutPhotos];
 else [self relayoutAround:NSMakePoint(NSMidX(visible),NSMidY(visible))];
}
-(void)recordRatio:(NSImage*)image forPhoto:(RGPhoto*)p{
 if(!image||p.taken||image.size.height<=0||image.size.width<=0)return;
 CGFloat ratio=image.size.width/image.size.height;
 if(fabs(ratio-p.ratio)<.005)return;
 p.ratio=ratio;ratiosChanged=YES;
 if(!ratioTimer&&!scrollIdle){
  __weak Gallery *weak=self;
  ratioTimer=[NSTimer scheduledTimerWithTimeInterval:.055 repeats:NO block:^(NSTimer *timer){[weak applyRatios];}];
 }
}
-(void)scrolled:(NSNotification*)n{
 if(single)return;
 // Keep embedded previews flowing. Only start new ACR work after scrolling settles.
 if(scrollIdle)scrollIdle.fireDate=[NSDate dateWithTimeIntervalSinceNow:.14];
 else{
  __weak Gallery *weak=self;
  scrollIdle=[NSTimer scheduledTimerWithTimeInterval:.14 repeats:NO block:^(NSTimer *timer){
   Gallery *g=weak;if(!g)return;
   g->scrollIdle=nil;
   if(!g->single&&g.window.visible){[g applyRatios];[g fillForScroll:YES];}
  }];
 }
 [self fillForScroll:YES];
 if(!keyboardFocus&&!selecting&&frames.count==items.count&&items.count){
  NSPoint pt=board.visibleRect.origin;
  if(mode==2)pt.x+=NSWidth(board.visibleRect)/2;
  current=MIN((NSInteger)items.count-1,[self indexAt:pt]);focus=items[current].url.path;
 }
}
-(void)cycleCaption:(id)sender{
 captionMode=(captionMode+1)%3;[prefs setInteger:captionMode forKey:@"CaptionMode"];
 [self arrange];[self revealBar];
}
-(void)fill{[self fillForScroll:NO];}
-(void)fillForScroll:(BOOL)scrolling{
 if(single||frames.count!=items.count)return;
 NSRect visible=board.visibleRect;
 NSRect area=NSInsetRect(visible,mode==2?-NSWidth(visible)*.7:0,mode==2?0:-NSHeight(visible)*.7);
 for(NSNumber *n in tiles.allKeys)if(n.integerValue>=frames.count||!NSIntersectsRect(frames[n.integerValue].rectValue,area)){
 [tiles[n].renderJob cancel];[tasks[n] cancel];[tasks removeObjectForKey:n];[tiles[n] removeFromSuperview];[tiles removeObjectForKey:n];
 }
 for(NSInteger i=[self indexAt:area.origin];i<frames.count;i++){
  NSRect r=frames[i].rectValue;if(!NSIntersectsRect(r,area))break;
  RGPhoto *p=items[i];NSNumber *key=@(i);Tile *t=tiles[key];BOOL fresh=!t;
  if(!t){
   t=[Tile new];t.wantsLayer=YES;t.bordered=NO;t.title=@"";t.tag=i;t.target=self;t.action=@selector(clicked:);t.toolTip=p.url.lastPathComponent;
   if(p.others.count){
    NSMutableString *tip=[NSMutableString stringWithFormat:@"✓ %@  (%@)",p.url.lastPathComponent,RGText(@"отображается")];
    for(RGPhoto *other in p.others)[tip appendFormat:@"\n   %@",other.url.lastPathComponent];
    t.toolTip=tip;
   }
   t.caption=[RGTileCaption new];t.caption.item=p;[t addSubview:t.caption];
   __weak Gallery *weak=self;t.held=^(Tile *tile){[weak hold:tile];};t.context=^NSMenu*(NSInteger idx){return [weak context:idx];};
   tiles[key]=t;[board addSubview:t];
  }
  BOOL onScreen=NSIntersectsRect(visible,r);
  if(fresh||!scrolling){
   if(!NSEqualRects(t.frame,r))t.frame=r;
   BOOL focused=keyboardFocus&&i==current,selected=[chosen containsObject:p.url.path];
   RGTileCaption *label=t.caption;
   BOOL starred=[self starred:p],hidePair=[prefs boolForKey:@"HideBadge"];
   CGFloat height=MIN(NSHeight(r),captionMode==RGFiles&&p.others.count?43+17*p.others.count:45);
   NSRect area=R(0,NSHeight(r)-height,NSWidth(r),height);
   label.hidden=captionMode==RGOnlyPhotos;
   if(fresh||label.mode!=captionMode||label.starred!=starred||label.hidePair!=hidePair||!NSEqualRects(label.frame,area)){
    label.frame=area;label.mode=captionMode;label.starred=starred;label.hidePair=hidePair;label.needsDisplay=YES;
   }
   if(fresh||t.focused!=focused||t.square!=(mode==1)||t.chosen!=selected){
    t.focused=focused;t.square=mode==1;t.chosen=selected;
    t.accessibilityLabel=[NSString stringWithFormat:@"%@ %@",t.toolTip,selected?RGText(@"выбрано"):@""];
    t.needsDisplay=YES;
   }
  }else if(!t.photo){
   NSOperation *pending=tasks[key];
   NSOperationQueuePriority priority=onScreen?NSOperationQueuePriorityHigh:NSOperationQueuePriorityLow;
   if(pending&&pending.queuePriority!=priority)pending.queuePriority=priority;
  }
  if(!onScreen&&t.renderJob&&!t.renderJob.executing&&!t.renderJob.finished){
   [t.renderJob cancel];t.renderJob=nil;
  }
  if(!scrollIdle&&onScreen&&!t.renderJob&&kind(p.url)==1){
   __weak Tile *target=t;
   t.renderJob=[self develop:p.url limit:1280 priority:NO ready:^(NSImage *image){
    Tile *tile=target;if(!tile||self->tiles[key]!=tile)return;
    [self recordRatio:image forPhoto:p];
    tile.developed=YES;tile.photo=image;tile.failure=nil;tile.needsDisplay=YES;
    [self->cache setObject:image forKey:p.stamp cost:image.size.width*image.size.height*4];
   }];
  }
  if(!fresh)continue;
  t.photo=[cache objectForKey:p.stamp];if(t.photo){[self recordRatio:t.photo forPhoto:p];continue;}
  NSBlockOperation *op=[NSBlockOperation new];__weak NSOperation *weak=op;tasks[key]=op;
  op.queuePriority=onScreen?NSOperationQueuePriorityHigh:NSOperationQueuePriorityLow;
  [op addExecutionBlock:^{@autoreleasepool{
   if(weak.cancelled)return;
   NSImage *image=listPreview(p.url);if(weak.cancelled)return;
   dispatch_async(dispatch_get_main_queue(),^{
    if(self->tiles[key]!=t)return;
    [self->tasks removeObjectForKey:key];if(t.developed)return;
    if(image)[self->cache setObject:image forKey:p.stamp cost:image.size.width*image.size.height*4];
    else t.failure=p.url.lastPathComponent;
    [self recordRatio:image forPhoto:p];t.photo=image;t.needsDisplay=YES;
   });
  }}];[loader addOperation:op];
 }
}
-(void)togglePhotoFill:(id)sender{
 if(!single)return;
 autoFill=!autoFill;[prefs setBool:autoFill forKey:@"AutoFillPhoto"];
 manualZoom=NO;zoom=0;
 [self fit];[self controls];[self reveal];
}
-(void)fit{
 NSSize sz=scroll.contentSize,d=photo.image.size;if(!d.width||!d.height)return;
 // Zoom is a ratio of display pixels to original pixels, independent of preview resolution.
 CGFloat f=zoom?zoom*(sourceEdge?:MAX(d.width,d.height))/(_window.backingScaleFactor*MAX(d.width,d.height)):viewerScale(sz,d,autoFill);
 CGFloat w=d.width*f,h=d.height*f;
 // Only manual zoom should create a scrollable canvas. Center any crop.
 board.frame=R(0,0,zoom?MAX(w,sz.width):sz.width,zoom?MAX(h,sz.height):sz.height);
 if(!zoom)[board scrollPoint:NSZeroPoint];
 photo.frame=R((NSWidth(board.bounds)-w)/2,(NSHeight(board.bounds)-h)/2,w,h);
 board.single=!zoom;
}
-(void)reveal{
 if(!single)return;
 bottom.hidden=NO;
 if(bottom.alphaValue<1)[self fadeBar:bottom to:1];
 [hide invalidate];
 __weak Gallery *weak=self;
 hide=[NSTimer scheduledTimerWithTimeInterval:2.7 repeats:NO block:^(NSTimer *t){[weak conceal];}];
}
-(void)fadeBar:(NSView*)bar to:(CGFloat)value{
 [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context){
  context.duration=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion?0:.2;
  bar.animator.alphaValue=value;
 }];
}
-(void)conceal{
 if(!single)return;
 NSPoint p=[_window.contentView convertPoint:_window.mouseLocationOutsideOfEventStream fromView:nil];
 if(NSPointInRect(p,bottom.frame)){[self reveal];return;}
 [self fadeBar:bottom to:0];
}
-(void)transitionPage:(NSInteger)direction{
 NSInteger effect=[prefs integerForKey:@"PageEffect"];
 if(!direction||!photo.image||effect==2||NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion)return;
 CATransition *page=[CATransition animation];
 page.type=effect==1?kCATransitionFade:kCATransitionPush;
 if(!effect)page.subtype=direction>0?kCATransitionFromRight:kCATransitionFromLeft;
 page.duration=effect==1?.16:.21;
 page.timingFunction=[CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
 [scroll.layer addAnimation:page forKey:kCATransition];
}
-(void)refine:(NSURL*)url token:(NSUInteger)token edge:(int)edge{
 [self develop:url limit:edge priority:YES ready:^(NSImage *image){
  if(token!=self->serial||!self->single||![url isEqual:[self visibleFile]])return;
  NSRect old=self->photo.frame,vis=self->board.visibleRect;
  CGFloat x=NSWidth(vis)/2,y=NSHeight(vis)/2;
  CGFloat u=NSWidth(old)?(NSMidX(vis)-NSMinX(old))/NSWidth(old):.5;
  CGFloat v=NSHeight(old)?(NSMidY(vis)-NSMinY(old))/NSHeight(old):.5;

  if(!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
   CATransition *fade=[CATransition animation];fade.type=kCATransitionFade;fade.duration=.16;
   [self->photo.layer addAnimation:fade forKey:kCATransition];
  }
  self->empty.hidden=YES;self->photo.image=image;self->details.image=image;
  if(self->showInfo)[self->details render];
  [self fit];[self controls];
  if(self->zoom)[self->board scrollPoint:NSMakePoint(u*NSWidth(self->photo.frame)-x,v*NSHeight(self->photo.frame)-y)];
 }];
}
-(void)displayPhoto{[self displayPhotoMoving:0];}
-(void)displayPhotoMoving:(NSInteger)direction{
 if(!items.count)return;
 focus=[self visibleFile].path;
 [self clearTiles];[viewer cancelAllOperations];NSUInteger token=++serial;
 NSURL *url=[self visibleFile];manualZoom=NO;zoom=sourceEdge=0;watchStamp=alternate&&alternate<=items[current].others.count?items[current].others[alternate-1].stamp:items[current].stamp;
 [scroll.layer removeAnimationForKey:kCATransition];
 NSImage *preview=alternate?nil:[cache objectForKey:items[current].stamp];
 // Keep the outgoing frame until a cache miss finishes decoding.
 BOOL pending=direction&&!preview&&photo.image;
 if(!pending){
  if(preview)[self transitionPage:direction];
  photo.image=preview;
 }
 details.rows=nil;details.image=nil;[details render];[self arrange];[self reveal];
 caption.toolTip=url.lastPathComponent;
 int edge=MAX(2048,MAX(scroll.contentSize.width,scroll.contentSize.height)*_window.backingScaleFactor);
 [viewer addOperationWithBlock:^{@autoreleasepool{
  NSImage *image=kind(url)==1?(preview?:listPreview(url)):decode(url,edge);
  NSDictionary *meta=properties(url);
  CGFloat nativeEdge=MAX([meta[@"PixelWidth"] doubleValue],[meta[@"PixelHeight"] doubleValue]);
  NSArray *groups=metadataGroups(url,meta);
  dispatch_async(dispatch_get_main_queue(),^{
   if(token!=self->serial||!self->single)return;
   self->sourceEdge=nativeEdge?:MAX(image.size.width,image.size.height);
   self->details.rows=groups;self->details.image=image;if(self->showInfo)[self->details render];
   if(pending&&image)[self transitionPage:direction];
   self->photo.image=image;[self fit];
   [self refine:url token:token edge:edge];
   self->empty.hidden=!!image;self->empty.textColor=NSColor.whiteColor;self->empty.stringValue=RGText(@"Превью недоступно. Попробуйте открыть в Camera Raw.");
  });
 }}];
 for(NSInteger i=current-1;i<=current+1;i+=2)if(i>=0&&i<items.count){
  RGPhoto *p=items[i];if([cache objectForKey:p.stamp])continue;
  [viewer addOperationWithBlock:^{NSImage *img=listPreview(p.url);if(img)[self->cache setObject:img forKey:p.stamp cost:img.size.width*img.size.height*4];}];
 }
}
-(void)openIndex:(NSInteger)i{
 if(i<0||i>=items.count)return;
 if(!single)[self save];
 NSInteger direction=single?i-current:0;
 single=YES;alternate=NO;current=i;[self displayPhotoMoving:direction];[_window makeFirstResponder:board];
}
-(void)goBack:(id)sender{
 if(!single)return;
 [_window makeFirstResponder:board];single=NO;serial++;[self cancelRenders];[viewer cancelAllOperations];[hide invalidate];empty.textColor=NSColor.secondaryLabelColor;
 NSInteger target=current;[self arrange];[self restorePosition];
 current=target;focus=items[current].url.path;
 if(current<frames.count&&!NSIntersectsRect(board.visibleRect,frames[current].rectValue))[board scrollRectToVisible:frames[current].rectValue];
 current=target;focus=items[current].url.path;
 if(filter)[self apply:all];[_window makeFirstResponder:board];
}
-(void)move:(NSInteger)d{
 if(!items.count)return;
 NSInteger i=MAX(0,MIN((NSInteger)items.count-1,current+d));
 if(single){if(i!=current)[self openIndex:i];return;}
 current=i;focus=items[i].url.path;keyboardFocus=YES;[self fill];
 NSRect r=frames[i].rectValue;
 if(mode==2)[board scrollPoint:NSMakePoint(MAX(0,NSMidX(r)-NSWidth(board.visibleRect)/2),0)];
 else{
  if(barPinned){r.origin.y-=galleryTopSpace;r.size.height+=galleryTopSpace;}
  [board scrollRectToVisible:r];
 }
 [board.window makeFirstResponder:board];
}
-(void)step:(NSButton*)b{[self move:b.tag];}
-(void)actual:(id)sender{
 if(!single||!photo.image||!sourceEdge)return;
 manualZoom=NO;zoom=zoom?0:1;
 [self fit];[self controls];[self reveal];
 if(!zoom)return;
 [board scrollPoint:NSMakePoint(MAX(0,(NSWidth(board.bounds)-NSWidth(board.visibleRect))/2),MAX(0,(NSHeight(board.bounds)-NSHeight(board.visibleRect))/2))];
 NSURL *u=[self visibleFile];NSUInteger token=++serial;[self cancelRenders];
 [viewer cancelAllOperations];
 NSImage *shown=photo.image;
 [viewer addOperationWithBlock:^{
  NSImage *original=kind(u)==1?(quickPreview(u,20000)?:shown):decode(u,20000);
  NSArray *groups=metadataGroups(u,properties(u));
  dispatch_async(dispatch_get_main_queue(),^{
   if(self->serial!=token||!self->single||!original)return;
   self->details.rows=groups;self->details.image=original;if(self->showInfo)[self->details render];
   [self refine:u token:token edge:20000];
   self->photo.image=original;[self fit];[self controls];
  });
 }];
}
-(void)setGalleryScale:(CGFloat)value around:(NSPoint)point{
 CGFloat target=MAX(slider.minValue,MIN(slider.maxValue,value));
 if(single)return;
 maximumZoom=target==slider.maxValue;
 if(target==scale&&!stepCount)return;
 stepCount=0;
 for(Tile *tile in tiles.allValues)[tile.layer removeAnimationForKey:@"Reflow"];
 [snapTimer invalidate];snapTimer=nil;
 scale=target;fitFraction=0;
 NSPoint zoomPoint=NSMakePoint(point.x-NSMinX(board.visibleRect),point.y-NSMinY(board.visibleRect));
 [self relayoutAround:point];
 if(!items.count||[prefs boolForKey:@"DisableAutoFit"])return;
 __weak Gallery *weak=self;
 snapTimer=[NSTimer scheduledTimerWithTimeInterval:.18 repeats:NO block:^(NSTimer *timer){
  [weak settleZoom:zoomPoint];
 }];
}
-(void)settleZoom:(NSPoint)zoomPoint{
 if(single||!items.count||[prefs boolForKey:@"DisableAutoFit"])return;
 CFTimeInterval start=CACurrentMediaTime();
 BOOL instant=NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
 __weak Gallery *weak=self;
 snapTimer=[NSTimer scheduledTimerWithTimeInterval:1.0/60 repeats:YES block:^(NSTimer *timer){
  Gallery *g=weak;
  if(!g||g->single||!g->items.count){[timer invalidate];return;}
  CGFloat t=instant?1:MIN(1,(CACurrentMediaTime()-start)/.22);
  g->fitFraction=t*t*(3-2*t);
  NSRect visible=g->board.visibleRect;
  [g relayoutAround:NSMakePoint(NSMinX(visible)+zoomPoint.x,NSMinY(visible)+zoomPoint.y)];
  if(t>=1){[timer invalidate];g->snapTimer=nil;[g applyRatios];}
 }];
}
-(void)relayoutAround:(NSPoint)point{
 NSRect visible=board.visibleRect;
 // A point in a gutter or below a short row has no tile. Use the closest
 // visible edge for scroll compensation, never as a condition for resizing.
 NSInteger anchorIndex=-1;
 CGFloat best=CGFLOAT_MAX;
 NSPoint fixed=point;
 for(NSInteger i=[self indexAt:visible.origin];i<frames.count;i++){
  NSRect rect=frames[i].rectValue;
  if(mode==2?NSMinX(rect)>=NSMaxX(visible):NSMinY(rect)>=NSMaxY(visible))break;
  if(!NSIntersectsRect(rect,visible))continue;
  NSPoint edge=NSMakePoint(MAX(NSMinX(rect),MIN(point.x,NSMaxX(rect))),
                          MAX(NSMinY(rect),MIN(point.y,NSMaxY(rect))));
  CGFloat distance=hypot(point.x-edge.x,point.y-edge.y);
  if(distance<best){best=distance;anchorIndex=i;fixed=edge;}
  if(!best)break;
 }
 NSRect old=anchorIndex>=0?frames[anchorIndex].rectValue:NSZeroRect;
 [self layoutPhotos];
 if(anchorIndex<0||anchorIndex>=frames.count||NSIsEmptyRect(old))return;
 NSRect updated=frames[anchorIndex].rectValue;
 CGFloat fx=(fixed.x-NSMinX(old))/NSWidth(old),fy=(fixed.y-NSMinY(old))/NSHeight(old);
 [board scrollPoint:NSMakePoint(NSMinX(visible)+NSMinX(updated)+fx*NSWidth(updated)-fixed.x,
                               NSMinY(visible)+NSMinY(updated)+fy*NSHeight(updated)-fixed.y)];
}
-(void)magnify:(CGFloat)factor at:(NSPoint)p{
 NSPoint before=[board convertPoint:p fromView:nil];
 if(!single){[self setGalleryScale:slider.doubleValue*(1+factor) around:before];return;}
 NSRect vis=board.visibleRect,r=photo.frame;
 if(!photo.image||NSIsEmptyRect(r))return;
 CGFloat fx=(before.x-r.origin.x)/NSWidth(r),fy=(before.y-r.origin.y)/NSHeight(r);
 if(!sourceEdge)return;
 CGFloat pixels=_window.backingScaleFactor/sourceEdge;
 CGFloat ratio=MAX(NSWidth(r),NSHeight(r))*pixels;
 CGFloat base=viewerScale(scroll.contentSize,photo.image.size,autoFill)*MAX(photo.image.size.width,photo.image.size.height)*pixels;
 CGFloat targetZoom=MIN(MAX(12,base),ratio*(1+factor));
 BOOL atFit=ratio>=base-.00001;
 manualZoom=YES;zoom=(atFit&&targetZoom<=base)?0:MAX(.01,targetZoom);
 [self fit];[self controls];[self reveal];r=photo.frame;
 if(!zoom)return;
 [board scrollPoint:NSMakePoint(r.origin.x+fx*NSWidth(r)-before.x+vis.origin.x,r.origin.y+fy*NSHeight(r)-before.y+vis.origin.y)];
}
-(void)resize:(id)sender{
 NSRect visible=board.visibleRect;
 [self setGalleryScale:slider.doubleValue around:NSMakePoint(NSMidX(visible),NSMidY(visible))];
}
-(void)change:(id)sender{if(single&&items[current].others.count){alternate=(alternate+1)%(items[current].others.count+1);[self displayPhoto];}}
-(void)exif:(id)sender{showInfo=!showInfo;[prefs setBool:showInfo forKey:@"ShowExif"];[self arrange];if(showInfo)[details render];[self controls];[self reveal];[_window makeFirstResponder:board];}
-(void)heart:(id)sender{
 if(!items.count)return;
 RGPhoto *p=items[current];if([self starred:p]){for(RGPhoto *version in p.versions)[stars removeObject:version.url.path];}
 else [stars addObject:p.url.path];
 [prefs setObject:stars.allObjects forKey:@"Hearts"];
 if(single){[self controls];[self reveal];}else if(filter)[self apply:all];else [self fill];
}
-(void)clicked:(Tile*)t{
 keyboardFocus=NO;NSInteger i=t.tag;if(i>=items.count)return;
 NSEventModifierFlags flags=NSApp.currentEvent.modifierFlags;
 if(!selecting&&!(flags&(NSEventModifierFlagCommand|NSEventModifierFlagShift))){[self openIndex:i];return;}
 selecting=YES;current=i;focus=items[i].url.path;
 NSInteger a=[self find:anchor];
 if((flags&NSEventModifierFlagShift)&&a>=0){
  for(NSInteger j=MIN(a,i);j<=MAX(a,i);j++)[chosen addObject:items[j].url.path];
 }else{
  if([chosen containsObject:focus]){
   [chosen removeObject:focus];
   if(!chosen.count){[self reset:nil];[_window makeFirstResponder:board];return;}
  }else [chosen addObject:focus];
  anchor=focus;
 }
 [self arrange];[_window makeFirstResponder:board];
}
-(void)hold:(Tile*)tile{
 if(tiles[@(tile.tag)]!=tile)return;
 selecting=YES;[self clicked:tile];
}
-(void)selectMode:(id)sender{
 if(!items.count)return;
 if(!selecting)selecting=YES;
 else if(chosen.count==items.count){[self reset:nil];return;}
 else for(RGPhoto *p in items)[chosen addObject:p.url.path];
 [self arrange];[_window makeFirstResponder:board];
}
-(void)reset:(id)sender{selecting=NO;anchor=nil;[chosen removeAllObjects];[self arrange];}
-(NSArray*)outgoing{
 NSMutableArray *batch=[NSMutableArray array];
 if(single)[batch addObject:[self output:items[current]]];
 else for(RGPhoto *p in items)if([chosen containsObject:p.url.path])[batch addObject:[self output:p]];
 return batch;
}
-(void)send:(id)sender{NSArray *batch=[self outgoing];if(batch.count){[self save];self.sendFiles(batch);}}
-(void)sidebar:(id)sender{[self save];panel=!panel;[self arrange];[self restorePosition];}
-(void)pausePreviews{[scrollIdle invalidate];scrollIdle=nil;++serial;[self cancelRenders];[viewer cancelAllOperations];}
-(void)enterCompact:(id)sender{
 if(!self.compactMode)return;
 [self save];[self pausePreviews];[counter cancelAllOperations];
 [_window orderOut:nil];self.compactMode();
}
-(void)homePage:(id)sender{
 [self save];++epoch;++serial;[reader cancelAllOperations];[viewer cancelAllOperations];
 [self clearTiles];[hide invalidate];[cache removeAllObjects];photo.image=nil;
 [_window orderOut:nil];self.home();
}
-(void)windowWillClose:(NSNotification*)n{if(n.object==settingsPanel){[self closeSettings];return;}[self closeSettings];[barTimer invalidate];[scrollIdle invalidate];scrollIdle=nil;[self cancelRenders];[self save];}
-(void)windowDidExitFullScreen:(NSNotification*)n{[self arrange];}
-(void)menuItem:(NSMenu*)m title:(NSString*)name tag:(NSInteger)tag checked:(BOOL)on{
 NSMenuItem *it=[m addItemWithTitle:name action:@selector(command:) keyEquivalent:@""];it.target=self;it.tag=tag;it.state=on;
}
-(void)modes:(NSButton*)b{
 NSMenu *m=[NSMenu new];
 [self menuItem:m title:RGText(@"Ряды") tag:0 checked:mode==0];
 [self menuItem:m title:RGText(@"Лента") tag:2 checked:mode==2];
 [self menuItem:m title:RGText(@"Сетка") tag:1 checked:mode==1];
 [m popUpMenuPositioningItem:nil atLocation:NSZeroPoint inView:b];
}
-(NSMenu*)context:(NSInteger)i{
 current=i;focus=items[i].url.path;
 NSMenu *m=[NSMenu new];
 [self menuItem:m title:RGText(@"Посмотреть") tag:20 checked:NO];
 [self menuItem:m title:[self starred:items[i]]?RGText(@"Убрать отметку"):RGText(@"Отметить  ♡") tag:21 checked:NO];
 [self menuItem:m title:RGText(@"Показать в Finder") tag:22 checked:NO];
 [self menuItem:m title:RGText(@"Открыть в Camera Raw") tag:23 checked:NO];
 if(items[i].others.count){
  [m addItem:NSMenuItem.separatorItem];
  for(RGPhoto *other in items[i].others){
   [self menuItem:m title:other.url.lastPathComponent tag:24 checked:NO];
   m.itemArray.lastObject.representedObject=other.url.path;
  }
 }
 return m;
}
-(void)addSorting:(NSMenu*)menu{
 int i=0;
 for(NSString *name in @[RGText(@"По имени"),RGText(@"По дате съёмки"),RGText(@"По дате изменения")]){
  [self menuItem:menu title:name tag:5+i checked:sort==i];i++;
 }
 [self menuItem:menu title:RGText(@"Обратный порядок") tag:8 checked:reverse];
}
-(void)sortMenu:(NSButton*)sender{
 NSMenu *menu=[NSMenu new];[self addSorting:menu];
 [menu popUpMenuPositioningItem:nil atLocation:NSZeroPoint inView:sender];
}
-(void)menu:(NSButton*)b{
 NSMenu *m=[NSMenu new];
 if(!single){
  [self menuItem:m title:RGText(@"Добавить папку…") tag:13 checked:NO];
  if(root&&!externalFiles)[self menuItem:m title:RGText(@"Открыть папку в Camera Raw") tag:14 checked:NO];
  if(!externalFiles)[self menuItem:m title:RGText(@"Включая подпапки") tag:4 checked:recursive];
  [self menuItem:m title:RGText(@"Обновить папку") tag:11 checked:NO];
  if(starFilter.hidden||sortButton.hidden){
   [m addItem:NSMenuItem.separatorItem];
   if(starFilter.hidden)[self menuItem:m title:RGText(@"Только отмеченные") tag:3 checked:filter];
   if(sortButton.hidden)[self addSorting:m];
  }
  [m addItem:NSMenuItem.separatorItem];
 }else{
  [self menuItem:m title:RGText(@"Показать в Finder") tag:22 checked:NO];
  [self menuItem:m title:RGText(@"Настройки просмотра…") tag:10 checked:NO];
  [self menuItem:m title:RGText(@"Обновить папку") tag:11 checked:NO];
 }
 [self menuItem:m title:RGText(@"На стартовый экран") tag:12 checked:NO];
 [m popUpMenuPositioningItem:nil atLocation:NSZeroPoint inView:b];
}
-(void)command:(id)item{
 NSInteger t=[item tag];
 if(t<=2){
  if(mode==t)return;
  [self save];[self resetAutoFit];
  mode=(int)t;[self restoreZoom];offset=0;[self arrange];[self restorePosition];
  if(mode==2){
   NSInteger idx=MAX(0,[self find:restore]);
   if(idx<frames.count)[board scrollPoint:NSMakePoint(NSMidX(frames[idx].rectValue)-NSWidth(board.visibleRect)/2,0)];
  }
  return;
 }
 if(t==3){filter=!filter;[self apply:all];return;}
 if(t==4)recursive=!recursive;
 if(t>=5&&t<=7)sort=(int)t-5;
 if(t==8)reverse=!reverse;
 if(t==10){[self settings:nil];return;}
 if(t==11){[cache removeAllObjects];[exifMatches removeAllObjects];}
 if(t==14&&root){if(self.editFolder)self.editFolder([NSURL fileURLWithPath:root]);return;}
 if(t==13){[self add:nil];return;}
 if(t==12){[self homePage:nil];return;}
 if(t==20){[self openIndex:current];return;}
 if(t==21){[self heart:nil];return;}
 if(t==22){RGPhoto *p=items[current];[NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:[p.versions valueForKey:@"url"]];return;}
 if(t==23){self.sendFiles(@[[self output:items[current]]]);return;}
 if(t==24){
  NSUInteger index=[items[current] indexOfPath:[item representedObject]];
  if(index==NSNotFound)return;
  [self save];single=YES;alternate=index;[self displayPhoto];[_window makeFirstResponder:board];return;
 }
 [self scan:YES];
}
-(void)updateLanguage{
 folderHeading.stringValue=RGText(@"Папки");symbol(preferences,@"gearshape",RGText(@"Настройки просмотра (⌘,)"));
 symbol(compactButton,@"pip.enter",RGText(@"Компактный режим"));slider.accessibilityLabel=RGText(@"Размер снимков");
 addFirst.title=RGText(@"＋  Добавить папку…");clear.title=RGText(@"Снять выбор");
 symbol(railAdd,@"plus",RGText(@"Добавить папку…"));symbol(side,@"sidebar.left",RGText(@"Папки"));
 symbol(back,@"square.grid.2x2",RGText(@"Вернуться в галерею"));symbol(more,@"ellipsis",RGText(@"Вид и настройки"));
 symbol(prev,@"chevron.left",RGText(@"Назад"));symbol(next,@"chevron.right",RGText(@"Вперёд"));
 info.toolTip=RGText(@"Информация");
 symbol(details.autoCompact,@"rectangle.compress.vertical",RGText(@"Упрощать при уходе курсора"));
 symbol(details.fieldsButton,@"slider.horizontal.3",RGText(@"Поля упрощённой панели"));
 symbol(details.hist,@"chart.bar.xaxis",RGText(@"Гистограмма превью"));symbol(details.closeButton,@"xmark",RGText(@"Закрыть информацию"));
 if(externalFiles)_window.title=RGText(@"Выбранные снимки");
 [self setCameraVersion:self.cameraVersion];[self buildRail];[self arrange];
}
-(void)syncPairControls:(NSView*)view{
 BOOL grouped=![prefs boolForKey:@"Separate"];
 for(NSView *field in view.subviews){
  if(!field.identifier||![@[@"JPEG",@"SendRaw",@"HideBadge",@"JPEGLabel",@"SendRawLabel",@"HideBadgeLabel"] containsObject:field.identifier])continue;
  field.alphaValue=grouped?1:.42;
  if([field isKindOfClass:NSControl.class])[(NSControl*)field setEnabled:grouped];
 }
}
-(void)checkRawGoUpdate:(id)sender{
 if(self.checkRawGo)self.checkRawGo();
}
-(void)refreshUpdateButton{
 NSString *title=_availableVersion.length?[NSString stringWithFormat:RGText(@"Скачать версию %@"),_availableVersion]:RGText(@"Проверить обновления…");
 updateButton.title=title;
 updateButton.contentTintColor=_availableVersion.length?NSColor.controlAccentColor:nil;
 symbol(releaseBadge,@"arrow.down.circle.fill",title);
 releaseBadge.hidden=!_availableVersion.length;
}
-(void)setAvailableVersion:(NSString*)value{
 _availableVersion=[value copy];[self refreshUpdateButton];[self arrange];
}
-(void)toggleGlassSettings:(id)sender{
 showingGlass=!showingGlass;
 NSRect frame=settingsPanel.frame;
 CGFloat height=showingGlass?372:644;
 frame.origin.y+=frame.size.height-height;frame.size.height=height;
 [settingsPanel setFrame:frame display:NO];
 [self buildSettings:settingsPanel];
}
-(void)updateGlassPreferences{
 [self refreshGlass:nil];
 [NSNotificationCenter.defaultCenter postNotificationName:@"RawGoGlassChanged" object:self];
}
-(void)changeGlass:(NSControl*)sender{
 if([sender isKindOfClass:NSSlider.class]){
  NSInteger percent=lround(sender.doubleValue);
  [prefs setInteger:percent forKey:sender.identifier];
  NSTextField *value=(NSTextField*)[sender.superview viewWithTag:sender.tag+100];
  value.stringValue=[NSString stringWithFormat:@"%ld%%",(long)percent];
 }else [prefs setBool:![(NSButton*)sender state] forKey:sender.identifier];
 [self updateGlassPreferences];
}
-(void)resetGlass:(id)sender{
 for(NSString *key in @[@"GlassBackground",@"GlassPanel",@"GlassShade",@"DisableGlassBlur"])
  [prefs removeObjectForKey:key];
 [self updateGlassPreferences];[self buildSettings:settingsPanel];
}
-(void)buildGlassSettings:(NSView*)v{
 NSButton *backButton=btn(v,@"",self,@selector(toggleGlassSettings:));
 symbol(backButton,@"chevron.left",RGText(@"Назад"));backButton.identifier=@"AppearanceBack";
 backButton.frame=R(24,312,38,38);
 text(v,RGText(@"Оформление"),22).frame=R(76,315,460,30);
 NSView *card=[[NSView alloc]initWithFrame:R(24,99,528,196)];
 card.wantsLayer=YES;card.layer.cornerRadius=16;
 card.layer.backgroundColor=[NSColor colorWithWhite:dark(v)?1:0 alpha:dark(v)?.075:.055].CGColor;
 [v addSubview:card];
 NSArray *names=@[RGText(@"Размытие"),RGText(@"Прозрачность фона"),RGText(@"Затемнение фона"),RGText(@"Прозрачность панелей")];
 NSArray *keys=@[@"DisableGlassBlur",@"GlassBackground",@"GlassShade",@"GlassPanel"];
 BOOL reduced=reduceGlass();
 for(NSInteger i=0;i<4;i++){
  CGFloat y=246-i*49;
  if(i){NSBox *line=[NSBox new];line.boxType=NSBoxSeparator;line.frame=R(40,y+49,496,1);[v addSubview:line];}
  NSString *key=keys[i];
  NSTextField *label=text(v,names[i],14);label.frame=R(41,y+13,250,22);
  NSControl *control;
  if(!i){
   RGSettingsSwitch *toggle=[[RGSettingsSwitch alloc]initWithFrame:R(488,y+10,46,28)];
   toggle.state=!reduced&&![prefs boolForKey:key];control=toggle;
  }else{
   RGSizeSlider *bar=[[RGSizeSlider alloc]initWithFrame:R(292,y+12,188,25)];
   bar.minValue=0;bar.maxValue=i==2?100:75;bar.continuous=YES;bar.tag=10+i;
   bar.integerValue=reduced&&i!=2?0:glassValue(key);
   NSTextField *value=text(v,[NSString stringWithFormat:@"%ld%%",(long)bar.integerValue],13);
   value.tag=bar.tag+100;value.alignment=NSTextAlignmentRight;value.frame=R(482,y+13,51,21);
   value.font=[NSFont monospacedDigitSystemFontOfSize:13 weight:NSFontWeightMedium];
   value.textColor=NSColor.labelColor;control=bar;
  }
  control.identifier=key;control.accessibilityLabel=names[i];
  control.target=self;control.action=@selector(changeGlass:);control.enabled=!reduced||i==2;
  if(!control.enabled){control.alphaValue=.45;label.alphaValue=.55;}
  [v addSubview:control];
 }
 NSTextField *hint=text(v,reduced?RGText(@"В macOS включено уменьшение прозрачности."):RGText(@"Снимки и текст остаются непрозрачными."),13);
 hint.maximumNumberOfLines=3;hint.lineBreakMode=NSLineBreakByWordWrapping;
 CGFloat hintHeight=ceil([hint.cell cellSizeForBounds:R(0,0,360,68)].height);
 hint.frame=R(26,round(50-hintHeight/2),360,hintHeight);
 hint.textColor=NSColor.secondaryLabelColor;
 NSButton *reset=btn(v,RGText(@"Сбросить"),self,@selector(resetGlass:));
 reset.identifier=@"GlassReset";reset.frame=R(400,32,152,36);
 reset.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
}
-(void)buildSettings:(NSPanel*)sheet{
 sheet.appearance=_window.appearance;sheet.opaque=NO;sheet.backgroundColor=NSColor.clearColor;
 NSView *v=[[NSView alloc]initWithFrame:sheet.contentView.bounds];sheet.contentView=v;
 NSVisualEffectView *glassLayer=[[NSVisualEffectView alloc]initWithFrame:v.bounds];
 settingsBlur=glassLayer;[v addSubview:glassLayer];
 NSView *wash=[[NSView alloc]initWithFrame:v.bounds];wash.wantsLayer=YES;
 settingsWash=wash;[v addSubview:wash];[Gallery styleBackground:glassLayer overlay:wash];
 if(showingGlass){[self buildGlassSettings:v];return;}
 NSButton *appearance=btn(v,RGText(@"Оформление"),self,@selector(toggleGlassSettings:));
 appearance.identifier=@"Appearance";appearance.frame=R(354,588,198,36);
 appearance.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
 appearance.image=[NSImage imageWithSystemSymbolName:@"slider.horizontal.3" accessibilityDescription:nil];
 appearance.imagePosition=NSImageLeading;
 NSColor *accent=NSColor.labelColor;
 text(v,RGText(@"Настройки"),22).frame=R(25,592,320,30);
 NSArray *sections=@[
  @[RGText(@"Общие"),@"gearshape",@[
   @[@"RawGoLanguage",RGText(@"Язык"),@[RGText(@"Автоматически"),@"Русский",@"English",@"Deutsch",@"Français",@"Español",@"Italiano",@"Српски",@"简体中文"]],
   @[@"Theme",RGText(@"Оформление галереи"),@[RGText(@"Тёмное"),RGText(@"Светлое"),RGText(@"Системное")]],
   @[@"DisableEscQuit",RGText(@"Завершать RawGo по Esc")]]],
  @[RGText(@"Просмотр фото"),@"photo.on.rectangle",@[
   @[@"DisableAutoFit",RGText(@"Автоподгонка после зума")],
   @[@"PageEffect",RGText(@"Переход между кадрами"),@[RGText(@"Слайд"),RGText(@"Растворение"),RGText(@"Без эффекта")]],
   @[@"ExifFilterScope",RGText(@"Запоминать фильтр EXIF"),@[RGText(@"Не сохранять"),RGText(@"Для всех папок"),RGText(@"Для каждой отдельно")]]]],
  @[RGText(@"Версии снимка"),@"square.stack",@[
   @[@"Separate",RGText(@"Объединять по имени")],
   @[@"JPEG",RGText(@"Приоритет формата"),@[@"RAW",@"JPEG"]],
   @[@"HideBadge",RGText(@"Значок группы на снимке")],
   @[@"SendRaw",RGText(@"Открывать в Camera Raw"),@[RGText(@"Как на экране"),RGText(@"RAW, если доступен")]]]]
 ];
 CGFloat y=556;
 for(NSArray *section in sections){
  NSImageView *icon=[NSImageView imageViewWithImage:[NSImage imageWithSystemSymbolName:section[1] accessibilityDescription:nil]];
  icon.contentTintColor=accent;icon.frame=R(27,y+1,19,19);[v addSubview:icon];
  NSTextField *heading=text(v,section[0],14);heading.frame=R(52,y,475,21);
  heading.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];heading.textColor=accent;
  NSArray *rows=section[2];CGFloat height=rows.count*38;
  y-=7;
  NSView *card=[[NSView alloc]initWithFrame:R(24,y-height,528,height)];
  card.wantsLayer=YES;card.layer.cornerRadius=15;card.layer.cornerCurve=kCACornerCurveContinuous;
  card.layer.backgroundColor=[NSColor colorWithWhite:dark(v)?1:0 alpha:dark(v)?.07:.045].CGColor;
  card.layer.borderColor=[NSColor colorWithWhite:dark(v)?1:0 alpha:.09].CGColor;card.layer.borderWidth=1;
  [v addSubview:card];
  for(NSArray *row in rows){
   NSString *key=row[0],*name=row[1];y-=38;
   if(row!=rows.firstObject){
    NSBox *rule=[NSBox new];rule.boxType=NSBoxSeparator;rule.frame=R(40,y+38,496,1);[v addSubview:rule];
   }
   NSTextField *label=text(v,name,14);label.frame=R(40,y+8,267,21);
   label.identifier=[key stringByAppendingString:@"Label"];
   NSControl *field;
   if(row.count==2){
    RGSettingsSwitch *toggle=[[RGSettingsSwitch alloc]initWithFrame:R(490,y+5,46,28)];
    toggle.state=![prefs boolForKey:key];field=toggle;
   }else{
    NSPopUpButton *pop=[[NSPopUpButton alloc]initWithFrame:R(308,y+4,232,30) pullsDown:NO];
    [pop addItemsWithTitles:row[2]];
    NSUInteger index=[key isEqual:@"RawGoLanguage"]?[languageCodes() indexOfObject:[prefs stringForKey:key]?:@""]:[prefs integerForKey:key];
    [pop selectItemAtIndex:index<[row[2] count]?index:0];
    pop.bordered=NO;pop.font=[NSFont systemFontOfSize:14 weight:NSFontWeightMedium];pop.contentTintColor=accent;field=pop;
   }
   if([key isEqual:@"SendRaw"])field.toolTip=RGText(@"Можно смотреть JPEG и отправлять в редактор RAW. Для одиночных снимков откроется доступный файл.");
   field.accessibilityLabel=name;field.identifier=key;field.target=self;field.action=@selector(settingChanged:);[v addSubview:field];
  }
  y-=39;
 }
 [self syncPairControls:v];
 NSButton *purge=btn(v,RGText(@"Очистить кэш превью"),self,@selector(purge:));
 updateButton=btn(v,@"",self,@selector(checkRawGoUpdate:));
 updateButton.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
 updateButton.frame=R(292,15,260,34);
 [self refreshUpdateButton];
 purge.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
 purge.frame=R(24,15,260,34);
}
-(void)settingChanged:(NSControl*)sender{
 NSString *key=sender.identifier;
 NSPanel *sheet=(NSPanel*)sender.window;
 NSInteger index=[sender isKindOfClass:NSPopUpButton.class]?[(NSPopUpButton*)sender indexOfSelectedItem]:0;
 if([key isEqual:@"ExifFilterScope"]){[self setExifFilterScope:index];return;}
 if([key isEqual:@"RawGoLanguage"]){
  [prefs setObject:languageCodes()[index] forKey:key];
  loadLanguage();[self clearTiles];[self updateLanguage];
  [NSNotificationCenter.defaultCenter postNotificationName:@"RawGoLanguageChanged" object:self];
  if(single)[self displayPhoto];
  [self buildSettings:sheet];return;
 }
 if([sender isKindOfClass:RGSettingsSwitch.class])[prefs setBool:![(NSButton*)sender state] forKey:key];
 else [prefs setInteger:index forKey:key];
 if([key isEqual:@"Theme"]){
  [self theme];[self arrange];[self buildSettings:sheet];
  [NSNotificationCenter.defaultCenter postNotificationName:@"RawGoGlassChanged" object:self];
 }else if([key isEqual:@"Separate"]||[key isEqual:@"JPEG"]){
  [self syncPairControls:sheet.contentView];alternate=NO;[self scan:YES];if([key isEqual:@"Separate"])[self refreshCounts];
 }else if([key isEqual:@"DisableAutoFit"]){
  [self resetAutoFit];[self arrange];
 }else if([key isEqual:@"HideBadge"]){
  if(!single)[self fill];
 }else if([key isEqual:@"SendRaw"])[self controls];
}
-(void)closeSettings{
 if(!settingsPanel)return;
 if(settingsClicks)[NSEvent removeMonitor:settingsClicks];
 if(otherClicks)[NSEvent removeMonitor:otherClicks];
 settingsClicks=otherClicks=nil;
 NSWindow *parent=settingsPanel.parentWindow;
 [parent removeChildWindow:settingsPanel];
 showingGlass=NO;settingsPanel.delegate=nil;[settingsPanel orderOut:nil];settingsPanel=nil;
 if(parent.visible&&NSApp.active)[parent makeKeyWindow];
}
-(void)settings:(id)sender{
 if(settingsPanel){[settingsPanel makeKeyAndOrderFront:nil];return;}
 NSWindow *parent=NSApp.keyWindow?:_window;
 settingsPanel=[[RGPreferencesPanel alloc]initWithContentRect:R(0,0,576,644) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
 settingsPanel.releasedWhenClosed=NO;settingsPanel.delegate=self;
 settingsPanel.titlebarAppearsTransparent=YES;settingsPanel.titleVisibility=NSWindowTitleHidden;settingsPanel.movableByWindowBackground=YES;
 [self buildSettings:settingsPanel];
 NSRect area=(parent.screen?:NSScreen.mainScreen).visibleFrame;
 NSPoint pos=NSMakePoint(NSMidX(parent.frame)-288,NSMidY(parent.frame)-322);
 pos.x=MAX(NSMinX(area),MIN(pos.x,NSMaxX(area)-576));
 pos.y=MAX(NSMinY(area),MIN(pos.y,NSMaxY(area)-644));
 [settingsPanel setFrameOrigin:pos];[parent addChildWindow:settingsPanel ordered:NSWindowAbove];
 [settingsPanel makeKeyAndOrderFront:nil];
 __weak Gallery *weak=self;
 NSEventMask clicks=NSEventMaskLeftMouseDown|NSEventMaskRightMouseDown|NSEventMaskOtherMouseDown;
 settingsClicks=[NSEvent addLocalMonitorForEventsMatchingMask:clicks handler:^NSEvent*(NSEvent *event){
  Gallery *g=weak;
  if(!g||event.window!=g->settingsPanel.parentWindow)return event;
  [g closeSettings];return nil;
 }];
 otherClicks=[NSEvent addGlobalMonitorForEventsMatchingMask:clicks handler:^(NSEvent *event){[weak closeSettings];}];
}
-(void)purge:(NSButton*)b{
 if(purgeJob&&!purgeJob.finished)return;
 [cache removeAllObjects];[self cancelRenders];
 b.enabled=NO;b.title=RGText(@"Очистка…");b.toolTip=nil;
 purgeJob=[NSBlockOperation blockOperationWithBlock:^{
  NSError *error=nil;
  BOOL cleared=clearPreviewFolder(previewFolder(),&error);
  dispatch_async(dispatch_get_main_queue(),^{
   b.enabled=YES;b.title=RGText(cleared?@"Кэш очищен":@"Ошибка очистки");
   b.toolTip=error.localizedDescription;
  });
 }];
 [renderer addOperation:purgeJob];
}
-(BOOL)handle:(NSEvent*)e{
 NSString *k=e.charactersIgnoringModifiers.lowercaseString;BOOL cmd=e.modifierFlags&NSEventModifierFlagCommand;
 if(e.keyCode==53||[k isEqual:@"\e"]){
  if(e.isARepeat)return YES;
  if(single&&details.choosingFields)[details chooseFields:details.fieldsButton];
  else if(single&&zoom)[self actual:nil];
  else if(_window.styleMask&NSWindowStyleMaskFullScreen)[_window toggleFullScreen:nil];
  else if(single)[self goBack:nil];
  else if(selecting||chosen.count)[self reset:nil];
  else if(![prefs boolForKey:@"DisableEscQuit"])[NSApp terminate:nil];
  return YES;
 }
 if(!k.length||!root)return NO;
 unichar ch=[k characterAtIndex:0];
 if(ch==NSRightArrowFunctionKey||ch==NSLeftArrowFunctionKey){[self move:ch==NSRightArrowFunctionKey?1:-1];return YES;}
 if(cmd){
  if(ch==13)[self send:nil];
  else if(ch=='a'&&!single){selecting=YES;for(RGPhoto *p in items)[chosen addObject:p.url.path];[self arrange];}
  else if(ch=='+'||ch=='='||ch=='-')[self magnify:ch=='-'?-.16:.2 at:[board convertPoint:NSMakePoint(NSMidX(board.visibleRect),NSMidY(board.visibleRect)) toView:nil]];
  else return NO;
 }else if(ch==' '||ch==13){if(single)[self goBack:nil];else [self openIndex:current];}
 else if(ch=='f'||e.keyCode==3)[self heart:nil];
 else if((ch=='i'||e.keyCode==34)&&single)[self exif:nil];
 else if(ch=='v'&&single)[self change:nil];
 else return NO;
 return YES;
}
@end
