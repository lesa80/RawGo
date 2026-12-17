#define main galleryTestsMain
#import "GalleryTests.m"
#undef main

static NSTask *worker(BOOL hang){
 NSTask *task=[NSTask new];
 task.executableURL=[NSURL fileURLWithPath:@"/bin/sh"];
 task.arguments=@[@"-c",hang?@"trap '' TERM; exec /bin/sleep 15":@"exit 0"];
 return task;
}
int main(void){@autoreleasepool{
 [NSApplication sharedApplication];
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.QueueTests"];
 NSURL *dir=previewFolder();
 assert(getenv("RG_TEST_CACHE")&&[dir.path hasPrefix:[NSFileManager.defaultManager.currentDirectoryPath stringByAppendingString:@"/work/queue."]]);
 assert([fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil]);
 NSOperationQueue *queue=[NSOperationQueue new];queue.maxConcurrentOperationCount=1;
 NSTask *stuck=worker(YES);
 double start=CACurrentMediaTime();
 [queue addOperationWithBlock:^{assert(!runPreviewWorker(stuck,nil,.4));}];
 [queue addOperationWithBlock:^{assert(runPreviewWorker(worker(NO),nil,3));}];
 [queue waitUntilAllOperationsAreFinished];
 assert(!stuck.running&&CACurrentMediaTime()-start<6);
 NSBlockOperation *cancelled=[NSBlockOperation new];
 NSTask *second=worker(YES);
 [queue addOperationWithBlock:^{assert(!runPreviewWorker(second,cancelled,90));}];
 for(int i=0;i<100&&!second.running;i++)spin(.01);
 assert(second.running);[cancelled cancel];[queue waitUntilAllOperationsAreFinished];
 assert(!second.running&&CACurrentMediaTime()-start<10);
 NSURL *old=[dir URLByAppendingPathComponent:@"old.jpg"];
 assert([fm createFileAtPath:old.path contents:nil attributes:nil]);
 NSFileHandle *h=[NSFileHandle fileHandleForWritingToURL:old error:nil];
 [h truncateFileAtOffset:1024ull*1024*1024];[h closeFile];
 [fm setAttributes:@{NSFileModificationDate:[NSDate dateWithTimeIntervalSince1970:1]} ofItemAtPath:old.path error:nil];
 trimPreviews(old);
 assert(writesUntilScan==128);
 NSURL *fresh=[dir URLByAppendingPathComponent:@"fresh.jpg"];
 assert([@"abc" writeToURL:fresh atomically:YES encoding:NSUTF8StringEncoding error:nil]);
 trimPreviews(fresh);
 assert(![fm fileExistsAtPath:old.path]&&previewBytes==3);
 NSURL *another=[dir URLByAppendingPathComponent:@"another.jpg"];
 assert([@"abc" writeToURL:another atomically:YES encoding:NSUTF8StringEncoding error:nil]);
 trimPreviews(another);assert(writesUntilScan==127&&previewBytes==6);
 Gallery *g=[Gallery new];NSButton *button=[NSButton new];
 NSOperationQueue *renderer=[g valueForKey:@"renderer"];
 renderer.suspended=YES;[g purge:button];[g pausePreviews];
 assert(!button.enabled&&[fm fileExistsAtPath:fresh.path]);
 renderer.suspended=NO;[renderer waitUntilAllOperationsAreFinished];spin(.1);
 assert(button.enabled&&[button.title isEqual:RGText(@"Кэш очищен")]&&![fm fileExistsAtPath:dir.path]);
 assert(clearPreviewFolder(dir,NULL));
 assert([fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil]);
 NSURL *parent=dir.URLByDeletingLastPathComponent;
 assert([fm setAttributes:@{NSFilePosixPermissions:@0500} ofItemAtPath:parent.path error:nil]);
 [g purge:button];[renderer waitUntilAllOperationsAreFinished];spin(.1);
 assert([fm setAttributes:@{NSFilePosixPermissions:@0700} ofItemAtPath:parent.path error:nil]);
 assert(button.enabled&&button.toolTip.length&&[button.title isEqual:RGText(@"Ошибка очистки")]);
 NSLog(@"Worker timeout, cancellation, cache budget and purge OK");
 return 0;
}}
