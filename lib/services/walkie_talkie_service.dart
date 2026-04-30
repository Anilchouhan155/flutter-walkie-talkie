import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../constants.dart';

/// Peer state for a single WebRTC connection.
class WalkiePeer {
  final String peerId;
  RTCPeerConnection? connection;
  RTCDataChannel? dataChannel;
  MediaStream? remoteStream;

  WalkiePeer({required this.peerId});
}

/// Manages WebRTC mesh networking for the Walkie-Talkie feature.
///
/// Architecture:
/// - On init, connects to the signaling server via Socket.IO.
/// - Creates an RTCPeerConnection for each peer that joins the room.
/// - Starts with a "silent" audio track (no mic access).
/// - On PTT press: gets real mic → replaceTrack on all peer connections.
/// - On PTT release: replaceTrack(null) → stop mic stream.
///
/// The signaling server uses rooms identified by flatId.
class WalkieTalkieService extends ChangeNotifier {
  final String _flatId;
  final String _uid;
  final String _userName;

  io.Socket? _socket;
  MediaStream? _localStream; // real mic stream (active only during PTT)
  MediaStream? _silentStream; // silent placeholder stream

  final Map<String, WalkiePeer> _peers = {};
  bool _isPttActive = false;
  bool _isConnected = false;
  String? _error;

  WalkieTalkieService({
    required String flatId,
    required String uid,
    required String userName,
  })  : _flatId = flatId,
        _uid = uid,
        _userName = userName;

  // ---------------------------------------------------------------------------
  // Public state
  // ---------------------------------------------------------------------------

  bool get isPttActive => _isPttActive;
  bool get isConnected => _isConnected;
  String? get error => _error;
  List<String> get connectedPeerIds => _peers.keys.toList();

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  /// Connect to the signaling server and join the flat's room.
  Future<void> initialize() async {
    try {
      await _createSilentStream();
      _connectSocket();
    } catch (e) {
      _error = 'Failed to initialize walkie: $e';
      debugPrint('[WalkieTalkie] Init error: $e');
      notifyListeners();
    }
  }

  /// Creates a silent (muted) MediaStream used as a placeholder track.
  /// This pre-warms the connection without capturing real audio.
  Future<void> _createSilentStream() async {
    try {
      // Create an empty stream; on some platforms we can't add silent tracks
      // directly, so we just prepare the structure and add the real track on PTT.
      _silentStream = await createLocalMediaStream('silent_$_uid');
      debugPrint('[WalkieTalkie] Silent stream created');
    } catch (e) {
      debugPrint('[WalkieTalkie] Could not create silent stream: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Socket.IO signaling
  // ---------------------------------------------------------------------------

  void _connectSocket() {
    _socket = io.io(
      kWalkieSignalingUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .setQuery({'uid': _uid, 'name': _userName, 'room': _flatId})
          .build(),
    );

    _socket!.onConnect((_) {
      _isConnected = true;
      _error = null;
      debugPrint('[WalkieTalkie] Socket connected');
      // Join the flat's room
      _socket!.emit('join', {'room': _flatId, 'uid': _uid, 'name': _userName});
      notifyListeners();
    });

    _socket!.onDisconnect((_) {
      _isConnected = false;
      debugPrint('[WalkieTalkie] Socket disconnected');
      notifyListeners();
    });

    _socket!.onConnectError((err) {
      _error = 'Signaling server unreachable';
      debugPrint('[WalkieTalkie] Connect error: $err');
      notifyListeners();
    });

    // A new peer joined the room - we initiate the offer
    _socket!.on('peer-joined', (data) async {
      final peerId = data['uid'] as String;
      if (peerId == _uid) return;
      debugPrint('[WalkieTalkie] Peer joined: $peerId');
      await _createPeerConnection(peerId, isInitiator: true);
    });

    // A peer left
    _socket!.on('peer-left', (data) {
      final peerId = data['uid'] as String;
      _removePeer(peerId);
    });

    // Existing peers in the room (sent on join)
    _socket!.on('room-peers', (data) async {
      final peers = List<String>.from(data as List);
      for (final peerId in peers) {
        if (peerId == _uid) continue;
        debugPrint('[WalkieTalkie] Existing peer: $peerId');
        await _createPeerConnection(peerId, isInitiator: false);
      }
    });

    // Receive SDP offer
    _socket!.on('offer', (data) async {
      final fromId = data['from'] as String;
      final sdp = data['sdp'] as Map<String, dynamic>;
      await _handleOffer(fromId, sdp);
    });

    // Receive SDP answer
    _socket!.on('answer', (data) async {
      final fromId = data['from'] as String;
      final sdp = data['sdp'] as Map<String, dynamic>;
      await _handleAnswer(fromId, sdp);
    });

    // Receive ICE candidate
    _socket!.on('ice-candidate', (data) async {
      final fromId = data['from'] as String;
      final candidate = data['candidate'] as Map<String, dynamic>;
      await _handleIceCandidate(fromId, candidate);
    });
  }

  // ---------------------------------------------------------------------------
  // WebRTC peer connections
  // ---------------------------------------------------------------------------

  Future<RTCPeerConnection> _createPeerConnection(
    String peerId, {
    required bool isInitiator,
  }) async {
    final peer = WalkiePeer(peerId: peerId);
    _peers[peerId] = peer;

    final config = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
        {'urls': 'stun:stun1.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan',
    };

    final pc = await createPeerConnection(config);
    peer.connection = pc;

    // Add local silent stream tracks (or real mic if PTT is active)
    final stream = _localStream ?? _silentStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        await pc.addTrack(track, stream);
      }
    }

    // Remote track handler
    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        peer.remoteStream = event.streams.first;
        debugPrint('[WalkieTalkie] Received remote track from $peerId');
        notifyListeners();
      }
    };

