import 'dart:convert';

import 'package:flutter/services.dart';

/// The family [loadTallScript] loads.
const tallScript = 'Tall Script';

/// A word [tallScript] draws and flutter_tester's own font does not.
const tallWord = '\u0F40\u0F41\u0F42\u0F44';

/// Arabic letters [tallScript] draws wider in Urdu.
const arabicWord = '\u0627\u0631\u062F\u0648';

/// Loads a font whose lines are 2.5 times its size, as those of Noto
/// Nastaliq Urdu and Noto Serif Tibetan are (2.5 and 2.8), its baseline 1.5
/// down: each glyph is a box from 0.7 under the baseline to 1.2 over it. It
/// has Tibetan and Arabic letters and Arabic digits, and stands behind a
/// text's own font as a script's fallback font does. In Urdu its Arabic letters
/// are 0.9 of the size wide instead of 0.5, as a language picks its own forms.
Future<void> loadTallScript() async {
  final loader = FontLoader(tallScript);
  loader.addFont(
    Future.value(
      ByteData.sublistView(base64Decode(_font.replaceAll('\n', ''))),
    ),
  );
  await loader.load();
}

// Made for these tests; it holds three boxes.
const _font = '''
AAEAAAALAIAAAwAwR1NVQglcI2AAAANMAAAASk9TLzJxIlMBAAABOAAAAGBjbWFwHGYdSgAAAaQA
AADAZ2x5ZjeG9fwAAAJsAAAAUmhlYWQxP8yOAAAAvAAAADZoaGVhCWH/0gAAAPQAAAAkaG10eAds
AJYAAAGYAAAADGxvY2EAGwA2AAACZAAAAAhtYXhwAAUABgAAARgAAAAgbmFtZb17sOoAAALAAAAA
bHBvc3QAAwAAAAADLAAAACAAAQAAAAEAAMIUMDlfDzz1AAMD6AAAAADnUkTdAAAAAOdSRN0AMv1E
A1IEsAAAAAMAAgAAAAAAAAABAAAF3PwYAAADhAAyADIDUgABAAAAAAAAAAAAAAAAAAAAAwABAAAA
AwAEAAEAAAAAAAIAAAAAAAAAAAAAAAAAAAAAAAMCeQGQAAUABAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAgAAAAAAAAAABAAAAAAD8/Pz8AAAYnD08F3PwYAAAF3APoAAAAAAAAAAAA
AAAAAAAAIAABAfQAMgH0ADIDhAAyAAAAAgAAAAMAAAAUAAMAAQAAABQABACsAAAACAAIAAIAAAZK
BmkPT///AAAGJwZgD0D//wAAAAAAAAABAAgATgBgAAAAAQABAAEAAQABAAEAAQABAAEAAQABAAEA
AQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQAB
AAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAEAAQABAAAADQAbACkAAQAyAAAB
wgK8AAMAADMRIREyAZACvP1EAAABADL9RAHCBLAAAwAAExEhETIBkP1EB2z4lAAAAQAy/UQDUgSw
AAMAABMRIREyAyD9RAds+JQAAAAAAAAEADYAAQAAAAAAAQALAAAAAQAAAAAAAgAHAAsAAwABBAkA
AQAWABIAAwABBAkAAgAOAChUYWxsIFNjcmlwdFJlZ3VsYXIAVABhAGwAbAAgAFMAYwByAGkAcAB0
AFIAZQBnAHUAbABhAHIAAwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABAAAACgAkADIA
AWFyYWIACAAAAAFVUkQgAAoAAP//AAEAAAABbG9jbAAIAAAAAQAAAAEABAABAAAAAQAIAAEABgAB
AAEAAQABAAA=
''';
