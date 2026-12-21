/// This file is entirely dedicated to supporting the functioning of
/// [RowToColumnRenderObject] and its associated widgets, etc.
library;

import 'dart:collection';
import 'dart:math';

import 'package:collection/collection.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// {@template FlexibleSometimesWidget}
///
/// This widget is inteded to be a child of a [RowToColumnRenderWidget].  It
/// allows its child to be flexible in the Row layout, the Column layout, both,
/// or neither.
///
/// {@endtemplate}
class FlexibleSometimesWidget
    extends RowToColumnDebugLabelWrapper {
  /// Constructor to create [FlexibleSometimesWidget] that has a
  /// [rowColumnCutOffWidth] and a [maxWidthRow] (i.e., a min and a max) instead
  /// of defining a FlexFit.
  ///
  /// ============================================================================
  /// Note from widget:
  ///
  /// {@macro RowToColumnRenderWidget}
  const FlexibleSometimesWidget.minMax({
    super.key,
    this.rowColumnCutoffWidth,
    this.maxWidthRow,
    this.flexV = 1,
    this.fitV,
    required super.child,
    this.debugLabel,
  }) : fitH = null,
       flexH = 1;

  /// Constructor to create [FlexibleSometimesWidget] that has a
  /// defines a FlexFit horizontally instead of the min/max approach
  ///
  /// ============================================================================
  /// Note from widget:
  ///
  /// {@macro RowToColumnRenderWidget}
  const FlexibleSometimesWidget.flexH({
    super.key,
    this.flexH = 1,
    required this.fitH,
    this.flexV = 1,
    this.fitV,
    required super.child,
    this.debugLabel,
  }) : rowColumnCutoffWidth = null,
       maxWidthRow = null;

  /// Constructor to create [FlexibleSometimesWidget] that lays out as a
  /// standard widget, not using FlexFit or the min/max approach
  ///
  /// ============================================================================
  /// Note from widget:
  ///
  /// {@macro RowToColumnRenderWidget}
  const FlexibleSometimesWidget.rigidH({
    super.key,
    this.flexV = 1,
    this.fitV,
    required super.child,
    this.debugLabel,
  }) : fitH = null,
       flexH = 1,
       rowColumnCutoffWidth = null,
       maxWidthRow = null;

  /// The flex value when this widget is laid out horizontally.  This is ignored
  /// if rowColumnCutoffWidth or maxWidthRow is set.
  final int flexH;

  /// The FlexFit setting when this widget is laid out horizontally.  This is
  /// ignored if rowColumnCutoffWidth or maxWidthRow is set.
  final FlexFit? fitH;

  /// The flex value when this widget is laid out vertically.  This is never
  /// ignored.
  final int flexV;

  /// The FlexFit setting when this widget is laid out vertically.  This is
  /// never ignored.
  final FlexFit? fitV;

  /// Theoretically, a manually set minimum width this widget needs before it
  /// triggers a column layout.  The widget could easily be laid out than this
  /// if it requests to be. Setting this causes flexH and fitH to be ignored.
  final double? rowColumnCutoffWidth;

  /// An artificial cap on the width of this widget when laid out in a row.
  /// Even if it asks to be more, it will not be allowed to be, when laid out in
  /// a row. Setting this causes flexH and fitH to be ignored.
  final double? maxWidthRow;

  /// A nullable string used in console printing of the render object to track
  /// which child is being handled at that time.  If omitted, the parent data
  /// object will use [key].
  final String? debugLabel;

  /// This method updates the parentData member of the passed renderObject
  /// according to this widget's values.  The [RenderObject] passed to this
  /// method is that created by this widget's child widget.  This method,
  /// however, is called by parent [RowToColumnRenderObject].
  @override
  void applyParentData(RenderObject renderObject) {
    // This is where the magic happens. This method is called automatically by
    // the framework.

    final RowToColumnRenderParentData parentData =
        renderObject.parentData as RowToColumnRenderParentData;

    bool needsLayout = false;

    if (parentData.rowColumnCutoffWidth != rowColumnCutoffWidth) {
      parentData.rowColumnCutoffWidth = rowColumnCutoffWidth;
      needsLayout = true;
    }

    if (parentData.maxWidthRow != maxWidthRow) {
      parentData.maxWidthRow = maxWidthRow;
      needsLayout = true;
    }

    if (parentData.flexH != flexH) {
      parentData.flexH = flexH;
      needsLayout = true;
    }

    if (parentData.fitH != fitH) {
      parentData.fitH = fitH;
      needsLayout = true;
    }
    if (parentData.flexV != flexV) {
      parentData.flexV = flexV;
      needsLayout = true;
    }

    if (parentData.fitV != fitV) {
      parentData.fitV = fitV;
      needsLayout = true;
    }

    String nonNullDebugLabel = debugLabel ?? key.toString();
    if (parentData.debugLabel != nonNullDebugLabel) {
      parentData.debugLabel = nonNullDebugLabel;
    }

    if (needsLayout) {
      final RenderObject targetParent = renderObject.parent!;
      targetParent.markNeedsLayout();
    }
  }

  // (Optional but highly recommended) This tells Flutter to throw a helpful
  // error if a developer tries to use this widget outside of your specific
  // custom MultiChildRenderObjectWidget.
  @override
  Type get debugTypicalAncestorWidgetClass => RowToColumnRenderWidget;
}

