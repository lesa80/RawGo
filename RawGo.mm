#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <Security/Security.h>
#include "Camera.mm"
#import "Gallery.h"

static NSString *const pluginPath=@"/Library/Application Support/Adobe/Plug-Ins/CC/File Formats/Camera Raw.plugin";
#include "Version.h"
#include "AppUpdates.h"
#include "InitialSettings.h"
static NSString *const extensions=@"dng cr2 cr3 crw nef nrw arw sr2 srf raf orf rw2 raw pef srw rwl 3fr iiq mos mef mrw dcr kdc erf fff x3f gpr bay cap r3d jpg jpeg jpe tif tiff heic heif png";
static BOOL supported(NSURL *url){
 if(!url.isFileURL)return NO;
 NSNumber *regular=nil;
 [url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil];
 return regular.boolValue && ([[extensions componentsSeparatedByString:@" "] containsObject:url.pathExtension.lowercaseString]||
 [[UTType typeWithFilenameExtension:url.pathExtension] conformsToType:UTTypeRAWImage]);
}
static NSString *installed(NSString *path){
 NSString *root=[path stringByAppendingPathComponent:@"Contents"];
 NSDictionary *info=[NSDictionary dictionaryWithContentsOfFile:[root stringByAppendingPathComponent:@"Info.plist"]];
 if(![info[@"CFBundleIdentifier"] isEqual:@"com.adobe.CameraRaw"])return nil;
 for(NSString *name in @[@"MacOS/Camera Raw",@"Resources/Camera Raw.rsrc"]){
  if(![NSFileManager.defaultManager isReadableFileAtPath:[root stringByAppendingPathComponent:name]])return nil;
 }
 return info[@"CFBundleShortVersionString"]?:info[@"CFBundleVersion"];
}
static bool validAdobe(){
 SecStaticCodeRef code=nullptr; SecRequirementRef req=nullptr;
 auto url=[NSURL fileURLWithPath:pluginPath];
 bool ok=SecStaticCodeCreateWithPath((CFURLRef)url,kSecCSDefaultFlags,&code)==0 &&
 SecRequirementCreateWithString(CFSTR("anchor apple generic and identifier \"com.adobe.CameraRaw\" and certificate leaf[subject.OU] = \"JQ525L2MZD\""),kSecCSDefaultFlags,&req)==0 &&
 SecStaticCodeCheckValidity(code,kSecCSDefaultFlags,req)==0;
 if(code)CFRelease(code);if(req)CFRelease(req);return ok;
}
static NSColor *rgb(int c){return [NSColor colorWithSRGBRed:((c>>16)&255)/255. green:((c>>8)&255)/255. blue:(c&255)/255. alpha:1];}
static NSColor *compactColor(int c){
 return [NSColor colorWithName:nil dynamicProvider:^NSColor *(NSAppearance *appearance){
  if([[appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqual:NSAppearanceNameDarkAqua])return rgb(c);
  switch(c){
   case 0xffb669:return rgb(0x904900);
   case 0xabb8ce:case 0xb5c0d0:return rgb(0x394d61);
   default:return rgb(0x172531);
  }
 }];
}
static NSTextField *label(NSView *parent,NSString *str,NSRect rect,CGFloat size,NSFontWeight weight,int color){
 auto t=[NSTextField labelWithString:str];t.frame=rect;t.textColor=compactColor(color);t.font=[NSFont systemFontOfSize:size weight:weight];
 t.lineBreakMode=NSLineBreakByTruncatingMiddle;[parent addSubview:t];return t;
}
@interface ActionButton:NSButton
@end
@implementation ActionButton
-(void)drawRect:(NSRect)rect{
 BOOL primary=self.controlSize==NSControlSizeLarge;
 NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,1,1) xRadius:21 yRadius:21];
 if(primary){
  [NSColor.controlAccentColor setFill];[shape fill];
 }else{
  [[NSColor colorWithWhite:1 alpha:.105]setFill];[shape fill];
  [[NSColor colorWithWhite:1 alpha:.19]setStroke];[shape stroke];
 }
 if(self.highlighted || !self.enabled){[[NSColor colorWithWhite:0 alpha:0.22]setFill];[shape fill];}
 NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:primary?15:14 weight:NSFontWeightSemibold],NSForegroundColorAttributeName:primary?RGAccentText():compactColor(0xd6e1ef)};
 NSSize size=[self.title sizeWithAttributes:attrs];
 [self.title drawAtPoint:NSMakePoint(round((self.bounds.size.width-size.width)/2),round((self.bounds.size.height-size.height)/2)) withAttributes:attrs];
}
@end
static NSButton *button(NSView* parent,NSString *title,NSRect r,id target,SEL action){
 NSButton *b=[[ActionButton alloc]initWithFrame:r];b.bordered=NO;b.title=title;b.target=target;b.action=action;b.bezelStyle=NSBezelStyleRounded;
 b.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];[parent addSubview:b];return [b autorelease];
}
static BOOL directory(NSURL *u){
 BOOL dir=NO;return u.isFileURL&&[NSFileManager.defaultManager fileExistsAtPath:u.path isDirectory:&dir]&&dir;
}
@interface DropView:NSView
@property BOOL highlight;
@property(copy) void (^receive)(NSArray<NSURL*>*);
@end
@implementation DropView
-(void)drawRect:(NSRect)dirty{
 NSBezierPath *p=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,2,2) xRadius:22 yRadius:22];
 NSColor *tone=_highlight?NSColor.controlAccentColor:NSColor.labelColor;
 NSGradient *g=[[NSGradient alloc]initWithStartingColor:[tone colorWithAlphaComponent:_highlight?.2:.09] endingColor:[tone colorWithAlphaComponent:_highlight?.09:.025]];
 [g drawInBezierPath:p angle:-40];[g release];
 CGFloat pattern[]={6,5};[p setLineDash:pattern count:2 phase:0];p.lineWidth=1.5;
 [[tone colorWithAlphaComponent:_highlight?.95:.24] setStroke];[p stroke];
}
-(NSArray*)files:(id<NSDraggingInfo>)sender{
 return [sender.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
}
-(NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender{
 for(NSURL *u in [self files:sender])if(directory(u)||supported(u)){_highlight=YES;self.needsDisplay=YES;return NSDragOperationCopy;}
 return NSDragOperationNone;
}
-(void)draggingExited:(id<NSDraggingInfo>)sender{_highlight=NO;self.needsDisplay=YES;}
-(BOOL)performDragOperation:(id<NSDraggingInfo>)sender{
 [self draggingExited:sender];NSArray *urls=[self files:sender];if(!urls.count)return NO;_receive(urls);return YES;
}
@end
@interface Launcher:NSObject<NSApplicationDelegate,NSWindowDelegate>{
 NSTimeInterval activatedAt;
 NSMenuItem *rawGoMenu,*autoMenu;BOOL checkingRawGo,manualRawGo;NSString *availableRawGo;
 Gallery *browser; NSView *history;NSButton *recent; BOOL browsing,preparing,compactMode;NSButton *returnButton;
 NSVisualEffectView *glass;NSView *wash;NSWindow *win;NSTextField *status,*line,*hint,*dropHeading;NSButton *folderButton;NSImageView *folderGlyph;NSButton *download,*choose,*clear;
 NSMutableOrderedSet<NSURL*> *finderFiles; NSTimer *finderTimer;
 NSMutableArray<NSURL*> *selection;BOOL editing;NSString *previous,*displayed,*latest; NSTimeInterval nextCheck;BOOL waiting,ready;
}
@end
@implementation Launcher
-(void)refreshUpdateMenu{
 NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
 autoMenu.title=RGText(@"Автоматически проверять обновления RawGo");
 autoMenu.state=![d boolForKey:@"DisableRawGoUpdates"];
 rawGoMenu.title=checkingRawGo?RGText(@"Проверка обновлений…"):RGText(@"Проверить обновления…");
}
-(void)installUpdateMenu:(NSMenu*)menu{
 rawGoMenu=[menu insertItemWithTitle:@"" action:@selector(checkRawGoNow:) keyEquivalent:@"" atIndex:4];
 autoMenu=[menu insertItemWithTitle:@"" action:@selector(toggleRawGoUpdates:) keyEquivalent:@"" atIndex:5];
 rawGoMenu.target=autoMenu.target=self;
 [menu insertItem:NSMenuItem.separatorItem atIndex:6];
 [self refreshUpdateMenu];
}
-(void)setRelease:(NSString*)remote{
 NSString *local=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
 NSString *newVersion=rgNewer(local,remote)?remote:nil;
 if(availableRawGo==newVersion||[availableRawGo isEqual:newVersion])return;
 [availableRawGo release];availableRawGo=[newVersion copy];browser.availableVersion=availableRawGo;
}
-(void)offerRelease{
 if(editing||!availableRawGo.length)return;
 NSAlert *alert=[[[NSAlert alloc]init] autorelease];
 alert.messageText=[NSString stringWithFormat:RGText(@"Доступна RawGo %@"),availableRawGo];
 alert.informativeText=RGText(@"Скачать DMG с GitHub? Откройте образ и перенесите RawGo в «Программы».");
 [alert addButtonWithTitle:RGText(@"Скачать")];[alert addButtonWithTitle:RGText(@"Позже")];
 NSURL *url=rgDownload(availableRawGo);
 if([alert runModal]==NSAlertFirstButtonReturn&&![NSWorkspace.sharedWorkspace openURL:url])notice(RGText(@"Не удалось открыть ссылку GitHub."));
}
-(void)beginRawGoCheck:(BOOL)manual{
 if(editing)return;
 NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
 if(!manual&&!rgCheckDue(d,NSDate.timeIntervalSinceReferenceDate))return;
 manualRawGo|=manual;
 if(checkingRawGo)return;
 checkingRawGo=YES;[self refreshUpdateMenu];
 rgCheckRelease(^(NSString *version){
  BOOL show=manualRawGo;
  manualRawGo=checkingRawGo=NO;[self refreshUpdateMenu];
  if(!show&&[d boolForKey:@"DisableRawGoUpdates"])return;
  [d setDouble:NSDate.timeIntervalSinceReferenceDate+(version?86400:3600) forKey:@"RawGoNextCheck"];
  if(version){
   [d setObject:version forKey:@"RawGoLatestStable"];[self setRelease:version];
  }
  if(!show||editing)return;
  if(!version)notice(RGText(@"Не удалось проверить обновления RawGo. Попробуйте позже."));
  else if(availableRawGo)[self offerRelease];
  else notice([NSString stringWithFormat:RGText(@"Установлена актуальная версия RawGo %@."),[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]]);
 });
}
-(void)checkRawGoNow:(id)sender{[self beginRawGoCheck:YES];}
-(void)toggleRawGoUpdates:(id)sender{
 NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
 [d setBool:![d boolForKey:@"DisableRawGoUpdates"] forKey:@"DisableRawGoUpdates"];
 [self refreshUpdateMenu];[self beginRawGoCheck:NO];
}
-(void)refreshBackground:(NSNotification*)note{
 if(browser)win.appearance=browser.window.appearance;
 [Gallery styleBackground:glass overlay:wash];
}
-(instancetype)init{if((self=[super init])){selection=[NSMutableArray new];finderFiles=[NSMutableOrderedSet new];}return self;}
-(void)applicationDidFinishLaunching:(NSNotification*)n{
 win=[[NSWindow alloc]initWithContentRect:NSMakeRect(0,0,558,418) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskFullSizeContentView backing:NSBackingStoreBuffered defer:NO];
 win.delegate=self;win.releasedWhenClosed=NO;win.title=@"RawGo";win.titleVisibility=NSWindowTitleHidden;win.titlebarAppearsTransparent=YES;
 win.opaque=NO;win.backgroundColor=NSColor.clearColor;win.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];win.movableByWindowBackground=YES;
 NSView *v=win.contentView;v.wantsLayer=YES;
 glass=[[[NSVisualEffectView alloc]initWithFrame:v.bounds] autorelease];
 [v addSubview:glass];
 wash=[[[NSView alloc]initWithFrame:v.bounds] autorelease];wash.wantsLayer=YES;[v addSubview:wash];
 [self refreshBackground:nil];
 [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(refreshBackground:) name:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification object:nil];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshBackground:) name:NSSystemColorsDidChangeNotification object:nil];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refreshBackground:) name:@"RawGoGlassChanged" object:nil];
 NSImageView *logo=[NSImageView imageViewWithImage:[[NSImage alloc]initWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"RawGo" ofType:@"icns"]]];logo.frame=NSMakeRect(22,329,54,54);[v addSubview:logo];
 NSTextField *title=label(v,@"RawGo",NSMakeRect(84,345,180,31),24,NSFontWeightBold,0xf6f7fb);
 NSString *version=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
 if(version.length){
  CGFloat x=NSMinX(title.frame)+ceil(title.intrinsicContentSize.width)+6;
  label(v,[@"v" stringByAppendingString:version],NSMakeRect(x,349,340-x,18),13,NSFontWeightMedium,0xabb8ce);
 }
 status=label(v,@"",NSMakeRect(85,328,270,18),13,NSFontWeightMedium,0xabb8ce);status.textColor=NSColor.controlAccentColor;
 download=button(v,RGText(@"Скачать Camera Raw"),NSMakeRect(351,337,184,32),self,@selector(fetch:));
 DropView *drop=[[DropView alloc]initWithFrame:NSMakeRect(23,70,512,239)];[v addSubview:drop];
 [drop registerForDraggedTypes:@[NSPasteboardTypeFileURL]];
 drop.receive=^(NSArray *urls){[self acceptDrop:urls];};
 returnButton=[NSButton buttonWithImage:[NSImage imageWithSystemSymbolName:@"square.grid.2x2" accessibilityDescription:RGText(@"Вернуться в галерею")] target:self action:@selector(returnToGallery:)];
 returnButton.frame=NSMakeRect(455,184,40,38);returnButton.bezelStyle=NSBezelStyleCircular;
 returnButton.keyEquivalent=@"\e";returnButton.hidden=YES;[drop addSubview:returnButton];
 auto glyph=folderGlyph=[NSImageView imageViewWithImage:[[NSImage imageWithSystemSymbolName:@"folder" accessibilityDescription:RGText(@"Снимки")] imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:27 weight:NSFontWeightRegular]]];
 glyph.contentTintColor=NSColor.controlAccentColor;glyph.frame=NSMakeRect(218,155,76,54);[drop addSubview:glyph];
 dropHeading=label(drop,RGText(@"Перетащите снимки или папку"),NSMakeRect(12,112,488,32),23,NSFontWeightSemibold,0xf4f7ff);dropHeading.alignment=NSTextAlignmentCenter;
 hint=label(drop,RGText(@"Снимки откроются в Camera Raw, папка — в RawGo"),NSMakeRect(10,86,492,21),14,NSFontWeightMedium,0xabb8ce);hint.alignment=NSTextAlignmentCenter;
 choose=button(drop,RGText(@"Выбрать файлы…"),NSMakeRect(54,28,193,42),self,@selector(pick:));choose.controlSize=NSControlSizeLarge;choose.frame=NSMakeRect(54,28,193,42);choose.bezelColor=rgb(0x285eac);choose.keyEquivalent=@"\r";
 NSButton *folder=folderButton=button(drop,RGText(@"Открыть папку…"),NSMakeRect(258,28,197,42),self,@selector(folder:));
 folder.toolTip=@"⌘⇧O";

 for(NSView *child in v.subviews) child.autoresizingMask=NSViewMinYMargin;
 wash.autoresizingMask=glass.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
 history=[[NSView alloc]initWithFrame:NSZeroRect];[v addSubview:history];
 line=label(v,@"",NSMakeRect(28,25,395,21),13,NSFontWeightRegular,0xb5c0d0);
 clear=button(v,RGText(@"Сбросить"),NSMakeRect(427,20,106,32),self,@selector(reset:));
 [win center];[NSApp activateIgnoringOtherApps:YES];
 [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(languageChanged:) name:@"RawGoLanguageChanged" object:nil];
 NSApp.servicesProvider=self;
 NSRegisterServicesProvider(self,@"RawGo");
 ready=YES;[self update];
 if(!finderFiles.count){browsing=YES;[[self gallery] start];}
 [self scheduleFinderOpen];[self checkVersion];
 if(rawGoMenu){
  [self setRelease:[NSUserDefaults.standardUserDefaults stringForKey:@"RawGoLatestStable"]];
  [self beginRawGoCheck:NO];
 }
 [NSTimer scheduledTimerWithTimeInterval:2 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
}
-(void)languageChanged:(NSNotification*)note{
 [self refreshUpdateMenu];
 dropHeading.stringValue=RGText(@"Перетащите снимки или папку");
 folderGlyph.accessibilityLabel=RGText(@"Снимки");
 folderButton.title=RGText(@"Открыть папку…");choose.title=RGText(@"Выбрать файлы…");clear.title=RGText(@"Сбросить");
 NSArray *titles=@[RGText(@"Открыть в Camera Raw…"),RGText(@"Открыть в RawGo…"),RGText(@"Открыть папку…"),
  RGText(@"Настройки просмотра…"),RGText(@"Закрыть окно"),RGText(@"На весь экран"),RGText(@"Завершить RawGo")];
 for(NSMenuItem *item in NSApp.mainMenu.itemArray.firstObject.submenu.itemArray)
  if(item.representedObject&&[item.representedObject isKindOfClass:NSNumber.class]&&[item.representedObject unsignedIntegerValue]<titles.count)
   item.title=titles[[item.representedObject unsignedIntegerValue]];
 [self update];
}
-(void)checkVersion{
 if(!installed(pluginPath))return;
 nextCheck=NSDate.timeIntervalSinceReferenceDate+21600;
 checkAdobe(^(NSString *version){
  [latest release];latest=[version copy];
  if(!latest)nextCheck=NSDate.timeIntervalSinceReferenceDate+900;
  [self update];
 });
}
-(void)update{
 NSString *v=installed(pluginPath);
 browser.cameraVersion=v;
 [displayed release];displayed=[v copy];
 returnButton.hidden=!compactMode;
 returnButton.toolTip=RGText(@"Вернуться в галерею");returnButton.accessibilityLabel=returnButton.toolTip;
 hint.stringValue=waiting?RGText(@"Откройте скачанный DMG и запустите установщик PKG"):compactMode?RGText(@"Открыть в Camera Raw"):RGText(@"Снимки откроются в Camera Raw, папка — в RawGo");
 status.stringValue=v?[@"●  Camera Raw " stringByAppendingString:v]:RGText(@"●  Camera Raw не установлен");
 CGFloat headerY=NSHeight(win.contentView.bounds)-81;
 BOOL compactStatus=!waiting&&v&&!shouldOffer(v,latest);
 status.alignment=compactStatus?NSTextAlignmentRight:NSTextAlignmentLeft;
 status.frame=compactStatus?NSMakeRect(263,headerY+12,263,22):NSMakeRect(85,headerY-9,270,19);
 status.textColor=v?NSColor.controlAccentColor:compactColor(0xffb669);
 download.hidden=waiting || !shouldOffer(v,latest);

 download.title=v && latest?[NSString stringWithFormat:RGText(@"Скачать версию %@"),latest]:RGText(@"Скачать Camera Raw");
 clear.hidden=editing||(!waiting&&!selection.count);
 choose.enabled=!editing;
 download.enabled=!editing;
 line.stringValue=editing?[NSString stringWithFormat:RGText(@"В Camera Raw  ·  %lu фото"),selection.count]:
 waiting?RGText(@"Ожидаем завершения установки…"):
 selection.count?[NSString stringWithFormat:RGText(@"Выбрано файлов — %lu. Установите Camera Raw."),selection.count]:
 @"";
 line.hidden=!line.stringValue.length;
 NSArray *paths=([NSUserDefaults.standardUserDefaults arrayForKey:@"RecentFolders"]?:[NSUserDefaults.standardUserDefaults arrayForKey:@"Folders"]);
 NSUInteger rows=line.hidden&&!compactMode?MIN(2,paths.count):0;
 CGFloat extra=rows?54+rows*49:0;
 history.hidden=!rows;
 history.frame=NSMakeRect(24,10,510,extra);
 for(NSView *child in [[history.subviews copy] autorelease])[child removeFromSuperview];
 if(rows){
  label(history,RGText(@"Недавние папки"),NSMakeRect(3,extra-34,300,25),16,NSFontWeightSemibold,0xf0f3f7);
  recent=[NSButton buttonWithTitle:RGText(@"Все   ›") target:self action:@selector(recent:)];
  recent.frame=NSMakeRect(438,extra-33,70,26);recent.bordered=NO;recent.font=[NSFont systemFontOfSize:14];[history addSubview:recent];
  for(NSUInteger i=0;i<rows;i++){
   NSString *path=paths[i];CGFloat y=extra-49*(i+2)+3;
   NSBox *rule=[[[NSBox alloc]initWithFrame:NSMakeRect(2,y+48,506,1)]autorelease];rule.boxType=NSBoxSeparator;[history addSubview:rule];
   NSButton *row=[NSButton buttonWithTitle:[@"   " stringByAppendingString:path.lastPathComponent] target:self action:@selector(openRecent:)];
   row.frame=NSMakeRect(4,y,470,46);row.bordered=NO;row.alignment=NSTextAlignmentLeft;row.toolTip=path;row.font=[NSFont systemFontOfSize:16 weight:NSFontWeightMedium];row.image=[NSImage imageWithSystemSymbolName:@"folder" accessibilityDescription:nil];row.imagePosition=NSImageLeading;
   [history addSubview:row];label(history,@"›",NSMakeRect(485,y+12,21,27),20,NSFontWeightMedium,0xc7ccd5);
  }
 }
 CGFloat delta=(line.hidden?371+extra:418)-NSHeight(win.contentView.bounds);
 if(delta){
  NSRect frame=win.frame;
  frame.origin.y-=delta;
  frame.size.height+=delta;
  [win setFrame:frame display:YES];
 }
}
-(void)tick:(NSTimer*)timer{
 if(rawGoMenu&&!checkingRawGo)[self beginRawGoCheck:NO];
 NSString *v=installed(pluginPath);
 if(v && !waiting && NSDate.timeIntervalSinceReferenceDate>=nextCheck)[self checkVersion];
 if(waiting && v && ![previous isEqual:v] && validAdobe()){
  waiting=NO;[self update];[self checkVersion];
  if(selection.count)[self launchSelection];else [self pick:nil];
 }else if(!editing && !waiting && !(displayed==v || [displayed isEqual:v]))[self update];
}
-(void)reset:(id)sender{if(!editing){waiting=NO;[selection removeAllObjects];[self update];}}
-(void)fetch:(id)sender{
 if(editing)return;
 if(!shouldOffer(installed(pluginPath),latest)){[self update];return;}
 [previous release];previous=[installed(pluginPath) copy];
 if(![NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:installer]]){
  notice(RGText(@"Не удалось открыть ссылку Adobe. Проверьте подключение к интернету."));return;
 }
 waiting=YES;[self update];

}
-(void)pick:(id)sender{
 if(editing)return;
 if(selection.count && installed(pluginPath)){[self launchSelection];return;}
 NSOpenPanel *p=[NSOpenPanel openPanel];p.allowsMultipleSelection=YES;p.canChooseDirectories=NO;
 p.prompt=RGText(@"Открыть");NSMutableArray *types=[NSMutableArray arrayWithObject:UTTypeRAWImage];
 for(NSString *ext in [extensions componentsSeparatedByString:@" "]){
  UTType *t=[UTType typeWithFilenameExtension:ext];if(t)[types addObject:t];
 }
 p.allowedContentTypes=types;
 if([p runModal]==NSModalResponseOK)[self acceptFiles:p.URLs];
}
-(void)acceptDrop:(NSArray*)urls{
 if(compactMode)[self route:urls editor:YES];else [self acceptFiles:urls];
}
-(void)returnToGallery:(id)sender{
 if(editing||preparing||!compactMode)return;
 compactMode=NO;browsing=YES;[win orderOut:nil];
 [browser resume];
}
-(Gallery*)gallery{
 if(!browser){
  browser=[Gallery new];browser.cameraVersion=installed(pluginPath);
  browser.checkRawGo=^{if(availableRawGo)[self offerRelease];else [self checkRawGoNow:nil];};
  if(availableRawGo)browser.availableVersion=availableRawGo;
  browser.editFolder=^(NSURL *dir){[self route:@[dir] editor:YES];};
  browser.sendFiles=^(NSArray *files){[self acceptFiles:files];};
  browser.compactMode=^{
   win.appearance=browser.window.appearance;[self refreshBackground:nil];
   compactMode=YES;browsing=NO;[self update];
   NSScreen *screen=browser.window.screen?:NSScreen.mainScreen;
   NSRect area=screen.visibleFrame;
   [win setFrameOrigin:NSMakePoint(NSMidX(area)-NSWidth(win.frame)/2,NSMidY(area)-NSHeight(win.frame)/2)];
   [win makeKeyAndOrderFront:nil];
  };
  browser.home=^{compactMode=NO;browsing=NO;[self update];[win makeKeyAndOrderFront:nil];};
 }
 return browser;
}
-(void)preferences:(id)sender{if(!editing)[[self gallery] settings:nil];}
-(void)folder:(id)sender{
 if(editing)return;
 NSOpenPanel *p=NSOpenPanel.openPanel;p.canChooseDirectories=YES;p.canChooseFiles=NO;p.allowsMultipleSelection=YES;p.prompt=RGText(@"Открыть");
 if([p runModal]==NSModalResponseOK)[self acceptDrop:p.URLs];
}
-(void)openRecent:(NSButton*)sender{[self showFolders:@[[NSURL fileURLWithPath:sender.toolTip]]];}
-(void)recent:(id)sender{
 NSMenu *m=[[[NSMenu alloc]init] autorelease];
 for(NSString *path in ([NSUserDefaults.standardUserDefaults arrayForKey:@"RecentFolders"]?:[NSUserDefaults.standardUserDefaults arrayForKey:@"Folders"])){
  NSMenuItem *it=[m addItemWithTitle:path.lastPathComponent action:@selector(reopenPath:) keyEquivalent:@""];
  it.toolTip=path;it.representedObject=path;it.target=self;
 }
 [m popUpMenuPositioningItem:nil atLocation:NSZeroPoint inView:recent];
}
-(void)reopenPath:(NSMenuItem*)it{
 [self showFolders:@[[NSURL fileURLWithPath:it.representedObject]]];
}
-(void)route:(NSArray<NSURL*>*)urls editor:(BOOL)editor{
 if(editing){notice(RGText(@"Завершите текущий сеанс Camera Raw перед открытием новой подборки."));return;}
 BOOL onlyFolders=YES;
 for(NSURL *url in urls)if(!directory(url)){onlyFolders=NO;break;}
 if(!editor&&onlyFolders){[self acceptFiles:urls];return;}
 if(preparing){notice(RGText(@"Дождитесь подготовки текущей подборки."));return;}
 preparing=YES;
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{@autoreleasepool{
  NSString *error=nil;
  NSArray *batch=[Gallery expandSelection:urls forEditor:editor error:&error];
  dispatch_async(dispatch_get_main_queue(),^{
   preparing=NO;
   if(!batch.count){notice(error?:RGText(@"Не удалось прочитать выбранные снимки."));return;}
   if(editing){notice(RGText(@"В Camera Raw уже открыта другая подборка."));return;}
   if(editor)[self acceptFiles:batch];
   else{
    compactMode=NO;browsing=YES;[win orderOut:nil];[[self gallery] previewFiles:batch];
    [browser.window deminiaturize:nil];[NSApp activateIgnoringOtherApps:YES];
   }
  });
 }});
}
-(void)chooseDestination:(NSMenuItem*)sender{
 if(editing||preparing)return;
 NSOpenPanel *p=NSOpenPanel.openPanel;p.canChooseDirectories=YES;p.canChooseFiles=YES;p.allowsMultipleSelection=YES;
 p.prompt=sender.tag?RGText(@"В Camera Raw"):RGText(@"В RawGo");
 NSMutableArray *types=[NSMutableArray arrayWithObjects:UTTypeFolder,UTTypeRAWImage,nil];
 for(NSString *ext in [extensions componentsSeparatedByString:@" "]){
  UTType *t=[UTType typeWithFilenameExtension:ext];if(t)[types addObject:t];
 }
 p.allowedContentTypes=types;
 if([p runModal]==NSModalResponseOK)[self route:p.URLs editor:sender.tag!=0];
}
-(void)openInCameraRaw:(NSPasteboard*)board userData:(NSString*)data error:(NSString**)error{
 [self handleService:board editor:YES error:error];
}
-(void)openFoldersInRawGo:(NSPasteboard*)board userData:(NSString*)data error:(NSString**)error{
 [self handleService:board editor:NO error:error];
}
-(void)handleService:(NSPasteboard*)board editor:(BOOL)editor error:(NSString**)error{
 NSArray *urls=[board readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey:@YES}];
 if(!urls.count){
  NSMutableArray *legacy=[NSMutableArray array];
  for(NSString *path in [board propertyListForType:NSFilenamesPboardType])
   if([path isKindOfClass:NSString.class]&&path.isAbsolutePath)[legacy addObject:[NSURL fileURLWithPath:path]];
  urls=legacy;
 }
 if(editing||preparing){if(error)*error=RGText(@"Дождитесь завершения текущего сеанса Camera Raw или подготовки файлов.");return;}
 if(!urls.count){if(error)*error=RGText(@"Выберите папки или фотографии в Finder.");return;}
 for(NSURL *url in urls)if(!directory(url)&&!supported(url)){
  if(error)*error=RGText(@"Выберите доступные папки или фотографии поддерживаемых форматов.");return;
 }
 [self route:urls editor:editor];
 [NSApp activateIgnoringOtherApps:YES];
}
-(void)showFolders:(NSArray*)dirs{
 compactMode=NO;browsing=YES;[win orderOut:nil];[[self gallery] addFolders:dirs];
}
-(void)acceptFiles:(NSArray<NSURL*>*)urls{
 if(editing){
  [self showReopenWindow:[self reopenWindow:NSApp]];
  notice(RGText(@"Закройте текущий сеанс Camera Raw, затем откройте новую подборку."));return;
 }
 NSMutableArray *dirs=[NSMutableArray array];
 for(NSURL *u in urls)if(directory(u))[dirs addObject:u];
 if(dirs.count){
  if(dirs.count!=urls.count){notice(RGText(@"Перетащите отдельно папки для просмотра или снимки для Camera Raw."));return;}
  [self showFolders:dirs];return;
 }
 NSMutableOrderedSet *batch=[NSMutableOrderedSet orderedSet];
 for(NSURL *u in urls)if(supported(u))[batch addObject:u.URLByResolvingSymlinksInPath];
 if(!batch.count){notice(RGText(@"Выберите доступные фотографии поддерживаемого формата."));return;}
 if(batch.count<urls.count && batch.count!=[NSSet setWithArray:urls].count){
  NSAlert *a=[[[NSAlert alloc]init] autorelease];a.messageText=RGText(@"Некоторые файлы недоступны или не поддерживаются");
  a.informativeText=[NSString stringWithFormat:RGText(@"Открыть доступные снимки (%lu из %lu)?"),batch.count,urls.count];
  [a addButtonWithTitle:RGText(@"Открыть")];[a addButtonWithTitle:RGText(@"Отмена")];if([a runModal]!=NSAlertFirstButtonReturn)return;
 }
 [selection setArray:batch.array];
 if(ready)[self launchSelection];
}
// Launch Services can split a single Finder selection across several events.
// Never start the modal editor from inside the Apple event callback.
-(void)scheduleFinderOpen{
 if(!ready || !finderFiles.count)return;
 [finderTimer invalidate];
 finderTimer=[NSTimer scheduledTimerWithTimeInterval:0.45 target:self selector:@selector(flushFinderOpen:) userInfo:nil repeats:NO];
}
-(void)flushFinderOpen:(NSTimer*)timer{
 if(timer!=finderTimer)return;
 finderTimer=nil;
 NSArray *files=[NSArray arrayWithArray:finderFiles.array];
 [finderFiles removeAllObjects];
 [self acceptFiles:files];
 if(!editing&&!browsing&&!win.visible){browsing=YES;[[self gallery] start];}
}
-(void)application:(NSApplication*)app openURLs:(NSArray<NSURL*>*)urls{
 for(NSURL *u in urls)if(u.fileURL)[finderFiles addObject:u.URLByResolvingSymlinksInPath.standardizedURL];
 [self scheduleFinderOpen];
}
-(void)application:(NSApplication*)app openFiles:(NSArray<NSString*>*)paths{
 NSMutableArray *urls=[NSMutableArray array];
 for(NSString *path in paths)[urls addObject:[NSURL fileURLWithPath:path]];
 [self application:app openURLs:urls];
 [app replyToOpenOrPrint:NSApplicationDelegateReplySuccess];
}
-(void)launchSelection{
 if(editing||!selection.count)return;
 [self update];
 if(!installed(pluginPath)){
  if(!browsing)[win makeKeyAndOrderFront:nil];
  if(!waiting){
   NSAlert *a=[[[NSAlert alloc]init] autorelease];a.messageText=RGText(@"Для открытия нужен Adobe Camera Raw");
   a.informativeText=RGText(@"Скачайте установщик Adobe. Откройте DMG и запустите PKG. После установки RawGo откроет выбранные снимки.");
   [a addButtonWithTitle:RGText(@"Скачать")];[a addButtonWithTitle:RGText(@"Позже")];
   if([a runModal]==NSAlertFirstButtonReturn)[self fetch:nil];
  }
  return;
 }
 waiting=NO;
 editing=YES;
 NSScreen *source=(browsing?browser.window:win).screen?:NSScreen.mainScreen;
 [self update];
 [win orderOut:nil];
 if(browsing){[browser pausePreviews];[browser.window orderOut:nil];}
 // Enter the plug-in modal loop after the Finder/drag event has returned.
 dispatch_async(dispatch_get_main_queue(),^{
  int rc=0;
  if(!installed(pluginPath)||!validAdobe()){
   notice(RGText(@"Не удалось проверить подпись Adobe Camera Raw. Переустановите плагин с сайта Adobe."));
  }else{
   rc=invoke(selection,source);
   if(rc && !editorShown && rc!=userCanceledErr)
    notice([NSString stringWithFormat:RGText(@"Camera Raw не открыл снимки (код %d)."),rc]);
  }
  editing=NO;
  [selection removeAllObjects];
  [self update];
  if(browsing)[browser resume];else if(compactMode)[win makeKeyAndOrderFront:nil];else{browsing=YES;[[self gallery] start];}
  [NSApp activateIgnoringOtherApps:YES];
 });
}
-(void)applicationDidBecomeActive:(NSNotification*)note{
 // AppKit may activate a background app immediately before sending reopen.
 activatedAt=NSProcessInfo.processInfo.systemUptime;
}
-(NSWindow*)reopenWindow:(NSApplication*)app{
 if(app.modalWindow)return app.modalWindow;
 if(!editing)return browsing?browser.window:win;
 if(isCameraEditor(app.keyWindow))return app.keyWindow;
 for(NSWindow *w in app.windows)if(isCameraEditor(w))return w;
 return app.keyWindow;
}
-(void)showReopenWindow:(NSWindow*)target{
 if(!target)return;
 if(NSApp.hidden)[NSApp unhide:nil];
 if(target.miniaturized)[target deminiaturize:nil];
 [target makeKeyAndOrderFront:nil];
}
-(BOOL)applicationShouldHandleReopen:(NSApplication*)app hasVisibleWindows:(BOOL)visible{
 NSWindow *target=[self reopenWindow:app];
 if(!target)return YES;
 BOOL foreground=app.active&&!app.hidden&&target.keyWindow&&
                 NSProcessInfo.processInfo.systemUptime-activatedAt>.25;
 BOOL mainWindow=editing?isCameraEditor(target):target==(browsing?browser.window:win);
 if(foreground&&mainWindow&&target.visible&&!target.miniaturized&&
    !target.attachedSheet&&!target.sheetParent&&!(target.styleMask&NSWindowStyleMaskFullScreen)){
  if(target.styleMask&NSWindowStyleMaskMiniaturizable)[target miniaturize:nil];
  else if(editing)[app hide:nil];
 }else [self showReopenWindow:target];
 // Do not let AppKit immediately restore the window we just minimized.
 return NO;
}
-(NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)app{
 if(!editing)return NSTerminateNow;
 NSAlert *a=[[[NSAlert alloc]init] autorelease];
 a.messageText=RGText(@"Завершить RawGo и закрыть Camera Raw?");
 a.informativeText=RGText(@"Несохранённые изменения могут быть потеряны. Чтобы сохранить их, вернитесь в редактор и нажмите «Готово».");
 [a addButtonWithTitle:RGText(@"Вернуться в редактор")];
 [a addButtonWithTitle:RGText(@"Завершить без сохранения")];
 return [a runModal]==NSAlertSecondButtonReturn?NSTerminateNow:NSTerminateCancel;
}
-(void)applicationWillTerminate:(NSNotification*)note{
 [browser save];[NSUserDefaults.standardUserDefaults synchronize];
 // AppKit has approved termination. Avoid the plug-in's process-wide C++
 // destructors racing GPU callbacks after the modal session has ended.
 if(cameraLoaded){fflush(stderr);_exit(EXIT_SUCCESS);}
}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return !editing;}
@end
int main(int argc,char**argv){@autoreleasepool{
 [NSApplication sharedApplication];
 if(argc==3&&!strcmp(argv[1],"--render-raw")){
  [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
  alarm(60);
  if(!validAdobe())return 3;
  NSURL *url=[NSURL fileURLWithPath:@(argv[2])];
  _exit(invoke(@[url],nil,true)?1:0);
 }
 NSArray<NSString*>*args=NSProcessInfo.processInfo.arguments;
 rgInitialSettings(NSUserDefaults.standardUserDefaults,NSBundle.mainBundle.bundleIdentifier);
 [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
 NSMenu *bar=[NSMenu new];NSMenuItem *item=[NSMenuItem new];[bar addItem:item];item.submenu=[NSMenu new];
 [item.submenu addItemWithTitle:RGText(@"Завершить RawGo") action:@selector(terminate:) keyEquivalent:@"q"];NSApp.mainMenu=bar;
  Launcher *app=[Launcher new];NSApp.delegate=app;
  NSMenuItem *open=[item.submenu insertItemWithTitle:RGText(@"Открыть в Camera Raw…") action:@selector(chooseDestination:) keyEquivalent:@"o" atIndex:0];open.target=app;open.tag=1;
  NSMenuItem *preview=[item.submenu insertItemWithTitle:RGText(@"Открыть в RawGo…") action:@selector(chooseDestination:) keyEquivalent:@"o" atIndex:0];preview.target=app;preview.keyEquivalentModifierMask=NSEventModifierFlagCommand|NSEventModifierFlagOption;
  NSMenuItem *folders=[item.submenu insertItemWithTitle:RGText(@"Открыть папку…") action:@selector(folder:) keyEquivalent:@"o" atIndex:2];folders.target=app;folders.keyEquivalentModifierMask=NSEventModifierFlagCommand|NSEventModifierFlagShift;
  [item.submenu insertItemWithTitle:RGText(@"Настройки просмотра…") action:@selector(preferences:) keyEquivalent:@"," atIndex:3].target=app;
  [item.submenu insertItemWithTitle:RGText(@"Закрыть окно") action:@selector(performClose:) keyEquivalent:@"w" atIndex:4];
  [item.submenu insertItemWithTitle:RGText(@"На весь экран") action:@selector(toggleFullScreen:) keyEquivalent:@"f" atIndex:5].keyEquivalentModifierMask=NSEventModifierFlagControl|NSEventModifierFlagCommand;
  for(NSUInteger i=0;i<item.submenu.numberOfItems;i++)[item.submenu itemAtIndex:i].representedObject=@(i);
  [app installUpdateMenu:item.submenu];
  NSMutableArray *urls=[NSMutableArray array];for(int i=1;i<argc;i++)if(argv[i][0]=='/')[urls addObject:[NSURL fileURLWithPath:args[i]]];
  if(urls.count)[app application:NSApp openURLs:urls];
 [NSApp run];return 0;
}}
