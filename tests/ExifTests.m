#define main galleryTestsMain
#import "GalleryTests.m"
#undef main
static void waitForScan(Gallery *gallery){
 for(int i=0;i<200&&[[gallery valueForKey:@"busy"] boolValue];i++)spin(.02);
 assert(![[gallery valueForKey:@"busy"] boolValue]);
 spin(.1);
}
int main(int argc,char **argv){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.ExifTests"];
 [prefs removePersistentDomainForName:@"local.rawgo.ExifTests"];
 NSURL *dir=[NSURL fileURLWithPath:@"EXIF" isDirectory:YES];
 assert([fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil]);
 CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:@"Alps/1.jpg"],NULL);
 CGImageRef image=CGImageSourceCreateImageAtIndex(src,0,NULL);assert(image);
 NSArray *metadata=@[@{@"FNumber":@2.8,@"ExposureTime":@0.01},@{@"DateTimeOriginal":@"2026:12:17 01:00:00"},@{}];
 for(int i=0;i<3;i++){
  NSURL *u=[dir URLByAppendingPathComponent:[NSString stringWithFormat:@"%d.jpg",i]];
  CGImageDestinationRef dest=CGImageDestinationCreateWithURL((__bridge CFURLRef)u,CFSTR("public.jpeg"),1,NULL);
  CGImageDestinationAddImage(dest,image,(__bridge CFDictionaryRef)@{(id)kCGImagePropertyExifDictionary:metadata[i]});
  assert(CGImageDestinationFinalize(dest));CFRelease(dest);
  assert(hasCameraExif(properties(u))==(i==0));
 }
 CGImageRelease(image);CFRelease(src);
 assert(hasCameraExif(@{@"{TIFF}":@{@"Model":@"Camera"},@"{Exif}":metadata[1]}));
 assert(!hasCameraExif(@{@"{TIFF}":@{@"Software":@"Editor"},@"{Exif}":metadata[1]}));
 Gallery *g=[Gallery new];[g.window setFrameAutosaveName:@""];
 [g.window setContentSize:NSMakeSize(1280,760)];[g addFolders:@[dir]];waitForScan(g);
 RGPill *button=[g valueForKey:@"exifFilter"];
 assert(button.image&&button.enabled&&!button.active&&[[g valueForKey:@"items"] count]==3);
 [button performClick:nil];waitForScan(g);
 NSArray *items=[g valueForKey:@"items"];
 assert(button.active&&items.count==1&&[[items[0] url].lastPathComponent isEqual:@"0.jpg"]);
 NSView *railList=[g valueForKey:@"folders"];
 assert([[(RGFolderRow*)railList.subviews.firstObject countText] isEqual:@"1/3"]);
 snap(g.window.contentView.superview,@"exif-filter.png");
 [button performClick:nil];waitForScan(g);
 assert(!button.active&&[[g valueForKey:@"items"] count]==3);
 [g toggleExifFilter:nil];[g toggleExifFilter:nil];waitForScan(g);
 assert(!button.active&&[[g valueForKey:@"items"] count]==3);
 NSURL *other=[NSURL fileURLWithPath:@"Alps" isDirectory:YES];
 [g toggleExifFilter:nil];[g addFolders:@[other]];waitForScan(g);assert(!button.active);
 [g setExifFilterScope:1];[g toggleExifFilter:nil];
 [g addFolders:@[dir]];waitForScan(g);assert(button.active);
 [g setExifFilterScope:2];
 [g addFolders:@[other]];waitForScan(g);assert(!button.active);
 [g addFolders:@[dir]];waitForScan(g);assert(button.active);
 Gallery *restored=[Gallery new];[restored addFolders:@[dir]];waitForScan(restored);
 assert([[restored valueForKey:@"cameraOnly"] boolValue]);
 [g setExifFilterScope:0];[g addFolders:@[dir]];waitForScan(g);assert(!button.active);
 NSArray *order=[[g valueForKey:@"paths"] copy];
 assert(order.count==2&&[order[0] isEqual:dir.URLByResolvingSymlinksInPath.path]);
 [g addFolders:@[other]];waitForScan(g);
 assert([order isEqual:[g valueForKey:@"paths"]]);
 [g addFolders:@[dir]];waitForScan(g);
 RGFolderRow *first=railList.subviews.firstObject,*second=railList.subviews.lastObject;
 assert([first.countText isEqual:@"3"]&&[second.countText isEqual:@"12"]);
 NSPoint origin=[first convertPoint:NSMakePoint(20,20) toView:nil];
 NSPoint end=[second convertPoint:NSMakePoint(20,35) toView:nil];
 NSEvent *(^mouse)(NSEventType,NSPoint)=^NSEvent*(NSEventType type,NSPoint point){
  return [NSEvent mouseEventWithType:type location:point modifierFlags:0 timestamp:0 windowNumber:g.window.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
 };
 [NSApp postEvent:mouse(NSEventTypeLeftMouseUp,end) atStart:YES];
 [NSApp postEvent:mouse(NSEventTypeLeftMouseDragged,end) atStart:YES];
 [first mouseDown:mouse(NSEventTypeLeftMouseDown,origin)];
 assert([[[g valueForKey:@"paths"] firstObject] isEqual:order[1]]);
 assert([[prefs arrayForKey:@"Folders"].lastObject isEqual:order[0]]);
 assert([[prefs arrayForKey:@"RecentFolders"].firstObject isEqual:order[0]]);
 [g start];waitForScan(g);assert([[g valueForKey:@"root"] isEqual:order[0]]);
 [g toggleExifFilter:nil];waitForScan(g);
 snap(g.window.contentView.superview,@"order.png");
 NSMenuItem *favorites=[NSMenuItem new];favorites.tag=3;[g command:favorites];
 assert([[(RGFolderRow*)railList.subviews.lastObject countText] isEqual:@"0/3"]);
 NSURL *multi=[NSURL fileURLWithPath:@"Versions" isDirectory:YES];
 assert([fm createDirectoryAtURL:multi withIntermediateDirectories:YES attributes:nil error:nil]);
 for(NSString *ext in @[@"dng",@"jpg",@"png",@"tiff"]){
  NSURL *url=[multi URLByAppendingPathComponent:[@"Lake-0834." stringByAppendingString:ext]];
  if([ext isEqual:@"dng"]||[ext isEqual:@"jpg"]){
   assert([fm copyItemAtPath:[@"Alps/0." stringByAppendingString:ext] toPath:url.path error:nil]);
  }else{
   NSBitmapImageRep *rep=(NSBitmapImageRep*)[NSBitmapImageRep imageRepWithContentsOfFile:@"Alps/1.jpg"];
   assert([[rep representationUsingType:[ext isEqual:@"png"]?NSBitmapImageFileTypePNG:NSBitmapImageFileTypeTIFF properties:@{}] writeToURL:url atomically:YES]);
  }
 }
 [prefs setBool:YES forKey:@"JPEG"];[prefs setInteger:1 forKey:@"CaptionMode"];
 Gallery *viewer=[Gallery new];[viewer addFolders:@[multi]];waitForScan(viewer);
 NSArray *groupList=[viewer valueForKey:@"items"];assert(groupList.count==1);
 RGPhoto *mainPhoto=groupList.firstObject;
 assert(mainPhoto.others.count==3&&kind(mainPhoto.url)==2);
 Tile *preview=[viewer valueForKey:@"tiles"][@0];
 assert([preview.toolTip componentsSeparatedByString:@"\n"].count==4);
 [preview.caption setFrameSize:NSMakeSize(540,96)];snap(preview.caption,@"wide-group.png");
 [preview.caption setFrameSize:NSMakeSize(235,96)];snap(preview.caption,@"small-group.png");
 [viewer openIndex:0];NSMutableSet *formats=[NSMutableSet set];
 RGPill *versionButton=[viewer valueForKey:@"swap"];
 NSString *fixedTitle=versionButton.title;
 NSRect fixedFrame=versionButton.frame;
 for(int i=0;i<4;i++){
  assert([versionButton.title isEqual:fixedTitle]&&NSEqualRects(fixedFrame,versionButton.frame));
  NSString *ext=[viewer visibleFile].pathExtension;
  assert([versionButton.activeFormat isEqual:ext.uppercaseString]&&[[versionButton.title substringWithRange:versionButton.formatRange] isEqual:ext.uppercaseString]);
  assert([versionButton.title componentsSeparatedByString:@"  "].count==4);
  if(i==1)snap([viewer valueForKey:@"bottom"],@"second-format.png");
  [formats addObject:ext];[viewer change:nil];
 }
 spin(.3);snap([viewer valueForKey:@"bottom"],@"version-bar.png");
 assert(formats.count==4&&kind([viewer visibleFile])==2);
 [prefs setBool:YES forKey:@"SendRaw"];assert(kind([viewer outgoing].firstObject)==1);
 [viewer goBack:nil];[prefs setBool:YES forKey:@"Separate"];[viewer scan:YES];waitForScan(viewer);
 assert([[viewer valueForKey:@"items"] count]==4);
 RGPhoto *camera=[RGPhoto new];camera.url=[multi URLByAppendingPathComponent:@"Lake-0834.nef"];
 NSArray *withCamera=[[viewer valueForKey:@"items"] arrayByAddingObject:camera];
 assert(grouped(withCamera,YES,NO).firstObject==camera&&camera.others.count==4);
 NSLog(@"Multiple versions OK");
 NSLog(@"Folder order and counts OK");
 NSLog(@"EXIF filter OK");
}}
