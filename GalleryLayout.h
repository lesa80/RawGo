// Pure frame calculation, shared by all three gallery arrangements.
static NSSize layoutFrames(NSArray<RGPhoto*> *items,NSMutableArray<NSValue*> *frames,
 NSInteger mode,NSInteger stepCount,BOOL barPinned,CGFloat inset,CGFloat fitFraction,
 CGFloat width,CGFloat height,CGFloat size,CGFloat maximum,CGFloat available){
 BOOL horizontal=mode==2;
 CGFloat x=6,y=6,extent=horizontal?height:width;
 if(mode==1){
  NSInteger cols=stepCount?:MAX(1,floor((width-6)/(size+6)));
  CGFloat d=stepCount?(width-6)/cols:size+6+fitFraction*((width-6)/cols-(size+6));
  CGFloat margin=(width-cols*d+6)/2;
  for(NSUInteger i=0;i<items.count;i++)[frames addObject:[NSValue valueWithRect:R(margin+(i%cols)*d,inset+(i/cols)*d,d-6,d-6)]];
  y=NSMaxY(frames.lastObject.rectValue)+6;
 }else{
  // Transpose the same packing algorithm for horizontal scrolling.
  CGFloat cursor=horizontal?6:inset;
  for(NSUInteger i=0;i<items.count;){
   NSUInteger start=i;
   CGFloat first=horizontal?1/items[i].ratio:items[i].ratio;
   CGFloat progress=MAX(0,2*size/maximum-1);
   CGFloat target=size+progress*MAX(0,available/first-maximum);
   CGFloat sum=first;i++;
   while(i<items.count){
    CGFloat ratio=horizontal?1/items[i].ratio:items[i].ratio;
    if(stepCount?i-start>=stepCount:(sum+ratio)*target+6*(i-start)>available)break;
    sum+=ratio;i++;
   }
   CGFloat gaps=6*(i-start-1),fitted=(available-gaps)/sum;
   CGFloat thickness=MIN(target,fitted);
   // Avoid blowing up a lone trailing thumbnail in an incomplete line.
   if(stepCount){
    if(i-start==stepCount)thickness=fitted;
   }else if(i<items.count||!start||fitted<target*1.5)thickness+=fitFraction*(fitted-thickness);
   CGFloat pos=horizontal&&!barPinned?0:(extent-sum*thickness-gaps)/2;
   for(NSUInteger j=start;j<i;j++){
    CGFloat length=(horizontal?1/items[j].ratio:items[j].ratio)*thickness;
    NSRect r=horizontal?R(cursor,pos,thickness,length):R(pos,cursor,length,thickness);
    [frames addObject:[NSValue valueWithRect:r]];pos+=length+6;
   }
   cursor+=thickness+6;
  }
  if(horizontal)x=cursor;else y=cursor;
 }
 return NSMakeSize(x,y);
}
