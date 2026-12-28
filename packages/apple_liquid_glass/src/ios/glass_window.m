#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

#import "glass_engine.h"
#import "glass_platform.h"

void *glass_controller_of_engine(int64_t identifier) {
  id engine = glass_engine(identifier);
  SEL controllerSelector = NSSelectorFromString(@"viewController");
  if (![engine respondsToSelector:controllerSelector]) return NULL;
  id controller = ((id(*)(id, SEL))objc_msgSend)(engine, controllerSelector);
  if (![controller isKindOfClass:[UIViewController class]]) return NULL;
  return (__bridge void *)controller;
}

// Nil in an app extension, where Flutter runs too and which has no shared
// application to ask.
UIApplication *glass_application(void) {
  if ([NSBundle.mainBundle.bundlePath hasSuffix:@".appex"]) return nil;
  return UIApplication.sharedApplication;
}

void *glass_controller_of_scenes(void) {
  Class flutterController = NSClassFromString(@"FlutterViewController");
  if (flutterController == nil) return NULL;
  for (UIScene *scene in glass_application().connectedScenes) {
    if (![scene isKindOfClass:[UIWindowScene class]]) continue;
    for (UIWindow *window in ((UIWindowScene *)scene).windows) {
      UIViewController *root = window.rootViewController;
      if ([root isKindOfClass:flutterController]) return (__bridge void *)root;
    }
  }
  return NULL;
}

// The interaction outlives a hot restart, which starts Dart over: the one
// installed last is kept on its view and taken off when another comes.
static char glassHingeKey;

void glass_install_hinge(void *view, void *interaction) {
  UIView *flutterView = (__bridge UIView *)view;
  id<UIInteraction> previous = objc_getAssociatedObject(flutterView, &glassHingeKey);
  if (previous != nil) [flutterView removeInteraction:previous];
  id<UIInteraction> hinge = (__bridge id<UIInteraction>)interaction;
  objc_setAssociatedObject(flutterView, &glassHingeKey, hinge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  [flutterView addInteraction:hinge];
}

// UIKit posts nothing when a reserved region or the side column's edge
// changes, and changes them after the safe area whose change Flutter reports.
// What it does is run updateConstraints again in a view that read them there.
API_AVAILABLE(ios(27.1))
@interface GlassRegionWatch : UIView
@property(nonatomic, copy) void (^changed)(void);
@end

@implementation GlassRegionWatch
// A window without constraints runs no updateConstraints otherwise.
+ (BOOL)requiresConstraintBasedLayout {
  return YES;
}

- (void)updateConstraints {
  (void)self.traitCollection.verticalBarEdge;
  for (UIViewReservedRegionKind *kind in @[
         UIViewReservedRegionKind.occlusionRegionKind,
         UIViewReservedRegionKind.divisionRegionKind,
       ]) {
    (void)[self reservedRegionsOfKind:kind options:UIViewReservedRegionQueryOptionsNone];
  }
  [super updateConstraints];
  self.changed();
}
@end

static char glassRegionWatchKey;

void glass_watch_regions(void *view, void (^changed)(void)) {
  if (@available(iOS 27.1, *)) {
    UIView *flutterView = (__bridge UIView *)view;
    GlassRegionWatch *watch = objc_getAssociatedObject(flutterView, &glassRegionWatchKey);
    if (watch != nil) {
      watch.changed = changed;
      return;
    }
    watch = [[GlassRegionWatch alloc] initWithFrame:flutterView.bounds];
    watch.changed = changed;
    watch.userInteractionEnabled = NO;
    watch.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    objc_setAssociatedObject(flutterView, &glassRegionWatchKey, watch,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [flutterView insertSubview:watch atIndex:0];
  }
}

static char glassVerticalBarBehaviorKey;

static NSInteger GlassPreferredVerticalBarBehavior(id self, SEL _cmd) {
  NSNumber *behavior = objc_getAssociatedObject(self, &glassVerticalBarBehaviorKey);
  return behavior.integerValue;
}

API_AVAILABLE(ios(27.1))
static UIVerticalBarBehavior GlassVerticalBarBehaviorOf(GlassNativeBarColumnBehavior behavior) {
  switch (behavior) {
    case GlassNativeBarColumnBehaviorAutomatic:
      return UIVerticalBarBehaviorAutomatic;
    case GlassNativeBarColumnBehaviorDisabled:
      return UIVerticalBarBehaviorDisabled;
  }
}

// UIKit asks the root view controller for its vertical bar behavior and
// FlutterViewController has no answer of its own, so one is added to its
// class. It answers at once from the value kept on the controller, and never
// calls Dart, which may be gone after a hot restart. A class that answers
// already, a runner's subclass, keeps its answer, and a window with no
// column leaves the class as it is until one shows.
int glass_set_vertical_bar_behavior(void *controller, GlassNativeBarColumnBehavior behavior) {
  if (@available(iOS 27.1, *)) {
    UIVerticalBarBehavior preferred = GlassVerticalBarBehaviorOf(behavior);
    UIViewController *viewController = (__bridge UIViewController *)controller;
    NSNumber *previous = objc_getAssociatedObject(viewController, &glassVerticalBarBehaviorKey);
    if (previous.integerValue == preferred) return 1;
    if (previous == nil &&
        viewController.traitCollection.verticalBarEdge == UIVerticalBarEdgeUnspecified) {
      return 0;
    }
    SEL selector = @selector(preferredVerticalBarBehavior);
    Class cls = [viewController class];
    IMP implementation = (IMP)GlassPreferredVerticalBarBehavior;
    Method current = class_getInstanceMethod(cls, selector);
    if (method_getImplementation(current) != implementation &&
        !class_addMethod(cls, selector, implementation, method_getTypeEncoding(current))) {
      return 0;
    }
    objc_setAssociatedObject(viewController, &glassVerticalBarBehaviorKey, @(preferred),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [viewController setNeedsUpdateOfVerticalBarConfiguration];
    return 1;
  }
  return 0;
}
