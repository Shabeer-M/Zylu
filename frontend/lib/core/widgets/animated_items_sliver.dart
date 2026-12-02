import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_animations.dart';

typedef AnimatedItemBuilder<T> = Widget Function(BuildContext context, T item, int index);

/// A sliver list/grid that animates changes to its items.
///
/// The widget keeps its own copy of the items and, when [items] changes, diffs by [idOf]:
/// * ids that disappear collapse and fade out;
/// * new ids expand and fade/slide in, staggered within the batch;
/// * ids that stay are never re-animated, so unrelated state changes (a refresh that returns
///   the same people, a loading flag) restart no animation and keep the scroll position;
/// * if the common ids change relative order (a new sort), the list is replaced as a whole.
///
/// [crossAxisCount] > 1 renders a grid (with a fixed [gridMainAxisExtent]); otherwise a list.
class AnimatedItemsSliver<T> extends StatefulWidget {
  const AnimatedItemsSliver({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    this.crossAxisCount = 1,
    this.gridMainAxisExtent,
    this.spacing = 0,
  });

  final List<T> items;
  final Object Function(T item) idOf;
  final AnimatedItemBuilder<T> itemBuilder;
  final int crossAxisCount;
  final double? gridMainAxisExtent;

  /// Gap between items (inside the animated extent for lists, grid spacing for grids).
  final double spacing;

  @override
  State<AnimatedItemsSliver<T>> createState() => _AnimatedItemsSliverState<T>();
}

class _AnimatedItemsSliverState<T> extends State<AnimatedItemsSliver<T>> {
  final _listKey = GlobalKey<SliverAnimatedListState>();
  final _gridKey = GlobalKey<SliverAnimatedGridState>();
  late List<T> _items = List<T>.of(widget.items);

  /// Position of each newly inserted id within its batch (drives the stagger).
  final Map<Object, int> _batchIndex = {};

  bool get _isGrid => widget.crossAxisCount > 1;

  Duration get _insertDuration => AppAnimations.of(context, AppAnimations.slow);

  Duration get _removeDuration => AppAnimations.of(context, AppAnimations.base);

  @override
  void didUpdateWidget(AnimatedItemsSliver<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.crossAxisCount > 1) != _isGrid) {
      // The sliver type changed (window resized across a breakpoint): start fresh, no animation.
      _items = List<T>.of(widget.items);
      return;
    }
    _sync(widget.items);
  }

  void _sync(List<T> next) {
    final oldIds = _items.map(widget.idOf).toList();
    final newIds = next.map(widget.idOf).toList();

    if (listEquals(oldIds, newIds)) {
      // Same people in the same order: refresh the data in place, animate nothing.
      setState(() => _items = List<T>.of(next));
      return;
    }

    final newSet = newIds.toSet();
    final oldSet = oldIds.toSet();
    final commonOld = oldIds.where(newSet.contains).toList();
    final commonNew = newIds.where(oldSet.contains).toList();

    if (!listEquals(commonOld, commonNew)) {
      // Survivors were reordered (a different sort): replace everything.
      for (var i = _items.length - 1; i >= 0; i--) {
        _removeAt(i);
      }
      _insertBatch(next, 0);
      setState(() {});
      return;
    }

    for (var i = _items.length - 1; i >= 0; i--) {
      if (!newSet.contains(widget.idOf(_items[i]))) _removeAt(i);
    }

    var batch = 0;
    for (var k = 0; k < next.length; k++) {
      if (k < _items.length && widget.idOf(_items[k]) == newIds[k]) {
        _items[k] = next[k];
        continue;
      }
      _batchIndex[newIds[k]] = batch++;
      _items.insert(k, next[k]);
      _notifyInserted(k);
    }
    setState(() {});
  }

  void _insertBatch(List<T> items, int start) {
    var batch = 0;
    for (var k = 0; k < items.length; k++) {
      _batchIndex[widget.idOf(items[k])] = batch++;
      _items.insert(start + k, items[k]);
      _notifyInserted(start + k);
    }
  }

  void _notifyInserted(int index) {
    if (_isGrid) {
      _gridKey.currentState?.insertItem(index, duration: _insertDuration);
    } else {
      _listKey.currentState?.insertItem(index, duration: _insertDuration);
    }
  }

  void _removeAt(int index) {
    final removed = _items.removeAt(index);
    Widget builder(BuildContext context, Animation<double> animation) => _animate(context, widget.itemBuilder(context, removed, index), animation, stagger: 0);
    if (_isGrid) {
      _gridKey.currentState?.removeItem(index, builder, duration: _removeDuration);
    } else {
      _listKey.currentState?.removeItem(index, builder, duration: _removeDuration);
    }
  }

  /// Fade + slight slide for every item; lists also expand/collapse their height so neighbours
  /// glide into place. The stagger delays only the fade/slide, never the layout change.
  Widget _animate(BuildContext context, Widget child, Animation<double> animation, {required int stagger}) {
    final begin = (stagger.clamp(0, AppAnimations.maxStaggered) * 0.07).clamp(0.0, 0.55);
    final visual = CurvedAnimation(parent: animation, curve: Interval(begin, 1, curve: AppAnimations.standard), reverseCurve: AppAnimations.exit);
    final layout = CurvedAnimation(parent: animation, curve: AppAnimations.standard, reverseCurve: AppAnimations.exit);

    Widget result = FadeTransition(
      opacity: visual,
      child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(visual), child: child),
    );
    if (!_isGrid) {
      result = SizeTransition(sizeFactor: layout, alignment: Alignment.topCenter, child: result);
    }
    return result;
  }

  Widget _buildItem(BuildContext context, int index, Animation<double> animation) {
    if (index >= _items.length) return const SizedBox.shrink();
    final item = _items[index];
    var child = widget.itemBuilder(context, item, index);
    if (!_isGrid && widget.spacing > 0) {
      child = Padding(padding: EdgeInsets.only(bottom: widget.spacing), child: child);
    }
    return KeyedSubtree(key: ValueKey<Object>(widget.idOf(item)), child: _animate(context, child, animation, stagger: _batchIndex[widget.idOf(item)] ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    if (_isGrid) {
      return SliverAnimatedGrid(
        key: _gridKey,
        initialItemCount: _items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: widget.crossAxisCount,
          mainAxisExtent: widget.gridMainAxisExtent,
          crossAxisSpacing: widget.spacing,
          mainAxisSpacing: widget.spacing,
        ),
        itemBuilder: _buildItem,
      );
    }
    return SliverAnimatedList(key: _listKey, initialItemCount: _items.length, itemBuilder: _buildItem);
  }
}
