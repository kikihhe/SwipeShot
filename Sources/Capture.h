#pragma once
#import <AppKit/AppKit.h>

NSData *encodeScreenshot(CGImageRef image, CGFloat scale);
BOOL copyScreenshot(NSData *png, NSPasteboard *board);
// The image is valid during completion on the main thread. NULL means capture or copy failed.
void captureMainDisplay(void (^completion)(CGImageRef image));
