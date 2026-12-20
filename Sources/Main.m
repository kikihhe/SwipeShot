#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <ServiceManagement/ServiceManagement.h>
#import "Capture.h"
#import "ShotPreview.h"
#import "Trackpad.h"

static NSString *const soundKey = @"ShutterSoundEnabled";
static NSString *const pasteKey = @"DoubleTapPasteEnabled";

@interface SwipeShot : NSObject <NSApplicationDelegate, NSMenuDelegate>
@property(nonatomic, strong) NSStatusItem *item;
@property(nonatomic, strong) NSSound *shutter;
@property(nonatomic, strong) ShotPreview *preview;
@property(nonatomic) NSInteger connected;
@property(nonatomic) BOOL paused, capturing;
@property(nonatomic, copy) NSString *feedback;
- (void)takeShot;
- (void)paste;
@end

static void didGesture(Gesture gesture) {
    SwipeShot *app = (SwipeShot *)NSApp.delegate;
    if (app.paused || app.connected <= 0) return;
    if (gesture == GestureScreenshot) [app takeShot];
    if (gesture == GesturePaste) [app paste];
}

@implementation SwipeShot

- (void)refreshIcon {
    NSString *symbol = @"camera.viewfinder";
    NSString *hint = @"三指下滑，截取主屏并复制";
    if (self.paused) {
        symbol = @"pause.circle";
        hint = @"手势已暂停";
    } else if (self.connected <= 0) {
        symbol = @"exclamationmark.triangle";
        hint = self.connected < 0 ? @"触控板接口不可用" : @"未连接触控板";
    }
    if (self.feedback) {
        symbol = [self.feedback isEqualToString:@"已复制"] ? @"checkmark.circle.fill" : @"exclamationmark.circle";
        hint = self.feedback;
    }
    NSStatusBarButton *button = self.item.button;
    button.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:@"SwipeShot"];
    button.toolTip = [@"SwipeShot · " stringByAppendingString:hint];
}

- (void)clearFeedback {
    self.feedback = nil;
    [self refreshIcon];
}

- (void)showFeedback:(NSString *)message {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(clearFeedback) object:nil];
    self.feedback = message;
    [self refreshIcon];
    [self performSelector:@selector(clearFeedback) withObject:nil afterDelay:1.6];
}

- (void)connect {
    if (!self.paused) self.connected = startTrackpads(didGesture);
    [self refreshIcon];
}

- (void)wokeUp:(NSNotification *)note {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(connect) object:nil];
    [self performSelector:@selector(connect) withObject:nil afterDelay:0.8];
}

- (void)togglePause:(id)sender {
    self.paused = !self.paused;
    if (self.paused) {
        self.connected = 0;
        stopTrackpads();
    } else {
        [self connect];
    }
    [self clearFeedback];
}

- (void)changeLogin:(id)sender {
    SMAppService *service = SMAppService.mainAppService;
    if (service.status == SMAppServiceStatusRequiresApproval) {
        [SMAppService openSystemSettingsLoginItems];
        return;
    }
    NSError *error = nil;
    BOOL ok = service.status == SMAppServiceStatusEnabled
        ? [service unregisterAndReturnError:&error] : [service registerAndReturnError:&error];
    if (!ok) {
        NSLog(@"Login item: %@", error.localizedDescription);
        [self showFeedback:@"无法更改登录项"];
        if (sender) [SMAppService openSystemSettingsLoginItems];
    }
}

- (void)openPermission:(id)sender {
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"];
    [NSWorkspace.sharedWorkspace openURL:url];
}

- (void)openPastePermission:(id)sender {
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"];
    [NSWorkspace.sharedWorkspace openURL:url];
}

- (BOOL)checkPasteAccess {
    if (CGPreflightPostEventAccess()) return YES;
    NSUserDefaults *settings = NSUserDefaults.standardUserDefaults;
    if (![settings boolForKey:@"DidAskForPasteAccess"]) {
        [settings setBool:YES forKey:@"DidAskForPasteAccess"];
        CGRequestPostEventAccess();
    }
    return NO;
}

- (void)togglePaste:(NSMenuItem *)sender {
    NSUserDefaults *settings = NSUserDefaults.standardUserDefaults;
    BOOL enabled = ![settings boolForKey:pasteKey];
    [settings setBool:enabled forKey:pasteKey];
    sender.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
    if (enabled && ![self checkPasteAccess]) [self openPastePermission:sender];
}

- (void)paste {
    if (![NSUserDefaults.standardUserDefaults boolForKey:pasteKey] || self.capturing) return;
    if (![self checkPasteAccess]) {
        [self showFeedback:@"请在菜单中开启辅助功能权限"];
        return;
    }
    // Let the focused application handle paste. Never read the pasteboard here.
    CGEventRef down = CGEventCreateKeyboardEvent(NULL, kVK_ANSI_V, true);
    CGEventRef up = CGEventCreateKeyboardEvent(NULL, kVK_ANSI_V, false);
    if (down && up) {
        CGEventSetFlags(down, kCGEventFlagMaskCommand);
        CGEventSetFlags(up, kCGEventFlagMaskCommand);
        CGEventPost(kCGHIDEventTap, down);
        CGEventPost(kCGHIDEventTap, up);
    }
    if (down) CFRelease(down);
    if (up) CFRelease(up);
}

