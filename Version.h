#pragma once
#import <Foundation/Foundation.h>

static NSString *const installer=@"https://www.adobe.com/go/acr_installer_mac";

static NSString *releaseFromURL(NSURL *url){
 NSString *host=url.host.lowercaseString;
 if(![url.scheme.lowercaseString isEqual:@"https"] ||
    !([host isEqual:@"adobe.com"] || [host hasSuffix:@".adobe.com"]))return nil;
 NSString *file=url.lastPathComponent.lowercaseString;
 NSRange range=[file rangeOfString:@"^cameraraw_[0-9]+([_.][0-9]+){1,3}\\.dmg$" options:NSRegularExpressionSearch];
 if(range.location==NSNotFound)return nil;
 NSString *number=[file.stringByDeletingPathExtension substringFromIndex:[@"cameraraw_" length]];
 return [number stringByReplacingOccurrencesOfString:@"_" withString:@"."];
}

static BOOL shouldOffer(NSString *local,NSString *latest){
 if(!local)return YES;
 if(!latest.length)return NO;
 NSRange r=[local rangeOfString:@"^[0-9]+(\\.[0-9]+){1,3}(?=$|\\s|f[0-9])" options:NSRegularExpressionSearch];
 if(r.location==NSNotFound)return NO;
 NSArray *a=[[local substringWithRange:r] componentsSeparatedByString:@"."];
 NSArray *b=[latest componentsSeparatedByString:@"."];
 for(NSUInteger i=0;i<MAX(a.count,b.count);i++){
  NSInteger x=i<a.count?[a[i] integerValue]:0,y=i<b.count?[b[i] integerValue]:0;
  if(x!=y)return x<y;
 }
 return NO;
}

// Only fetch response headers. A failed check must not advertise an update.
static void checkAdobe(void (^done)(NSString *)){
 NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:installer] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:15];
 request.HTTPMethod=@"HEAD";
 [[[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData*,NSURLResponse *response,NSError *error){
  NSInteger code=[(NSHTTPURLResponse*)response statusCode];
  NSString *version=(!error && code==200)?releaseFromURL(response.URL):nil;
  dispatch_async(dispatch_get_main_queue(),^{done(version);});
 }] resume];
}
