import 'package:glass_ci/src/bundles.dart';
import 'package:glass_ci/src/jobs.dart';
import 'package:glass_ci/src/results.dart';
import 'package:glass_ci/src/workspace.dart';

/// The run that tests by itself each file of [package] that failed in
/// [results]: files that shared a process may have failed for what another
/// left there.
///
/// Null where that would tell nothing: no test failed though the run did, a
/// process ended before it told of its files, or so many failed that the
/// change broke them.
Run? runAgain(Package package, Results results) {
  final files = {for (final it in results.failures) it.file};
  if (files.isEmpty || files.length > _most || files.any(isBundle)) return null;
  return Run(package.name, {
    for (final file in files) file.substring(package.path.length + 1): null,
  });
}

/// The files that are worth a second run: they take a job a minute or two.
const _most = 30;
