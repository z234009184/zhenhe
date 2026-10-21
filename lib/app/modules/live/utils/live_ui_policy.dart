enum LiveLayoutMode { mobilePortrait, immersive, wide }

enum LiveChannelDirection { previous, next }

class LiveChannelPosition {
  final int groupIndex;
  final int channelIndex;

  const LiveChannelPosition({
    required this.groupIndex,
    required this.channelIndex,
  });

  @override
  bool operator ==(Object other) {
    return other is LiveChannelPosition &&
        other.groupIndex == groupIndex &&
        other.channelIndex == channelIndex;
  }

  @override
  int get hashCode => Object.hash(groupIndex, channelIndex);
}

class LiveUiPolicy {
  static const double wideBreakpoint = 600;
  static const double swipeDistanceThreshold = 48;
  static const double swipeVelocityThreshold = 700;

  static LiveLayoutMode layoutMode({
    required double width,
    required double height,
    required bool isMobile,
    required bool isFullScreen,
  }) {
    if (isFullScreen || (isMobile && width > height)) {
      return LiveLayoutMode.immersive;
    }
    if (width >= wideBreakpoint) return LiveLayoutMode.wide;
    return LiveLayoutMode.mobilePortrait;
  }

  static LiveChannelDirection? resolveSwipe({
    required double distance,
    required double velocity,
  }) {
    if (distance.abs() >= swipeDistanceThreshold) {
      return distance < 0
          ? LiveChannelDirection.next
          : LiveChannelDirection.previous;
    }
    if (velocity.abs() >= swipeVelocityThreshold) {
      return velocity < 0
          ? LiveChannelDirection.next
          : LiveChannelDirection.previous;
    }
    return null;
  }

  static LiveChannelPosition? adjacentPosition({
    required List<int> groupSizes,
    required LiveChannelPosition current,
    required LiveChannelDirection direction,
  }) {
    if (!_isValidPosition(groupSizes, current)) return null;

    if (direction == LiveChannelDirection.next) {
      final currentGroupSize = groupSizes[current.groupIndex];
      if (current.channelIndex + 1 < currentGroupSize) {
        return LiveChannelPosition(
          groupIndex: current.groupIndex,
          channelIndex: current.channelIndex + 1,
        );
      }
      for (
        var group = current.groupIndex + 1;
        group < groupSizes.length;
        group++
      ) {
        if (groupSizes[group] > 0) {
          return LiveChannelPosition(groupIndex: group, channelIndex: 0);
        }
      }
      return null;
    }

    if (current.channelIndex > 0) {
      return LiveChannelPosition(
        groupIndex: current.groupIndex,
        channelIndex: current.channelIndex - 1,
      );
    }
    for (var group = current.groupIndex - 1; group >= 0; group--) {
      if (groupSizes[group] > 0) {
        return LiveChannelPosition(
          groupIndex: group,
          channelIndex: groupSizes[group] - 1,
        );
      }
    }
    return null;
  }

  static bool _isValidPosition(
    List<int> groupSizes,
    LiveChannelPosition position,
  ) {
    if (position.groupIndex < 0 || position.groupIndex >= groupSizes.length) {
      return false;
    }
    final groupSize = groupSizes[position.groupIndex];
    return position.channelIndex >= 0 && position.channelIndex < groupSize;
  }
}
