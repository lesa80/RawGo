// Fast path for TIFF-based RAWs with a self-contained JPEG in IFD0.
// Read bounded ranges only. Defer other containers, rotations, multi-strip
// images, and non-JPEG data to ImageIO's normal RAW handler.
#include <fcntl.h>
#include <unistd.h>
static NSData *embeddedJPEG(int fd){
 uint8_t header[8];
 if(pread(fd,header,8,0)!=8)return nil;
 BOOL le=header[0]=='I';
 if((!le&&header[0]!='M')||header[0]!=header[1])return nil;
 uint16_t (^word)(const uint8_t*)=^uint16_t(const uint8_t *p){
  return le?p[0]|p[1]<<8:p[1]|p[0]<<8;
 };
 uint32_t (^number)(const uint8_t*)=^uint32_t(const uint8_t *p){
  return le?word(p)|((uint32_t)word(p+2)<<16):word(p+2)|((uint32_t)word(p)<<16);
 };
 if(word(header+2)!=42)return nil;
 off_t offset=number(header+4);
 if(offset<8||offset>16*1024*1024||pread(fd,header,2,offset)!=2)return nil;
 int count=word(header);
 uint8_t entries[512*12];
 if(count<1||count>512||pread(fd,entries,count*12,offset+2)!=count*12)return nil;
 uint32_t compression=0,strip=0,bytes=0,jpeg=0,length=0;
 for(int i=0;i<count;i++){
  const uint8_t *entry=entries+12*i;
  int type=word(entry+2);
  if(number(entry+4)!=1||(type!=3&&type!=4))continue;
  uint32_t value=type==3?word(entry+8):number(entry+8);
  switch(word(entry)){
   case 259:compression=value;break;
   case 273:strip=value;break;
   case 274:if(value!=1)return nil;break;
   case 279:bytes=value;break;
   case 513:jpeg=value;break;
   case 514:length=value;break;
  }
 }
 if(!jpeg&&compression==7){jpeg=strip;length=bytes;}
 if(!jpeg||length<128||length>8*1024*1024)return nil;
 if(pread(fd,header,3,jpeg)!=3||header[0]!=255||header[1]!=216||header[2]!=255)return nil;
 NSMutableData *data=[NSMutableData dataWithLength:length];
 return pread(fd,data.mutableBytes,length,jpeg)==length?data:nil;
}
static NSImage *quickPreview(NSURL *url,int limit){
 int fd=open(url.fileSystemRepresentation,O_RDONLY|O_CLOEXEC);
 if(fd<0)return nil;
 NSData *data=embeddedJPEG(fd);close(fd);
 if(!data)return nil;
 CGImageSourceRef source=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);
 if(!source)return nil;
 NSDictionary *opts=@{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
  (id)kCGImageSourceThumbnailMaxPixelSize:@(limit),(id)kCGImageSourceCreateThumbnailWithTransform:@YES,
  (id)kCGImageSourceShouldCacheImmediately:@YES};
 CGImageRef cg=CGImageSourceCreateThumbnailAtIndex(source,0,(__bridge CFDictionaryRef)opts);
 CFRelease(source);
 if(!cg)return nil;
 NSSize size=NSMakeSize(CGImageGetWidth(cg),CGImageGetHeight(cg));
 NSImage *image=MAX(size.width,size.height)>=240?[[NSImage alloc]initWithCGImage:cg size:size]:nil;
 CGImageRelease(cg);return image;
}
