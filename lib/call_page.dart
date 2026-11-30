import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VedoroCallPage extends StatefulWidget {
  const VedoroCallPage({
    super.key,
    required this.callId,
    required this.conversationId,
    required this.callType,
    required this.isCaller,
    required this.title,
  });
  final String callId;
  final String conversationId;
  final String callType;
  final bool isCaller;
  final String title;

  @override
  State<VedoroCallPage> createState() => _VedoroCallPageState();
}

class _VedoroCallPageState extends State<VedoroCallPage> {
  final _client = Supabase.instance.client;
  final _localRenderer = RTCVideoRenderer();
  final Map<String, RTCPeerConnection> _peers = {};
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  final Map<String, String> _names = {};
  final Set<String> _sentOffers = {};
  final Set<String> _handledSignals = {};
  final Map<String, List<RTCIceCandidate>> _pendingIce = {};
  MediaStream? _localStream;
  RealtimeChannel? _signalChannel;
  RealtimeChannel? _participantChannel;
  bool _ready = false;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speaker = true;
  bool _ending = false;
  String _status = 'جارٍ الاتصال...';
  List<String> _participantIds = [];

  static const _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
    'sdpSemantics': 'unified-plan',
  };

  @override
  void initState() {
    super.initState();
    _startCall();
  }

  Future<void> _startCall() async {
    try {
      await _localRenderer.initialize();
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': widget.callType == 'audio'
            ? false
            : {'facingMode': 'user', 'width': 640, 'height': 480, 'frameRate': 24},
      });
      _localRenderer.srcObject = _localStream;
      // Route call audio to the loudspeaker by default; users can switch it off.
      await Helper.setSpeakerphoneOn(true);
      final rows = await _client.from('call_participants')
          .select('user_id,status').eq('call_id', widget.callId);
      _participantIds = rows.map((r) => r['user_id'].toString())
          .where((id) => id != _client.auth.currentUser!.id).toList();
      final profiles = await _client.from('profiles').select('id,username')
          .inFilter('id', _participantIds.isEmpty ? ['00000000-0000-0000-0000-000000000000'] : _participantIds);
      for (final p in profiles) { _names[p['id'].toString()] = '@${p['username']}'; }

      _signalChannel = _client.channel('vedoro-call-signals-${widget.callId}')
        ..onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'call_signals',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'call_id', value: widget.callId),
          callback: (payload) => _handleSignal(Map<String, dynamic>.from(payload.newRecord)),
        )
        ..subscribe();
      _participantChannel = _client.channel('vedoro-call-members-${widget.callId}')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'call_participants',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'call_id', value: widget.callId),
          callback: (_) => _refreshParticipants(),
        )
        ..subscribe();

      await _client.from('call_participants').update({
        'status': 'joined', 'joined_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('call_id', widget.callId).eq('user_id', _client.auth.currentUser!.id);

      if (widget.isCaller) {
        await _client.from('call_sessions').update({
          'status': 'active', 'answered_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', widget.callId);
      }
      if (mounted) setState(() { _ready = true; _status = 'بانتظار انضمام المشاركين'; });
      if (widget.isCaller) {
        for (final id in _participantIds) { await _createOffer(id); }
      } else {
        final pending = await _client.from('call_signals').select()
            .eq('call_id', widget.callId).eq('to_user', _client.auth.currentUser!.id)
            .order('created_at');
        for (final signal in pending) { await _handleSignal(Map<String, dynamic>.from(signal)); }
      }
    } catch (e) {
      if (mounted) setState(() => _status = 'تعذر بدء المكالمة: $e');
    }
  }

  Future<RTCPeerConnection> _peer(String remoteId) async {
    if (_peers.containsKey(remoteId)) return _peers[remoteId]!;
    final pc = await createPeerConnection(_iceConfig);
    _peers[remoteId] = pc;
    for (final track in _localStream!.getTracks()) { await pc.addTrack(track, _localStream!); }
    pc.onIceCandidate = (candidate) async {
      if (candidate.candidate == null) return;
      await _sendSignal(remoteId, 'ice', {
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      });
    };
    pc.onTrack = (event) async {
      // Some peers send streamless Unified Plan tracks. Do not discard them:
      // that can leave the call connected while both users hear silence.
      final RTCVideoRenderer renderer = _remoteRenderers.putIfAbsent(
        remoteId, () => RTCVideoRenderer(),
      );
      if (renderer.textureId == null) await renderer.initialize();

      MediaStream remoteStream;
      if (event.streams.isNotEmpty) {
        remoteStream = event.streams.first;
      } else {
        remoteStream = renderer.srcObject ??
            await createLocalMediaStream('vedoro-remote-$remoteId');
        if (event.track.kind == 'audio' &&
            !remoteStream.getAudioTracks().any((track) => track.id == event.track.id)) {
          await remoteStream.addTrack(event.track);
        } else if (event.track.kind == 'video' &&
            !remoteStream.getVideoTracks().any((track) => track.id == event.track.id)) {
          await remoteStream.addTrack(event.track);
        }
      }
      renderer.srcObject = remoteStream;
      if (event.track.kind == 'audio') {
        event.track.enabled = true;
        await Helper.setSpeakerphoneOn(_speaker);
      }
      if (mounted) setState(() {});
    };
    pc.onConnectionState = (state) {
      if (mounted) setState(() {
        _status = state == RTCPeerConnectionState.RTCPeerConnectionStateConnected
            ? 'متصل' : 'جارٍ ربط الاتصال...';
      });
    };
    return pc;
  }

  Future<void> _createOffer(String remoteId) async {
    if (_sentOffers.contains(remoteId)) return;
    _sentOffers.add(remoteId);
    final pc = await _peer(remoteId);
    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);
    await _sendSignal(remoteId, 'offer', {'sdp': offer.sdp, 'type': offer.type});
  }

  Future<void> _handleSignal(Map<String, dynamic> row) async {
    final signalId = row['id']?.toString();
    if (signalId != null && !_handledSignals.add(signalId)) return;
    if (row['to_user'] != _client.auth.currentUser?.id ||
        row['from_user'] == _client.auth.currentUser?.id) return;
    final type = row['signal_type']?.toString();
    final payload = Map<String, dynamic>.from(row['payload'] as Map);
    final remoteId = row['from_user'].toString();
    final pc = await _peer(remoteId);
    if (type == 'offer') {
      await pc.setRemoteDescription(RTCSessionDescription(payload['sdp'] as String, payload['type'] as String));
      final pending = _pendingIce.remove(remoteId) ?? [];
      for (final candidate in pending) { await pc.addCandidate(candidate); }
      final answer = await pc.createAnswer();
      await pc.setLocalDescription(answer);
      await _sendSignal(remoteId, 'answer', {'sdp': answer.sdp, 'type': answer.type});
    } else if (type == 'answer') {
      await pc.setRemoteDescription(RTCSessionDescription(payload['sdp'] as String, payload['type'] as String));
      final pending = _pendingIce.remove(remoteId) ?? [];
      for (final candidate in pending) { await pc.addCandidate(candidate); }
    } else if (type == 'ice') {
      final candidate = RTCIceCandidate(
        payload['candidate'] as String,
        payload['sdpMid'] as String?,
        payload['sdpMLineIndex'] as int?,
      );
      final description = await pc.getRemoteDescription();
      if (description == null) {
        (_pendingIce[remoteId] ??= []).add(candidate);
      } else {
        await pc.addCandidate(candidate);
      }
    }
  }

  Future<void> _sendSignal(String to, String type, Map<String, dynamic> payload) async {
    await _client.from('call_signals').insert({
      'call_id': widget.callId, 'from_user': _client.auth.currentUser!.id,
      'to_user': to, 'signal_type': type, 'payload': payload,
    });
  }

  Future<void> _refreshParticipants() async {
    final rows = await _client.from('call_participants').select('user_id,status')
        .eq('call_id', widget.callId);
    final active = rows.where((r) => r['status'] == 'joined').length;
    if (mounted) setState(() => _status = 'المشاركون المتصلون: $active');
  }

  Future<void> _toggleMic() async {
    _muted = !_muted;
    for (final t in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) { t.enabled = !_muted; }
    if (mounted) setState(() {});
  }

  Future<void> _toggleCamera() async {
    _cameraOff = !_cameraOff;
    for (final t in _localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) { t.enabled = !_cameraOff; }
    if (mounted) setState(() {});
  }

  Future<void> _switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? [];
    if (tracks.isNotEmpty) await Helper.switchCamera(tracks.first);
  }

  Future<void> _endCall() async {
    if (_ending) return;
    _ending = true;
    try {
      final uid = _client.auth.currentUser!.id;
      await _client.from('call_participants').update({
        'status': 'left', 'left_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('call_id', widget.callId).eq('user_id', uid);
      if (widget.isCaller) {
        await _client.from('call_sessions').update({
          'status': 'ended', 'ended_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', widget.callId);
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _signalChannel?.unsubscribe();
    _participantChannel?.unsubscribe();
    for (final pc in _peers.values) { pc.close(); }
    for (final r in _remoteRenderers.values) { r.srcObject = null; r.dispose(); }
    _localRenderer.srcObject = null;
    _localRenderer.dispose();
    for (final t in _localStream?.getTracks() ?? <MediaStreamTrack>[]) { t.stop(); }
    _localStream?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final videoCall = widget.callType != 'audio';
    return Scaffold(
      backgroundColor: const Color(0xFF090711),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090711),
        title: Text(widget.title),
        actions: [Padding(padding: const EdgeInsets.all(14), child: Text(_status, style: const TextStyle(fontSize: 11)))],
      ),
      body: SafeArea(child: Column(children: [
        Expanded(child: !_ready
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(color: Color(0xFF9B6DFF)),
              const SizedBox(height: 16), Text(_status, textAlign: TextAlign.center),
            ]))
          : videoCall
            ? GridView.count(crossAxisCount: 2, children: [
                RTCVideoView(_localRenderer, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
                ..._remoteRenderers.entries.map((e) => RTCVideoView(e.value, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)),
                if (_remoteRenderers.isEmpty) const Center(child: Text('بانتظار الطرف الآخر...')),
              ])
            : Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircleAvatar(radius: 52, backgroundColor: Color(0xFF34264F), child: Icon(Icons.call, size: 48, color: Colors.white)),
                const SizedBox(height: 18), Text(widget.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8), Text(_status, style: const TextStyle(color: Colors.white70)),
              ])),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), child: Wrap(
          alignment: WrapAlignment.center, spacing: 18, runSpacing: 14, children: [
            _control(_muted ? Icons.mic_off : Icons.mic, _toggleMic, _muted),
            if (videoCall) _control(_cameraOff ? Icons.videocam_off : Icons.videocam, _toggleCamera, _cameraOff),
            if (videoCall) _control(Icons.cameraswitch, _switchCamera, false),
            _control(_speaker ? Icons.volume_up : Icons.hearing, () async {
              _speaker = !_speaker;
              await Helper.setSpeakerphoneOn(_speaker);
              if (mounted) setState(() {});
            }, !_speaker),
            _control(Icons.call_end, _endCall, true),
          ],
        )),
      ])),
    );
  }

  Widget _control(IconData icon, VoidCallback action, bool active) => InkWell(
    onTap: action,
    borderRadius: BorderRadius.circular(40),
    child: CircleAvatar(radius: 28,
      backgroundColor: active ? Colors.redAccent : Colors.white12,
      child: Icon(icon, color: Colors.white)),
  );
}
