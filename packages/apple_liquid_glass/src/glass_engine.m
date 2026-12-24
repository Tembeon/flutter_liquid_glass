#import "glass_engine.h"

#import <objc/message.h>
#import <objc/runtime.h>

// FlutterEngine keeps engineForIdentifier: in its internal header, so it is
// asked for at run time.
id glass_engine(int64_t identifier) {
  Class engineClass = NSClassFromString(@"FlutterEngine");
  SEL lookup = NSSelectorFromString(@"engineForIdentifier:");
  if (![engineClass respondsToSelector:lookup]) return nil;
  return ((id(*)(id, SEL, int64_t))objc_msgSend)(engineClass, lookup, identifier);
}

static id glass_engine_keeper(int64_t identifier) {
  static NSObject *nameless;
  id engine = glass_engine(identifier);
  if (engine != nil) return engine;
  if (nameless == nil) nameless = [[NSObject alloc] init];
  return nameless;
}

void glass_engine_keep(int64_t identifier, const void *key, id value) {
  objc_setAssociatedObject(glass_engine_keeper(identifier), key, value,
                           OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

id glass_engine_kept(int64_t identifier, const void *key) {
  return objc_getAssociatedObject(glass_engine_keeper(identifier), key);
}

@implementation GlassObservers {
  NSMutableArray<NSArray *> *_observers;
}

- (void)observe:(NSNotificationName)name
             of:(NSNotificationCenter *)center
           with:(void (^)(NSNotification *note))told {
  if (_observers == nil) _observers = [NSMutableArray array];
  id<NSObject> observer = [center addObserverForName:name
                                              object:nil
                                               queue:NSOperationQueue.mainQueue
                                          usingBlock:told];
  [_observers addObject:@[ center, observer ]];
}

- (void)dealloc {
  for (NSArray *pair in _observers) [pair[0] removeObserver:pair[1]];
}

@end