/// {@template RowToColumnDebugLabelWrapper}
///
/// Wrapper widget that adds a [debugLabel] to the parent data of its child
/// widget.
///
/// {@endtemplate}
class RowToColumnDebugLabelWrapper
    extends ParentDataWidget<RowToColumnRenderParentData> {
  /// {@macro RowToColumnDebugLabelWrapper}
  const RowToColumnDebugLabelWrapper({
    super.key,
    this.debugLabel,
    required super.child,
  });

  final String? debugLabel;

  @override
  void applyParentData(RenderObject renderObject) {
    if (!kDebugMode || (debugLabel == null && key == null)) return;
    final RowToColumnRenderParentData parentData =
        renderObject.parentData as RowToColumnRenderParentData;
    if (parentData.debugLabel != debugLabel) {
      parentData.debugLabel = debugLabel ?? key.toString();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => RowToColumnRenderWidget;
}

/// {@template RowToColumnRenderWidget}
///
/// A responsive layout widget that arranges its children horizontally like a
/// [Row] if sufficient width is available or stacks them vertically like a
/// [Column] otherwise.
///
/// Because of these two modes, this widget accepts separate
/// [MainAxisAlignment], [MainAxisSize], [CrossAxisAlignment], and spacing
/// parameters for both Row and Column layouts.
///
/// Standard [Flexible] and [Expanded] widgets will not behave as expected here.
/// Instead, wrap children in [FlexibleSometimesWidget] to configure per-axis
/// flexibility or width cutoffs.
///
/// ### Layout Process ([RowToColumnRenderObject.performLayout])
///
/// **1. Mode Selection (Row vs. Column)**
/// * Children are categorized horizontally into **rigid**, **flexible**
///   (loose/tight), and **min/max** (those with a `rowColumnCutoffWidth` or
///   `maxWidthRow`).
/// * The minimum required Row width is calculated by summing:
///   1. The intrinsic widths of all rigid children.
///   2. The `rowColumnCutoffWidth` of all min/max children.
///   3. Total `rowSpacing` across all children (flexible children are assumed
///      to take `0` width for this check).
/// * If this sum is `<= constraints.maxWidth`, it lays out as a **Row**;
///   otherwise, it falls back to a **Column**.
///
/// **2. Row Layout**
/// * The render object tests whether there is enough width for rigid children
///  *plus* the full desired widths of min/max children (each capped at its own
///  `maxWidthRow`):
/// * **Case A — Enough room for full min/max widths:**
///   * Rigid and min/max children keep their full desired widths.
///   * Any remaining width is distributed to flexible children proportionally
///     by `flexH`. If loose children exist, an iterative pass frees up unused
///     space from any of them that hit their intrinsic max width and
///     redistributes it to the remaining flexible children.  **This is
///     different from the layout alogrithm in Row, which does not
///     redistribute any space freed up by loose children hitting their max
///     intrinsic widths.
///   * Children are positioned along the X-axis using `rowMainAxisAlignment`
///     (or `start` if `MainAxisSize.min` or `Expanded` children consume all
///     space).
/// * **Case B — Tight squeeze (between minimum cutoffs and desired maxes):**
///   * Flexible children are starved (`0` width), and rigid children keep their
///     intrinsic widths.
///   * Remaining width is divided among min/max children via a water-filling
///     algorithm (`allocateWidth`): min/max children are sorted by desired
///     width ascending. Smaller children that fit within an equal share get
///     their full desired width, and whatever width remains is split equally
///     among the larger, capped children.
///   * Because all available width is consumed, `rowMainAxisAlignment` defaults
///     to `start`.
///
/// **3. Column Layout**
/// * `min/max` horizontal rules are ignored; children are re-categorized
///   vertically into **rigid** and **flexible** (`flexV` / `fitV`).
/// * Rigid children are laid out first with unbounded height, and remaining
///   height is distributed to flexible children.  Like the row layout above,
///   this differs slightly with the layout algorithm in [Column] because if any
///   loose children hit their maximum intrinsic height, any additional height
///   is further distributed to Expanded children or loose children that have
///   *not* yet hit their maximum intrinsic height.
/// * Children are positioned along the Y-axis using `columnMainAxisAlignment`.
///
/// {@endtemplate}
class RowToColumnRenderWidget extends MultiChildRenderObjectWidget {
  /// {@macro RowToColumnRenderWidget}
  const RowToColumnRenderWidget({
    super.key,
    this.rowMainAxisAlignment = MainAxisAlignment.start,
    this.rowMainAxisSize = MainAxisSize.max,
    this.rowCrossAxisAlignment = CrossAxisAlignment.start,
    this.columnMainAxisAlignment = MainAxisAlignment.start,
    this.columnMainAxisSize = MainAxisSize.max,
    this.columnCrossAxisAlignment = CrossAxisAlignment.start,
    this.rowSpacing = 0,
    this.columnSpacing = 0,
    super.children,
  });

  /// [MainAxisAlignment] to use if laying out as a [Row].  See also
  /// [Row.mainAxisAlignment]
  final MainAxisAlignment rowMainAxisAlignment;

  /// [MainAxisSize] to use if laying out as a [Row].  See also
  /// [Row.mainAxisSize]
  final MainAxisSize rowMainAxisSize;

  /// [CrossAxisAlignment] to use if laying out as a [Row].  See also
  /// [Row.crossAxisAlignment]
  final CrossAxisAlignment rowCrossAxisAlignment;

  /// [MainAxisAlignment] to use if laying out as a [Column].  See also
  /// [Column.mainAxisAlignment]
  final MainAxisAlignment columnMainAxisAlignment;

  /// [MainAxisSize] to use if laying out as a [Column].  See also
  /// [Column.mainAxisSize]
  final MainAxisSize columnMainAxisSize;

  /// [CrossAxisAlignment] to use if laying out as a [Column].  See also
  /// [Column.crossAxisAlignment]
  final CrossAxisAlignment columnCrossAxisAlignment;

  /// [double] to use if laying out as a [Row].  See also [Row.spacing]
  final double rowSpacing;

  /// [double] to use if laying out as a [Column].  See also [Column.spacing]
  final double columnSpacing;

  @override
  RowToColumnRenderObject createRenderObject(BuildContext context) {
    if (kDebugMode) {
      print(
        '$key: Running RowToColumnRenderWidget.creatRenderObject for key: $key',
      );
    }
    return RowToColumnRenderObject(
      rowMainAxisAlignment: rowMainAxisAlignment,
      rowMainAxisSize: rowMainAxisSize,
      rowCrossAxisAlignment: rowCrossAxisAlignment,
      columnMainAxisAlignment: columnMainAxisAlignment,
      columnMainAxisSize: columnMainAxisSize,
      columnCrossAxisAlignment: columnCrossAxisAlignment,
      rowSpacing: rowSpacing,
      columnSpacing: columnSpacing,
      keyText: key.toString(),
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RowToColumnRenderObject renderObject,
  ) {
    if (kDebugMode) {
      print('$key: Running RowToColumnRenderWidget.updateRenderObject');
    }
    renderObject
      ..rowMainAxisAlignment = rowMainAxisAlignment
      ..rowMainAxisSize = rowMainAxisSize
      ..rowCrossAxisAlignment = rowCrossAxisAlignment
      ..columnMainAxisAlignment = columnMainAxisAlignment
      ..columnMainAxisSize = columnMainAxisSize
      ..columnCrossAxisAlignment = columnCrossAxisAlignment
      ..rowSpacing = rowSpacing
      ..columnSpacing = columnSpacing
      ..keyText = key.toString();
  }
}

/// {@template RowToColumnRenderParentData}
///
/// Customized version of [FlexParentData] that is intended to be used for
/// children of [RowToColumnRenderWidget].  See [FlexibleSometimesWidget] for
/// definitions of parameters.
///
/// Note that this class has overriden setters that handle the occurence when
/// Flexible or Expanded widgets set their flex or fit values.
///
/// {@endtemplate}
class RowToColumnRenderParentData extends FlexParentData {
  /// {@macro RowToColumnRenderParentData}
  RowToColumnRenderParentData({
    this.flexV = 0,
    this.fitV,
    this.flexH = 0,
    this.fitH,
    double? rowColumnCutoffWidth,
    double? maxWidthRow,
    this.debugLabel,
  }) : _rowColumnCutoffWidth = rowColumnCutoffWidth ?? 0,
       _maxWidthRow = maxWidthRow ?? double.infinity;

  int flexV;
  FlexFit? fitV;
  int flexH;
  FlexFit? fitH;
  double _rowColumnCutoffWidth;
  double _maxWidthRow;
  String? debugLabel;

  double get maxWidthRow => _maxWidthRow;
  set maxWidthRow(double? value) {
    if (value == _maxWidthRow) return;
    _maxWidthRow = value ?? double.infinity;
  }

  double get rowColumnCutoffWidth => _rowColumnCutoffWidth;
  set rowColumnCutoffWidth(double? value) {
    if (value == _rowColumnCutoffWidth) return;
    _rowColumnCutoffWidth = value ?? 0;
  }

  // Intercept the Expanded widget writing to 'flex'
  @override
  set flex(int? value) {
    super.flex = value;
    flexH = value ?? 0;
    flexV = value ?? 0;
  }

  // Intercept the Expanded widget writing to 'fit'
  @override
  set fit(FlexFit? value) {
    super.fit = value;
    fitH = value;
    fitV = value;
  }
}

/// {@template RowToColumnRenderObject}
///
/// Render Object configured by [RowToColumnRenderWidget].  All parameters
/// passed directly, or nearly so, from that widget.
///
///
/// {@endtemplate}
/// ============================================================================
/// Note from widget:
///
/// {@macro RowToColumnRenderWidget}
class RowToColumnRenderObject extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, RowToColumnRenderParentData>,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          RowToColumnRenderParentData
        > {
  /// {@macro RowToColumnRenderObject}
  RowToColumnRenderObject({
    required this._rowMainAxisAlignment,
    required this._rowMainAxisSize,
    required this._rowCrossAxisAlignment,
    required this._columnMainAxisAlignment,
    required this._columnMainAxisSize,
    required this._columnCrossAxisAlignment,
    required this._rowSpacing,
    required this._columnSpacing,
    this.keyText,
  });

  /// The key of the widget passed as a string.  This is for tracking/debugging
  /// purposes only.
  String? keyText;

  BoxConstraints? _prevConstraints;
  int? _prevFrame;
  int _passInFrame = 0;
  int? _prevChildCount;
  bool _forceNextLayoutLog = false;

  MainAxisAlignment _rowMainAxisAlignment;
  MainAxisAlignment get rowMainAxisAlignment => _rowMainAxisAlignment;
  set rowMainAxisAlignment(MainAxisAlignment value) {
    _rowMainAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisSize _rowMainAxisSize;
  MainAxisSize get rowMainAxisSize => _rowMainAxisSize;
  set rowMainAxisSize(MainAxisSize value) {
    _rowMainAxisSize = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _rowCrossAxisAlignment;
  CrossAxisAlignment get rowCrossAxisAlignment => _rowCrossAxisAlignment;
  set rowCrossAxisAlignment(CrossAxisAlignment value) {
    _rowCrossAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisAlignment _columnMainAxisAlignment;
  MainAxisAlignment get columnMainAxisAlignment => _columnMainAxisAlignment;
  set columnMainAxisAlignment(MainAxisAlignment value) {
    _columnMainAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisSize _columnMainAxisSize;
  MainAxisSize get columnMainAxisSize => _columnMainAxisSize;
  set columnMainAxisSize(MainAxisSize value) {
    _columnMainAxisSize = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _columnCrossAxisAlignment;
  CrossAxisAlignment get columnCrossAxisAlignment => _columnCrossAxisAlignment;
  set columnCrossAxisAlignment(CrossAxisAlignment value) {
    _columnCrossAxisAlignment = value;
    markNeedsLayout();
  }

  double _rowSpacing;
  double get rowSpacing => _rowSpacing;
  set rowSpacing(double value) {
    _rowSpacing = value;
    markNeedsLayout();
  }

  double _columnSpacing;
  double get columnSpacing => _columnSpacing;
  set columnSpacing(double value) {
    _columnSpacing = value;
    markNeedsLayout();
  }

  /// This method is critical.  This makes sure that any child of this render
  /// object whose ParentData is not already a RowToColumnParentData becomes one
  /// now.  I have already made sure
  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! RowToColumnRenderParentData) {
      child.parentData = RowToColumnRenderParentData();
    }
  }

  /// For notes on this method, see [RowToColumnRenderWidget]
  @override
  void performLayout() {
    final int currentFrame = LayoutFrameTracker.frame;
    if (_prevFrame != currentFrame) {
      _prevFrame = currentFrame;
      _passInFrame = 0;
    } else {
      _passInFrame++;
    }

    if (kDebugMode) {
      print(
        '$keyText: starting performLayout for RowToColumnRenderObject, '
        'maxWidth: ${constraints.maxWidth}, minWidth: ${constraints.minWidth}, '
        'Constraints: $constraints, Attached: $attached, Parent data '
        'dirty/null: ${parentData == null}, f: $currentFrame, p: $_passInFrame',
      );
    }

    final bool constraintsChanged = _prevConstraints != constraints;
    final int childCount = getChildrenAsList().length;
    final bool childCountChanged =
        _prevChildCount != null && _prevChildCount != childCount;
    final bool forced = _forceNextLayoutLog;
    _forceNextLayoutLog = false;

    final bool shouldPrintDetailed =
        kDebugMode &&
        (forced ||
            constraintsChanged ||
            childCountChanged ||
            _passInFrame == 0);

    if (shouldPrintDetailed) {
      print(
        '$keyText: f=$currentFrame, p=$_passInFrame, '
        'constraints: $_prevConstraints -> $constraints, '
        'childCount: $_prevChildCount -> $childCount, '
        'forced: $forced',
      );
    } else if (kDebugMode) {
      print('$keyText: shouldPrintDetailed: false');
    }

    _prevConstraints = constraints;
    _prevChildCount = childCount;

    RenderBox? child = firstChild;
    int totalFlexH = 0;

    // Lists to keep track of who is who / These children are laid out simply
    //and directly.
    List<RenderBox> rigidHChildren = [];

    /// These children are flexible with flexfit loose when in a row layout.
    List<RenderBox> looseHChildren = [];

    /// These children are flexible with flexfit expanded when in a row layout.
    List<RenderBox> expandedHChildren = [];

    /// These children are flexible when in a row layout.
    List<RenderBox> flexibleHChildren() => [
      ...looseHChildren,
      ...expandedHChildren,
    ];

    /// These children have either a rowColumnCutoffWidth or a maxWidthRow.  A
    /// rowColumnCutoffWidth is a minimum width that, if they are only allowed
    /// less width, they force this Render object to layout as a column.  A
    /// maxWidthRow defines that max width this child should be allowed to have
    /// regardless of how much is available.
    List<RenderBox> minMaxHChildren = [];

    // Group children by whether flexible
    while (child != null) {
      final RowToColumnRenderParentData childParentData =
          child.parentData as RowToColumnRenderParentData;
      if (shouldPrintDetailed) {
        print(
          '$keyText: categorizing a child at the start.  Child data: '
          'child debugLabel: ${childParentData.debugLabel}, '
          'childParentData.fitH: ${childParentData.fitH}, childParentData.flexH: ${childParentData.flexH}.',
        );
      }
      if (childParentData.rowColumnCutoffWidth > 0 ||
          childParentData.maxWidthRow < double.infinity) {
        minMaxHChildren.add(child);
      } else if (childParentData.fitH == FlexFit.loose &&
          childParentData.flexH > 0) {
        // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
        looseHChildren.add(child);
        totalFlexH += childParentData.flexH;
      } else if (childParentData.fitH == FlexFit.tight &&
          childParentData.flexH > 0) {
        // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
        expandedHChildren.add(child);
        totalFlexH += childParentData.flexH;
      } else {
        // This child is rigid. It is safe to use unbounded constraints.
        rigidHChildren.add(child);
      }
      child = childParentData.nextSibling;
    }

    final int qtyAllChildren =
        rigidHChildren.length +
        minMaxHChildren.length +
        flexibleHChildren().length;

    double Function(double height, double rowLargestChildHeight) calcY;
    final double rowChildMinHeight;

    switch (rowCrossAxisAlignment) {
      case CrossAxisAlignment.start:
        calcY = (double height, double rowLargestChildHeight) => 0;
        rowChildMinHeight = 0;
        break;
      case CrossAxisAlignment.stretch:
        calcY = (double height, double rowLargestChildHeight) => 0;
        rowChildMinHeight = constraints.maxHeight;
        break;
      case CrossAxisAlignment.end:
        calcY = (double height, double rowLargestChildHeight) =>
            rowLargestChildHeight - height;
        rowChildMinHeight = 0;
        break;
      case CrossAxisAlignment.center:
      case CrossAxisAlignment.baseline:
        rowChildMinHeight = 0;
        calcY = (double height, double rowLargestChildHeight) =>
            (rowLargestChildHeight - height) / 2;
        break;
    }

    /// This is the smallest total parent width that would allow this to be laid
    /// out as a row.
    double minRowWidthRequiredByAllChildren = 0;

    if (shouldPrintDetailed) {
      print(
        '$keyText: first step after categorizing children is to lay out minMaxChildren with given cutoff row width and rigid children to determine if it can be a row',
      );
    }

    /// Decide if row or column by laying out min/max Children and rigid
    /// children.   Loose and Expanded children are allowed to be given zero
    /// width.
    for (final RenderBox child in minMaxHChildren) {
      if (shouldPrintDetailed) {
        print(
          '$keyText: getting rowColumnCutoffWidth for minmax child, child '
          'debugLabel: '
          '${(child.parentData as RowToColumnRenderParentData).debugLabel}, ',
        );
      }
      final RowToColumnRenderParentData childParentData =
          child.parentData as RowToColumnRenderParentData;
      minRowWidthRequiredByAllChildren += childParentData.rowColumnCutoffWidth;
    }

    for (final RenderBox child in rigidHChildren) {
      if (shouldPrintDetailed) {
        print(
          '$keyText: beginning to lay out a rigid child, child debugLabel: ${(child.parentData as RowToColumnRenderParentData).debugLabel}, ',
        );
      }
      child.layout(
        BoxConstraints(
          minWidth: 0,
          maxWidth: double.infinity,
          minHeight: rowChildMinHeight,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      minRowWidthRequiredByAllChildren += child.size.width;
    }

    minRowWidthRequiredByAllChildren += rowSpacing * (qtyAllChildren - 1);

    if (shouldPrintDetailed) {
      print(
        '$keyText: calculated minRowWidth: $minRowWidthRequiredByAllChildren, '
        'and constraints.maxWidth: $constraints.maxWidth, and anyFlexible: '
        '${flexibleHChildren().isNotEmpty}',
      );
    }

    MainAxisSize effectiveRowMainAxisSize =
        rowMainAxisSize; // Move this into the if statements for better clarity

    if (minRowWidthRequiredByAllChildren <= constraints.maxWidth) {
      // layout as a row

      if (shouldPrintDetailed) {
        print(
          '$keyText, going to lay out as a row because '
          'minRowWidthRequiredByAllChildren <= constraints.maxWidth',
        );
      }

      double takenWidth = 0; // This value tracks how much width is used by children and then is used in layout out their x locations.

      // Now that we know it will be a row, check for row-specific throw
      // conditions
      if (expandedHChildren.isNotEmpty) {
        effectiveRowMainAxisSize = MainAxisSize.max;
        if (constraints.maxWidth.isInfinite) {
          throw 'RowToColumnRenderObject is trying to be a row but was given inifinite width also given at least one expanded child';
        }
      } else if (constraints.maxWidth.isInfinite) {
        effectiveRowMainAxisSize = MainAxisSize.min;
      }
      if (rowCrossAxisAlignment == CrossAxisAlignment.stretch &&
          constraints.maxHeight.isInfinite) {
        throw 'RowToColumnRenderOject is trying to be a row but given infinite maxHeight and rowCrossAxisAlingment of stretch and is trying to lay out as a row.  This is not possible.';
      }

      /// Figure out situation of width, compared to minMax children's
      /// preferences, for instance.
      double rowWidthRequestedByRigidAndMinMaxChildren = 0;

      if (shouldPrintDetailed) {
        print(
          '$keyText: now we need to know if there is enough width for all '
          'minMaxChildren to get their desired widths.  So, we will lay them '
          'each out as big as thier self-imposed maxRowWidth is to see what '
          'they actually WANT to be.  Then, we will check that against the '
          'space we have.',
        );
      }

      for (final RenderBox child in minMaxHChildren) {
        if (shouldPrintDetailed) {
          print(
            '$keyText: laying out a minMaxChild with min at '
            'rowColumnCutoffWidth and max at maxWidthRow, child debugLabel: ${(child.parentData as RowToColumnRenderParentData).debugLabel}, ',
          );
        }
        final RowToColumnRenderParentData childParentData =
            child.parentData as RowToColumnRenderParentData;
        child.layout(
          BoxConstraints(
            minWidth: childParentData.rowColumnCutoffWidth,
            maxWidth: childParentData.maxWidthRow,
            minHeight: rowChildMinHeight,
            maxHeight: constraints.maxHeight,
          ),
          parentUsesSize: true,
        );
        rowWidthRequestedByRigidAndMinMaxChildren += child.size.width;
      }

      double rowLargestChildHeight = 0;
      final double renderObjectWidth;

      for (final RenderBox child in rigidHChildren) {
        rowWidthRequestedByRigidAndMinMaxChildren += child.size.width;
        rowLargestChildHeight = max(rowLargestChildHeight, child.size.height);
      }

      rowWidthRequestedByRigidAndMinMaxChildren +=
          rowSpacing * (qtyAllChildren - 1);

      final bool minMaxHChildrenGetRequestedWidths =
          rowWidthRequestedByRigidAndMinMaxChildren <= constraints.maxWidth;

      MainAxisAlignment effectiveRowMainAxisAlignment = rowMainAxisAlignment;

      if (shouldPrintDetailed) {
        print(
          '$keyText: minMaxHChildrenGetRequestedWidths: '
          '$minMaxHChildrenGetRequestedWidths, '
          'rowWidthRequestedByRigidAndMinMaxChildren: '
          '$rowWidthRequestedByRigidAndMinMaxChildren',
        );
      }

      if (minMaxHChildrenGetRequestedWidths) {
        /// There is enough available width for minmax children to get their
        /// full requested widths.  They will get exactly that and not be forced
        /// bigger. Any extra width will therefore need to be allocated to
        /// flexible and/or expanded children, if they exist.

        for (final child in minMaxHChildren) {
          rowLargestChildHeight = max(rowLargestChildHeight, child.size.height);
        }

        if (effectiveRowMainAxisSize == MainAxisSize.min) {
          /// Since effectiveRowMainAxisSize is min, we know that there are NO
          /// Expanded children.  There still could be flexible loose children,
          /// however.  If they are able to reach their desired widths, then
          /// they function like non-flexible children. We also know that, if
          /// maxWidth was finite and MainAxisSize.max, MainAxisSize would have
          /// been forced to become min.

          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisSize: $effectiveRowMainAxisSize, now inside .min.  takenWidth will be set equal to rowWidthRequestedByRigidAndMinMaxChildren.  If there are looseHChildren, they will be laid out and their widths added to it.  If not, takenWidth is done.',
            );
          }

          effectiveRowMainAxisAlignment = MainAxisAlignment
              .start; // Since MainAxisSize.min, MainAxisAlignment becomes moot.

          takenWidth = rowWidthRequestedByRigidAndMinMaxChildren;

          if (looseHChildren.isNotEmpty) {
            if (shouldPrintDetailed) {
              print(
                '$keyText: looseHChildren.isNotEmpty: $looseHChildren.isNotEmpty, looseHChildren.isNotEmpty found to be true',
              );
            }
            if (takenWidth < constraints.maxWidth) {
              if (shouldPrintDetailed) {
                print(
                  '$keyText: after laying our rigid children, and given MainAxisSize.min, there is remaining width allocatable to loose children',
                );
              }
              List<RenderBox> flexibleHChildrenRequiringLayout =
                  flexibleHChildren();
              int nextIterationTotalFlexH = totalFlexH;
              int thisIterationTotalFlexH = 0;

              /// During this loop, thisIterationTotalFlexH tracks the sum of
              /// flex values for children that have not yet hit a maximum in
              /// previous iterations.  nextIterationTotalFlexH keeps a running
              /// tally of children who, after this iteration still have not hit
              /// their max.  These values will be different at the end of an
              /// iteration if and only if at least one child hits its maximum.
              /// If that doesn't happen during an iteration, you can stop
              /// looping because nothing will change any more.
              while (flexibleHChildrenRequiringLayout.isNotEmpty &&
                  thisIterationTotalFlexH != nextIterationTotalFlexH) {
                thisIterationTotalFlexH = nextIterationTotalFlexH;
                nextIterationTotalFlexH = 0;
                double remainingWidth = max(
                  0,
                  constraints.maxWidth - takenWidth,
                );
                double widthPerFlex =
                    remainingWidth / max(thisIterationTotalFlexH, 1);
                for (final RenderBox child in [
                  ...flexibleHChildrenRequiringLayout,
                ]) {
                  final RowToColumnRenderParentData childParentData =
                      child.parentData as RowToColumnRenderParentData;
                  final double maxWidthThisChild =
                      widthPerFlex * childParentData.flexH;
                  child.layout(
                    BoxConstraints(
                      minWidth: 0,
                      maxWidth: maxWidthThisChild,
                      minHeight: rowChildMinHeight,
                      maxHeight: constraints.maxHeight,
                    ),
                    parentUsesSize: true,
                  );
                  if (child.size.width < maxWidthThisChild) {
                    flexibleHChildrenRequiringLayout.remove(child);
                    takenWidth += child.size.width;
                    rowLargestChildHeight = max(
                      rowLargestChildHeight,
                      child.size.height,
                    );
                  } else {
                    nextIterationTotalFlexH += childParentData.flexH;
                  }
                }
              }
              for (final RenderBox child in flexibleHChildrenRequiringLayout) {
                takenWidth += child.size.width;
                rowLargestChildHeight = max(
                  rowLargestChildHeight,
                  child.size.height,
                );
              }
              if (shouldPrintDetailed) {
                print(
                  '$keyText: finished laying out flexible loose children.  now, takenWidth: $takenWidth',
                );
              }
            } else {
              if (shouldPrintDetailed) {
                print(
                  '$keyText: after laying our rigid children, there is no space left for flexible loose children.  They will now be laid out with 0 width.',
                );
              }
              for (final RenderBox child in looseHChildren) {
                child.layout(
                  BoxConstraints(
                    minWidth: 0,
                    maxWidth: 0,
                    minHeight: rowChildMinHeight,
                    maxHeight: constraints.maxHeight,
                  ),
                  parentUsesSize: true,
                );
                rowLargestChildHeight = max(
                  rowLargestChildHeight,
                  child.size.height,
                );
              }
            }
          } else {
            if (shouldPrintDetailed) {
              print('$keyText: no looseHChildren found');
            }
          }

          if (shouldPrintDetailed) {
            print(
              '$keyText: takenWidth: $takenWidth, rowLargestChildHeight: $rowLargestChildHeight',
            );
          }

          renderObjectWidth = takenWidth;

          size = constraints.constrainDimensions(
            renderObjectWidth,
            rowLargestChildHeight,
          );

          if (shouldPrintDetailed) {
            print('$keyText: size: $size');
          }
        } else {
          // effectiveMainAxisSize is max

          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveMainAxisSize is max, effectiveRowMainAxisSize: $effectiveRowMainAxisSize.  This means that there COULD be expanded children and that contraints.maxWidth CANNOT be infinite',
            );
          }

          // There is enough available width for minmax children to get their
          // full requested widths and there may be additional space available.
          // All of that additional space, if available, will be given to the
          // flexible children, if they exist.  The minmax children will not be
          // forced bigger.  Since MainAxisSize.max, we know maxWidth is finite.

          renderObjectWidth = constraints.maxWidth;
          takenWidth = rowWidthRequestedByRigidAndMinMaxChildren;
          if (shouldPrintDetailed) {
            print(
              '$keyText: before checking for flexible children, takenWidth: $takenWidth and renderObjectWidth/constraints.maxWidth: $renderObjectWidth',
            );
          }
          if (flexibleHChildren().isNotEmpty) {
            if (shouldPrintDetailed) {
              print(
                '$keyText: flexibleHChildren is NOT empty.  Since rigid and minMax children were already laid out and get their entire desired widths, we will no just lay out the flexible children with the algorithm',
              );
            }

            if (takenWidth < constraints.maxWidth) {
              if (shouldPrintDetailed) {
                print(
                  '$keyText: after laying out rigid children, and given MainAxisSize.max, there is remaining width allocatable to flexbile children',
                );
              }
              if (looseHChildren.isNotEmpty) {
                if (shouldPrintDetailed) {
                  print(
                    '$keyText: there are more than zero loose children, so the full looping algorithm must be used',
                  );
                }
                List<RenderBox> flexibleHChildrenRequiringLayout =
                    flexibleHChildren();
                int nextIterationTotalFlexH = totalFlexH;
                int thisIterationTotalFlexH = 0;

                /// During this loop, thisIterationTotalFlexH tracks the sum of
                /// flex values for children that have not yet hit a maximum in
                /// previous iterations.  nextIterationTotalFlexH keeps a
                /// running tally of children who, after this iteration still
                /// have not hit their max.  These values will be different at
                /// the end of an iteration if and only if at least one child
                /// hits its maximum.  If that doesn't happen during an
                /// iteration, you can stop looping because nothing will change
                /// any more.
                while (flexibleHChildrenRequiringLayout.isNotEmpty &&
                    thisIterationTotalFlexH != nextIterationTotalFlexH) {
                  thisIterationTotalFlexH = nextIterationTotalFlexH;
                  nextIterationTotalFlexH = 0;
                  double remainingWidth = max(
                    0,
                    constraints.maxWidth - takenWidth,
                  );
                  double widthPerFlex =
                      remainingWidth / max(thisIterationTotalFlexH, 1);
                  for (final RenderBox child in [
                    ...flexibleHChildrenRequiringLayout,
                  ]) {
                    final RowToColumnRenderParentData childParentData =
                        child.parentData as RowToColumnRenderParentData;
                    final double maxWidthThisChild =
                        widthPerFlex * childParentData.flexH;
                    child.layout(
                      BoxConstraints(
                        minWidth: childParentData.fitH == FlexFit.loose
                            ? 0
                            : maxWidthThisChild,
                        maxWidth: maxWidthThisChild,
                        minHeight: rowChildMinHeight,
                        maxHeight: constraints.maxHeight,
                      ),
                      parentUsesSize: true,
                    );
                    if (childParentData.fitH == FlexFit.loose &&
                        child.size.width < maxWidthThisChild) {
                      flexibleHChildrenRequiringLayout.remove(child);
                      takenWidth += child.size.width;
                      rowLargestChildHeight = max(
                        rowLargestChildHeight,
                        child.size.height,
                      );
                    } else {
                      nextIterationTotalFlexH += childParentData.flexH;
                    }
                  }
                }
                for (final RenderBox child
                    in flexibleHChildrenRequiringLayout) {
                  takenWidth += child.size.width;
                  rowLargestChildHeight = max(
                    rowLargestChildHeight,
                    child.size.height,
                  );
                }
              } else {
                if (shouldPrintDetailed) {
                  print(
                    '$keyText: there are no loose children, only expanded, so the looping algorithm is not necessary',
                  );
                }
                final double remainingWidth = max(
                  0,
                  constraints.maxWidth - takenWidth,
                );
                final double widthPerFlex = remainingWidth / max(totalFlexH, 1);
                for (final RenderBox child in expandedHChildren) {
                  final RowToColumnRenderParentData childParentData =
                      child.parentData as RowToColumnRenderParentData;
                  final double widthThisChild =
                      widthPerFlex * childParentData.flexH;
                  child.layout(
                    BoxConstraints(
                      minWidth: 0,
                      maxWidth: widthThisChild,
                      minHeight: rowChildMinHeight,
                      maxHeight: constraints.maxHeight,
                    ),
                    parentUsesSize: true,
                  );
                  takenWidth += child.size.height;
                  rowLargestChildHeight = max(
                    rowLargestChildHeight,
                    child.size.height,
                  );
                }
              }
            } else {
              if (shouldPrintDetailed) {
                print(
                  '$keyText: after laying out rigid children, there is no space left for flexible children.  They will now be laid out with 0 width.',
                );
              }
              for (final RenderBox child in flexibleHChildren()) {
                child.layout(
                  BoxConstraints(
                    minWidth: 0,
                    maxWidth: 0,
                    minHeight: rowChildMinHeight,
                    maxHeight: constraints.maxHeight,
                  ),
                  parentUsesSize: true,
                );
                rowLargestChildHeight = max(
                  rowLargestChildHeight,
                  child.size.height,
                );
              }
            }
            if (shouldPrintDetailed) {
              print(
                '$keyText: finished laying out flexible children.  Now takenWidth: $takenWidth',
              );
            }
          } else {
            if (shouldPrintDetailed) {
              print(
                '$keyText: flexibleHChildren IS EMPTY.  Since rigid and minMax children were already laid out and get to have their entire width, no more layouts required.',
              );
            }
          }

          size = constraints.constrainDimensions(
            renderObjectWidth,
            rowLargestChildHeight,
          );
          if (shouldPrintDetailed) {
            print('$keyText: size: $size');
          }
        }
      } else {
        // Since there is NOT enough room for ALL the minmax children to get
        // their requested widths, they will each get the same amount or their
        // own requesated amount, whichever is smaller.  This RenderObject will
        // take the entire contraints.maxWidth, which means that MainAxisSize
        // has become irrelevant.  I do still need to layout the flex children,
        // if they exist, but give them 0 width.  Their height could still
        // impact the other children's location and if
        // CrossAxisAlignment.stretch, size.

        if (shouldPrintDetailed) {
          print(
            '$keyText: there is NOT enough width for the minMaxChildren to get their full widths.  They will split up the available width, but flexible children will get 0 width.  This also means that effectiveRowMainAxisAlignment becomes start no matter what',
          );
        }

        effectiveRowMainAxisAlignment = MainAxisAlignment.start;
        renderObjectWidth = constraints.maxWidth;
        takenWidth =
            (rigidHChildren.map((e) => e.size.width)).sum +
            rowSpacing * (qtyAllChildren - 1);

        final MinMaxChildConfigList listMinMaxChildConfigInfo =
            MinMaxChildConfigList.fromRenderBoxes(
              renderBoxes: minMaxHChildren,
              constraints: constraints,
              rowChildMinHeight: rowChildMinHeight,
            );

        // Using map objects set up above, determine current scenario using
        // maxWidth.  This step actually decides what width each minMaxChild
        //will get, but it doesn't lay it out.
        final List<MinMaxChildConfigItemFinalized>
        listMinMaxChildConfigItemFinalized = listMinMaxChildConfigInfo
            .allocateWidth(constraints.maxWidth - takenWidth);

        // Given current scenario, layout minMaxChildren such that those below
        // the threshold get their full requested width and those above it
        // equally split what remains
        for (final MinMaxChildConfigItemFinalized minMaxChildConfigItemFinalized
            in listMinMaxChildConfigItemFinalized) {
          final RenderBox child =
              minMaxChildConfigItemFinalized.minMaxChildTableItem.child;
          if (minMaxChildConfigItemFinalized.couldTakeMore) {
            child.layout(
              BoxConstraints(
                minWidth: minMaxChildConfigItemFinalized.finalWidth,
                maxWidth: minMaxChildConfigItemFinalized.finalWidth,
                minHeight: rowChildMinHeight,
                maxHeight: constraints.maxHeight,
              ),
              parentUsesSize: true,
            );
            takenWidth += child.size.width;
            rowLargestChildHeight = max(
              rowLargestChildHeight,
              child.size.height,
            );
          } else {
            // No need to layout since child already was laid out with its
            // intrinsic desired width
            rowLargestChildHeight = max(
              rowLargestChildHeight,
              child.size.height,
            );
            takenWidth += child.size.width;
          }
        }

        // Now lay out flexible children with zero width.
        for (final RenderBox child in flexibleHChildren()) {
          child.layout(
            BoxConstraints(
              minWidth: 0,
              maxWidth: 0,
              minHeight: rowChildMinHeight,
              maxHeight: constraints.maxHeight,
            ),
            parentUsesSize: true,
          );

          rowLargestChildHeight = max(rowLargestChildHeight, child.size.height);
        }

        if (shouldPrintDetailed) {
          print(
            '$keyText: now finished allocating widths to minMaxChildren, laying them out, and laying out any flexible children with 0 width, takenWidth should be the same as renderObjectWidth and constraints.maxWidth, takenWidth: $takenWidth, renderObjectWidth: $renderObjectWidth, constraints.maxWidth: ${constraints.maxWidth}',
          );
        }

        size = constraints.constrainDimensions(
          renderObjectWidth,
          rowLargestChildHeight,
        );
      }

      /// Now that all children have a set size (particularly width), proceed by
      /// setting offsets. If takenWidth greater than or equal to
      /// constraints.maxWidth, there is no extra space to allocate to children,
      /// and the code for any RowMainAxisAlignment would yield the same,
      /// correct results.  For simplicity, we force it to use
      /// MainAxisAlignment.start

      if (takenWidth >= renderObjectWidth || expandedHChildren.isNotEmpty) {
        effectiveRowMainAxisAlignment = MainAxisAlignment.start;
      }

      if (shouldPrintDetailed) {
        print(
          '$keyText: about to start setting offsets.  rowMainAxisAlignment: $rowMainAxisAlignment, effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
        );
      }

      double runningDx = 0;
      switch (effectiveRowMainAxisAlignment) {
        case MainAxisAlignment.start:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDx += child.size.width + rowSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.end:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = lastChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            runningDx += child.size.width;
            childParentData.offset = Offset(
              renderObjectWidth - runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDx += rowSpacing;
            child = childParentData.previousSibling;
          }
          break;
        case MainAxisAlignment.center:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          runningDx = (renderObjectWidth - takenWidth) / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDx += child.size.width + rowSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceBetween:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectWidth - takenWidth) / (qtyAllChildren - 1);
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDx += child.size.width + rowSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceAround:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectWidth - takenWidth) / (qtyAllChildren);
          runningDx += nominalSpaceAllocation / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDx += child.size.width + rowSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceEvenly:
          // There cannot be any expanded children MainAxisSize must be max
          // There may be flexible loose children, but they have acheieved their
          // full intrinsic width
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveRowMainAxisAlignment: $effectiveRowMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectWidth - takenWidth) / (qtyAllChildren + 1);
          runningDx += nominalSpaceAllocation;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              runningDx,
              calcY(child.size.height, rowLargestChildHeight),
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDx += child.size.width + rowSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
      }
      if (shouldPrintDetailed) {
        print(
          '$keyText: just finished setting offsets, and now finished performLayout, as a row',
        );
      }
    } else {
      /// layout as column

      if (shouldPrintDetailed) {
        print('$keyText: beginning to layout as a column');
      }

      MainAxisSize effectiveColumnMainAxisSize = columnMainAxisSize;

      RenderBox? child = firstChild;
      int totalFlexV = 0;

      // Lists to keep track of who is who
      List<RenderBox> rigidVChildren = [];
      List<RenderBox> looseVChildren = [];
      List<RenderBox> expandedVChildren = [];
      List<RenderBox> flexibleVChildren() => [
        ...looseVChildren,
        ...expandedVChildren,
      ];

      // IT SEEMS LIKE, ONCE WE MOVE TO COLUMN, MINMAXHCHILDREN ARE TREATED
      // IDENTICALLY TO EXPANDED OR LOOSE CHILDREN.  SOMETHING FEELS WEIRD ABOUT
      // THAT.

      if (shouldPrintDetailed) {
        print('$keyText: the first step is to categorize children');
      }

      // Group children by whether flexible
      while (child != null) {
        final RowToColumnRenderParentData childParentData =
            child.parentData as RowToColumnRenderParentData;

        if (childParentData.fitV == FlexFit.loose &&
            childParentData.flexV > 0) {
          // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
          looseVChildren.add(child);
          totalFlexV += childParentData.flexV;
        } else if (childParentData.fitV == FlexFit.tight &&
            childParentData.flexV > 0) {
          // This child is wrapped in Expanded/Flexible. DO NOT lay it out yet.
          expandedVChildren.add(child);
          totalFlexV += childParentData.flexV;
        } else {
          // This child is rigid. It is safe to use unbounded constraints.
          rigidVChildren.add(child);
        }
        child = childParentData.nextSibling;
      }

      if (shouldPrintDetailed) {
        print('$keyText: next, look for throw conditions');
      }

      /// Now that we know it will be a column, check for column-specific throw
      /// conditions
      if (expandedVChildren.isNotEmpty) {
        if (constraints.maxHeight.isInfinite) {
          throw 'RowToColumnRenderObject is trying to be a column but was given inifinite height also given at least one flexible child';
        } else {
          effectiveColumnMainAxisSize = MainAxisSize.max;
        }
      } else if (constraints.maxHeight.isInfinite) {
        effectiveColumnMainAxisSize = MainAxisSize.min;
      }
      if (columnCrossAxisAlignment == CrossAxisAlignment.stretch &&
          constraints.maxWidth.isInfinite) {
        throw 'RowToColumnRenderOject is trying to lay out as column but given infinite maxHeight and rowCrossAxisAlingment of stretch and is trying to lay out as a row.  This is not possible.';
      }

      if (shouldPrintDetailed) {
        print(
          '$keyText: next, define calcX and columnChildMinWidth based on columnCrossAxisAlignment',
        );
      }

      double Function(double width, double columnLargestChildWidth) calcX;
      final double columnChildMinWidth;

      switch (columnCrossAxisAlignment) {
        case CrossAxisAlignment.start:
          calcX = (double width, double columnLargestChildWidth) => 0;
          columnChildMinWidth = 0;
          break;
        case CrossAxisAlignment.stretch:
          calcX = (double width, double columnLargestChildWidth) => 0;
          columnChildMinWidth = constraints.maxWidth;
          break;
        case CrossAxisAlignment.end:
          calcX = (double width, double columnLargestChildWidth) =>
              columnLargestChildWidth - width;
          columnChildMinWidth = 0;
          break;
        case CrossAxisAlignment.center:
        case CrossAxisAlignment.baseline:
          columnChildMinWidth = 0;
          calcX = (double width, double columnLargestChildWidth) =>
              (columnLargestChildWidth - width) / 2;
          break;
      }

      if (shouldPrintDetailed) {
        print(
          '$keyText: now that all the column set up is done, start by laying out the rigid children since this will be the same regardless of MainAxisSize',
        );
      }

      double columnHeightRequiredByRigidChildren = 0;
      double takenHeight = 0;
      double columnLargestChildWidth = 0;
      final double renderObjectHeight;
      MainAxisAlignment effectiveColumnMainAxisAlignment =
          columnMainAxisAlignment;

      /// In column mode, there is no such thing an minMaxChildren. That means
      /// that we can follow the typical Row/Column 2 pass system where there
      /// second pass is actually an algorithm.
      for (final RenderBox child in rigidVChildren) {
        child.layout(
          BoxConstraints(
            minWidth: columnChildMinWidth,
            maxWidth: constraints.maxWidth,
            minHeight: 0,
            maxHeight: double.infinity,
          ),
          parentUsesSize: true,
        );
        columnHeightRequiredByRigidChildren += child.size.height;
        columnLargestChildWidth = max(
          columnLargestChildWidth,
          child.size.width,
        );
      }
      columnHeightRequiredByRigidChildren +=
          columnSpacing * (qtyAllChildren - 1);

      if (effectiveColumnMainAxisSize == MainAxisSize.min) {
        if (shouldPrintDetailed) {
          print(
            '$keyText: effectiveColumnMainAxisSize is min, which means there are not any Expanded children.',
          );
        }

        effectiveColumnMainAxisAlignment = MainAxisAlignment
            .start; // Since MainAxisSize.min, MainAxisAlignemnt becomes moot.

        takenHeight = columnHeightRequiredByRigidChildren;
        if (looseVChildren.isNotEmpty) {
          if (shouldPrintDetailed) {
            print(
              '$keyText: looseVChildren is NOT empty, so they will now be laid out',
            );
          }

          if (takenHeight < constraints.maxHeight) {
            if (shouldPrintDetailed) {
              print(
                '$keyText: after laying our rigid children, and given MainAxisSize.min, there is remaining height allocatable to loose children',
              );
            }
            List<RenderBox> flexibleVChildrenRequiringLayout =
                flexibleVChildren();
            int nextIterationTotalFlexV = totalFlexV;
            int thisIterationTotalFlexV = 0;

            /// During this loop, thisIterationTotalFlexV tracks the sum of flex
            /// values for children that have not yet hit a maximum in previous
            /// iterations.  nextIterationTotalFlexV keeps a running tally of
            /// children who, after this iteration still have not hit their max.
            /// These values will be different at the end of an iteration if and
            /// only if at least one child hits its maximum.  If that doesn't
            /// happen during an iteration, you can stop looping because nothing
            /// will change any more.
            while (flexibleVChildrenRequiringLayout.isNotEmpty &&
                thisIterationTotalFlexV != nextIterationTotalFlexV) {
              thisIterationTotalFlexV = nextIterationTotalFlexV;
              nextIterationTotalFlexV = 0;
              double remainingHeight = max(
                0,
                constraints.maxHeight - takenHeight,
              );
              double heightPerFlex =
                  remainingHeight / max(thisIterationTotalFlexV, 1);
              for (final RenderBox child in [
                ...flexibleVChildrenRequiringLayout,
              ]) {
                final RowToColumnRenderParentData childParentData =
                    child.parentData as RowToColumnRenderParentData;
                final double maxHeightThisChild =
                    heightPerFlex * childParentData.flexV;
                child.layout(
                  BoxConstraints(
                    minWidth: columnChildMinWidth,
                    maxWidth: constraints.maxWidth,
                    minHeight: 0,
                    maxHeight: maxHeightThisChild,
                  ),
                  parentUsesSize: true,
                );
                if (child.size.height < maxHeightThisChild) {
                  flexibleVChildrenRequiringLayout.remove(child);
                  takenHeight += child.size.height;
                  columnLargestChildWidth = max(
                    columnLargestChildWidth,
                    child.size.width,
                  );
                } else {
                  nextIterationTotalFlexV += childParentData.flexV;
                }
              }
            }
            for (final RenderBox child in flexibleVChildrenRequiringLayout) {
              takenHeight += child.size.height;
              columnLargestChildWidth = max(
                columnLargestChildWidth,
                child.size.width,
              );
            }
            if (shouldPrintDetailed) {
              print(
                '$keyText: finished laying our flexible loose children.  now, takenHeight: $takenHeight',
              );
            }
          } else {
            if (shouldPrintDetailed) {
              print(
                '$keyText: after laying our rigid children, there is no space left for flexible loose children.  They will now be laid out with 0 height.',
              );
            }
            for (final RenderBox child in looseVChildren) {
              child.layout(
                BoxConstraints(
                  minWidth: columnChildMinWidth,
                  maxWidth: constraints.maxWidth,
                  minHeight: 0,
                  maxHeight: 0,
                ),
                parentUsesSize: true,
              );
              columnLargestChildWidth = max(
                columnLargestChildWidth,
                child.size.width,
              );
            }
          }
        } else {
          if (shouldPrintDetailed) {
            print(
              '$keyText: looseVChildren is empty.  rigid children have already been laid out.',
            );
          }
        }

        if (shouldPrintDetailed) {
          print(
            '$keyText: takenHeight: $takenHeight, columnLargestChildWidth: $columnLargestChildWidth',
          );
        }

        renderObjectHeight = takenHeight;

        size = constraints.constrainDimensions(
          columnLargestChildWidth,
          renderObjectHeight,
        );

        if (shouldPrintDetailed) {
          print('$keyText: size: $size');
        }
      } else {
        if (shouldPrintDetailed) {
          print(
            '$keyText: effectiveColumnMainAxisSize is max, which means that maxHeight is finite.  Also, there may be expanded children.',
          );
        }

        renderObjectHeight = constraints.maxHeight;
        takenHeight = columnHeightRequiredByRigidChildren;
        if (shouldPrintDetailed) {
          print(
            '$keyText: before checking for flexible children, takenHeight: $takenHeight and renderObjectHeight/constraints.maxHeight: $renderObjectHeight',
          );
        }
        if (flexibleVChildren().isNotEmpty) {
          if (shouldPrintDetailed) {
            print(
              '$keyText: flexibleVChildren is NOT empty.  Since rigid children were already laid out, we will now just lay out the flexible children with the algorithm',
            );
          }

          if (takenHeight < constraints.maxHeight) {
            if (shouldPrintDetailed) {
              print(
                '$keyText: after laying out rigid children, and given MainAxisSize.max, there is remaining height allocatable to flexbile children',
              );
            }
            if (looseVChildren.isNotEmpty) {
              if (shouldPrintDetailed) {
                print(
                  '$keyText: there are more than zero loose children, so the full looping algorithm must be used',
                );
              }
              List<RenderBox> flexibleVChildrenRequiringLayout =
                  flexibleVChildren();
              int nextIterationTotalFlexV = totalFlexV;
              int thisIterationTotalFlexV = 0;

              /// During this loop, thisIterationTotalFlexV tracks the sum of
              /// flex values for children that have not yet hit a maximum in
              /// previous iterations.  nextIterationTotalFlexV keeps a running
              /// tally of children who, after this iteration still have not hit
              /// their max.  These values will be different at the end of an
              /// iteration if and only if at least one child hits its maximum.
              /// If that doesn't happen during an iteration, you can stop
              /// looping because nothing will change any more.
              while (flexibleVChildrenRequiringLayout.isNotEmpty &&
                  thisIterationTotalFlexV != nextIterationTotalFlexV) {
                thisIterationTotalFlexV = nextIterationTotalFlexV;
                nextIterationTotalFlexV = 0;
                double remainingHeight = max(
                  0,
                  constraints.maxHeight - takenHeight,
                );
                double heightPerFlex =
                    remainingHeight / max(thisIterationTotalFlexV, 1);
                for (final RenderBox child in [
                  ...flexibleVChildrenRequiringLayout,
                ]) {
                  final RowToColumnRenderParentData childParentData =
                      child.parentData as RowToColumnRenderParentData;
                  final double maxHeightThisChild =
                      heightPerFlex * childParentData.flexV;
                  child.layout(
                    BoxConstraints(
                      minWidth: columnChildMinWidth,
                      maxWidth: constraints.maxWidth,
                      minHeight: 0,
                      maxHeight: maxHeightThisChild,
                    ),
                    parentUsesSize: true,
                  );
                  if (child.size.height < maxHeightThisChild) {
                    flexibleVChildrenRequiringLayout.remove(child);
                    takenHeight += child.size.height;
                    columnLargestChildWidth = max(
                      columnLargestChildWidth,
                      child.size.width,
                    );
                  } else {
                    nextIterationTotalFlexV += childParentData.flexV;
                  }
                }
              }
              for (final RenderBox child in flexibleVChildrenRequiringLayout) {
                takenHeight += child.size.height;
                columnLargestChildWidth = max(
                  columnLargestChildWidth,
                  child.size.width,
                );
              }
            } else {
              if (shouldPrintDetailed) {
                print(
                  '$keyText: there are no loose children, only expanded, so the looping algorithm is not necessary',
                );
              }
              final double remainingHeight = max(
                0,
                constraints.maxHeight - takenHeight,
              );
              final double heightPerFlex = remainingHeight / max(1, totalFlexV);
              for (final RenderBox child in expandedVChildren) {
                final RowToColumnRenderParentData childParentData =
                    child.parentData as RowToColumnRenderParentData;
                final double heightThisChild =
                    heightPerFlex * childParentData.flexV;
                child.layout(
                  BoxConstraints(
                    minWidth: columnChildMinWidth,
                    maxWidth: constraints.maxWidth,
                    minHeight: 0,
                    maxHeight: heightThisChild,
                  ),
                  parentUsesSize: true,
                );
                takenHeight += child.size.height;
                columnLargestChildWidth = max(
                  columnLargestChildWidth,
                  child.size.width,
                );
              }
            }
          } else {
            if (shouldPrintDetailed) {
              print(
                '$keyText: after laying out rigid children, there is no space left for flexible children.  They will now be laid out with 0 height.',
              );
            }
            for (final RenderBox child in flexibleVChildren()) {
              child.layout(
                BoxConstraints(
                  minWidth: columnChildMinWidth,
                  maxWidth: constraints.maxWidth,
                  minHeight: 0,
                  maxHeight: 0,
                ),
                parentUsesSize: true,
              );
              columnLargestChildWidth = max(
                columnLargestChildWidth,
                child.size.width,
              );
            }
          }
          if (shouldPrintDetailed) {
            print(
              '$keyText: finished laying out flexible children.  now, takenHeight: $takenHeight',
            );
          }
        } else {
          if (shouldPrintDetailed) {
            print(
              '$keyText: flexibleVChildren IS EMPTY.  Since rigid children were already laid out, no more layouts required.',
            );
          }
        }

        size = constraints.constrainDimensions(
          columnLargestChildWidth,
          renderObjectHeight,
        );
        if (shouldPrintDetailed) {
          print('$keyText: size: $size');
        }
      }

      /// Now that all children have a set size (particularly height), proceed
      /// by setting offsets. If takenHeight is greater than or equal to
      /// constraints.maxHeight, there is no extra space to allocate to
      /// children, and the code for any RowMainAxisAlignment would yield the
      /// same, correct results.  For simplicity, we force it to use
      /// MainAxisAlignment.start

      if (takenHeight >= renderObjectHeight || expandedVChildren.isNotEmpty) {
        effectiveColumnMainAxisAlignment = MainAxisAlignment.start;
      }

      if (shouldPrintDetailed) {
        print(
          '$keyText: about to start setting offsets.  columnMainAxisAlignment: $columnMainAxisAlignment, effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
        );
      }

      double runningDy = 0;

      switch (effectiveColumnMainAxisAlignment) {
        case MainAxisAlignment.start:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDy += child.size.height + columnSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.end:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = lastChild;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            runningDy += child.size.height;
            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              renderObjectHeight - runningDy,
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDy += columnSpacing;
            child = childParentData.previousSibling;
          }
          break;
        case MainAxisAlignment.center:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          runningDy = (renderObjectHeight - takenHeight) / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDy += child.size.height + columnSpacing;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceBetween:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectHeight - takenHeight) / (qtyAllChildren - 1);
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDy +=
                child.size.height + columnSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceAround:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectHeight - takenHeight) / (qtyAllChildren);
          runningDy += nominalSpaceAllocation / 2;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDy +=
                child.size.height + columnSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
        case MainAxisAlignment.spaceEvenly:
          if (shouldPrintDetailed) {
            print(
              '$keyText: effectiveColumnMainAxisAlignment: $effectiveColumnMainAxisAlignment',
            );
          }
          child = firstChild;
          final double nominalSpaceAllocation =
              (renderObjectHeight - takenHeight) / (qtyAllChildren + 1);
          runningDy += nominalSpaceAllocation;
          while (child != null) {
            final RowToColumnRenderParentData childParentData =
                child.parentData as RowToColumnRenderParentData;

            childParentData.offset = Offset(
              calcX(child.size.width, columnLargestChildWidth),
              runningDy,
            );
            if (shouldPrintDetailed) {
              print(
                '$keyText: just set child offset: ${childParentData.offset}, '
                'child debugLabel: ${childParentData.debugLabel}',
              );
            }
            runningDy +=
                child.size.height + columnSpacing + nominalSpaceAllocation;
            child = childParentData.nextSibling;
          }
          break;
      }
      if (shouldPrintDetailed) {
        print(
          '$keyText: just finished setting offsets, and now finished performLayout, as a column',
        );
      }
    }
  }

  /// Required to institute
  /// [RenderBoxContainerDefaultsMixin.defaultPaint]
  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  /// Required to institute
  /// [RenderBoxContainerDefaultsMixin.defaultHitTestChildren]
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      EnumProperty<MainAxisAlignment>(
        'rowMainAxisAlignment',
        rowMainAxisAlignment,
      ),
    );
    properties.add(
      EnumProperty<MainAxisSize>('rowMainAxisSize', rowMainAxisSize),
    );
    properties.add(
      EnumProperty<CrossAxisAlignment>(
        'rowCrossAxisAlignment',
        rowCrossAxisAlignment,
      ),
    );
    properties.add(
      EnumProperty<MainAxisAlignment>(
        'columnMainAxisAlignment',
        columnMainAxisAlignment,
      ),
    );
    properties.add(
      EnumProperty<MainAxisSize>('columnMainAxisSize', columnMainAxisSize),
    );
    properties.add(
      EnumProperty<CrossAxisAlignment>(
        'columnCrossAxisAlignment',
        columnCrossAxisAlignment,
      ),
    );
    properties.add(DoubleProperty('rowSpacing', rowSpacing));
    properties.add(DoubleProperty('columnSpacing', columnSpacing));
    properties.add(StringProperty('keyText', keyText, defaultValue: null));
  }
}

