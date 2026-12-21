// Included by Gallery.m. All metadata is read locally, without touching the source file.
@interface RGPlot:NSView
@property NSImage *source;
@end
@implementation RGPlot
-(void)drawRect:(NSRect)dirty{
 [[NSColor colorWithWhite:0 alpha:.24]setFill];
 [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:8 yRadius:8]fill];
 CGImageRef image=[_source CGImageForProposedRect:NULL context:nil hints:nil];
 if(!image)return;
 unsigned char pixels[96*96*4];
 CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
 CGContextRef ctx=CGBitmapContextCreate(pixels,96,96,8,96*4,space,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
 CGColorSpaceRelease(space);if(!ctx)return;
 CGContextSetBlendMode(ctx,kCGBlendModeCopy);
 CGContextDrawImage(ctx,R(0,0,96,96),image);CGContextRelease(ctx);
 int bins[3][128]={},peak=1;
 for(int i=0;i<96*96;i++)for(int c=0;c<3;c++){
  int n=++bins[c][pixels[4*i+c]/2];peak=MAX(n,peak);
 }
 NSArray<NSColor*> *colors=@[ink(0xff727c),ink(0x63f1aa),ink(0x67aaff)];
 for(int c=0;c<3;c++){
  NSBezierPath *line=[NSBezierPath bezierPath];[line moveToPoint:NSMakePoint(5,4)];
  for(int i=0;i<128;i++)[line lineToPoint:NSMakePoint(5+i*(NSWidth(self.bounds)-10)/127,4+(NSHeight(self.bounds)-9)*sqrt(bins[c][i]/(double)peak))];
  [line lineToPoint:NSMakePoint(NSWidth(self.bounds)-5,4)];
  [[colors[c] colorWithAlphaComponent:.3]setFill];[line fill];[colors[c] setStroke];[line stroke];
 }
}
@end

