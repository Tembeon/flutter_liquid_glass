#import <Accessibility/Accessibility.h>
#import <AppKit/AppKit.h>

#import "glass_engine.h"
#import "glass_platform.h"

int glass_reduce_motion(void) {
  return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion ? 1 : 0;
}

int glass_increase_contrast(void) {
  return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldIncreaseContrast ? 1 : 0;
}

int glass_reduce_transparency(void) {
  return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceTransparency ? 1 : 0;
}

int glass_show_borders(void) {
  if (@available(macOS 26.1, *)) return AXShowBordersEnabled() ? 1 : 0;
  return 0;
}

int glass_prefers_cross_fade(void) {
  return -1;
}

int glass_reduce_highlighting(void) {
  if (@available(macOS 26.4, *)) return AXReduceHighlightingEffectsEnabled() ? 1 : 0;
  return -1;
}

int glass_prefers_reduced_resource_usage(void) {
  return -1;
}

double glass_tint_amount(void) {
  return -1;
}

static char glassSettingsObserversKey;

void glass_observe_settings(int64_t engine, void (^changed)(void)) {
  GlassObservers *observers = [[GlassObservers alloc] init];
  void (^told)(NSNotification *) = ^(NSNotification *note) {
    changed();
  };
  // AppKit posts display option changes to the workspace's own center.
  [observers observe:NSWorkspaceAccessibilityDisplayOptionsDidChangeNotification
                  of:NSWorkspace.sharedWorkspace.notificationCenter
                with:told];
  NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
  if (@available(macOS 26.1, *)) {
    [observers observe:AXShowBordersEnabledStatusDidChangeNotification of:center with:told];
  }
  if (@available(macOS 26.4, *)) {
    [observers observe:AXReduceHighlightingEffectsEnabledDidChangeNotification
                    of:center
                  with:told];
  }
  glass_engine_keep(engine, &glassSettingsObserversKey, observers);
}
