#import <Foundation/Foundation.h>

// The FlutterEngine of identifier, PlatformDispatcher.engineId; nil where
// there is none. Main thread only.
id glass_engine(int64_t identifier);

// Keeps value under key, an address, for as long as the engine lives, in place
// of the one kept before; for the process's life where no engine is found. An
// engine lets go of what it keeps after its Dart ended. Main thread only.
void glass_engine_keep(int64_t identifier, const void *key, id value);
id glass_engine_kept(int64_t identifier, const void *key);

// Observers of notifications, on the main queue, which stop as this goes.
@interface GlassObservers : NSObject
- (void)observe:(NSNotificationName)name
             of:(NSNotificationCenter *)center
           with:(void (^)(NSNotification *note))told;
@end
