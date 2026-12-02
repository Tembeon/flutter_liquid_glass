#import <AppKit/AppKit.h>

#import "glass_platform.h"

// The Force Touch trackpad plays only while a finger rests on it, so a
// gesture made with a mouse feels nothing. AppKit has three patterns: a
// selection plays alignment, every impact and notification the generic one.
void glass_haptic_touch_began(void) {}

void glass_haptic_prepare(int64_t kind) {}

void glass_haptic_play(int64_t kind, double intensity) {
  NSHapticFeedbackPattern pattern =
      kind == 0 ? NSHapticFeedbackPatternAlignment : NSHapticFeedbackPatternGeneric;
  void (^play)(void) = ^{
    [NSHapticFeedbackManager.defaultPerformer
        performFeedbackPattern:pattern
               performanceTime:NSHapticFeedbackPerformanceTimeNow];
  };
  if (NSThread.isMainThread) {
    play();
  } else {
    dispatch_async(dispatch_get_main_queue(), play);
  }
}