// Stable field identifiers are shared by the reader and compact display preferences.
static NSArray *exifFields(void){
 static NSArray *fields;static dispatch_once_t once;
 dispatch_once(&once,^{fields=@[
  @[@"name",@"Файл",@"Имя"],
  @[@"format",@"Файл",@"Формат"],
  @[@"size",@"Файл",@"Размер"],
  @[@"resolution",@"Файл",@"Разрешение"],
  @[@"make",@"Камера",@"Производитель"],
  @[@"camera",@"Камера",@"Модель"],
  @[@"software",@"Камера",@"ПО"],
  @[@"firmware",@"Камера",@"Прошивка"],
  @[@"lens",@"Объектив",@"Модель"],
  @[@"focal",@"Объектив",@"Фокусное"],
  @[@"equivalent",@"Объектив",@"В экв. 35 мм"],
  @[@"exposure",@"Экспозиция",@"Выдержка"],
  @[@"aperture",@"Экспозиция",@"Диафрагма"],
  @[@"iso",@"Экспозиция",@"ISO"],
  @[@"bias",@"Экспозиция",@"Коррекция"],
  @[@"program",@"Съёмка",@"Режим"],
  @[@"meter",@"Съёмка",@"Замер"],
  @[@"balance",@"Съёмка",@"Баланс белого"],
  @[@"flash",@"Съёмка",@"Вспышка"],
  @[@"profile",@"Цвет",@"Профиль"],
  @[@"depth",@"Цвет",@"Глубина"],
  @[@"date",@"Дата и место",@"Дата"],
  @[@"gps",@"Дата и место",@"GPS"],
  @[@"artist",@"Авторство",@"Автор"],
  @[@"rights",@"Авторство",@"Права"]
 ];});
 return fields;
}
static NSArray *compactFields(void){
 return [prefs stringArrayForKey:@"CompactExifFields"]?:@[@"camera",@"lens",@"focal",@"exposure",@"aperture",@"iso",@"bias"];
}
static NSArray *selectedExifRows(NSArray *rows,NSArray *selected){
 NSMutableDictionary *values=[NSMutableDictionary dictionary];
 for(NSArray *row in rows)values[row[3]]=row;
 NSMutableArray *ordered=[NSMutableArray array];
 for(NSArray *field in exifFields()){
  NSString *key=field[0];
  NSArray *row=values[key];
  if(row&&[selected containsObject:key])[ordered addObject:@[RGText(field[1]),RGText(field[2]),row[2],key]];
 }
 return ordered;
}
static NSString *compactValue(NSArray *row){
 NSString *key=row[3],*value=row[2];
 if([key isEqual:@"iso"])return [@"ISO " stringByAppendingString:value];
 if([@[@"equivalent",@"balance",@"flash"] containsObject:key])return [NSString stringWithFormat:@"%@ · %@",row[1],value];
 return value;
}
static NSArray *metadataGroups(NSURL *url,NSDictionary *d){
 NSDictionary *e=d[(id)kCGImagePropertyExifDictionary],*t=d[(id)kCGImagePropertyTIFFDictionary];
 NSDictionary *g=d[(id)kCGImagePropertyGPSDictionary],*iptc=d[(id)kCGImagePropertyIPTCDictionary];
 NSMutableArray *groups=[NSMutableArray array];
 static NSDictionary *index;static dispatch_once_t once;
 dispatch_once(&once,^{
  NSMutableDictionary *map=[NSMutableDictionary dictionary];
  for(NSArray *field in exifFields())map[field[0]]=field;
  index=map.copy;
 });
 void (^add)(NSString*,id)=^(NSString *key,id value){
  if(!value||value==NSNull.null)return;
  NSString *str=[[value description] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  if(!str.length)return;
  NSArray *field=index[key];
  [groups addObject:@[RGText(field[1]),RGText(field[2]),str,key]];
 };
 add(@"name",url.lastPathComponent);
 add(@"format",url.pathExtension.uppercaseString);
 NSNumber *size=nil;[url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
 if(size)add(@"size",[NSByteCountFormatter stringFromByteCount:size.longLongValue countStyle:NSByteCountFormatterCountStyleFile]);
 NSInteger w=[d[@"PixelWidth"] integerValue],h=[d[@"PixelHeight"] integerValue];
 if(w&&h)add(@"resolution",[NSString stringWithFormat:RGText(@"%ld × %ld · %.1f МП"),w,h,w*h/1e6]);
 add(@"make",t[@"Make"]);
 add(@"camera",t[@"Model"]);
 add(@"software",t[@"Software"]);
 add(@"firmware",e[@"FirmwareVersion"]?:t[@"FirmwareVersion"]);
 add(@"lens",e[@"LensModel"]?:d[@"{ExifAux}"][@"LensModel"]);
 if(e[@"FocalLength"])add(@"focal",[NSString stringWithFormat:RGText(@"%@ мм"),e[@"FocalLength"]]);
 if(e[@"FocalLenIn35mmFilm"])add(@"equivalent",[NSString stringWithFormat:RGText(@"%@ мм"),e[@"FocalLenIn35mmFilm"]]);
 double time=[e[@"ExposureTime"] doubleValue];
 if(time>0)add(@"exposure",time<.25?[NSString stringWithFormat:RGText(@"1/%.0f с"),1/time]:[NSString stringWithFormat:RGText(@"%g с"),time]);
 if(e[@"FNumber"])add(@"aperture",[NSString stringWithFormat:@"ƒ/%@",e[@"FNumber"]]);
 id iso=e[@"ISOSpeedRatings"];add(@"iso",[iso isKindOfClass:NSArray.class]?[iso firstObject]:iso);
 if(e[@"ExposureBiasValue"])add(@"bias",[NSString stringWithFormat:@"%+.2g EV",[e[@"ExposureBiasValue"] doubleValue]]);
 add(@"program",@{@1:RGText(@"Ручной"),@2:RGText(@"Программа"),@3:RGText(@"Приоритет диафрагмы"),@4:RGText(@"Приоритет выдержки"),@5:RGText(@"Творческий"),@6:RGText(@"Спорт"),@7:RGText(@"Портрет"),@8:RGText(@"Пейзаж")}[e[@"ExposureProgram"]?:@0]);
 add(@"meter",@{@1:RGText(@"Средний"),@2:RGText(@"Центровзвешенный"),@3:RGText(@"Точечный"),@4:RGText(@"Многоточечный"),@5:RGText(@"Матричный"),@6:RGText(@"Частичный")}[e[@"MeteringMode"]?:@0]);
 if(e[@"WhiteBalance"])add(@"balance",[e[@"WhiteBalance"] intValue]?RGText(@"Ручной"):RGText(@"Авто"));
 if(e[@"Flash"])add(@"flash",([e[@"Flash"] intValue]&1)?RGText(@"Сработала"):RGText(@"Выкл."));
 add(@"profile",d[@"ProfileName"]?:d[@"ColorModel"]);
 if(d[@"Depth"])add(@"depth",[NSString stringWithFormat:RGText(@"%@ бит"),d[@"Depth"]]);
 add(@"date",e[@"DateTimeOriginal"]?:t[@"DateTime"]);
 if(g[@"Latitude"]&&g[@"Longitude"])add(@"gps",[NSString stringWithFormat:@"%.5f° %@, %.5f° %@",[g[@"Latitude"] doubleValue],g[@"LatitudeRef"]?:@"",[g[@"Longitude"] doubleValue],g[@"LongitudeRef"]?:@""]);
 add(@"artist",t[@"Artist"]?:iptc[@"Byline"]);
 add(@"rights",t[@"Copyright"]?:iptc[@"CopyrightNotice"]);
 return groups;
}

@interface RGInspector:NSView
@property RGGlassPanel *backdrop;
@property NSView *summary;
@property NSTimer *collapseTimer;
@property BOOL compact;
@property NSRect expandedFrame;
-(void)place:(NSRect)frame visible:(BOOL)visible;
-(void)showCompact:(BOOL)value;

@property NSArray *rows;
@property NSImage *image;
@property NSScrollView *scroll;
@property Board *body;
@property NSButton *fieldsButton;
@property BOOL choosingFields;
@property NSButton *hist,*closeButton,*autoCompact;
@property NSMutableSet *collapsed;
-(void)render;
@end
@implementation RGInspector
-(instancetype)initWithFrame:(NSRect)frame{
 if(!(self=[super initWithFrame:frame]))return nil;
 self.wantsLayer=YES;self.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
 _backdrop=[[RGGlassPanel alloc]initWithFrame:self.bounds];_backdrop.layer.cornerRadius=24;
 [self addSubview:_backdrop];
 _summary=[[NSView alloc]initWithFrame:R(0,0,144,40)];_summary.hidden=YES;[self addSubview:_summary];
 [self addTrackingArea:[[NSTrackingArea alloc]initWithRect:NSZeroRect options:NSTrackingInVisibleRect|NSTrackingMouseEnteredAndExited|NSTrackingActiveAlways owner:self userInfo:nil]];
 _collapsed=[NSMutableSet set];
 _fieldsButton=btn(self,@"",self,@selector(chooseFields:));
 symbol(_fieldsButton,@"slider.horizontal.3",RGText(@"Поля упрощённой панели"));
 _hist=btn(self,@"",self,@selector(togglePlot:));symbol(_hist,@"chart.bar.xaxis",RGText(@"Гистограмма превью"));
 _closeButton=btn(self,@"",nil,NULL);symbol(_closeButton,@"xmark",RGText(@"Закрыть информацию"));
 _autoCompact=btn(self,@"",self,@selector(toggleCompact:));
 symbol(_autoCompact,@"rectangle.compress.vertical",RGText(@"Упрощать при уходе курсора"));
 _autoCompact.state=![prefs boolForKey:@"KeepExifExpanded"];
 _autoCompact.contentTintColor=_autoCompact.state?NSColor.controlAccentColor:nil;
 _scroll=[NSScrollView new];_scroll.drawsBackground=NO;_scroll.hasVerticalScroller=YES;_scroll.autohidesScrollers=YES;
 _scroll.automaticallyAdjustsContentInsets=NO;_body=[Board new];_scroll.documentView=_body;[self addSubview:_scroll];
 return self;
}
-(void)positionPanel{
 NSRect target=_expandedFrame;
 if(_compact){
  target.origin.x=NSMaxX(target)-NSWidth(_summary.frame);
  target.size=_summary.frame.size;
 }
 if(!NSEqualRects(self.frame,target))self.frame=target;
 _backdrop.frame=self.bounds;
}
-(void)toggleCompact:(NSButton*)sender{
 sender.state=[prefs boolForKey:@"KeepExifExpanded"];
 sender.contentTintColor=sender.state?NSColor.controlAccentColor:nil;
 sender.needsDisplay=YES;
 [prefs setBool:!sender.state forKey:@"KeepExifExpanded"];
 [_collapseTimer invalidate];_collapseTimer=nil;
 if(sender.state)[self collapseAfter:.28];else [self showCompact:NO];
}
-(void)collapseAfter:(NSTimeInterval)delay{
 if([prefs boolForKey:@"KeepExifExpanded"]||_choosingFields)return;
 [_collapseTimer invalidate];
 __weak RGInspector *weak=self;
 _collapseTimer=[NSTimer scheduledTimerWithTimeInterval:delay repeats:NO block:^(NSTimer *timer){
  RGInspector *panel=weak;
  if(!panel||panel.hidden||!panel.window)return;
  NSPoint point=[panel convertPoint:panel.window.mouseLocationOutsideOfEventStream fromView:nil];
  if(!NSPointInRect(point,panel.bounds))[panel showCompact:YES];
 }];
}
-(void)place:(NSRect)frame visible:(BOOL)visible{
 BOOL opening=self.hidden&&visible;
 _expandedFrame=frame;self.hidden=!visible;
 if(!visible&&_choosingFields)[self chooseFields:_fieldsButton];
 if(!visible){[_collapseTimer invalidate];_collapseTimer=nil;}
 if(opening){[self showCompact:NO];[self collapseAfter:1.35];}
 [self positionPanel];
}
-(void)mouseEntered:(NSEvent*)event{
 [_collapseTimer invalidate];_collapseTimer=nil;
 if(!self.hidden)[self showCompact:NO];
}
-(void)mouseExited:(NSEvent*)event{
 if(!self.hidden&&!_compact)[self collapseAfter:.28];
}
-(void)showCompact:(BOOL)value{
 if(_compact==value)return;
 _compact=value;
 _autoCompact.hidden=_fieldsButton.hidden=_hist.hidden=_closeButton.hidden=_scroll.hidden=value;
 _summary.hidden=!value||!_rows.count;_backdrop.hidden=value&&!_rows.count;
 _backdrop.layer.cornerRadius=value?15:24;
 _backdrop.layer.borderWidth=value?.5:1;
 _backdrop.alphaValue=value&&!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency?.55:1;
 [self positionPanel];
 if(!value)[self render];
 self.needsLayout=YES;
 if(!NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
  CATransition *fade=[CATransition animation];fade.duration=.16;fade.type=kCATransitionFade;
  [self.layer addAnimation:fade forKey:kCATransition];
 }
}
-(void)renderSummary{
 if(!_rows.count)return;
 NSFont *font=[NSFont systemFontOfSize:11 weight:NSFontWeightRegular];
 NSFont *heading=[NSFont systemFontOfSize:10 weight:NSFontWeightRegular];
 NSMutableArray<NSString*> *lines=[NSMutableArray array];
 NSMutableIndexSet *titles=[NSMutableIndexSet indexSet];
 NSString *group=nil;
 // Use the same ordering as the field picker, independent of selection order.
 for(NSArray *row in selectedExifRows(_rows,compactFields())){
  if(![row[0] isEqual:group]){
   group=row[0];
   [titles addIndex:lines.count];
   [lines addObject:group];
  }
  NSString *value=compactValue(row);
  if(![titles containsIndex:lines.count-1]){
   NSString *joined=[NSString stringWithFormat:@"%@  ·  %@",lines.lastObject,value];
   if([joined sizeWithAttributes:@{NSFontAttributeName:font}].width<=254){
    lines[lines.count-1]=joined;continue;
   }
  }
  [lines addObject:value];
 }
 if(!lines.count)[lines addObject:@"EXIF —"];
 CGFloat gaps=MAX(0,(NSInteger)titles.count-1)*6;
 NSUInteger limit=MAX(1,(NSInteger)((NSHeight(_expandedFrame)-18-gaps)/16));
 if(lines.count>limit){
  if(limit>1&&[titles containsIndex:limit-2])limit--;
  [lines removeObjectsInRange:NSMakeRange(limit,lines.count-limit)];
  [titles removeIndexesInRange:NSMakeRange(limit-1,_rows.count*2+1)];lines[limit-1]=@"…";
 }
 for(NSView *child in _summary.subviews.copy)[child removeFromSuperview];
 CGFloat height=18+lines.count*16+MAX(0,(NSInteger)titles.count-1)*6,width=146,spacing=0;
 for(NSUInteger i=0;i<lines.count;i++){
  BOOL title=[titles containsIndex:i];
  CGFloat length=[lines[i] sizeWithAttributes:@{NSFontAttributeName:title?heading:font}].width;
  width=MAX(width,MIN(282,ceil(length)+(title?56:28)));
 }
 _summary.frame=R(0,0,width,height);
 for(NSUInteger i=0;i<lines.count;i++){
  BOOL title=[titles containsIndex:i];
  if(title&&i)spacing+=6;
  CGFloat y=height-25-i*16-spacing;
  NSTextField *label=text(_summary,lines[i],11);
  label.font=title?heading:font;
  label.alignment=title?NSTextAlignmentLeft:NSTextAlignmentRight;
  label.textColor=title?NSColor.controlAccentColor:NSColor.whiteColor;
  label.alphaValue=title?.52:.60;
  label.frame=R(12,y,width-24,15);
  NSShadow *shadow=[NSShadow new];shadow.shadowColor=[NSColor colorWithWhite:0 alpha:.7];
  shadow.shadowBlurRadius=2;shadow.shadowOffset=NSMakeSize(0,-1);label.shadow=shadow;
  if(title){
   CGFloat x=MIN(width-28,ceil(label.intrinsicContentSize.width)+19);
   NSView *rule=[[NSView alloc]initWithFrame:R(x,y+8,width-12-x,1)];
   rule.wantsLayer=YES;rule.layer.backgroundColor=[NSColor colorWithWhite:1 alpha:.19].CGColor;
   [_summary addSubview:rule];
  }
 }
 if(_compact)[self positionPanel];
}
-(void)layout{
 [super layout];if(_compact)return;CGFloat h=NSHeight(self.bounds),w=NSWidth(self.bounds);
 _hist.frame=R(14,h-48,35,35);
 _autoCompact.frame=R(56,h-48,35,35);
 _fieldsButton.frame=R(98,h-48,35,35);
 _closeButton.frame=R(w-49,h-48,35,35);
 _scroll.frame=R(0,12,w,MAX(0,h-70));
}
-(void)toggleField:(NSButton*)item{
 NSMutableArray *selected=compactFields().mutableCopy;
 NSString *key=item.identifier;
 if([selected containsObject:key]){
  if(selected.count==1){item.state=YES;return;}
  [selected removeObject:key];
 }else [selected addObject:key];
 [prefs setObject:selected forKey:@"CompactExifFields"];
 [self renderSummary];
}
-(void)renderFields{
 CGFloat y=0;
 NSString *previous=nil;
 NSArray *selected=compactFields();
 for(NSArray *field in exifFields()){
  if(![previous isEqual:field[1]]){
   previous=field[1];
   NSTextField *heading=text(_body,RGText(previous),14);
   heading.textColor=NSColor.controlAccentColor;heading.frame=R(18,y+6,284,20);y+=30;
  }
  NSButton *item=[NSButton checkboxWithTitle:RGText(field[2]) target:self action:@selector(toggleField:)];
  item.identifier=field[0];item.state=[selected containsObject:field[0]];
  item.frame=R(18,y,288,26);[_body addSubview:item];y+=26;
 }
 _body.frame=R(0,0,320,y+8);
}
-(void)chooseFields:(NSButton*)sender{
 _choosingFields=!_choosingFields;[_collapseTimer invalidate];
 sender.contentTintColor=_choosingFields?NSColor.controlAccentColor:nil;sender.needsDisplay=YES;
 [self render];[_body scrollPoint:NSZeroPoint];
 if(!_choosingFields)[self collapseAfter:.28];
}
-(void)togglePlot:(id)sender{if(_choosingFields)[self chooseFields:_fieldsButton];[prefs setBool:![prefs boolForKey:@"Plot"] forKey:@"Plot"];[self render];[_body scrollPoint:NSZeroPoint];}
-(void)collapse:(NSButton*)b{
 NSString *key=b.accessibilityLabel;
 if([_collapsed containsObject:key])[_collapsed removeObject:key];else [_collapsed addObject:key];
 [self render];
}
-(void)render{
 _summary.hidden=!_compact||!_rows.count;_backdrop.hidden=_compact&&!_rows.count;
 [self renderSummary];
 if(_compact&&_rows.count)return;
 for(NSView *v in _body.subviews.copy)[v removeFromSuperview];
 CGFloat width=NSWidth(self.bounds)-36,y=0;
 BOOL plot=[prefs boolForKey:@"Plot"];_hist.contentTintColor=plot?NSColor.controlAccentColor:nil;
 if(_choosingFields){[self renderFields];return;}
 if(plot&&_image){
  RGPlot *chart=[[RGPlot alloc]initWithFrame:R(18,4,width,78)];chart.source=_image;chart.toolTip=RGText(@"RGB · По изображению превью");[_body addSubview:chart];y=90;
 }
 NSString *previous=nil;
 for(NSArray *r in _rows){

  BOOL closed=[_collapsed containsObject:r[0]];
  if(![previous isEqual:r[0]]){
   previous=r[0];
   NSButton *head=btn(_body,[NSString stringWithFormat:@"%@   %@",closed?@"›":@"⌄",previous],self,@selector(collapse:));
   head.accessibilityLabel=previous;head.frame=R(6,y,width+24,32);head.contentTintColor=NSColor.controlAccentColor;
   ((RGPill*)head).row=YES;head.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];y+=34;
  }
  if(closed)continue;
  NSTextField *name=text(_body,r[1],12);name.frame=R(18,y+2,106,19);name.textColor=[NSColor colorWithWhite:1 alpha:.7];
  NSTextField *value=[NSTextField wrappingLabelWithString:r[2]];value.font=[NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
  value.textColor=NSColor.whiteColor;value.selectable=YES;value.alignment=NSTextAlignmentRight;value.toolTip=r[2];
  value.lineBreakMode=NSLineBreakByCharWrapping;value.preferredMaxLayoutWidth=width-110;
  CGFloat height=MAX(19,ceil(value.intrinsicContentSize.height));
  value.frame=R(128,y+1,width-110,height);[_body addSubview:value];y+=height+7;
 }
 _body.frame=R(0,0,width+20,y+4);
}
@end
