#import <Foundation/Foundation.h>

#define GLASS_EXPORT __attribute__((visibility("default"))) __attribute__((used))

GLASS_EXPORT int glass_is_main_thread(void);

// iOS only.
GLASS_EXPORT void *glass_controller_of_engine(int64_t identifier);
GLASS_EXPORT void *glass_controller_of_scenes(void);
GLASS_EXPORT void glass_install_hinge(void *view, void *interaction);
GLASS_EXPORT int glass_set_vertical_bar_behavior(void *controller, int64_t behavior);

// The settings Flutter does not report: 1 on, 0 off, -1 where the platform
// says nothing or Flutter reports it.
GLASS_EXPORT int glass_reduce_motion(void);
GLASS_EXPORT int glass_increase_contrast(void);
GLASS_EXPORT int glass_reduce_transparency(void);
GLASS_EXPORT int glass_show_borders(void);
GLASS_EXPORT int glass_prefers_cross_fade(void);
GLASS_EXPORT int glass_reduce_highlighting(void);
GLASS_EXPORT int glass_prefers_reduced_resource_usage(void);

// Where the Liquid Glass slider stands, from 0 to 1, or -1 where the platform
// says nothing.
GLASS_EXPORT double glass_tint_amount(void);

// Calls changed on the main thread whenever one of the settings may have
// changed, in place of the block given before, which a hot restart leaves
// behind.
GLASS_EXPORT void glass_observe_settings(void (^changed)(void));

// Haptics, by kind in the order of kinesis's MotionHaptic: selection, light,
// medium, heavy, soft and rigid impacts, then success, warning and error.
// Called on the main thread, as Flutter runs Dart there; elsewhere they hop
// to it.
GLASS_EXPORT void glass_haptic_touch_began(void);
GLASS_EXPORT void glass_haptic_prepare(int64_t kind);
GLASS_EXPORT void glass_haptic_play(int64_t kind, double intensity);

// iOS only. Calls changed on the main thread for each keyboard notification,
// in place of the block given before: the height the keyboard rests at or
// heads to over the bottom of its screen, in points, the seconds its move
// takes, and its phase: 0 hidden, 1 showing, 2 shown, 3 hiding.
GLASS_EXPORT void glass_observe_keyboard(void (^changed)(double restHeight,
                                                         double duration,
                                                         int64_t phase));

// iOS only. The keyboard as a probe riding on its top reads it in the latest
// display frame: its height over the bottom of the view glass_keyboard_track
// measures, in points, how fast that height changes, in points a second, the
// display's frame period in seconds, whether the height changes, and whether
// a finger drags the keyboard down.
typedef struct {
  double height;
  double velocity;
  double period;
  int64_t moving;
  int64_t interactive;
} GlassKeyboardFrame;

// iOS only. Puts the probe on Flutter's text input view and measures the
// keyboard over view, a Flutter view; returns 0, installing nothing, where
// Flutter's text input view is not found. Calls moved on the main thread, in
// place of the block given before, when the height starts to change or a
// drag starts or stops moving the keyboard. Also lays a pan on view that
// drags the keyboard down, for a touch that landed at one of the points
// glass_keyboard_dismiss_from gives.
GLASS_EXPORT int glass_keyboard_track(void *view, void (^moved)(void));
GLASS_EXPORT const GlassKeyboardFrame *glass_keyboard_frame(void);

// iOS only. Where the touches now down that may drag the keyboard down
// landed on the tracked view, in points as left and top; count points in
// all.
GLASS_EXPORT void glass_keyboard_dismiss_from(const double *points, int64_t count);
