#pragma once
#import <Foundation/Foundation.h>

static NSString *const rgEndpoint=@"https://api.github.com/repos/lesa80/RawGo/releases/latest";
static BOOL rgVersionValid(id version){
 if(![version isKindOfClass:NSString.class]||[version length]>32)return NO;
 NSRange match=[version rangeOfString:@"^[0-9]{1,8}([.][0-9]{1,8}){2}$" options:NSRegularExpressionSearch];
 return match.location==0&&match.length==[version length];
}
static NSURL *rgDownload(NSString *version){
 if(!rgVersionValid(version))return nil;
 return [NSURL URLWithString:[NSString stringWithFormat:@"https://github.com/lesa80/RawGo/releases/download/v%@/RawGo-%@.dmg",version,version]];
}
static NSString *rgReleaseVersion(NSData *data){
 if(!data.length||data.length>2*1024*1024)return nil;
 id json=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
 if(![json isKindOfClass:NSDictionary.class])return nil;
 NSDictionary *release=json;
 if(![release[@"draft"] isEqual:@NO]||![release[@"prerelease"] isEqual:@NO])return nil;
 NSString *tag=release[@"tag_name"];
 if(![tag isKindOfClass:NSString.class]||![tag hasPrefix:@"v"])return nil;
 NSString *version=[tag substringFromIndex:1];
 NSURL *expected=rgDownload(version);
 if(!expected||![release[@"assets"] isKindOfClass:NSArray.class])return nil;
 for(NSDictionary *asset in release[@"assets"]){
  if(![asset isKindOfClass:NSDictionary.class])continue;
  if([asset[@"state"] isEqual:@"uploaded"]&&[asset[@"name"] isEqual:expected.lastPathComponent]&&
     [asset[@"size"] isKindOfClass:NSNumber.class]&&[asset[@"size"] longLongValue]>0&&
     [asset[@"browser_download_url"] isEqual:expected.absoluteString])return version;
 }
 return nil;
}
static BOOL rgNewer(NSString *local,NSString *remote){
 return rgVersionValid(local)&&rgVersionValid(remote)&&[local compare:remote options:NSNumericSearch]==NSOrderedAscending;
}
static BOOL rgCheckDue(NSUserDefaults *defaults,NSTimeInterval now){
 if([defaults boolForKey:@"DisableRawGoUpdates"])return NO;
 NSTimeInterval next=[defaults doubleForKey:@"RawGoNextCheck"];
 return next<=now||next-now>86400;
}
static void rgCheckRelease(void (^completion)(NSString *)){
 NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:rgEndpoint] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
 [request setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
 [request setValue:@"RawGo-macOS" forHTTPHeaderField:@"User-Agent"];
 request.HTTPShouldHandleCookies=NO;
 [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData *data,NSURLResponse *response,NSError *error){
  BOOL ok=!error&&[response isKindOfClass:NSHTTPURLResponse.class]&&[(NSHTTPURLResponse*)response statusCode]==200&&[response.URL.absoluteString isEqual:rgEndpoint];
  NSString *result=ok?rgReleaseVersion(data):nil;
  dispatch_async(dispatch_get_main_queue(),^{completion(result);});
 }] resume];
}
