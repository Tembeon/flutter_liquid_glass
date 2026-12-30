/// Liquid glass for Flutter: what an app needs to put glass on screen, in
/// one import.
///
/// `widgets` puts glass in the tree (`LiquidGlass`, `LiquidGlassLayer`,
/// `LiquidGlassBlendGroup`, `LiquidGlassTheme`), and of `painting` it has the
/// values they take: shapes, settings, color models, shadows.
///
/// Those who build on the renderer import two more libraries by name, each
/// with the values that only it takes: `rendering`, the backdrop filter layer
/// and its render object, bent content and the body close shapes form, and
/// `composer`, the frame's composer, which is off until it is installed, and
/// the report of what a frame's glass took.
library;

export 'painting.dart'
    show
        LiquidGlassAvailableSupport,
        LiquidGlassBackdrop,
        LiquidGlassBody,
        LiquidGlassColorMatrixFilterEffect,
        LiquidGlassColorModel,
        LiquidGlassCustomSettings,
        LiquidGlassDeviceClass,
        LiquidGlassDirectColorModel,
        LiquidGlassFallback,
        LiquidGlassField,
        LiquidGlassFilterEffect,
        LiquidGlassFrostFilterEffect,
        LiquidGlassGlow,
        LiquidGlassImageFilterEffect,
        LiquidGlassIos27ColorModel,
        LiquidGlassIos27LensColorModel,
        LiquidGlassIos27LensSettings,
        LiquidGlassIos27LoupeSettings,
        LiquidGlassIos27Settings,
        LiquidGlassLayerFrame,
        LiquidGlassLens,
        LiquidGlassPathSilhouette,
        LiquidGlassPendingSupport,
        LiquidGlassReadBackdrop,
        LiquidGlassSettings,
        LiquidGlassShaderFilterEffect,
        LiquidGlassShadow,
        LiquidGlassShapeFrame,
        LiquidGlassShapeSilhouette,
        LiquidGlassSilhouette,
        LiquidGlassSolidBackdrop,
        LiquidGlassStandIn,
        LiquidGlassSupport,
        LiquidGlassThemeData,
        LiquidGlassUnavailableSupport,
        LiquidOval,
        LiquidPathShape,
        LiquidRoundedRectangle,
        LiquidRoundedSuperellipse,
        LiquidShape;
export 'widgets.dart';