    // ICE candidate handler
    pc.onIceCandidate = (RTCIceCandidate candidate) {
      _socket?.emit('ice-candidate', {
        'to': peerId,
        'from': _uid,
        'candidate': candidate.toMap(),
      });
    };

    pc.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('[WalkieTalkie] Peer $peerId state: $state');
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        _removePeer(peerId);
      }
    };

    if (isInitiator) {
      // Create data channel (for future text signaling)
      final dcInit = RTCDataChannelInit()..ordered = true;
      peer.dataChannel = await pc.createDataChannel('control', dcInit);

      // Create and send offer
      final offer = await pc.createOffer({'offerToReceiveAudio': true});
      await pc.setLocalDescription(offer);
      _socket?.emit('offer', {
        'to': peerId,
        'from': _uid,
        'sdp': offer.toMap(),
      });
    }

    notifyListeners();
    return pc;
  }

  Future<void> _handleOffer(
      String fromId, Map<String, dynamic> sdpMap) async {
    if (!_peers.containsKey(fromId)) {
      await _createPeerConnection(fromId, isInitiator: false);
    }
    final peer = _peers[fromId]!;
    final pc = peer.connection;
    if (pc == null) return;

    await pc.setRemoteDescription(
        RTCSessionDescription(sdpMap['sdp'] as String, sdpMap['type'] as String));

    final answer = await pc.createAnswer({'offerToReceiveAudio': true});
    await pc.setLocalDescription(answer);

    _socket?.emit('answer', {
      'to': fromId,
      'from': _uid,
      'sdp': answer.toMap(),
    });
  }

  Future<void> _handleAnswer(
      String fromId, Map<String, dynamic> sdpMap) async {
    final pc = _peers[fromId]?.connection;
    if (pc == null) return;
    await pc.setRemoteDescription(
        RTCSessionDescription(sdpMap['sdp'] as String, sdpMap['type'] as String));
  }

  Future<void> _handleIceCandidate(
      String fromId, Map<String, dynamic> candidateMap) async {
    final pc = _peers[fromId]?.connection;
    if (pc == null) return;
    try {
      await pc.addCandidate(RTCIceCandidate(
        candidateMap['candidate'] as String?,
        candidateMap['sdpMid'] as String?,
        candidateMap['sdpMLineIndex'] as int?,
      ));
    } catch (e) {
      debugPrint('[WalkieTalkie] ICE candidate error: $e');
    }
  }

  void _removePeer(String peerId) {
    final peer = _peers.remove(peerId);
    peer?.connection?.close();
    peer?.remoteStream?.dispose();
    debugPrint('[WalkieTalkie] Removed peer: $peerId');
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Push-to-Talk
  // ---------------------------------------------------------------------------

  /// Activates the microphone and broadcasts to all peers.
  Future<void> startPtt() async {
    if (_isPttActive) return;
    _isPttActive = true;
    notifyListeners();

    try {
      // Get real mic stream
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });

      final audioTracks = _localStream!.getAudioTracks();
      if (audioTracks.isEmpty) return;
      final micTrack = audioTracks.first;

      // Replace the silent track with the real mic track on all connections
      for (final peer in _peers.values) {
        final pc = peer.connection;
        if (pc == null) continue;
        final senders = await pc.getSenders();
        for (final sender in senders) {
          if (sender.track?.kind == 'audio') {
            await sender.replaceTrack(micTrack);
          }
        }
      }
      debugPrint('[WalkieTalkie] PTT activated');
    } catch (e) {
      _isPttActive = false;
      _error = 'Microphone access denied';
      debugPrint('[WalkieTalkie] PTT error: $e');
      notifyListeners();
    }
  }

  /// Releases the microphone and stops broadcasting.
  Future<void> stopPtt() async {
    if (!_isPttActive) return;
    _isPttActive = false;
    notifyListeners();

    // Replace real mic track with null (mute) on all connections
    for (final peer in _peers.values) {
      final pc = peer.connection;
      if (pc == null) continue;
      final senders = await pc.getSenders();
      for (final sender in senders) {
        if (sender.track?.kind == 'audio') {
          await sender.replaceTrack(null);
        }
      }
    }

    // Stop and release the mic stream
    _localStream?.getTracks().forEach((t) => t.stop());
    await _localStream?.dispose();
    _localStream = null;
    debugPrint('[WalkieTalkie] PTT released');
  }

  // ---------------------------------------------------------------------------
  // Cleanup
  // ---------------------------------------------------------------------------

  Future<void> disconnect() async {
    await stopPtt();
    for (final peer in _peers.values) {
      peer.connection?.close();
      await peer.remoteStream?.dispose();
    }
    _peers.clear();
    await _silentStream?.dispose();
    _silentStream = null;
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
    notifyListeners();
    debugPrint('[WalkieTalkie] Disconnected');
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helper
  // ---------------------------------------------------------------------------

  /// Returns a random annoy text.
  static String randomAnnoyText() {
    final rng = Random();
    return kAnnoyTexts[rng.nextInt(kAnnoyTexts.length)];
  }
}
