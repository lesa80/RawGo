#import "../AppUpdates.h"
#import "../InitialSettings.h"
#include <cassert>
static NSString *parse(NSDictionary *payload){
 return rgReleaseVersion([NSJSONSerialization dataWithJSONObject:payload options:0 error:nil]);
}
int main(int argc,char **argv){@autoreleasepool{
 assert(rgNewer(@"2.6.9",@"2.6.10"));
 assert(!rgNewer(@"2.6.24",@"2.6.23")&&!rgNewer(@"2.6.24",@"2.6.24"));
 assert(!rgNewer(@"2.6.24",@"2.7.0-beta")&&!rgDownload(@"../other"));
 assert(!rgReleaseVersion(nil)&&!rgReleaseVersion([@"{}" dataUsingEncoding:NSUTF8StringEncoding]));
 NSMutableDictionary *asset=[@{@"name":@"RawGo-2.7.0.dmg",@"state":@"uploaded",@"size":@123,@"browser_download_url":@"https://github.com/lesa80/RawGo/releases/download/v2.7.0/RawGo-2.7.0.dmg"} mutableCopy];
 NSMutableDictionary *release=[@{@"tag_name":@"v2.7.0",@"draft":@NO,@"prerelease":@NO,@"assets":@[asset]} mutableCopy];
 assert([parse(release) isEqual:@"2.7.0"]);
 for(NSString *flag in @[@"prerelease",@"draft"]){
  release[flag]=@YES;assert(!parse(release));release[flag]=@NO;
 }
 asset[@"browser_download_url"]=@"https://example.org/RawGo-2.7.0.dmg";assert(!parse(release));
 release[@"assets"]=@[];assert(!parse(release));
 release[@"tag_name"]=NSNull.null;assert(!parse(release));
 NSString *domain=@"local.rawgo.UpdateTests";
 NSUserDefaults *d=[[NSUserDefaults alloc]initWithSuiteName:domain];[d removePersistentDomainForName:domain];
 rgInitialSettings(d,domain);
 for(NSString *key in @[@"GalleryBarPinned",@"ShowExif",@"Plot",@"SendRaw"])assert([d boolForKey:key]);
 assert([d integerForKey:@"ExifFilterScope"]==1&&![d boolForKey:@"GlobalExifFilter"]&&![d objectForKey:@"Folders"]);
 [d setBool:NO forKey:@"ShowExif"];rgInitialSettings(d,domain);assert(![d boolForKey:@"ShowExif"]);
 [d removePersistentDomainForName:domain];[d setObject:@[@"example"] forKey:@"Folders"];
 rgInitialSettings(d,domain);assert(![d boolForKey:@"SendRaw"]&&![d boolForKey:@"GalleryBarPinned"]);
 assert(rgCheckDue(d,100));[d setDouble:200 forKey:@"RawGoNextCheck"];
 assert(!rgCheckDue(d,150)&&rgCheckDue(d,201));[d setBool:YES forKey:@"DisableRawGoUpdates"];assert(!rgCheckDue(d,300));
 [d removePersistentDomainForName:domain];puts("App updates and first-launch preferences OK");
 if(argc>1){
  rgCheckRelease(^(NSString *version){
   NSLog(@"GitHub latest = %@, DMG = %@",version,rgDownload(version));exit(version?0:1);
  });dispatch_main();
 }
 return 0;
}}
