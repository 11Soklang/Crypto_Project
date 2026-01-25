import 'package:flutter/foundation.dart';

/// Provides replay attack protection using sequence numbers.
class ReplayProtection {
  int _expectedSeq = 0;
  final Set<int> _seenPackets = {};
  
  /// Size of the sliding window for out-of-order packets.
  static const int windowSize = 1000;

  /// Current sequence number for sending.
  int _sendSeq = 0;

  /// Gets the next sequence number for sending and increments counter.
  int getNextSequence() {
    return _sendSeq++;
  }

  /// Current send sequence (for reading without incrementing).
  int get currentSendSequence => _sendSeq;

  /// Validates a received sequence number.
  /// Returns true if valid (not a replay), false if replay detected.
  bool validateSequence(int seq) {
    // Reject if too old (before our window)
    if (seq < _expectedSeq - windowSize) {
      debugPrint('❌ Replay: seq $seq too old (expected >= ${_expectedSeq - windowSize})');
      return false;
    }

    // Reject if already seen
    if (_seenPackets.contains(seq)) {
      debugPrint('❌ Replay: seq $seq already seen');
      return false;
    }

    // Accept packet
    _seenPackets.add(seq);

    // Update expected sequence if this is newer
    if (seq >= _expectedSeq) {
      _expectedSeq = seq + 1;
    }

    // Clean up old entries outside window
    _seenPackets.removeWhere((s) => s < _expectedSeq - windowSize);

    return true;
  }

  /// Resets state for new session.
  void reset() {
    _expectedSeq = 0;
    _sendSeq = 0;
    _seenPackets.clear();
  }
}
