import 'dart:ui' show Rect;

/// How claimed seats share the One View table.
///
/// The table menu picks one of [optionsFor] the current player count.
/// Seats in the top half face the other way via [oneViewSeatUpsideDown].
enum OneViewSeatLayout {
  full,
  stacked,
  sideBySide,
  oneOverTwo,
  twoOverOne,
  oneBesideTwo,
  twoBesideOne,
  grid2x2,
  oneOverThree,
  threeOverOne,
  twoOverThree,
  threeOverTwo,
  threeOverThree,
  threeRowsOfTwo;

  static OneViewSeatLayout defaultFor(int seatCount) {
    return switch (seatCount) {
      2 => stacked,
      3 => oneOverTwo,
      4 => grid2x2,
      5 => twoOverThree,
      6 => threeOverThree,
      _ => full,
    };
  }

  static List<OneViewSeatLayout> optionsFor(int seatCount) {
    return switch (seatCount) {
      1 => const [full],
      2 => const [stacked, sideBySide],
      3 => const [oneOverTwo, twoOverOne, oneBesideTwo, twoBesideOne],
      4 => const [grid2x2, oneOverThree, threeOverOne],
      5 => const [twoOverThree, threeOverTwo],
      6 => const [threeOverThree, threeRowsOfTwo],
      _ => const [full],
    };
  }

  bool fits(int seatCount) => optionsFor(seatCount).contains(this);

  /// Row and column tree. Leaves are seat indexes, all upright.
  SeatSplit get split => switch (this) {
    full => const SeatLeaf(0),
    stacked => const SeatCol([SeatLeaf(0), SeatLeaf(1)]),
    sideBySide => const SeatRow([SeatLeaf(0), SeatLeaf(1)]),
    oneOverTwo => const SeatCol([
      SeatLeaf(0),
      SeatRow([SeatLeaf(1), SeatLeaf(2)]),
    ]),
    twoOverOne => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1)]),
      SeatLeaf(2),
    ]),
    oneBesideTwo => const SeatRow([
      SeatLeaf(0),
      SeatCol([SeatLeaf(1), SeatLeaf(2)]),
    ]),
    twoBesideOne => const SeatRow([
      SeatCol([SeatLeaf(0), SeatLeaf(1)]),
      SeatLeaf(2),
    ]),
    grid2x2 => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1)]),
      SeatRow([SeatLeaf(2), SeatLeaf(3)]),
    ]),
    oneOverThree => const SeatCol([
      SeatLeaf(0),
      SeatRow([SeatLeaf(1), SeatLeaf(2), SeatLeaf(3)]),
    ]),
    threeOverOne => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1), SeatLeaf(2)]),
      SeatLeaf(3),
    ]),
    twoOverThree => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1)]),
      SeatRow([SeatLeaf(2), SeatLeaf(3), SeatLeaf(4)]),
    ]),
    threeOverTwo => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1), SeatLeaf(2)]),
      SeatRow([SeatLeaf(3), SeatLeaf(4)]),
    ]),
    threeOverThree => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1), SeatLeaf(2)]),
      SeatRow([SeatLeaf(3), SeatLeaf(4), SeatLeaf(5)]),
    ]),
    threeRowsOfTwo => const SeatCol([
      SeatRow([SeatLeaf(0), SeatLeaf(1)]),
      SeatRow([SeatLeaf(2), SeatLeaf(3)]),
      SeatRow([SeatLeaf(4), SeatLeaf(5)]),
    ]),
  };
}

/// One node in a sitting layout. Leaves are seats; rows and columns share space.
sealed class SeatSplit {
  const SeatSplit();
}

class SeatLeaf extends SeatSplit {
  const SeatLeaf(this.index);

  final int index;
}

class SeatRow extends SeatSplit {
  const SeatRow(this.children);

  final List<SeatSplit> children;
}

class SeatCol extends SeatSplit {
  const SeatCol(this.children);

  final List<SeatSplit> children;
}

/// True when [seatIndex] sits in the top half, so that player faces the far edge.
bool oneViewSeatUpsideDown(SeatSplit split, int seatIndex) {
  final bounds = oneViewSeatBounds(split, seatIndex);
  return bounds != null && oneViewBandUpsideDown(bounds.top, bounds.bottom);
}

/// True when a seat dialog should rotate so it faces that player.
bool oneViewSeatFacesDown({
  required OneViewSeatLayout layout,
  required int seatCount,
  required int seatIndex,
  required bool flipped,
}) {
  final resolved =
      layout.fits(seatCount) ? layout : OneViewSeatLayout.defaultFor(seatCount);
  return oneViewSeatUpsideDown(resolved.split, seatIndex) != flipped;
}

/// A band is the far side when its midpoint is above the middle of the table.
bool oneViewBandUpsideDown(double start, double end) => (start + end) / 2 < 0.5;

/// Fractional table bounds before card padding or player-facing rotation.
Rect? oneViewSeatBounds(
  SeatSplit split,
  int seatIndex, [
  Rect bounds = const Rect.fromLTWH(0, 0, 1, 1),
]) {
  switch (split) {
    case SeatLeaf(:final index):
      return index == seatIndex ? bounds : null;
    case SeatRow(:final children) || SeatCol(:final children):
      if (children.isEmpty) return null;
      final row = split is SeatRow;
      final width = row ? bounds.width / children.length : bounds.width;
      final height = row ? bounds.height : bounds.height / children.length;
      for (var i = 0; i < children.length; i++) {
        final seat = oneViewSeatBounds(
          children[i],
          seatIndex,
          Rect.fromLTWH(
            bounds.left + (row ? i * width : 0),
            bounds.top + (row ? 0 : i * height),
            width,
            height,
          ),
        );
        if (seat != null) return seat;
      }
      return null;
  }
}

/// Seat indexes in reading order. Used to check a layout covers every seat.
List<int> oneViewLayoutIndexes(SeatSplit split) {
  return switch (split) {
    SeatLeaf(:final index) => [index],
    SeatRow(:final children) => [
      for (final child in children) ...oneViewLayoutIndexes(child),
    ],
    SeatCol(:final children) => [
      for (final child in children) ...oneViewLayoutIndexes(child),
    ],
  };
}
