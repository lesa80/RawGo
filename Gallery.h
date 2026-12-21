#import <Cocoa/Cocoa.h>
static inline NSColor *RGAccentText(void){
 NSColor *c=[NSColor.controlAccentColor colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
 CGFloat r=c.redComponent,g=c.greenComponent,b=c.blueComponent;
 return .2126*r*r+.7152*g*g+.0722*b*b>.20?NSColor.blackColor:NSColor.whiteColor;
}
@interface Gallery : NSObject
+(void)styleBackground:(NSVisualEffectView*)blur overlay:(NSView*)overlay;
@property(copy) void (^sendFiles)(NSArray<NSURL*> *);
@property(copy) void (^compactMode)(void);
@property(copy) void (^checkRawGo)(void);
@property(nonatomic,copy) NSString *availableVersion;
@property(copy) void (^home)(void);
@property(readonly) NSWindow *window;
@property(nonatomic,copy) NSString *cameraVersion;
-(void)addFolders:(NSArray<NSURL*>*)folders;
+(NSArray<NSURL*>*)expandSelection:(NSArray<NSURL*>*)urls forEditor:(BOOL)editor error:(NSString**)error;
-(void)previewFiles:(NSArray<NSURL*>*)files;
@property(copy) void (^editFolder)(NSURL*);
-(void)start;
-(void)resume;
-(void)pausePreviews;
-(void)save;
-(void)settings:(id)sender;
@end
