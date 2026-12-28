import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:moyoung_ble_plugin/moyoung_ble.dart';

void main() => runApp(const DexProbe());
class DexProbe extends StatelessWidget {
  const DexProbe({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DexOS · P114',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff7fefe7), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xff070d16)),
    home: const ProbeScreen());
}
class ProbeScreen extends StatefulWidget {
  const ProbeScreen({super.key});
  @override
  State<ProbeScreen> createState() => _ProbeScreenState();
}
class _ProbeScreenState extends State<ProbeScreen> {
  final ble = MoYoungBle();
  final found = <String, BleScanBean>{};
  final subscriptions = <StreamSubscription<dynamic>>[];
  String? selected, activeAddress;
  String status = 'Pronto';
  String? firmware;
  final capabilities = <String, String>{};
  static const diagnostics = MethodChannel('method_connection');
  int? battery, platform;
  bool busy = false, connected = false, requested = false;
  bool scanning = false, closing = false, verifying = false, scanUncertain = false;
  int generation = 0;
  Timer? deadline, talkPoll;
  bool talkActive = false, talkBusy = false, talkPolling = false;
  int talkGeneration = 0;
  String talkStatus = 'Disattivo';
  Map<String, String>? confirmedAudio;
  Map<String, dynamic> get talkArgs => {'address': activeAddress ?? ''};
  Future<void> cancelTalk() async {
    talkGeneration++;
    try { await diagnostics.invokeMethod('dexTalkCancel').timeout(const Duration(seconds: 2)); } catch (_) {}
    talkPoll?.cancel();
    if (mounted) setState(() { talkActive = false; talkBusy = false; talkStatus = 'Disattivo'; });
  }
  Future<void> setupTalk() async {
    if (!connected || platform != 6 || busy || talkActive || talkBusy) return;
    final token = generation, talkToken = ++talkGeneration;
    setState(() { talkBusy = true; confirmedAudio = null; talkStatus = 'Verifica audio…'; });
    try {
      final mic = await diagnostics.invokeMethod<bool>('dexTalkMic', talkArgs).timeout(const Duration(seconds: 45));
      if (!mounted || token != generation || talkToken != talkGeneration || !connected) return;
      if (mic != true) throw StateError('Microfono non autorizzato');
      final candidates = await diagnostics.invokeListMethod<Map<dynamic,dynamic>>('dexTalkCandidates', talkArgs).timeout(const Duration(seconds: 5));
      if (!mounted || token != generation || talkToken != talkGeneration || !connected) return;
      if (candidates == null || candidates.isEmpty) throw StateError('Nessun ingresso HFP: abbina anche il Bluetooth audio del P114');
      final chosen = await showModalBottomSheet<String>(context: context, builder: (ctx) => SafeArea(child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text('Seleziona il dispositivo audio del P114'), subtitle: Text('Non scegliere cuffie o altri dispositivi. Nessuna registrazione ora.')),
          for (final item in candidates) ListTile(title: Text(item['name']?.toString() ?? '?'), onTap: () => Navigator.pop(ctx, item['uid']?.toString())),
      ])));
      if (!mounted || token != generation || talkToken != talkGeneration || !connected || chosen == null) return;
      final route = await diagnostics.invokeMapMethod<String,String>('dexTalkEnroll', {...talkArgs, 'uid': chosen}).timeout(const Duration(seconds: 5));
      if (!mounted || token != generation || talkToken != talkGeneration || !connected) return;
      if (route == null || route['inputUID'] == null || route['outputUID'] == null) throw StateError('Ingresso e uscita HFP non confermati');
      final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Conferma P114'), content: Text('Il percorso audio rilevato è ${route['name']}. Confermi che microfono e altoparlante appartengono al tuo P114 selezionato?'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confermo'))]));
      if (!mounted || token != generation || talkToken != talkGeneration || !connected) return;
      setState(() { confirmedAudio = yes == true ? route : null; talkStatus = yes == true ? 'Audio confermato. Nessuna registrazione.' : 'Disattivo'; });
    } catch (e) { if (mounted && token == generation && talkToken == talkGeneration) setState(() { talkStatus = e is StateError ? e.message : 'Configurazione audio non riuscita'; }); }
    finally { if (mounted && token == generation && talkToken == talkGeneration) setState(() { talkBusy = false; }); }
  }
  Future<void> armTalk() async {
    final audio = confirmedAudio;
    if (audio == null || talkBusy || talkActive || !connected || platform != 6) return;
    final token = generation, talkToken = ++talkGeneration;
    setState(() { talkBusy = true; });
    try {
      final yes = await diagnostics.invokeMethod<bool>('dexTalkArm', {...talkArgs, ...audio}).timeout(const Duration(seconds: 3));
      if (!mounted || token != generation || talkToken != talkGeneration || !connected) return;
      setState(() { talkActive = yes == true; talkStatus = yes == true ? 'Pronto: tocca Trova telefono sul P114. Ascolto locale max 6 s.' : 'Attivazione non riuscita'; });
      if (yes == true) { talkPoll?.cancel(); talkPoll = Timer.periodic(const Duration(milliseconds: 250), (_) => unawaited(pollTalk(token))); }
    } catch (_) { if (mounted && token == generation && talkToken == talkGeneration) setState(() { talkStatus = 'Attivazione non riuscita'; }); }
    finally { if (mounted && token == generation && talkToken == talkGeneration) setState(() { talkBusy = false; }); }
  }
  Future<void> pollTalk(int token) async {
    if (talkPolling || !talkActive || token != generation || !connected) return;
    talkPolling = true;
    try {
      final state = await diagnostics.invokeMapMethod<String,dynamic>('dexTalkStatus', talkArgs).timeout(const Duration(seconds: 2));
      if (!mounted || token != generation) return;
      setState(() { talkActive = state?['active'] == true; talkStatus = state?['text']?.toString() ?? 'Disattivo'; });
      if (!talkActive) talkPoll?.cancel();
    } catch (_) { await cancelTalk(); }
    finally { talkPolling = false; }
  }

  Completer<int?>? batteryWaiter;
  @override
  void initState() {
    super.initState();
    subscriptions.add(ble.bleScanEveStm.listen((e) {
      if (!mounted || !scanning || requested) return;
      if (e.isCompleted) {
        deadline?.cancel();
        setState(() { scanning = false; busy = false; scanUncertain = false; status = found.isEmpty ? 'P114 non trovato' : found.length > 1 ? 'Più P114 rilevati: allontana gli altri' : 'Seleziona il tuo P114'; });
      } else if (e.name.trim().toUpperCase() == 'P114' && e.address.isNotEmpty) {
        setState(() { found[e.address] = e; if (found.length == 1) selected = e.address; });
      }
    }, onError: (Object e) => unawaited(stopScan('Scansione non riuscita'))));
    subscriptions.add(ble.connStateEveStm.listen((e) {
      if (!mounted || !requested || closing) return;
      if (e.connectState == 2 && !connected) {
        unawaited(verifyConnected(generation));
      } else if (e.connectState == 0 && connected) {
        unawaited(checkLost(generation));
      }
    }, onError: (Object e) { if (mounted && requested && !closing) unawaited(disconnect(reason: 'Errore Bluetooth')); }));
    subscriptions.add(ble.findPhoneEveStm.listen((e) {
      if (!mounted || !talkActive || !connected || closing || activeAddress == null) return;
      if (e.type != FindPhoneType.find && e.type != FindPhoneType.complete) return;
      unawaited(diagnostics.invokeMethod('dexTalkEvent', {...talkArgs, 'find': e.type == FindPhoneType.find}).timeout(const Duration(seconds: 3)).then<void>((_) {}, onError: (Object _, StackTrace __) { unawaited(cancelTalk()); }));
    }, onError: (Object _, StackTrace __) { unawaited(cancelTalk()); }));
    subscriptions.add(ble.deviceBatteryEveStm.listen((e) {
      final waiter = batteryWaiter;
      if (mounted && connected && requested && !closing && waiter != null && !waiter.isCompleted && e.type == DeviceBatteryType.deviceBattery) {
        waiter.complete(e.deviceBattery);
      }
    }, onError: (Object e) { final w = batteryWaiter; if (w != null && !w.isCompleted) w.completeError(e); }));
  }
  Future<void> stopScan(String reason) async {
    if (!mounted || requested || (!scanning && !scanUncertain)) return;
    deadline?.cancel();
    final token = ++generation;
    setState(() { scanning = false; busy = true; status = 'Termino la ricerca…'; });
    bool stopped = false;
    try { await ble.cancelScan.timeout(const Duration(seconds: 4)); stopped = true; } catch (_) {}
    if (mounted && generation == token) setState(() { busy = false; scanUncertain = !stopped; status = stopped ? reason : 'Ricerca non terminata: riprova a fermarla'; });
  }
  Future<void> scan() async {
    if (busy || requested || scanUncertain) return;
    final token = ++generation;
    setState(() { found.clear(); selected = null; firmware = null; battery = null; platform = null; status = 'Ricerca del P114…'; busy = true; scanning = true; });
    deadline = Timer(const Duration(seconds: 12), () {
      if (mounted && generation == token && scanning) unawaited(stopScan(found.isEmpty ? 'P114 non trovato' : 'Seleziona il tuo P114'));
    });
    try {
      final started = await ble.startScan(10000).timeout(const Duration(seconds: 12));
      if (mounted && generation == token && scanning && !started) await stopScan('Scansione non avviata');
    } catch (_) { if (mounted && generation == token && scanning) await stopScan('Bluetooth non disponibile'); }
  }
  Future<void> connect() async {
    final entry = found[selected];
    if (entry == null || found.length != 1 || busy || requested || scanUncertain) return;
    deadline?.cancel();
    final token = ++generation;
    setState(() { requested = true; busy = true; activeAddress = entry.address; platform = entry.platform; firmware = null; battery = null; capabilities.clear(); status = 'Connessione…'; });
    deadline = Timer(const Duration(seconds: 15), () {
      if (mounted && generation == token && requested && !connected) unawaited(disconnect(reason: 'Connessione scaduta'));
    });
    try {
      await ble.cancelScan.timeout(const Duration(seconds: 4));
      if (!mounted || generation != token || !requested) return;
      await ble.connect(ConnectBean(autoConnect: false, address: entry.address)).timeout(const Duration(seconds: 8));
      if (mounted && generation == token && requested && !connected) await verifyConnected(token);
    } catch (_) { if (mounted && generation == token) await disconnect(reason: 'Connessione non riuscita'); }
  }
  Future<void> verifyConnected(int token) async {
    if (verifying || !requested || connected || closing || activeAddress == null) return;
    verifying = true;
    try {
      final yes = await ble.isConnected(activeAddress!).timeout(const Duration(seconds: 4));
      if (!mounted || token != generation || !requested || closing || !yes) return;
      deadline?.cancel();
      setState(() { connected = true; busy = false; status = 'Connesso tramite MoYoung'; });
      unawaited(readInformation());
    } catch (_) { if (mounted && token == generation) unawaited(disconnect(reason: 'Connessione non verificata')); }
    finally { verifying = false; }
  }
  Future<void> checkLost(int token) async {
    final id = activeAddress;
    if (id == null) return;
    try {
      final yes = await ble.isConnected(id).timeout(const Duration(seconds: 4));
      if (!mounted || generation != token || closing || yes) return;
      await disconnect(reason: 'Connessione interrotta');
    } catch (_) { if (mounted && generation == token && !closing) await disconnect(reason: 'Connessione non verificata'); }
  }
  Future<void> readInformation() async {
    if (!connected || !requested || busy || closing) return;
    final token = generation;
    setState(() { busy = true; battery = null; firmware = null; status = 'Lettura versione e batteria…'; });
    Completer<int?>? waiter;
    try {
      final version = await ble.queryFirmwareVersion.timeout(const Duration(seconds: 8));
      if (!mounted || token != generation || !connected) return;
      if (version.trim().isEmpty) throw StateError('Versione vuota');
      setState(() { firmware = version; });
      waiter = Completer<int?>(); batteryWaiter = waiter;
      final batteryFuture = waiter.future.timeout(const Duration(seconds: 8));
      // Await both the SDK request and the corresponding asynchronous response.
      final result = await Future.wait<int?>([ble.queryDeviceBattery.timeout(const Duration(seconds: 8)).then<int?>((_) => null), batteryFuture]);
      if (!mounted || token != generation || !connected) return;
      if (result[1] == null || result[1]! < 0) throw StateError('Batteria non ricevuta');
      setState(() { battery = result[1]; status = 'Lettura completata'; busy = false; });
    } catch (_) { if (mounted && token == generation) setState(() { busy = false; status = 'Lettura incompleta'; }); }
    finally { if (identical(batteryWaiter, waiter)) batteryWaiter = null; }
  }
  Future<void> testLink() async {
    if (!connected || !requested || busy || closing || activeAddress == null) return;
    final token = generation;
    final id = activeAddress!;
    final watch = Stopwatch()..start();
    setState(() { busy = true; status = 'Verifica stabilità: 0/20 s'; });
    try {
      while (watch.elapsedMilliseconds < 20000) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted || token != generation || !connected || closing) return;
        if (!await ble.isConnected(id).timeout(const Duration(seconds: 3))) {
          if (mounted && token == generation) await disconnect(reason: 'Connessione persa durante il test');
          return;
        }
        if (!mounted || token != generation || !connected) return;
        setState(() { status = 'Verifica stabilità: ${watch.elapsed.inSeconds.clamp(0,20)}/20 s'; });
      }
      // A fresh device query, not merely the cached native connection state.
      final version = await ble.queryFirmwareVersion.timeout(const Duration(seconds: 8));
      if (!mounted || token != generation || !connected) return;
      if (version.trim().isEmpty) throw StateError('Versione non ricevuta');
      setState(() { busy = false; firmware = version; status = 'MoYoung: collegamento attivo per 20 s'; });
    } catch (_) { if (mounted && token == generation) await disconnect(reason: 'Test di stabilità non riuscito'); }
  }
  Future<void> readCapabilities({bool fingerprintOnly = false}) async {
    if (!connected || !requested || busy || closing || activeAddress == null || platform != 6) return;
    final token = generation;
    final id = activeAddress!;
    setState(() { busy = true; capabilities.clear(); status = fingerprintOnly ? 'Lettura identificativi hardware…' : 'Verifica funzioni native…'; });
    final steps = fingerprintOnly
      ? const {'Piattaforma / chip (raw)': 'dexReadPlatform', 'Versione risorse UI': 'dexReadUiVersion'}
      : const {'DFU (stato)': 'dexReadDfu', 'Schermo': 'dexReadScreen', 'AI nativa': 'dexReadAi'};
    try {
      for (final entry in steps.entries) {
        if (!mounted || token != generation || !connected || closing) return;
        if (!await ble.isConnected(id).timeout(const Duration(seconds: 4))) {
          await disconnect(reason: 'Connessione persa');
          return;
        }
        try {
          final data = await diagnostics.invokeMapMethod<String, dynamic>(entry.value, fingerprintOnly ? {'address': id} : null).timeout(const Duration(seconds: 12));
          if (!mounted || token != generation || !connected || closing) return;
          final error = data?['error'];
          String label = 'Nessuna risposta valida';
          if (error is int && error != 0) {
            label = 'Non confermato (SDK: $error)';
          } else if (error == 0) {
            switch (entry.value) {
              case 'dexReadPlatform':
                final rawPlatform = data?['platform'], rawChip = data?['chip'];
                label = rawPlatform is int && rawPlatform >= 0 && rawChip is int && rawChip >= 0
                  ? 'Piattaforma $rawPlatform · chip $rawChip (raw)' : 'Identificativi non confermati';
                break;
              case 'dexReadUiVersion':
                final ui = data?['value'];
                label = ui is String && ui.trim().isNotEmpty ? ui.trim() : 'Versione non disponibile';
                break;
              case 'dexReadDfu':
                final value = data?['value'];
                label = value is String && value.isNotEmpty ? 'Risposta: $value' : 'Stato sconosciuto';
                break;
              case 'dexReadScreen':
                final w = data?['w'], h = data?['h'];
                label = w is int && h is int && w > 0 && h > 0 ? '$w × $h px' : 'Dimensioni non confermate';
                break;
              case 'dexReadAi':
                final type = data?['type'];
                label = switch (type) {0 => 'Non supportata', 1 => 'DaGPT', 2 => 'AI Watch', 3 => 'DaGPT + AI Watch', _ => 'Sconosciuta'};
                if (type is int && type > 0 && type <= 3) label += data?['stream'] == true ? ' · streaming' : '';
                break;
            }
          }
          setState(() { capabilities[entry.key] = label; });
        } on TimeoutException {
          if (mounted && token == generation) setState(() { capabilities[entry.key] = 'Nessuna risposta (timeout)'; });
          // A native request may remain outstanding after a Dart timeout.
          // End the fingerprint session before permitting another request.
          if (fingerprintOnly && mounted && token == generation) {
            await disconnect(reason: 'Timeout identificativi; riconnetti per riprovare');
          }
          break;
        } on PlatformException catch (e) {
          if (mounted && token == generation) setState(() { capabilities[entry.key] = 'Errore: ${e.code}'; });
          break;
        }
      }
    } catch (_) {
      if (mounted && token == generation) setState(() { status = 'Verifica interrotta'; });
    } finally {
      if (mounted && token == generation && connected) setState(() { busy = false; status = 'Verifica terminata'; });
    }
  }
  Future<void> disconnect({String reason = 'Disconnesso'}) async {
    if (closing) return;
    deadline?.cancel(); generation++;
    closing = true;
    await cancelTalk();
    if (mounted) setState(() { confirmedAudio = null; talkBusy = false; });
    final id = activeAddress;
    final w = batteryWaiter; batteryWaiter = null;
    if (w != null && !w.isCompleted) w.complete(null);
    if (mounted) setState(() { connected = false; busy = true; status = 'Chiusura connessione…'; });
    bool confirmed = false;
    try {
      await ble.disconnect.timeout(const Duration(seconds: 8));
      confirmed = id != null && !await ble.isConnected(id).timeout(const Duration(seconds: 4));
    } catch (_) {}
    closing = false;
    if (mounted) setState(() { status = confirmed ? reason : 'Disconnessione non verificata: riprova'; busy = false; requested = !confirmed; if (confirmed) activeAddress = null; firmware = null; battery = null; platform = null; capabilities.clear(); });
  }
  @override
  void dispose() {
    deadline?.cancel(); generation++;
    talkPoll?.cancel();
    unawaited(diagnostics.invokeMethod('dexTalkCancel').then<void>((_) {}, onError: (Object _, StackTrace __) {}));
    final w = batteryWaiter; batteryWaiter = null;
    if (w != null && !w.isCompleted) w.complete(null);
    if (scanning || scanUncertain) unawaited(ble.cancelScan.then<void>((_) {}, onError: (Object _, StackTrace __) {}));
    if (requested) unawaited(ble.disconnect.then<void>((_) {}, onError: (Object _, StackTrace __) {}));
    for (final s in subscriptions) { unawaited(s.cancel()); }
    super.dispose();
  }
  String masked(String value) => value.length > 4 ? '•••• ${value.substring(value.length - 4)}' : '••••';
  String get batteryText => battery == null || battery! < 0 ? '—' : battery! > 100 ? 'In carica' : '${battery!}%';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('DexOS · P114')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.watch_outlined, size: 48, color: Color(0xff7fefe7)),
      const SizedBox(height: 12),
      Text(status, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
      const SizedBox(height: 20),
      if (busy) const LinearProgressIndicator(),
      for (final entry in found.values) RadioListTile<String>(
        title: Text('P114 · ${masked(entry.address)}'),
        subtitle: Text('Segnale ${entry.mRssi} dBm · piattaforma ${entry.platform}'),
        value: entry.address, groupValue: selected,
        onChanged: busy || requested ? null : (v) => setState(() => selected = v)),
      FilledButton(onPressed: busy || requested || scanUncertain ? null : scan, child: const Text('Cerca P114')),
      OutlinedButton(onPressed: busy || requested || scanUncertain || selected == null || found.length != 1 ? null : connect, child: const Text('Connetti')),
      if (scanUncertain) OutlinedButton(onPressed: busy ? null : () => stopScan('Ricerca terminata'), child: const Text('Ferma ricerca')),
      if (requested) OutlinedButton(onPressed: closing ? null : () => disconnect(), child: const Text('Disconnetti')),
      if (connected) OutlinedButton(onPressed: busy || talkActive || talkBusy ? null : readInformation, child: const Text('Rileggi informazioni')),
      if (connected) FilledButton(onPressed: busy || talkActive || talkBusy ? null : testLink, child: const Text('Verifica stabilità (20 s)')),
      if (connected && platform == 6) FilledButton(onPressed: busy || talkActive || talkBusy ? null : () => readCapabilities(), child: const Text('Verifica funzioni native')),
      if (connected && platform == 6) OutlinedButton(onPressed: busy || talkActive || talkBusy ? null : () => readCapabilities(fingerprintOnly: true), child: const Text('Leggi identificativi hardware')),
      if (connected && platform == 6) ...[
        const Divider(),
        const Text('Test audio P114', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
        const Text('Tocco del menu Trova telefono, non del quadrante. Test locale con risposta sintetica, nessuna AI o registrazione salvata.'),
        const SizedBox(height: 8),
        Text(talkStatus, style: TextStyle(color: talkActive ? Colors.orangeAccent : Colors.white70)),
        OutlinedButton(onPressed: busy || talkBusy || talkActive ? null : setupTalk, child: const Text('Configura audio P114')),
        FilledButton(onPressed: busy || talkBusy || talkActive || confirmedAudio == null ? null : armTalk, child: const Text('Attiva test una volta')),
        OutlinedButton(onPressed: talkActive || talkBusy ? cancelTalk : null, child: const Text('Annulla e disattiva microfono')),
      ],
      const SizedBox(height: 24),
      ListTile(title: const Text('Firmware'), trailing: Text(firmware ?? '—')),
      ListTile(title: const Text('Piattaforma'), trailing: Text(platform == null ? '—' : platform == 6 ? 'Jieli (6)' : '$platform')),
      ListTile(title: const Text('Batteria'), trailing: Text(batteryText)),
      for (final item in capabilities.entries) ListTile(title: Text(item.key), subtitle: Text(item.value)),
      const SizedBox(height: 16),
      const Text('Diagnostica in sola lettura. Non contiene comandi di aggiornamento firmware. Gli identificativi raw non provano compatibilità firmware, tipo di backup o recupero.', style: TextStyle(color: Colors.white60)),
    ])),
  );
}
