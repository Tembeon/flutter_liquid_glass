# The edit menu finds the app's FlutterView by its class's name
# (lib/src/foundation/edit_menu_android.dart), which R8 changes in a release
# build otherwise.
-keepnames class io.flutter.embedding.android.FlutterView
