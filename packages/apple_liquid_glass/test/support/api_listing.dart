import 'package:api_listing/api_listing.dart';

export 'package:api_listing/api_listing.dart'
    show ListedDeclaration, readApiListing;

/// The names the motion libraries export: every declaration shown under
/// `package:apple_liquid_glass/motion.dart` or a library of `motion/`, in
/// full or by reference.
///
/// The rules about the glass library's own API leave them out: the motion
/// libraries' API is springs and input, by design.
Set<String> motionNames(List<ListedDeclaration> declarations) => {
  for (final declaration in declarations)
    if (declaration.library == 'package:apple_liquid_glass/motion.dart' ||
        declaration.library.startsWith('package:apple_liquid_glass/motion/'))
      ?declaration.name,
};
