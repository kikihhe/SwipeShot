#import "ShotPreview.h"
#import <QuartzCore/QuartzCore.h>

static const NSTimeInterval holdTime = 3.0;
static const NSTimeInterval shrinkTime = 0.40;

// The final frames live on the model layers. Animate only the presentation
// so the thumbnail stays sharp and no window needs resizing mid-flight.
static void animateFrom(CALayer *layer, NSString *key, id from, CFTimeInterval start, double duration) {
    CABasicAnimation *animation = [CABasicAnimation animationWithKeyPath:key];
    animation.fromValue = from;
    animation.toValue = [layer valueForKeyPath:key];
    animation.beginTime = start;
    animation.duration = duration;
    animation.timingFunction = [CAMediaTimingFunction functionWithControlPoints:0.22 :0.74 :0.24 :1];
    animation.fillMode = kCAFillModeBackwards;
    [layer addAnimation:animation forKey:key];
}

@interface ShotPreview ()
@property(nonatomic, strong) NSPanel *panel;
@end

@implementation ShotPreview

- (void)showImage:(CGImageRef)image onScreen:(NSScreen *)screen {
    [self dismiss];
    if (!image || !screen) return;
    NSRect frame = screen.frame;
    NSRect visible = NSOffsetRect(screen.visibleFrame, -frame.origin.x, -frame.origin.y);
    CGFloat ratio = (CGFloat)CGImageGetWidth(image) / CGImageGetHeight(image);
    CGFloat width = floor(MIN(256, MIN(visible.size.width * 0.22, visible.size.height * 0.24 * ratio)));
    CGFloat height = round(width / ratio);
    NSRect thumb = NSMakeRect(NSMaxX(visible) - width - 20, NSMaxY(visible) - height - 20, width, height);

    NSPanel *panel = [[NSPanel alloc] initWithContentRect:frame
        styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO screen:screen];
    panel.backgroundColor = NSColor.clearColor;
    panel.opaque = NO;
    panel.hasShadow = NO;
    panel.ignoresMouseEvents = YES;
    panel.hidesOnDeactivate = NO;
    panel.animationBehavior = NSWindowAnimationBehaviorNone;
    panel.level = NSStatusWindowLevel;
    panel.collectionBehavior = NSWindowCollectionBehaviorMoveToActiveSpace |
        NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorTransient |
        NSWindowCollectionBehaviorIgnoresCycle;
    panel.contentView.wantsLayer = YES;
    self.panel = panel;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CALayer *root = panel.contentView.layer;
    CALayer *shadow = [CALayer layer];
    shadow.frame = thumb;
    shadow.backgroundColor = NSColor.whiteColor.CGColor;
    shadow.cornerRadius = 12;
    shadow.shadowColor = NSColor.blackColor.CGColor;
    shadow.shadowOpacity = 0.36;
    shadow.shadowRadius = 12;
    shadow.shadowOffset = CGSizeMake(0, -4);
    [root addSublayer:shadow];

    CALayer *photo = [CALayer layer];
    photo.frame = thumb;
    photo.contents = (__bridge id)image;
    photo.contentsGravity = kCAGravityResizeAspectFill;
    photo.minificationFilter = kCAFilterTrilinear;
    photo.cornerRadius = shadow.cornerRadius;
    photo.masksToBounds = YES;
    photo.borderWidth = 2;
    photo.borderColor = NSColor.whiteColor.CGColor;
    [root addSublayer:photo];

    BOOL reduce = NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    if (!reduce) {
        CALayer *flash = [CALayer layer];
        flash.frame = root.bounds;
        flash.backgroundColor = NSColor.whiteColor.CGColor;
        flash.opacity = 0;
        [root addSublayer:flash];
        CAKeyframeAnimation *pulse = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
        pulse.values = @[@0, @0.30, @0];
        pulse.keyTimes = @[@0, @0.24, @1];
        pulse.duration = 0.18;
        [flash addAnimation:pulse forKey:@"flash"];

        CFTimeInterval start = CACurrentMediaTime() + 0.05;
        NSPoint center = NSMakePoint(NSMidX(root.bounds), NSMidY(root.bounds));
        animateFrom(photo, @"position", [NSValue valueWithPoint:center], start, shrinkTime);
        animateFrom(photo, @"bounds", [NSValue valueWithRect:root.bounds], start, shrinkTime);
        animateFrom(photo, @"cornerRadius", @0, start, shrinkTime);
        animateFrom(photo, @"borderWidth", @0, start, shrinkTime);
        animateFrom(shadow, @"opacity", @0, start + shrinkTime * 0.72, 0.14);
    }
    [panel orderFrontRegardless];
    [CATransaction commit];
    [self performSelector:@selector(fadeOut) withObject:nil
               afterDelay:holdTime + (reduce ? 0 : shrinkTime + 0.05)
                  inModes:@[NSRunLoopCommonModes]];
}

- (void)fadeOut {
    NSPanel *panel = self.panel;
    [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
        context.duration = 0.22;
        [[panel animator] setAlphaValue:0];
    } completionHandler:^{
        if (self.panel == panel) [self dismiss];
    }];
}

- (void)dismiss {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(fadeOut) object:nil];
    [self.panel orderOut:nil];
    self.panel.contentView = nil;
    self.panel = nil;
}

@end
