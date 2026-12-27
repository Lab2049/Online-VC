import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:peerdart/peerdart.dart';

void main() => runApp(const MaterialApp(home: CallPage()));

class CallPage extends StatefulWidget {
  const CallPage({super.key});
  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  static const prefix = 'voicecall-app-';
  final code = '${100000 + Random.secure().nextInt(900000)}';
  final friend = TextEditingController();
  late final Peer peer = Peer(id: '$prefix$code');
  MediaConnection? call;
  MediaStream? mic;
  String status = 'Connecting...';
  bool ringing = false, speaker = false, muted = false;

  @override
  void initState() {
    super.initState();
    peer.on('open').listen((_) => say('Ready'));
    peer.on('error').listen((e) => end('Error: $e'));
    peer.on<MediaConnection>('call').listen((c) {
      if (call != null) return c.close();
      watch(c);
      setState(() {
        ringing = true;
        status = 'Incoming call';
      });
    });
  }

  void say(String text) {
    if (mounted) setState(() => status = text);
  }

  void watch(MediaConnection c) {
    call = c;
    c.on<MediaStream>('stream').listen((_) async {
      await Helper.setSpeakerphoneOn(speaker);
      say('In call');
    });
    c.on('close').listen((_) {
      if (call == c) end('Call ended');
    });
  }

  Future<bool> openMic() async {
    try {
      mic = await navigator.mediaDevices.getUserMedia({'audio': true, 'video': false});
      return true;
    } catch (_) {
      say('Allow microphone access, then try again.');
      return false;
    }
  }

  Future<void> start() async {
    final to = friend.text.trim();
    if (to.length != 6 || to == code) return say('Enter the other 6-digit code.');
    if (!await openMic()) return;
    watch(peer.call('$prefix$to', mic!));
    say('Calling...');
  }

  Future<void> answer() async {
    final c = call;
    if (!await openMic() || call != c || c == null) return;
    c.answer(mic!);
    setState(() => ringing = false);
  }

  void end(String text) {
    final c = call;
    call = null;
    c?.close();
    mic?.getTracks().forEach((t) => t.stop());
    mic = null;
    if (!mounted) return;
    setState(() {
      ringing = muted = speaker = false;
      status = text;
    });
  }

  Widget button(String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: FilledButton(onPressed: onTap, child: Text(label)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Voice call')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          const Text('Your code'),
          Text(code, style: const TextStyle(fontSize: 44, letterSpacing: 6)),
          if (call == null) ...[
            TextField(
              controller: friend,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: "Other person's code"),
            ),
            button('Call', start),
          ] else ...[
            if (ringing) button('Answer', answer),
            button(speaker ? 'Use earpiece' : 'Use speaker', () {
              setState(() => speaker = !speaker);
              Helper.setSpeakerphoneOn(speaker);
            }),
            button(muted ? 'Unmute' : 'Mute', () {
              if (mic == null) return;
              setState(() => muted = !muted);
              mic!.getAudioTracks().first.enabled = !muted;
            }),
            button('End call', () => end('Call ended')),
          ],
          const SizedBox(height: 16),
          Text(status),
        ]),
      );
}