- (void)toggleSound:(NSMenuItem *)sender {
    NSUserDefaults *settings = NSUserDefaults.standardUserDefaults;
    BOOL enabled = ![settings boolForKey:soundKey];
    [settings setBool:enabled forKey:soundKey];
    sender.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)playShutter {
    if (![NSUserDefaults.standardUserDefaults boolForKey:soundKey]) return;
    if (!self.shutter) {
        NSString *dir = @"/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system";
        for (NSString *file in @[@"Shutter.aif", @"Screen Capture.aif"]) {
            self.shutter = [[NSSound alloc] initWithContentsOfFile:[dir stringByAppendingPathComponent:file]
                                                      byReference:YES];
            if (self.shutter) break;
        }
    }
    if (self.shutter.isPlaying) [self.shutter stop];
    if (![self.shutter play]) NSBeep();
}

- (void)takeShot {
    if (self.capturing) return;
    if (!CGPreflightScreenCaptureAccess()) {
        [self showFeedback:@"请在菜单中开启屏幕录制权限"];
        return;
    }
    self.capturing = YES;
    [self.preview dismiss];
    captureMainDisplay(^(CGImageRef image) {
        self.capturing = NO;
        [self showFeedback:image ? @"已复制" : @"截屏失败，请检查屏幕录制权限"];
        if (image) {
            [self playShutter];
            [self.preview showImage:image onScreen:NSScreen.screens.firstObject];
            [NSHapticFeedbackManager.defaultPerformer performFeedbackPattern:NSHapticFeedbackPatternAlignment
                                                           performanceTime:NSHapticFeedbackPerformanceTimeNow];
        }
    });
}

- (void)captureFromMenu:(id)sender {
    // Let the menu finish closing before requesting the frame.
    [self performSelector:@selector(takeShot) withObject:nil afterDelay:0.25];
}

- (NSMenuItem *)add:(NSString *)title action:(SEL)action {
    NSMenuItem *entry = [self.item.menu addItemWithTitle:title action:action keyEquivalent:@""];
    entry.target = self;
    entry.enabled = action != NULL;
    return entry;
}

- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];
    [self add:@"SwipeShot" action:NULL];
    if (!CGPreflightScreenCaptureAccess()) {
        [self add:@"开启屏幕录制权限…" action:@selector(openPermission:)];
    } else {
        [self add:@"截取主屏并复制" action:@selector(captureFromMenu:)];
    }
    [menu addItem:NSMenuItem.separatorItem];
    if (!self.paused && self.connected <= 0) {
        [self add:self.connected < 0 ? @"触控板接口不可用" : @"重新连接触控板"
           action:self.connected < 0 ? NULL : @selector(reconnect:)];
    }
    [self add:self.paused ? @"恢复触控板手势" : @"暂停触控板手势" action:@selector(togglePause:)];
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItem:[NSMenuItem sectionHeaderWithTitle:@"设置"]];
    BOOL pasteEnabled = [NSUserDefaults.standardUserDefaults boolForKey:pasteKey];
    NSMenuItem *paste = [self add:@"三指双击粘贴（⌘V）" action:@selector(togglePaste:)];
    paste.state = pasteEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    if (pasteEnabled && !CGPreflightPostEventAccess()) {
        [self add:@"开启辅助功能权限…" action:@selector(openPastePermission:)];
    }
    NSMenuItem *sound = [self add:@"截图音效" action:@selector(toggleSound:)];
    sound.state = [NSUserDefaults.standardUserDefaults boolForKey:soundKey]
        ? NSControlStateValueOn : NSControlStateValueOff;
    SMAppServiceStatus login = SMAppService.mainAppService.status;
    NSMenuItem *autostart = [self add:login == SMAppServiceStatusRequiresApproval
        ? @"允许登录时打开…" : @"登录时打开" action:@selector(changeLogin:)];
    autostart.state = login == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *quit = [self add:@"退出 SwipeShot" action:@selector(terminate:)];
    quit.target = NSApp;
    quit.keyEquivalent = @"q";
}

- (void)reconnect:(id)sender {
    [self connect];
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    [NSUserDefaults.standardUserDefaults registerDefaults:@{soundKey: @YES, pasteKey: @YES}];
    self.preview = [ShotPreview new];
    self.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"SwipeShot"];
    menu.autoenablesItems = NO;
    menu.delegate = self;
    self.item.menu = menu;
    [self connect];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(wokeUp:)
        name:NSWorkspaceDidWakeNotification object:nil];

    NSUserDefaults *settings = NSUserDefaults.standardUserDefaults;
    BOOL first = ![settings boolForKey:@"DidSetUp"];
    if (first) {
        [settings setBool:YES forKey:@"DidSetUp"];
        SMAppServiceStatus status = SMAppService.mainAppService.status;
        if (status == SMAppServiceStatusNotRegistered || status == SMAppServiceStatusNotFound) {
            [self changeLogin:nil];
        }
    }
    BOOL allowed = CGPreflightScreenCaptureAccess();
    BOOL pasteEnabled = [settings boolForKey:pasteKey];
    NSLog(@"Trackpads=%ld, login=%ld, screenPermission=%d, pasteEnabled=%d, postPermission=%d",
          (long)self.connected, (long)SMAppService.mainAppService.status, allowed,
          pasteEnabled, pasteEnabled && CGPreflightPostEventAccess());
    if (first && !allowed) CGRequestScreenCaptureAccess();
    if (allowed && pasteEnabled) [self checkPasteAccess];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [self.item.button performClick:nil];
    return NO;
}

- (void)applicationWillTerminate:(NSNotification *)note {
    [self.preview dismiss];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    stopTrackpads();
}

@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        __attribute__((objc_precise_lifetime)) SwipeShot *delegate = [SwipeShot new];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
