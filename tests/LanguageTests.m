#define main galleryTestsMain
#import "GalleryTests.m"
#undef main
static NSControl *appearanceField(NSPanel *panel,NSString *name){
 for(NSControl *field in panel.contentView.subviews)if([field.identifier isEqual:name])return field;
 abort();
}
int main(){@autoreleasepool{
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
 prefs=[[NSUserDefaults alloc]initWithSuiteName:@"local.rawgo.LanguageTests"];
 [prefs removePersistentDomainForName:@"local.rawgo.LanguageTests"];
 assert([resolveLanguage(nil,(@[@"pt-BR",@"de-AT"])) isEqual:@"de"]);
 assert([resolveLanguage(nil,@[@"zh-CN"]) isEqual:@"zh-Hans"]);
 assert([resolveLanguage(nil,@[@"sr-Cyrl-RS"]) isEqual:@"sr"]);
 [prefs setObject:@"en" forKey:@"RawGoLanguage"];
 Gallery *g=[Gallery new];[g start];spin(.1);
 NSArray *names=@[@"",@"Папки",@"Folders",@"Ordner",@"Dossiers",@"Carpetas",@"Cartelle",@"Фасцикле",@"文件夹"];
 NSDictionary *reference=translations;
 NSRegularExpression *tokens=[NSRegularExpression regularExpressionWithPattern:@"%[.0-9]*l?[dfu@gs]" options:0 error:nil];
 for(int i=1;i<=9;i++){
  int index=i==9?1:i;
  [prefs setInteger:i%3 forKey:@"Theme"];[g theme];[g arrange];
  [g settings:nil];spin(.1);NSPanel *panel=[g valueForKey:@"settingsPanel"];
   NSView *view=panel.contentView;
   assert(dark(view)==dark(g.window.contentView));
   assert(CGColorEqualToColor(view.subviews[1].layer.backgroundColor,[(NSView*)[g valueForKey:@"tint"] layer].backgroundColor));
   snap(view,[currentLanguage stringByAppendingString:@".png"]);
   BOOL found=NO;int switches=0;
   for(NSView *field in view.subviews){
    if([field isKindOfClass:RGSettingsSwitch.class]){
     switches++;
     NSButton *button=(NSButton*)field;
     if([button.identifier isEqual:@"Separate"]){
      NSInteger original=button.state;
      [button performClick:nil];assert(button.state!=original);assert([prefs boolForKey:@"Separate"]==original);
      [button performClick:nil];assert(button.state==original);
     }
    }
    if([field.identifier isEqual:@"RawGoLanguage"]){found=YES;}
    if([field isKindOfClass:NSTextField.class]&&NSHeight(field.frame)<40){NSTextField *label=(id)field;assert(label.intrinsicContentSize.width<=NSWidth(label.frame)+1);}
   }
   for(NSView *field in view.subviews)if([field.identifier isEqual:@"RawGoLanguage"]){NSPopUpButton *pop=(id)field;
     [pop selectItemAtIndex:index];[pop sendAction:pop.action to:pop.target];
     assert([currentLanguage isEqual:languageCodes()[index]]);found=YES;}
   assert(found&&switches==4);
   for(NSControl *control in panel.contentView.subviews){
    if([control.identifier isEqual:@"ExifFilterScope"]){
     [(NSPopUpButton*)control selectItemAtIndex:i%3];[control sendAction:control.action to:control.target];
     assert([prefs integerForKey:@"ExifFilterScope"]==i%3);
    }
   }
   for(NSControl *control in panel.contentView.subviews){
    if([control.identifier isEqual:@"Theme"]){
     [(NSPopUpButton*)control selectItemAtIndex:(i+1)%3];[control sendAction:control.action to:control.target];
     assert([prefs integerForKey:@"Theme"]==(i+1)%3);
     assert(dark(panel.contentView)==dark(g.window.contentView));
    }
   }
   NSRect initial=panel.frame;
   [(NSButton*)appearanceField(panel,@"Appearance") performClick:nil];spin(.08);
   assert(NSMaxY(panel.frame)==NSMaxY(initial));
   snap(panel.contentView,[currentLanguage stringByAppendingString:@"-glass.png"]);
   RGGlassPanel *toolbar=[g valueForKey:@"top"];
   NSVisualEffectView *material=[g valueForKey:@"material"];
   NSView *tint=[g valueForKey:@"tint"];
   NSButton *blur=(NSButton*)appearanceField(panel,@"DisableGlassBlur");
   if(!reduceGlass()){
    assert(!material.hidden&&!toolbar.blur.hidden&&blur.state);
    [blur performClick:nil];assert(material.hidden&&toolbar.blur.hidden);
    [blur performClick:nil];assert(!material.hidden&&!toolbar.blur.hidden);
    for(NSString *key in @[@"GlassBackground",@"GlassPanel",@"GlassShade"]){
     NSControl *control=appearanceField(panel,key);
     control.integerValue=47;[control sendAction:control.action to:control.target];
     assert([prefs integerForKey:key]==47&&glassValue(key)==47);
    }
    assert(fabs(CGColorGetAlpha(tint.layer.backgroundColor)-.53)<.001);
    assert(fabs(CGColorGetAlpha(toolbar.wash.layer.backgroundColor)-.53)<.001);
    assert(CGColorEqualToColor(panel.contentView.subviews[1].layer.backgroundColor,tint.layer.backgroundColor));
   }else assert(!blur.enabled&&material.hidden&&toolbar.blur.hidden);
   [(NSButton*)appearanceField(panel,@"GlassReset") performClick:nil];
   assert(glassValue(@"GlassBackground")==35&&glassValue(@"GlassShade")==65&&glassValue(@"GlassPanel")==25);
   [(NSButton*)appearanceField(panel,@"AppearanceBack") performClick:nil];spin(.05);
   assert(NSEqualRects(panel.frame,initial));
   assert(panel.visible);[panel cancelOperation:nil];spin(.06);assert(!panel.visible);
  NSLog(@"%@ %@ %@ %lu",currentLanguage,RGText(@"Папки"),photoCount(21),translations.count);
  assert([currentLanguage isEqual:languageCodes()[index]]);
  assert([[[g valueForKey:@"folderHeading"] stringValue] isEqual:names[index]]);
  assert(translations.count==reference.count&&reference.count>190);
  for(NSString *key in reference){
   NSString *value=translations[key];assert(value.length);
   NSMutableArray *a=[NSMutableArray array],*b=[NSMutableArray array];
   for(NSTextCheckingResult *m in [tokens matchesInString:key options:0 range:NSMakeRange(0,key.length)])[a addObject:[key substringWithRange:m.range]];
   for(NSTextCheckingResult *m in [tokens matchesInString:value options:0 range:NSMakeRange(0,value.length)])[b addObject:[value substringWithRange:m.range]];
   assert([a isEqual:b]);
  }
  if(index==1)assert([photoCount(21) isEqual:@"21 кадр"]);
  if(index==2)assert([photoCount(21) isEqual:@"21 photos"]);
 }
 NSLog(@"Languages OK");
}}
