#pragma once
#import <AppKit/AppKit.h>

@interface ShotPreview : NSObject
- (void)showImage:(CGImageRef)image onScreen:(NSScreen *)screen;
- (void)dismiss;
@end
