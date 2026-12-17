#pragma once
#import <Foundation/Foundation.h>
// A prior installation may rely on the old implicit zero values.
static void rgInitialSettings(NSUserDefaults *defaults,NSString *domain){
 if(!domain.length||[defaults boolForKey:@"RawGoSettingsInitialized"])return;
 NSDictionary *stored=[defaults persistentDomainForName:domain];
 BOOL existing=NO;
 for(NSString *key in stored){
  if([key hasPrefix:@"NSWindow Frame RawGo"]||(![key hasPrefix:@"NS"]&&![key hasPrefix:@"Apple"])){
   existing=YES;break;
  }
 }
 if(!existing){
  [defaults setBool:YES forKey:@"GalleryBarPinned"];
  [defaults setInteger:1 forKey:@"ExifFilterScope"];
  [defaults setBool:YES forKey:@"ShowExif"];
  [defaults setBool:YES forKey:@"Plot"];
  [defaults setBool:YES forKey:@"SendRaw"];
 }
 [defaults setBool:YES forKey:@"RawGoSettingsInitialized"];
}
