#define main rawGoMain
#include "../RawGo.mm"
#undef main
#include <cassert>
@interface Probe:Launcher
@property(nonatomic,retain) NSMutableArray *received;
-(void)start;
@end
@implementation Probe
-(void)start{ready=YES;[self scheduleFinderOpen];}
-(void)acceptFiles:(NSArray*)urls{[self.received addObject:urls];}
@end
static void spin(double delay){
 [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:delay]];
}
int main(){@autoreleasepool{
 NSApplication *app=[NSApplication sharedApplication];
 Probe *p=[Probe new];p.received=[NSMutableArray array];
 NSURL *a=[NSURL fileURLWithPath:@"/private/tmp/first.dng"];
 NSURL *b=[NSURL fileURLWithPath:@"/private/tmp/second.dng"];
 [p application:app openURLs:@[a]];
 [p application:app openURLs:@[b]];
 assert(!p.received.count);[p start];spin(.65);
 assert(p.received.count==1 && [p.received[0] isEqual:(@[a,b])]);
 [p application:app openURLs:@[b]];spin(.28);
 [p application:app openFiles:@[a.path,b.path]];spin(.25);
 assert(p.received.count==1);spin(.4);
 assert(p.received.count==2 && [p.received[1] isEqual:(@[b,a])]);
 [p application:app openURLs:@[a]];spin(.6);
 assert(p.received.count==3 && [p.received[2] isEqual:@[a]]);
 NSPasteboard *pb=[NSPasteboard pasteboardWithUniqueName];
 NSURL *first=[NSURL fileURLWithPath:@"/Applications" isDirectory:YES];
 NSURL *second=[NSURL fileURLWithPath:@"/Users" isDirectory:YES];
 NSString *error=nil;
 [pb writeObjects:@[first,second]];[p openFoldersInRawGo:pb userData:nil error:&error];
 assert(!error&&[p.received.lastObject isEqual:(@[first,second])]);
 [pb clearContents];[pb setPropertyList:@[second.path] forType:NSFilenamesPboardType];
 [p openFoldersInRawGo:pb userData:nil error:&error];
 assert(!error&&[p.received.lastObject count]==1&&[[p.received.lastObject[0] path] isEqual:second.path]);
 [pb clearContents];[pb writeObjects:@[a]];[p openFoldersInRawGo:pb userData:nil error:&error];
 assert(error&&p.received.count==5);[pb releaseGlobally];
 puts("Finder folder service OK");
 puts("Finder cold, warm, order, deduplication, single file OK");
}}
