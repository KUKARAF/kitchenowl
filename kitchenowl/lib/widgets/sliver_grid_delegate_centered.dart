import 'package:flutter/rendering.dart';

/// A [SliverGridDelegateWithFixedCrossAxisCount] which horizontally centers
/// the children of an incomplete last row. Full rows are left untouched.
class SliverGridDelegateCenteredLastRow
    extends SliverGridDelegateWithFixedCrossAxisCount {
  /// Number of children in the grid, needed to find the incomplete row.
  final int childCount;

  const SliverGridDelegateCenteredLastRow({
    required this.childCount,
    required super.crossAxisCount,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.childAspectRatio,
  });

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final layout = super.getLayout(constraints) as SliverGridRegularTileLayout;
    final remainder = childCount % crossAxisCount;
    if (remainder == 0) return layout;

    return _CenteredLastRowLayout(
      layout,
      firstCenteredIndex: childCount - remainder,
      // Children start at the opposite side if the cross axis is reversed (RTL)
      crossAxisShift: (layout.reverseCrossAxis ? -1 : 1) *
          (crossAxisCount - remainder) *
          layout.crossAxisStride /
          2,
    );
  }

  @override
  bool shouldRelayout(SliverGridDelegateCenteredLastRow oldDelegate) =>
      oldDelegate.childCount != childCount || super.shouldRelayout(oldDelegate);
}

class _CenteredLastRowLayout extends SliverGridRegularTileLayout {
  final int firstCenteredIndex;
  final double crossAxisShift;

  _CenteredLastRowLayout(
    SliverGridRegularTileLayout layout, {
    required this.firstCenteredIndex,
    required this.crossAxisShift,
  }) : super(
          crossAxisCount: layout.crossAxisCount,
          mainAxisStride: layout.mainAxisStride,
          crossAxisStride: layout.crossAxisStride,
          childMainAxisExtent: layout.childMainAxisExtent,
          childCrossAxisExtent: layout.childCrossAxisExtent,
          reverseCrossAxis: layout.reverseCrossAxis,
        );

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final geometry = super.getGeometryForChildIndex(index);
    if (index < firstCenteredIndex) return geometry;

    return SliverGridGeometry(
      scrollOffset: geometry.scrollOffset,
      crossAxisOffset: geometry.crossAxisOffset + crossAxisShift,
      mainAxisExtent: geometry.mainAxisExtent,
      crossAxisExtent: geometry.crossAxisExtent,
    );
  }
}
