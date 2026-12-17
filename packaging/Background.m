#import <Cocoa/Cocoa.h>
static NSColor *c(unsigned x){
 return [NSColor colorWithSRGBRed:(x>>16)/255. green:((x>>8)&255)/255. blue:(x&255)/255. alpha:1];
}
static void title(NSString *s,CGFloat y,CGFloat size,CGFloat weight,unsigned color){
 NSDictionary *attrs=@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],NSForegroundColorAttributeName:c(color)};
 NSSize box=[s sizeWithAttributes:attrs];
 [s drawAtPoint:NSMakePoint(round(330-box.width/2),round(y-box.height/2)) withAttributes:attrs];
}
int main(){@autoreleasepool{
 for(int scale=1;scale<=2;scale++){
  NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:660*scale pixelsHigh:390*scale bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
  rep.size=NSMakeSize(660,390);
  NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
  NSGradient *bg=[[NSGradient alloc] initWithColors:@[c(0xd6f5f4),c(0xf3f8ff),c(0xe0e4ff)]];
  [bg drawInRect:NSMakeRect(0,0,660,390) angle:-22];
  for(int i=0;i<2;i++){
   NSBezierPath *p=[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(82+322*i,82,174,171) xRadius:32 yRadius:32];
   [[NSColor colorWithWhite:1 alpha:.52] setFill];[p fill];
   [[NSColor colorWithWhite:1 alpha:.88] setStroke];[p stroke];
  }
  title(@"RawGo",332,36,NSFontWeightBold,0x102338);
  title(@"Перетащите RawGo в папку «Программы»",289,17,NSFontWeightMedium,0x32455d);
  NSBezierPath *arrow=[NSBezierPath bezierPath];
  [arrow moveToPoint:NSMakePoint(299,182)];[arrow lineToPoint:NSMakePoint(361,182)];
  [arrow moveToPoint:NSMakePoint(346,197)];[arrow lineToPoint:NSMakePoint(361,182)];[arrow lineToPoint:NSMakePoint(346,167)];
  arrow.lineWidth=4.5;arrow.lineCapStyle=NSLineCapStyleRound;arrow.lineJoinStyle=NSLineJoinStyleRound;
  [c(0x25788e)setStroke];[arrow stroke];
  title(@"После копирования извлеките диск и запустите RawGo из «Программ».",40,13,NSFontWeightRegular,0x405875);
  [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:scale==1?@"work/install.png":@"work/install@2x.png" atomically:YES];
  NSGraphicsContext.currentContext=nil;
 }
}}
