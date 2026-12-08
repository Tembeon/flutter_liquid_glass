#import <UIKit/UIKit.h>

#import "glass_platform.h"

static GlassNativeHaptic glass_haptic_generator_key(GlassNativeHaptic haptic) {
  switch (haptic) {
    case GlassNativeHapticSuccess:
    case GlassNativeHapticWarning:
    case GlassNativeHapticError:
      return GlassNativeHapticSuccess;
    case GlassNativeHapticSelection:
    case GlassNativeHapticLightImpact:
    case GlassNativeHapticMediumImpact:
    case GlassNativeHapticHeavyImpact:
    case GlassNativeHapticSoftImpact:
    case GlassNativeHapticRigidImpact:
      return haptic;
  }
}

// One generator per haptic, kept for the app's life so a prepared one stays
// ready between plays; the notifications share one.
static UIFeedbackGenerator *glass_haptic_generator(GlassNativeHaptic haptic) {
  static NSMutableDictionary<NSNumber *, UIFeedbackGenerator *> *generators;
  if (generators == nil) generators = [NSMutableDictionary dictionary];
  NSNumber *key = @(glass_haptic_generator_key(haptic));
  UIFeedbackGenerator *generator = generators[key];
  if (generator != nil) return generator;
  switch (haptic) {
    case GlassNativeHapticSelection:
      generator = [[UISelectionFeedbackGenerator alloc] init];
      break;
    case GlassNativeHapticLightImpact:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
      break;
    case GlassNativeHapticMediumImpact:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
      break;
    case GlassNativeHapticHeavyImpact:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleHeavy];
      break;
    case GlassNativeHapticSoftImpact:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
      break;
    case GlassNativeHapticRigidImpact:
      generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid];
      break;
    case GlassNativeHapticSuccess:
    case GlassNativeHapticWarning:
    case GlassNativeHapticError:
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
    [glass_haptic_generator(GlassNativeHapticSelection) prepare];
    [glass_haptic_generator(GlassNativeHapticLightImpact) prepare];
  });
}

void glass_haptic_prepare(GlassNativeHaptic haptic) {
  glass_on_main(^{
    [glass_haptic_generator(haptic) prepare];
  });
}

void glass_haptic_play(GlassNativeHaptic haptic, double intensity) {
  glass_on_main(^{
    UIFeedbackGenerator *generator = glass_haptic_generator(haptic);
    switch (haptic) {
      case GlassNativeHapticSelection:
        [(UISelectionFeedbackGenerator *)generator selectionChanged];
        break;
      case GlassNativeHapticSuccess:
        [(UINotificationFeedbackGenerator *)generator
            notificationOccurred:UINotificationFeedbackTypeSuccess];
        break;
      case GlassNativeHapticWarning:
        [(UINotificationFeedbackGenerator *)generator
            notificationOccurred:UINotificationFeedbackTypeWarning];
        break;
      case GlassNativeHapticError:
        [(UINotificationFeedbackGenerator *)generator
            notificationOccurred:UINotificationFeedbackTypeError];
        break;
      case GlassNativeHapticLightImpact:
      case GlassNativeHapticMediumImpact:
      case GlassNativeHapticHeavyImpact:
      case GlassNativeHapticSoftImpact:
      case GlassNativeHapticRigidImpact:
        [(UIImpactFeedbackGenerator *)generator
            impactOccurredWithIntensity:MAX(0, MIN(1, intensity))];
        break;
    }
    // Ready for the next play of a run, as a scrub or a wheel plays them.
    [generator prepare];
  });
}
