import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sip_ua/sip_ua.dart';

void main() => runApp(const MyIpSoftphone());

class MyIpSoftphone extends StatelessWidget {
  const MyIpSoftphone({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF087F70);
    return MaterialApp(
      title: 'MyIP Softphone',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7F7),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
        useMaterial3: true,
      ),
      home: const SoftphoneHome(),
    );
  }
}

class SipAccount {
  String label, user, authUser, password, domain, wsUrl;
  SipAccount({
    this.label = 'My SIP',
    this.user = '',
    this.authUser = '',
    this.password = '',
    this.domain = '',
    this.wsUrl = '',
  });
}

class SoftphoneHome extends StatefulWidget {
  const SoftphoneHome({super.key});
  @override
  State<SoftphoneHome> createState() => _SoftphoneHomeState();
}

class _SoftphoneHomeState extends State<SoftphoneHome> implements SipUaHelperListener {
  final SIPUAHelper _sip = SIPUAHelper();
  final TextEditingController _number = TextEditingController();
  SipAccount _account = SipAccount();
  Call? _call;
  String _registration = 'Not configured';
  String _transport = 'Offline';
  String _callStatus = 'Ready';
  bool _muted = false, _held = false;
  final List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _sip.addSipUaHelperListener(this);
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _account = SipAccount(
        label: p.getString('label') ?? 'My SIP',
        user: p.getString('user') ?? '',
        authUser: p.getString('authUser') ?? '',
        password: p.getString('password') ?? '',
        domain: p.getString('domain') ?? '',
        wsUrl: p.getString('wsUrl') ?? '',
      );
      if (_account.user.isNotEmpty) _registration = 'Saved — tap Connect';
    });
  }

  Future<void> _saveAccount(SipAccount a) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('label', a.label);
    await p.setString('user', a.user);
    await p.setString('authUser', a.authUser);
    await p.setString('password', a.password);
    await p.setString('domain', a.domain);
    await p.setString('wsUrl', a.wsUrl);
    setState(() => _account = a);
  }

  void _connect() {
    if (_account.user.trim().isEmpty ||
        _account.domain.trim().isEmpty ||
        _account.password.isEmpty ||
        _account.wsUrl.trim().isEmpty) {
      _show('আগে SIP Account সেটিংস পূরণ করো');
      return;
    }
    final settings = UaSettings()
      ..webSocketUrl = _account.wsUrl.trim()
      ..uri = 'sip:${_account.user.trim()}@${_account.domain.trim()}'
      ..authorizationUser = (_account.authUser.trim().isEmpty
          ? _account.user.trim() : _account.authUser.trim())
      ..password = _account.password
      ..displayName = _account.label
      ..userAgent = 'MyIP-Softphone/1.0'
      ..transportType = TransportType.WS
      ..register = true
      ..dtmfMode = DtmfMode.RFC2833;
    setState(() => _registration = 'Connecting…');
    _sip.start(settings);
  }

  void _disconnect() {
    _sip.unregister();
    _sip.stop();
    setState(() {
      _registration = 'Disconnected';
      _transport = 'Offline';
    });
  }

  Future<void> _openSettings() async {
    final label = TextEditingController(text: _account.label);
    final user = TextEditingController(text: _account.user);
    final auth = TextEditingController(text: _account.authUser);
    final pass = TextEditingController(text: _account.password);
    final domain = TextEditingController(text: _account.domain);
    final ws = TextEditingController(text: _account.wsUrl);
    final result = await showModalBottomSheet<SipAccount>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('SIP Account', style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 14),
              _field(label, 'Account name'),
              _field(user, 'SIP username'),
              _field(auth, 'Authorization username (optional)'),
              _field(pass, 'SIP password', secret: true),
              _field(domain, 'SIP domain / registrar host', hint: 'sip.example.com'),
              _field(ws, 'SIP WebSocket URL', hint: 'wss://sip.example.com:8089/ws'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, SipAccount(
                  label: label.text, user: user.text, authUser: auth.text,
                  password: pass.text, domain: domain.text, wsUrl: ws.text,
                )),
                child: const Text('Save account'),
              ),
              const SizedBox(height: 8),
              const Text(
                'এই ক্লায়েন্ট WSS/WS SIP + WebRTC media চায়। শুধু UDP SIP port 5060 দিলে হবে না।',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null) {
      await _saveAccount(result);
      _show('SIP Account সংরক্ষণ হয়েছে');
    }
  }

  Widget _field(TextEditingController c, String label, {String? hint, bool secret = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          obscureText: secret,
          decoration: InputDecoration(
            labelText: label, hintText: hint,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  void _dial() {
    final target = _number.text.trim();
    if (target.isEmpty) return;
    if (!_sip.registered) {
      _show('SIP account registered নয়');
      return;
    }
    _sip.call(target, voiceOnly: true);
    setState(() {
      _callStatus = 'Calling $target…';
      _history.insert(0, 'Outgoing  $target');
    });
  }

  void _answer() {
    final c = _call;
    if (c == null) return;
    c.answer(_sip.buildCallOptions(true));
    setState(() => _callStatus = 'Connected');
  }

  void _hangup() {
    _call?.hangup();
    setState(() {
      _call = null;
      _callStatus = 'Call ended';
      _muted = false;
      _held = false;
    });
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void registrationStateChanged(RegistrationState state) {
    if (!mounted) return;
    setState(() => _registration = state.state.toString().split('.').last);
  }

  @override
  void transportStateChanged(TransportState state) {
    if (!mounted) return;
    setState(() => _transport = state.state.toString().split('.').last);
  }

  @override
  void callStateChanged(Call call, CallState state) {
    if (!mounted) return;
    setState(() {
      _call = call;
      _callStatus = state.state.toString().split('.').last;
      if (state.state == CallStateEnum.ENDED || state.state == CallStateEnum.FAILED) {
        _call = null;
        _muted = false;
        _held = false;
      }
      if (call.direction == Direction.INCOMING && state.state == CallStateEnum.CALL_INITIATION) {
        _history.insert(0, 'Incoming  ${call.remote_identity ?? 'Unknown'}');
      }
    });
  }

  @override
  void onNewMessage(SIPMessageRequest msg) {}
  @override
  void onNewNotify(Notify ntf) {}
  @override
  void onNewReinvite(ReInvite event) {}

  @override
  void dispose() {
    _sip.removeSipUaHelperListener(this);
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _call != null;
    final incoming = active && _call!.direction == Direction.INCOMING &&
        _call!.state == CallStateEnum.CALL_INITIATION;
    return Scaffold(
      appBar: AppBar(
        title: const Text('MyIP Softphone', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(onPressed: _openSettings, icon: const Icon(Icons.settings_outlined),
              tooltip: 'SIP Settings'),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'history' ? _show('Recent calls নিচে দেখানো হয়েছে') : _show('MyIP Softphone 1.0'),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'history', child: Text('Call history')),
              PopupMenuItem(value: 'about', child: Text('About')),
            ],
          )
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            _statusCard(),
            const SizedBox(height: 18),
            if (active) _activeCallCard(incoming) else _dialer(),
            const SizedBox(height: 18),
            _historyCard(),
          ],
        ),
      ),
    );
  }

  Widget _statusCard() => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.circle, size: 11, color: _sip.registered ? Colors.green : Colors.orange),
          const SizedBox(width: 8),
          Expanded(child: Text(_account.label, style: const TextStyle(fontWeight: FontWeight.bold))),
          Text(_registration, style: const TextStyle(fontSize: 12)),
        ]),
        const SizedBox(height: 7),
        Text('Transport: $_transport', style: Theme.of(context).textTheme.bodySmall),
        Text(_account.user.isEmpty ? 'No SIP account configured' : '${_account.user}@${_account.domain}',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: _sip.registered ? _disconnect : _connect,
            icon: Icon(_sip.registered ? Icons.link_off : Icons.link),
            label: Text(_sip.registered ? 'Disconnect' : 'Connect'),
          )),
          const SizedBox(width: 10),
          IconButton(onPressed: _openSettings, icon: const Icon(Icons.tune), tooltip: 'Account settings'),
        ])
      ]),
    ),
  );

  Widget _dialer() => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        TextField(
          controller: _number,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.phone,
          style: const TextStyle(fontSize: 28, letterSpacing: 1.5),
          decoration: InputDecoration(
            hintText: 'Enter number or SIP ID',
            border: InputBorder.none,
            suffixIcon: IconButton(
              onPressed: () {
                final s = _number.text;
                if (s.isNotEmpty) _number.text = s.substring(0, s.length - 1);
              },
              icon: const Icon(Icons.backspace_outlined),
            ),
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.65,
          children: const [
            _DialKey('1', ''), _DialKey('2', 'ABC'), _DialKey('3', 'DEF'),
            _DialKey('4', 'GHI'), _DialKey('5', 'JKL'), _DialKey('6', 'MNO'),
            _DialKey('7', 'PQRS'), _DialKey('8', 'TUV'), _DialKey('9', 'WXYZ'),
            _DialKey('*', ''), _DialKey('0', '+'), _DialKey('#', ''),
          ].map((k) => Builder(builder: (ctx) => InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              final state = ctx.findAncestorStateOfType<_SoftphoneHomeState>();
              if (state != null) state._number.text += k.digit;
            },
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(k.digit, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w500)),
              if (k.letters.isNotEmpty) Text(k.letters, style: const TextStyle(fontSize: 9, letterSpacing: 2)),
            ]),
          ))).toList(),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: 76, height: 58,
          child: FilledButton(
            onPressed: _dial,
            style: FilledButton.styleFrom(shape: const StadiumBorder(), backgroundColor: const Color(0xFF087F70)),
            child: const Icon(Icons.call, size: 28),
          ),
        ),
        const SizedBox(height: 8),
        Text(_callStatus, style: Theme.of(context).textTheme.bodySmall),
      ]),
    ),
  );

  Widget _activeCallCard(bool incoming) => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(children: [
        CircleAvatar(radius: 42, child: Icon(incoming ? Icons.call_received : Icons.person, size: 38)),
        const SizedBox(height: 12),
        Text(_call?.remote_display_name ?? _call?.remote_identity ?? 'SIP Call',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(incoming ? 'Incoming call' : _callStatus),
        const SizedBox(height: 22),
        if (incoming)
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _roundAction(Icons.call_end, 'Decline', Colors.red, _hangup),
            _roundAction(Icons.call, 'Answer', Colors.green, _answer),
          ])
        else ...[
          Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 18, children: [
            _roundAction(_muted ? Icons.mic_off : Icons.mic, 'Mute', null, () {
              setState(() => _muted = !_muted);
              _call?.mute(_muted, false);
            }),
            _roundAction(_held ? Icons.play_arrow : Icons.pause, 'Hold', null, () {
              setState(() => _held = !_held);
              if (_held) { _call?.hold(); } else { _call?.unhold(); }
            }),
            _roundAction(Icons.dialpad, 'DTMF', null, _showDtmf),
            _roundAction(Icons.call_end, 'End', Colors.red, _hangup),
          ]),
        ],
      ]),
    ),
  );

  Widget _roundAction(IconData icon, String label, Color? color, VoidCallback action) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        IconButton.filled(
          onPressed: action,
          icon: Icon(icon),
          iconSize: 25,
          style: IconButton.styleFrom(
            backgroundColor: color ?? Theme.of(context).colorScheme.secondaryContainer,
            foregroundColor: color == Colors.red || color == Colors.green ? Colors.white : null,
            fixedSize: const Size(58, 58),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ]);

  void _showDtmf() {
    final tones = TextEditingController();
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Send DTMF'),
      content: TextField(controller: tones, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '1234#')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          if (tones.text.isNotEmpty) _call?.sendDTMF(tones.text);
          Navigator.pop(ctx);
        }, child: const Text('Send')),
      ],
    ));
  }

  Widget _historyCard() => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Recent calls', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_history.isEmpty)
          const Text('No recent calls', style: TextStyle(color: Colors.grey))
        else
          ..._history.take(8).map((h) => ListTile(
            dense: true, contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.call_outlined),
            title: Text(h),
          )),
      ]),
    ),
  );
}

class _DialKey {
  final String digit, letters;
  const _DialKey(this.digit, this.letters);
}
