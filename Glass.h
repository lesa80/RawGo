// Window materials sit behind content. Only the backing layers change opacity.
static NSInteger glassValue(NSString *key){
 NSInteger fallback=[key isEqual:@"GlassBackground"]?35:[key isEqual:@"GlassShade"]?65:25;
 return [prefs objectForKey:key]?MAX(0,MIN([key isEqual:@"GlassShade"]?100:75,[prefs integerForKey:key])):fallback;
}
static BOOL reduceGlass(void){return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency;}
static void applyGlass(NSVisualEffectView *blur,NSView *wash,BOOL panel){
 BOOL solid=reduceGlass();
 CGFloat transparency=solid?0:glassValue(panel?@"GlassPanel":@"GlassBackground")/100.;
 CGFloat shade=glassValue(@"GlassShade")/100.;
 BOOL night=panel||dark(wash);
 NSColor *color=night?[ink(0x363941) blendedColorWithFraction:shade ofColor:ink(0x040507)]:
                      [ink(0xffffff) blendedColorWithFraction:shade ofColor:ink(0xd8dfe7)];
 blur.hidden=!transparency||[prefs boolForKey:@"DisableGlassBlur"];
 wash.layer.backgroundColor=[color colorWithAlphaComponent:1-transparency].CGColor;
}
@interface RGGlassPanel:NSView
@property NSVisualEffectView *blur;
@property NSView *wash;
-(void)refreshMaterial;
@end
@implementation RGGlassPanel
-(instancetype)initWithFrame:(NSRect)frame{
 if(!(self=[super initWithFrame:frame]))return nil;
 self.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
 self.wantsLayer=YES;self.layer.cornerCurve=kCACornerCurveContinuous;
 self.layer.masksToBounds=YES;self.layer.borderWidth=1;
 self.layer.borderColor=[NSColor colorWithWhite:1 alpha:.24].CGColor;
 _blur=[[NSVisualEffectView alloc]initWithFrame:self.bounds];
 _blur.blendingMode=NSVisualEffectBlendingModeWithinWindow;
 _blur.state=NSVisualEffectStateActive;_blur.material=NSVisualEffectMaterialHUDWindow;
 _wash=[[NSView alloc]initWithFrame:self.bounds];_wash.wantsLayer=YES;
 for(NSView *layer in @[_blur,_wash]){
  layer.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
  [self addSubview:layer];
 }
 [self refreshMaterial];return self;
}
-(void)refreshMaterial{applyGlass(_blur,_wash,YES);}
@end
