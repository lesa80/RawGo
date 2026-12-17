// Included by Gallery.m. All disk and worker operations run off the main thread.
#import <CommonCrypto/CommonDigest.h>
#include <signal.h>
static NSString *rawStamp(NSURL *url){
 NSMutableString *stamp=[url.path mutableCopy];
 NSURL *stem=url.URLByDeletingPathExtension;
 for(NSURL *file in @[url,[stem URLByAppendingPathExtension:@"xmp"],[stem URLByAppendingPathExtension:@"XMP"],[stem URLByAppendingPathExtension:@"acr"]]){
  NSDictionary *info=[fm attributesOfItemAtPath:file.path error:nil];
  [stamp appendFormat:@"|%.9f:%llu:%@",info.fileModificationDate.timeIntervalSince1970,info.fileSize,info[NSFileSystemFileNumber]];
 }
 return stamp.copy;
}
static NSURL *previewFolder(void){
#ifdef RAWGO_GALLERY_TEST
 NSString *folder=NSProcessInfo.processInfo.environment[@"RG_TEST_CACHE"];
 if(folder.length)return [NSURL fileURLWithPath:folder isDirectory:YES];
#endif
 return [[[fm URLsForDirectory:NSCachesDirectory inDomains:NSUserDomainMask] firstObject] URLByAppendingPathComponent:@"local.lesa.RawGo/ACR" isDirectory:YES];
}
static NSURL *previewFile(NSString *stamp,NSString *version){
 NSData *bytes=[[version stringByAppendingString:stamp] dataUsingEncoding:NSUTF8StringEncoding];
 unsigned char hash[CC_SHA256_DIGEST_LENGTH];
 CC_SHA256(bytes.bytes,(CC_LONG)bytes.length,hash);
 NSMutableString *name=[NSMutableString string];
 for(int i=0;i<CC_SHA256_DIGEST_LENGTH;i++)[name appendFormat:@"%02x",hash[i]];
 return [previewFolder() URLByAppendingPathComponent:[name stringByAppendingString:@".jpg"]];
}
// Accessed exclusively on the serial preview queue.
static unsigned long long previewBytes;
static NSUInteger writesUntilScan;
static BOOL clearPreviewFolder(NSURL *folder,NSError **failure){
 writesUntilScan=0;
 NSError *error=nil;
 if([fm removeItemAtURL:folder error:&error]||
    ([error.domain isEqual:NSCocoaErrorDomain]&&error.code==NSFileNoSuchFileError))return YES;
 if(failure)*failure=error;
 return NO;
}
static void trimPreviews(NSURL *added){
 const unsigned long long limit=1024ull*1024*1024, target=900ull*1024*1024;
 if(writesUntilScan){
  NSNumber *bytes=nil;
  if([added getResourceValue:&bytes forKey:NSURLFileSizeKey error:nil]){
   previewBytes+=bytes.unsignedLongLongValue;
   if(--writesUntilScan&&previewBytes<=limit)return;
  }
 }
 // Reconcile external deletions periodically and whenever we cross the limit.
 NSArray *keys=@[NSURLContentModificationDateKey,NSURLFileSizeKey];
 NSArray *files=[fm contentsOfDirectoryAtURL:previewFolder() includingPropertiesForKeys:keys options:0 error:nil];
 if(!files){writesUntilScan=0;return;}
 NSMutableDictionary *dates=[NSMutableDictionary dictionary],*sizes=[NSMutableDictionary dictionary];
 previewBytes=0;
 for(NSURL *u in files)if([u.pathExtension isEqual:@"jpg"]){
  NSDictionary *attrs=[u resourceValuesForKeys:keys error:nil];
  if(!attrs[NSURLContentModificationDateKey]||!attrs[NSURLFileSizeKey])continue;
  dates[u]=attrs[NSURLContentModificationDateKey];sizes[u]=attrs[NSURLFileSizeKey];
  previewBytes+=[sizes[u] unsignedLongLongValue];
 }
 if(previewBytes>limit)for(NSURL *u in [dates keysSortedByValueUsingSelector:@selector(compare:)]){
  if([fm removeItemAtURL:u error:nil])previewBytes-=[sizes[u] unsignedLongLongValue];
  if(previewBytes<=target)break;
 }
 writesUntilScan=128;
}
static BOOL runPreviewWorker(NSTask *task,NSOperation *job,NSTimeInterval timeout){
 dispatch_semaphore_t finished=dispatch_semaphore_create(0);
 task.terminationHandler=^(NSTask *ended){dispatch_semaphore_signal(finished);};
 if(job.cancelled||![task launchAndReturnError:nil])return NO;
 double deadline=NSProcessInfo.processInfo.systemUptime+timeout;
 while(dispatch_semaphore_wait(finished,dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC))){
  if(!job.cancelled&&NSProcessInfo.processInfo.systemUptime<deadline)continue;
  // Only this private, noninteractive --render-raw child can be stopped here.
  if(task.running)[task terminate];
  if(dispatch_semaphore_wait(finished,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC))&&task.running){
   pid_t child=task.processIdentifier;
   if(child>0)kill(child,SIGKILL);
   dispatch_semaphore_wait(finished,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC));
  }
  return NO;
 }
 return !job.cancelled&&task.terminationReason==NSTaskTerminationReasonExit&&task.terminationStatus==0;
}
static NSImage *renderRaw(NSURL *url,NSString *version,int limit,NSOperation *job){
 NSString *stamp=rawStamp(url);
 NSURL *file=previewFile(stamp,version);
 if([fm fileExistsAtPath:file.path]){
  NSImage *cached=decode(file,limit);
  if(cached)return cached;
  [fm removeItemAtURL:file error:nil];
 }
 if(job.cancelled||![fm createDirectoryAtURL:previewFolder() withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:nil])return nil;
 NSURL *tmp=[previewFolder() URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
 if(![fm createFileAtPath:tmp.path contents:nil attributes:@{NSFilePosixPermissions:@0600}])return nil;
 NSFileHandle *out=[NSFileHandle fileHandleForWritingToURL:tmp error:nil];
 NSTask *task=[NSTask new];task.executableURL=NSBundle.mainBundle.executableURL;
 task.arguments=@[@"--render-raw",url.path];task.standardOutput=out;task.standardError=NSFileHandle.fileHandleWithNullDevice;
 task.qualityOfService=NSQualityOfServiceUtility;
 BOOL success=out&&runPreviewWorker(task,job,90);[out closeFile];
 NSImage *image=nil;
 if(success&&!job.cancelled&&[stamp isEqual:rawStamp(url)]&&[fm moveItemAtURL:tmp toURL:file error:nil]){
  image=decode(file,limit);
  if(image)trimPreviews(file);else [fm removeItemAtURL:file error:nil];
 }else [fm removeItemAtURL:tmp error:nil];
 return image;
}
