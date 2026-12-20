#import "../Sources/Capture.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSPasteboard *board = [NSPasteboard pasteboardWithUniqueName];
        [board clearContents];
        [board setString:@"preserve" forType:NSPasteboardTypeString];
        assert(!copyScreenshot(encodeScreenshot(NULL, 2), board));
        assert([[board stringForType:NSPasteboardTypeString] isEqualToString:@"preserve"]);
        CGColorSpaceRef color = CGColorSpaceCreateDeviceRGB();
        CGContextRef ctx = CGBitmapContextCreate(NULL, 96, 64, 8, 0, color, kCGImageAlphaPremultipliedLast);
        CGContextSetRGBFillColor(ctx, 0.7, 0.5, 0.1, 1);
        CGContextFillRect(ctx, CGRectMake(0, 0, 96, 64));
        CGImageRef image = CGBitmapContextCreateImage(ctx);
        assert(copyScreenshot(encodeScreenshot(image, 1), board));
        NSImage *normal = [[NSImage alloc] initWithPasteboard:board];
        assert(normal.isValid && normal.size.width == 96 && normal.size.height == 64);
        assert(copyScreenshot(encodeScreenshot(image, 2), board));
        CGImageRelease(image);
        CGContextRelease(ctx);
        CGColorSpaceRelease(color);
        NSData *png = [board dataForType:NSPasteboardTypePNG];
        NSBitmapImageRep *read = [NSBitmapImageRep imageRepWithData:png];
        assert(read.pixelsWide == 96 && read.pixelsHigh == 64);
        assert(fabs(read.size.width - 48) < 0.1 && fabs(read.size.height - 32) < 0.1);
        [board releaseGlobally];
        puts("Passed 1x and 2x lossless PNG round-trip and empty capture on isolated pasteboard");
    }
    return 0;
}
