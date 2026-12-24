import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class const SearchScreen({super.key}) extends StatefulWidget {
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState() extends State<SearchScreen> {
  static const cities = ['Amsterdam', 'Berlin', 'Lisbon', 'Oslo', 'Paris'];
  String query = '';
  String scope = 'all';

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final city in cities)
        if (city.toLowerCase().contains(query.toLowerCase())) city,
    ];
    return GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        largeTitle: const Text('Cities'),
        searchField: GlassSearchField(
          placeholder: 'Search',
          onChanged: (text) => setState(() => query = text),
        ),
      ),
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: GlassSegmentedControl<String>(
              groupValue: scope,
              onChanged: (v) => setState(() => scope = v),
              segments: const [
                GlassSegment(value: 'all', label: Text('All')),
                GlassSegment(value: 'visited', label: Text('Visited')),
              ],
            ),
          ),
          GlassListSection(
            children: [
              for (final city in found)
                GlassListRow(title: Text(city), onPressed: () {}),
            ],
          ),
        ],
      ),
    );
  }
}
