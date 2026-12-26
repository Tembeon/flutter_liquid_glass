#import <UIKit/UIKit.h>

#import "../glass_engine.h"
#import "../glass_platform.h"

static char glassKeyboardObserversKey;

void glass_observe_keyboard(int64_t engine,
                            void (^changed)(double, double, GlassNativeKeyboardPhase)) {
  // The phase each notification starts; a frame change keeps the last one.
  NSDictionary<NSNotificationName, NSNumber *> *phases = @{
    UIKeyboardWillShowNotification : @(GlassNativeKeyboardPhaseShowing),
    UIKeyboardDidShowNotification : @(GlassNativeKeyboardPhaseShown),
    UIKeyboardWillHideNotification : @(GlassNativeKeyboardPhaseHiding),
    UIKeyboardDidHideNotification : @(GlassNativeKeyboardPhaseHidden),
  };
  NSArray<NSNotificationName> *names =
      [phases.allKeys arrayByAddingObject:UIKeyboardWillChangeFrameNotification];
  __block GlassNativeKeyboardPhase phase = GlassNativeKeyboardPhaseHidden;
  GlassObservers *observers = [[GlassObservers alloc] init];
  for (NSNotificationName name in names) {
    NSNumber *starts = phases[name];
    [observers observe:name
                    of:NSNotificationCenter.defaultCenter
                  with:^(NSNotification *note) {
                    if (starts != nil) phase = starts.longLongValue;
                    NSDictionary *info = note.userInfo;
                    CGRect end = [info[UIKeyboardFrameEndUserInfoKey] CGRectValue];
                    double duration = [info[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
                    // Since iOS 16 the notification's object is the keyboard's screen,
                    // whose coordinates the end frame is in.
                    CGFloat bottom = [note.object isKindOfClass:UIScreen.class]
                                         ? ((UIScreen *)note.object).bounds.size.height
                                         : end.origin.y + end.size.height;
                    BOOL away = phase == GlassNativeKeyboardPhaseHidden ||
                                phase == GlassNativeKeyboardPhaseHiding;
                    double rest = away ? 0 : MAX(0, bottom - end.origin.y);
                    changed(rest, duration, phase);
                  }];
  }
  glass_engine_keep(engine, &glassKeyboardObserversKey, observers);
}
