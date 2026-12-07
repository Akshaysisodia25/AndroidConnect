#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <SDL3/SDL.h>

@interface SamsungHoverBar : NSView
@end

@implementation SamsungHoverBar

- (void)mouseDown:(NSEvent *)event {
    [self.window performWindowDragWithEvent:event];
}

- (void)drawRect:(NSRect)dirtyRect {
    [[NSColor clearColor] setFill];
    NSRectFillUsingOperation(dirtyRect, NSCompositingOperationClear);
}

@end

void samsung_install_hover(SDL_Window *window) {
    if (!window) return;

    NSWindow *native = (__bridge NSWindow *)
        SDL_GetPointerProperty(
            SDL_GetWindowProperties(window),
            SDL_PROP_WINDOW_COCOA_WINDOW_POINTER,
            NULL
        );

    if (!native || !native.contentView) return;

    __weak NSWindow *gestureWindow = native;
    SDL_WindowID gestureWindowID = SDL_GetWindowID(window);
    __block BOOL pinchActive = NO;

    __block BOOL scrollActive = NO;
    __block BOOL navigationGesture = NO;
    __block BOOL bottomGesture = NO;
    __block double lastScrollMovement = 0;


    __block float scrollX = 0.5f;
    __block float scrollY = 0.5f;

    void (^sendTouch)(SDL_EventType) =
        ^(SDL_EventType type) {
            SDL_Event e = {0};
            e.type = type;
            e.tfinger.windowID = gestureWindowID;
            e.tfinger.touchID = 9100;
            e.tfinger.fingerID = 9101;
            e.tfinger.x = scrollX;
            e.tfinger.y = scrollY;
            e.tfinger.pressure =
                type == SDL_EVENT_FINGER_UP ? 0.0f : 1.0f;
            SDL_PushEvent(&e);
        };

    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskScrollWheel
        handler:^NSEvent *(NSEvent *event) {

        if (!gestureWindow || event.window != gestureWindow)
            return event;

        if (!event.hasPreciseScrollingDeltas)
            return event;

        if (event.momentumPhase != NSEventPhaseNone)
            return nil;

        if (pinchActive) {
            if (scrollActive) {
                sendTouch(SDL_EVENT_FINGER_UP);
                scrollActive = NO;
            }
            return nil;
        }

        if (event.phase == NSEventPhaseNone)
            return event;

        if (event.phase & (NSEventPhaseEnded |
                           NSEventPhaseCancelled)) {
            if (scrollActive) {
                double held =
                    [NSProcessInfo processInfo].systemUptime
                    - lastScrollMovement;

                if (bottomGesture &&
                    scrollY < 0.85f && held > 0.25) {

                    SDL_Event key = {0};
                    key.type = SDL_EVENT_FINGER_UP;

                    sendTouch(SDL_EVENT_FINGER_UP);
                    scrollActive = NO;

                    SDL_Event recent = {0};
                    recent.type = SDL_EVENT_USER + 100;
                    recent.user.windowID = gestureWindowID;
                    SDL_PushEvent(&recent);

                } else {
                    sendTouch(SDL_EVENT_FINGER_UP);
                    scrollActive = NO;
                }
            }
            return nil;
        }

        if (event.scrollingDeltaX == 0 &&
            event.scrollingDeltaY == 0)
            return nil;

        NSSize size = gestureWindow.contentView.bounds.size;

        if (size.width <= 0 || size.height <= 0)
            return event;

        if (!scrollActive) {
            scrollX = 0.5f;
            scrollY = 0.5f;
            navigationGesture = NO;
            bottomGesture = NO;

            NSPoint pos = [gestureWindow.contentView
                convertPoint:event.locationInWindow
                fromView:nil];

            float px = pos.x / size.width;
            float py = 1.0f - pos.y / size.height;

            float direction =
                event.isDirectionInvertedFromDevice
                ? 1.0f : -1.0f;

            float dx = direction * event.scrollingDeltaX;
            float dy = direction * event.scrollingDeltaY;

            if (py > 0.93f && dy < 0 &&
                SDL_fabsf(dy) > SDL_fabsf(dx)) {
                scrollX = 0.5f;
                scrollY = 0.995f;
                navigationGesture = YES;
                bottomGesture = YES;
            }
            else if (px < 0.07f && dx > 0 &&
                     SDL_fabsf(dx) > SDL_fabsf(dy)) {
                scrollX = 0.005f;
                scrollY = SDL_clamp(py, 0.15f, 0.85f);
                navigationGesture = YES;
            }
            else if (px > 0.93f && dx < 0 &&
                     SDL_fabsf(dx) > SDL_fabsf(dy)) {
                scrollX = 0.995f;
                scrollY = SDL_clamp(py, 0.15f, 0.85f);
                navigationGesture = YES;
            }
            sendTouch(SDL_EVENT_FINGER_DOWN);
            scrollActive = YES;
        }

        float direction =
            event.isDirectionInvertedFromDevice ? 1.0f : -1.0f;

        float nextX = scrollX +
            direction * event.scrollingDeltaX / size.width * 1.2f;

        float nextY = scrollY +
            direction * event.scrollingDeltaY / size.height * 1.2f;

        if (!navigationGesture &&
            (nextX < 0.08f || nextX > 0.92f ||
             nextY < 0.08f || nextY > 0.92f)) {
            sendTouch(SDL_EVENT_FINGER_UP);
            scrollX = 0.5f;
            scrollY = 0.5f;
            sendTouch(SDL_EVENT_FINGER_DOWN);
        }

        scrollX = SDL_clamp(scrollX +
            direction * event.scrollingDeltaX /
            size.width * 1.2f, 0.005f, 0.995f);

        scrollY = SDL_clamp(scrollY +
            direction * event.scrollingDeltaY /
            size.height * 1.2f, 0.005f, 0.995f);

        
        lastScrollMovement =
            [NSProcessInfo processInfo].systemUptime;

        sendTouch(SDL_EVENT_FINGER_MOTION);

        return nil;
    }];


    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMagnify | NSEventMaskRotate
        handler:^NSEvent *(NSEvent *event) {

        if (!gestureWindow || event.window != gestureWindow)
            return event;

        SDL_Event e = {0};
        e.pinch.windowID = gestureWindowID;

        if (!pinchActive) {
            e.type = SDL_EVENT_PINCH_BEGIN;
            SDL_PushEvent(&e);
            pinchActive = YES;
        }

        if (event.type == NSEventTypeRotate) {
            if (event.rotation != 0) {
                e.type = SDL_EVENT_USER + 101;
                e.pinch.scale =
                    -event.rotation * 0.01745329252f;
                SDL_PushEvent(&e);
            }
        }
        else if (event.magnification != 0) {
            e.type = SDL_EVENT_PINCH_UPDATE;
            e.pinch.scale = MAX(0.1, 1.0 + event.magnification);
            SDL_PushEvent(&e);
        }

        if (event.phase & (NSEventPhaseEnded |
                           NSEventPhaseCancelled)) {
            e.type = SDL_EVENT_PINCH_END;
            SDL_PushEvent(&e);
            pinchActive = NO;
        }

        

        return nil;
    }];


    NSView *content = native.contentView;

    native.opaque = NO;
    native.backgroundColor = [NSColor clearColor];
    native.hasShadow = YES;

    content.wantsLayer = YES;

    NSString *radiusValue =
        [[NSProcessInfo processInfo] environment][@"ANDROID_CONNECT_RADIUS"];

    CGFloat radius = radiusValue ? [radiusValue doubleValue] : 24.0;
    radius = MAX(0.0, MIN(50.0, radius));

    content.layer.cornerRadius = radius;

    content.layer.masksToBounds = YES;
    content.layer.cornerCurve = kCACornerCurveContinuous;


    SamsungHoverBar *bar = [[SamsungHoverBar alloc]
        initWithFrame:NSMakeRect(
            0, content.bounds.size.height - 30,
            content.bounds.size.width, 30
        )];

    bar.autoresizingMask =
        NSViewWidthSizable | NSViewMinYMargin;

    NSArray *types = @[
        @(NSWindowCloseButton),
        @(NSWindowMiniaturizeButton),
        @(NSWindowZoomButton)
    ];

    NSArray *actions = @[
        NSStringFromSelector(@selector(performClose:)),
        NSStringFromSelector(@selector(miniaturize:)),
        NSStringFromSelector(@selector(toggleFullScreen:))
    ];

    for (NSUInteger i = 0; i < 3; i++) {
        NSButton *button = [NSWindow
            standardWindowButton:[types[i] integerValue]
            forStyleMask:NSWindowStyleMaskTitled |
                         NSWindowStyleMaskClosable |
                         NSWindowStyleMaskMiniaturizable |
                         NSWindowStyleMaskResizable];

        button.frameOrigin = NSMakePoint(10 + i * 20, 8);
        button.target = native;
        button.action = NSSelectorFromString(actions[i]);
        [bar addSubview:button];
    }

    [content addSubview:bar
        positioned:NSWindowAbove relativeTo:nil];

    bar.wantsLayer = YES;
    bar.layer.backgroundColor =
        [NSColor clearColor].CGColor;
    bar.layer.zPosition = 10000;
    bar.layer.masksToBounds = YES;
    bar.hidden = YES;
    [native invalidateShadow];

    NSString *rememberLayout =
        [[NSProcessInfo processInfo] environment]
            [@"ANDROID_CONNECT_REMEMBER_LAYOUT"];

    if (![rememberLayout isEqualToString:@"0"]) {

        NSString *folder = [
            NSHomeDirectory()
            stringByAppendingPathComponent:
            @"Library/Application Support/AndroidConnect"
        ];

        [[NSFileManager defaultManager]
            createDirectoryAtPath:folder
            withIntermediateDirectories:YES
            attributes:nil
            error:nil];

        NSString *layoutPath = [
            folder stringByAppendingPathComponent:
            @"MirrorWindow.plist"
        ];

        NSDictionary *saved = [
            NSDictionary dictionaryWithContentsOfFile:layoutPath
        ];

        __weak NSWindow *layoutWindow = native;

        __block BOOL restored = NO;
        __block NSRect lastFrame = NSZeroRect;

        NSTimer *layoutTimer = [
            NSTimer timerWithTimeInterval:0.25
            repeats:YES
            block:^(NSTimer *timer) {

                NSWindow *w = layoutWindow;

                if (!w) {
                    [timer invalidate];
                    return;
                }

                if (!w.isVisible || w.isMiniaturized ||
                    (w.styleMask & NSWindowStyleMaskFullScreen)) {
                    return;
                }

                if (!restored) {
                    restored = YES;

                    if (saved[@"frame"]) {
                        NSRect frame =
                            NSRectFromString(saved[@"frame"]);

                        BOOL visible = NO;

                        for (NSScreen *screen in [NSScreen screens]) {
                            NSRect area = NSIntersectionRect(
                                frame, screen.visibleFrame);

                            if (area.size.width >= 80 &&
                                area.size.height >= 80) {
                                visible = YES;
                                break;
                            }
                        }

                        if (visible &&
                            frame.size.width >= 100 &&
                            frame.size.height >= 100) {

                            [w setFrame:frame display:YES];
                        }
                    }
                }

                NSRect current = w.frame;

                if (!NSEqualRects(current, lastFrame)) {
                    BOOL success = [
                        @{@"frame": NSStringFromRect(current)}
                        writeToFile:layoutPath
                        atomically:YES
                    ];

                    if (success) {
                        lastFrame = current;
                    }
                }
            }
        ];

        [[NSRunLoop mainRunLoop]
            addTimer:layoutTimer
            forMode:NSRunLoopCommonModes];
    }



    __weak NSWindow *weakWindow = native;
    __weak SamsungHoverBar *weakBar = bar;

    [NSTimer scheduledTimerWithTimeInterval:0.05
        repeats:YES block:^(NSTimer *timer) {

        NSWindow *w = weakWindow;
        SamsungHoverBar *b = weakBar;

        if (!w || !b) {
            [timer invalidate];
            return;
        }

        NSPoint p = [w mouseLocationOutsideOfEventStream];
        NSPoint local = [w.contentView
            convertPoint:p fromView:nil];

        CGFloat height = w.contentView.bounds.size.height;
        CGFloat width = w.contentView.bounds.size.width;

        if ([NSEvent pressedMouseButtons] & 1) return;

        b.hidden = !(
            local.x >= 0 && local.x <= width &&
            local.y >= height - 30 &&
            local.y <= height + 2);
    }];
}