/// {@template MinMaxChildConfigItem}
///
/// A utility class used in the process of allocating available width to min/max
/// children of [RowToColumnRenderObject] when there is enough to lay the object
/// out as a row but not enough for all min/max children to get their full
/// widths.  This class defines the necessary parameters for a single child.
///
/// This class should only ever be instatiated from within
/// [MinMaxChildConfigList.fromRenderBoxes]
///
/// {@endtemplate}
class MinMaxChildConfigItem {
  /// {@macro MinMaxChildConfigItem}
  const MinMaxChildConfigItem._({
    required this.child,
    required this.maxDesiredWidth,
    required this.qtyAtOrBigger,
    required this.sumOfSmallerMaxes,
  });

  /// The actual renderbox that this row applies to
  final RenderBox child;

  /// This MinMaxChild's maximum desired width.  The final list is sorted on
  /// this, ascending
  final double maxDesiredWidth;

  /// The number of MinMaxChildren with this same maxWidth or bigger
  final int qtyAtOrBigger;

  /// The total width that would be used if this row's maxWidth was the biggest
  /// width allowed
  // final double qtyAtOrBiggerTimesThisMax;
  double get qtyAtOrBiggerTimesThisMax => qtyAtOrBigger * maxDesiredWidth;

  /// Sum of the maxWidths below this one.  In other words, the width used by
  /// all smaller children than this, if they are all maxed out.
  final double sumOfSmallerMaxes;

