import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const MessagesPage({super.key}) extends StatefulWidget {
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState() extends State<MessagesPage> {
  static const _subjects = {
    'Ada Holm': 'The greenhouse roof',
    'Bo Lind': 'Seeds for March',
    'Cleo Marsh': 'Two photos of the fig',
    'Dag Berg': 'Lunch on Friday?',
    'Ewa Nowak': 'Minutes',
    'Finn Oak': 'The key is under the pot',
    'Gia Rossi': 'Invoice 204',
    'Hugo Stein': 'Rain tomorrow',
    'Ines Costa': 'A bench for the yard',
  };

  final List<String> _senders = _subjects.keys.toList();

  // #docregion look
  final _selection = GlassListSelectionController<String>({'Ada Holm'});

  void _archive(Set<String> senders) => withSpring(
    Spring.smooth,
    () => setState(() => _senders.removeWhere(senders.contains)),
  );

  Widget _list() => GlassListContextMenu<String>(
    menuBuilder: (context, senders) => [
      GlassMenuItem(
        title: senders.length == 1 ? 'Archive' : 'Archive ${senders.length}',
        onPressed: () => _archive(senders),
      ),
    ],
    child: GlassListSelection<String>(
      controller: _selection,
      ids: _senders,
      labelOf: (sender) => sender,
      onPrimaryAction: (senders) => debugPrint('open $senders'),
      autofocus: true,
      child: CustomScrollView(
        slivers: [
          SliverSafeArea(
            sliver: GlassSliverListSection(
              layout: GlassListLayout.plain,
              ids: _senders,
              itemCount: _senders.length,
              itemBuilder: (context, i) => GlassListRow(
                title: Text(_senders[i]),
                subtitle: Text(_subjects[_senders[i]]!),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  // #enddocregion look

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: ValueListenableBuilder(
        valueListenable: _selection,
        builder: (context, chosen, _) => Text(
          chosen.length > 1 ? '${chosen.length} selected' : 'Inbox',
        ),
      ),
    ),
    child: _list(),
  );
}
// #enddocregion

const demo = Demo(child: MessagesPage(), width: 760, height: 560);
