/// The app itself: `GlassApp`, a `WidgetsApp` set up for glass.
///
/// For the app developer who starts anew. It puts together what stands above
/// an app's pages, the scope of `liquid.dart` and the toaster and page route
/// of `widgets.dart`, so it lies above both, and nothing but the umbrella
/// imports it.
library;

export 'src/app/app.dart'
    show
        GlassApp,
        GlassBarColumnBehavior,
        GlassRenderer,
        GlassThemeData,
        GlassTraitsOverrideData,
        Spring;