  /// Sum of the smaller actual maxWidths and all children at or bigger using
  /// this row's maxWidth
  double get runningTotalWidthsUsed =>
      sumOfSmallerMaxes + qtyAtOrBiggerTimesThisMax;

  /// Shortcut method that creates a string that can be used inside [toString]
  /// to describe this object's [child]
  String toStringSunStrength() =>
      'RenderBox: runtimeType: ${child.runtimeType}, constraints: ${child.constraints}, '
      'attached: ${child.attached}, Parent data dirty/null: ${child.parentData == null}';

  @override
  String toString() =>
      'MinMaxChildTableRow: maxWidth: $maxDesiredWidth, qtyAtOrBigger: $qtyAtOrBigger, qtyAtOrBiggerTimesThisMax: $qtyAtOrBiggerTimesThisMax, sumOfSmallerMaxes: $sumOfSmallerMaxes, child: ${toStringSunStrength()},';
}

/// {@template MinMaxChildConfigList}
///
/// A utility class that creates the actual list of
/// [MinMaxChildConfigItem] objects and then performs [allocateWidth] in order
/// to define the final width that each min/max child should get.
///
/// {@endtemplate}
class MinMaxChildConfigList extends IterableBase<MinMaxChildConfigItem> {
  /// {@macro MinMaxChildConfigList}
  MinMaxChildConfigList._(List<MinMaxChildConfigItem> rows)
    : _rows = List<MinMaxChildConfigItem>.unmodifiable(rows);
  final List<MinMaxChildConfigItem> _rows;

