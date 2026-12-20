#import "Capture.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>

NSData *encodeScreenshot(CGImageRef image, CGFloat scale) {
    if (!image || scale <= 0) return nil;
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithCGImage:image];
    // Record the display density in PNG metadata without resampling the bitmap.
    bitmap.size = NSMakeSize(bitmap.pixelsWide / scale, bitmap.pixelsHigh / scale);
    return [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

BOOL copyScreenshot(NSData *png, NSPasteboard *board) {
    if (!png.length) return NO;
    NSPasteboardItem *item = [NSPasteboardItem new];
    if (![item setData:png forType:NSPasteboardTypePNG]) return NO;
    [board clearContents];
    return [board writeObjects:@[item]];
}

void captureMainDisplay(void (^completion)(CGImageRef)) {
    CGDirectDisplayID mainID = CGMainDisplayID();
    [SCShareableContent getShareableContentExcludingDesktopWindows:NO onScreenWindowsOnly:YES
        completionHandler:^(SCShareableContent *content, NSError *error) {
        SCDisplay *main = nil;
        for (SCDisplay *display in content.displays) {
            if (display.displayID == mainID) {
                main = display;
                break;
            }
        }
        if (error || !main) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(NULL); });
            return;
        }

        // A just-dismissed preview may still be in the window server's last frame.
        NSMutableArray<SCWindow *> *ours = [NSMutableArray array];
        for (SCWindow *window in content.windows) {
            if (window.owningApplication.processID == NSProcessInfo.processInfo.processIdentifier) {
                [ours addObject:window];
            }
        }
        SCContentFilter *filter = [[SCContentFilter alloc] initWithDisplay:main excludingWindows:ours];
        CGFloat scale = filter.pointPixelScale;
        SCStreamConfiguration *config = [SCStreamConfiguration new];
        config.captureResolution = SCCaptureResolutionBest;
        config.width = lround(filter.contentRect.size.width * scale);
        config.height = lround(filter.contentRect.size.height * scale);
        config.showsCursor = NO;
        [SCScreenshotManager captureImageWithFilter:filter configuration:config
            completionHandler:^(CGImageRef image, NSError *captureError) {
            @autoreleasepool {
                NSData *png = captureError ? nil : encodeScreenshot(image, scale);
                CGImageRef preview = png ? CGImageRetain(image) : NULL;
                dispatch_async(dispatch_get_main_queue(), ^{
                    BOOL copied = copyScreenshot(png, NSPasteboard.generalPasteboard);
                    completion(copied ? preview : NULL);
                    if (preview) CGImageRelease(preview);
                });
            }
        }];
    }];
}
