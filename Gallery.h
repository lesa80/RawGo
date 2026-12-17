#import <Cocoa/Cocoa.h>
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
