#import <UIKit/UIKit.h>

#import "../glass_platform.h"

static NSArray<id<NSObject>> *glassKeyboardObservers;

void glass_observe_keyboard(void (^changed)(double, double, int64_t)) {
  NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
  for (id<NSObject> observer in glassKeyboardObservers) [center removeObserver:observer];
  // The phase each notification starts; a frame change keeps the last one.
  NSDictionary<NSNotificationName, NSNumber *> *phases = @{
    UIKeyboardWillShowNotification : @1,
    UIKeyboardDidShowNotification : @2,
    UIKeyboardWillHideNotification : @3,
    UIKeyboardDidHideNotification : @0,
    UIKeyboardWillChangeFrameNotification : @-1,
  };
  __block int64_t phase = 0;
  NSMutableArray<id<NSObject>> *observers = [NSMutableArray array];
  for (NSNotificationName name in phases) {
    int64_t starts = phases[name].longLongValue;
    [observers addObject:[center addObserverForName:name
                                             object:nil
                                              queue:NSOperationQueue.mainQueue
                                         usingBlock:^(NSNotification *note) {
                                           if (starts >= 0) phase = starts;
                                           NSDictionary *info = note.userInfo;
                                           CGRect end =
                                               [info[UIKeyboardFrameEndUserInfoKey] CGRectValue];
                                           double duration =
                                               [info[UIKeyboardAnimationDurationUserInfoKey]
                                                   doubleValue];
                                           // Since iOS 16 the notification's object is the
                                           // keyboard's screen, whose coordinates the end
                                           // frame is in.
                                           CGFloat bottom =
                                               [note.object isKindOfClass:UIScreen.class]
                                                   ? ((UIScreen *)note.object).bounds.size.height
                                                   : end.origin.y + end.size.height;
                                           double rest = phase == 0 || phase == 3
                                                             ? 0
                                                             : MAX(0, bottom - end.origin.y);
                                           changed(rest, duration, phase);
                                         }]];
  }
  glassKeyboardObservers = observers;
}
