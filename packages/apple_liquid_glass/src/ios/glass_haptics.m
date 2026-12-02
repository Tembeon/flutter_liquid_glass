#import <UIKit/UIKit.h>

#import "glass_platform.h"

typedef NS_ENUM(int64_t, GlassHaptic) {
  GlassHapticSelection,
  GlassHapticLight,
  GlassHapticMedium,
  GlassHapticHeavy,
  GlassHapticSoft,
  GlassHapticRigid,
  GlassHapticSuccess,
  GlassHapticWarning,
  GlassHapticError,
};

// One generator per kind, kept for the app's life so a prepared one stays
// ready between plays; the notifications share one.
static UIFeedbackGenerator *glass_haptic_generator(int64_t kind) {
  static NSMutableDictionary<NSNumber *, UIFeedbackGenerator *> *generators;
  if (generators == nil) generators = [NSMutableDictionary dictionary];
  NSNumber *key = @(kind >= GlassHapticSuccess ? GlassHapticSuccess : kind);
  UIFeedbackGenerator *generator = generators[key];
  if (generator != nil) return generator;
  switch (kind) {
    case GlassHapticSelection:
      generator = [[UISelectionFeedbackGenerator alloc] init];
      break;
    case GlassHapticLight:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
      break;
    case GlassHapticMedium:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
      break;
    case GlassHapticHeavy:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleHeavy];
      break;
    case GlassHapticSoft:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
      break;
    case GlassHapticRigid:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid];
      break;
    default:
      generator = [[UINotificationFeedbackGenerator alloc] init];
      break;
  }
  generators[key] = generator;
  return generator;
}

static void glass_on_main(void (^block)(void)) {
  if (NSThread.isMainThread) {
    block();
  } else {
    dispatch_async(dispatch_get_main_queue(), block);
  }
}

void glass_haptic_touch_began(void) {
  glass_on_main(^{
    [glass_haptic_generator(GlassHapticSelection) prepare];
    [glass_haptic_generator(GlassHapticLight) prepare];
  });
}

void glass_haptic_prepare(int64_t kind) {
  glass_on_main(^{
    [glass_haptic_generator(kind) prepare];
  });
}

void glass_haptic_play(int64_t kind, double intensity) {
  glass_on_main(^{
    UIFeedbackGenerator *generator = glass_haptic_generator(kind);
    switch (kind) {
      case GlassHapticSelection:
        [(UISelectionFeedbackGenerator *)generator selectionChanged];
        break;
      case GlassHapticSuccess:
        [(UINotificationFeedbackGenerator *)generator
            notificationOccurred:UINotificationFeedbackTypeSuccess];
        break;
      case GlassHapticWarning:
        [(UINotificationFeedbackGenerator *)generator
            notificationOccurred:UINotificationFeedbackTypeWarning];
        break;
      case GlassHapticError:
        [(UINotificationFeedbackGenerator *)generator
            notificationOccurred:UINotificationFeedbackTypeError];
        break;
      default:
        [(UIImpactFeedbackGenerator *)generator
            impactOccurredWithIntensity:MAX(0, MIN(1, intensity))];
        break;
    }
    // Ready for the next play of a run, as a scrub or a wheel plays them.
    [generator prepare];
  });
}
