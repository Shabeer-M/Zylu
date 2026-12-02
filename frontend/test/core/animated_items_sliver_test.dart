import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/widgets/animated_items_sliver.dart';

import '../helpers/test_app.dart';

/// Counts how many times each id's State was created, to prove survivors are not rebuilt.
final inits = <int, int>{};

class _Probe extends StatefulWidget {
  const _Probe(this.id, this.label);

  final int id;
  final String label;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    inits[widget.id] = (inits[widget.id] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: 40, child: Text('item-${widget.id}:${widget.label}'));
}

class _Harness extends StatefulWidget {
  const _Harness({super.key, required this.initial, this.grid = false});

  final List<(int, String)> initial;
  final bool grid;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late List<(int, String)> items = widget.initial;

  void set(List<(int, String)> next) => setState(() => items = next);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: CustomScrollView(slivers: [
          AnimatedItemsSliver<(int, String)>(
            items: items,
            idOf: (e) => e.$1,
            crossAxisCount: widget.grid ? 2 : 1,
            gridMainAxisExtent: 40,
            itemBuilder: (context, e, _) => _Probe(e.$1, e.$2),
          ),
        ]),
      );
}

void main() {
  setUp(inits.clear);

  Future<GlobalKey<_HarnessState>> mount(WidgetTester tester, List<(int, String)> items, {bool reduceMotion = false, bool grid = false}) async {
    useWindow(tester, const Size(800, 900));
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(testApp(_Harness(key: key, initial: items, grid: grid), reduceMotion: reduceMotion));
    return key;
  }

  testWidgets('initial items appear immediately, without an entrance animation', (tester) async {
    await mount(tester, [(1, 'a'), (2, 'a'), (3, 'a')]);

    expect(find.textContaining('item-'), findsNWidgets(3));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('appended items animate in and never restart the items already there', (tester) async {
    final harness = await mount(tester, [(1, 'a'), (2, 'a'), (3, 'a')]);

    harness.currentState!.set([(1, 'a'), (2, 'a'), (3, 'a'), (4, 'a'), (5, 'a')]);
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue, reason: 'the new rows are animating');
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('item-'), findsNWidgets(5));
    expect({for (final id in [1, 2, 3]) id: inits[id]}, {1: 1, 2: 1, 3: 1}, reason: 'survivors keep their State');
    expect(inits[4], 1);
  });

  testWidgets('removed items stay visible while they collapse, then disappear', (tester) async {
    final harness = await mount(tester, [(1, 'a'), (2, 'a'), (3, 'a')]);

    harness.currentState!.set([(2, 'a')]);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('item-1:a'), findsOneWidget, reason: 'still fading out');

    // The survivor is never re-animated: it stays fully opaque while its neighbours leave.
    final fade = tester.widget<FadeTransition>(find.ancestor(of: find.text('item-2:a'), matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, 1.0);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('item-1:a'), findsNothing);
    expect(find.text('item-3:a'), findsNothing);
    expect(find.text('item-2:a'), findsOneWidget);
  });

  testWidgets('new data for the same ids updates in place and animates nothing (an unrelated BLoC emission)', (tester) async {
    final harness = await mount(tester, [(1, 'old'), (2, 'old')]);

    harness.currentState!.set([(1, 'new'), (2, 'new')]);
    await tester.pump();

    expect(find.text('item-1:new'), findsOneWidget);
    expect(find.text('item-2:new'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    expect(inits, {1: 1, 2: 1});
  });

  testWidgets('a search that shares no results replaces the list with the new items', (tester) async {
    final harness = await mount(tester, [(1, 'a'), (2, 'a'), (3, 'a')]);

    harness.currentState!.set([(7, 'a'), (8, 'a')]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.textContaining('item-'), findsNWidgets(2));
    expect(find.text('item-7:a'), findsOneWidget);
    expect(find.text('item-1:a'), findsNothing);
  });

  testWidgets('a new sort order (same people, different order) replaces the list', (tester) async {
    final harness = await mount(tester, [(1, 'a'), (2, 'a'), (3, 'a')]);

    harness.currentState!.set([(3, 'a'), (2, 'a'), (1, 'a')]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    final order = tester.widgetList<Text>(find.textContaining('item-')).map((t) => t.data).toList();
    expect(order, ['item-3:a', 'item-2:a', 'item-1:a']);
  });

  testWidgets('with reduced motion changes apply without lingering animations', (tester) async {
    final harness = await mount(tester, [(1, 'a'), (2, 'a')], reduceMotion: true);

    harness.currentState!.set([(2, 'a'), (3, 'a')]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    expect(find.text('item-1:a'), findsNothing);
    expect(find.text('item-3:a'), findsOneWidget);
  });

  testWidgets('the grid variant animates the same way', (tester) async {
    final harness = await mount(tester, [(1, 'a'), (2, 'a')], grid: true);

    harness.currentState!.set([(1, 'a'), (2, 'a'), (3, 'a')]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('item-'), findsNWidgets(3));
    expect(inits[1], 1);
  });
}