  @override
  Iterator<MinMaxChildConfigItem> get iterator => _rows.iterator;

  @override
  int get length => _rows.length;

  MinMaxChildConfigItem operator [](int index) => _rows[index];

  /// Lays out each [RenderBox] within its min/max bounds, sorts them ascending
  /// by desired width, and builds the immutable calculation table.
  factory MinMaxChildConfigList.fromRenderBoxes({
    required List<RenderBox> renderBoxes,
    required BoxConstraints constraints,
    required double rowChildMinHeight,
  }) {
    // 1. Lay out each child first so size.width reflects its true desired width
    //    within [rowColumnCutoffWidth, maxWidthRow], then sort ascending.
    final List<({RenderBox child, double width})> measured = renderBoxes.map((
      RenderBox child,
    ) {
      final RowToColumnRenderParentData childParentData =
          child.parentData as RowToColumnRenderParentData;
      child.layout(
        BoxConstraints(
          minWidth: childParentData.rowColumnCutoffWidth,
          maxWidth: childParentData.maxWidthRow,
          minHeight: rowChildMinHeight,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      return (child: child, width: child.size.width);
    }).toList()..sort((a, b) => a.width.compareTo(b.width));

    // 2. Build the sorted entries with running prefix sums.
    double previousSumOfMaxes = 0;
    final List<MinMaxChildConfigItem> rows = measured.mapIndexed((
      int index,
      ({RenderBox child, double width}) item,
    ) {
      final MinMaxChildConfigItem info = MinMaxChildConfigItem._(
        child: item.child,
        maxDesiredWidth: item.width,
        qtyAtOrBigger: measured.length - index,
        sumOfSmallerMaxes: previousSumOfMaxes,
      );
      previousSumOfMaxes += item.width;
      return info;
    }).toList();

    return MinMaxChildConfigList._(rows);
  }

  /// Allocates [availableWidth] across the min/max children using water-filling.
  List<MinMaxChildConfigItemFinalized> allocateWidth(double availableWidth) {
    final int firstIndexOverAllowedSize = _rows.indexWhere(
      (MinMaxChildConfigItem element) =>
          element.runningTotalWidthsUsed > availableWidth,
    );

    if (firstIndexOverAllowedSize > -1) {
      final double unallocatedWidth =
          availableWidth - _rows[firstIndexOverAllowedSize].sumOfSmallerMaxes;
      final int qtyChildrenSplittingUnallocatedWidth =
          _rows.length - firstIndexOverAllowedSize;
      final double widthPerRemainingChildren =
          unallocatedWidth / qtyChildrenSplittingUnallocatedWidth;

      return _rows
          .mapIndexed(
            (int index, MinMaxChildConfigItem e) =>
                index < firstIndexOverAllowedSize
                ? MinMaxChildConfigItemFinalized._(
                    minMaxChildTableItem: e,
                    finalWidth: e.maxDesiredWidth,
                  )
                : MinMaxChildConfigItemFinalized._(
                    minMaxChildTableItem: e,
                    finalWidth: widthPerRemainingChildren,
                  ),
          )
          .toList();
    } else {
      return _rows
          .map(
            (MinMaxChildConfigItem e) => MinMaxChildConfigItemFinalized._(
              minMaxChildTableItem: e,
              finalWidth: e.maxDesiredWidth,
            ),
          )
          .toList();
    }
  }
}

/// {@template MinMaxChildConfigItemFinalized}
///
/// Class that wraps [MinMaxChildConfigItem] along with its [finalWidth].
///
/// The list of these objects is created after
/// [MinMaxChildConfigList.allocateWidth] has run to determine the actual width
/// that each child will receive, i.e., its [finalWidth]
///
/// {@endtemplate}
class MinMaxChildConfigItemFinalized {
  /// {@macro MinMaxChildConfigItemFinalized}
  const MinMaxChildConfigItemFinalized._({
    required this.minMaxChildTableItem,
    required this.finalWidth,
  });

  final MinMaxChildConfigItem minMaxChildTableItem;

  /// The width allocated to this child
  final double finalWidth;

  /// If true, this child will get as much of the remaining space as it can but
  /// will still not reach its own max
  bool get couldTakeMore => finalWidth <= minMaxChildTableItem.maxDesiredWidth;

  @override
  String toString() =>
      'finalWidth: $finalWidth, '
      'maxedOut: $couldTakeMore, '
      'minMaxChildTableRow: $minMaxChildTableItem';
}
