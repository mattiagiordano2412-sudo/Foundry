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
  bool nativeProbeBlocked = false;
  static const diagnostics = MethodChannel('method_connection');
  int? battery, platform;
  bool busy = false, connected = false, requested = false;
  bool scanning = false, closing = false, verifying = false, scanUncertain = false;
  int generation = 0;
  Timer? deadline;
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
    setState(() { found.clear(); capabilities.clear(); nativeProbeBlocked = false; selected = null; firmware = null; battery = null; platform = null; status = 'Ricerca del P114…'; busy = true; scanning = true; });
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
    setState(() { requested = true; busy = true; activeAddress = entry.address; platform = entry.platform; firmware = null; battery = null; nativeProbeBlocked = false; status = 'Connessione…'; });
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
  Future<void> readCapability(String label, String method) async {
    if (!connected || !requested || busy || closing || nativeProbeBlocked || activeAddress == null || platform != 6) return;
    final token = generation;
    final id = activeAddress!;
    setState(() { busy = true; capabilities.remove(label); status = 'Verifica: $label'; });
    try {
      if (!await ble.isConnected(id).timeout(const Duration(seconds: 4))) {
        await disconnect(reason: 'Connessione persa');
        return;
      }
      final data = await diagnostics.invokeMapMethod<String, dynamic>(method, (method == 'dexReadPlatform' || method == 'dexReadUiVersion') ? {'address': id} : null).timeout(const Duration(seconds: 10));
      if (!mounted || token != generation || !connected || closing) return;
      final error = data?['error'];
      String valueLabel = 'Nessuna risposta valida';
      if (error is int && error != 0) {
        valueLabel = 'Non confermato (SDK: $error)';
      } else if (error == 0) {
        switch (method) {
          case 'dexReadPlatform':
            final rawPlatform = data?['platform'], rawChip = data?['chip'];
            valueLabel = rawPlatform is int && rawPlatform >= 0 && rawChip is int && rawChip >= 0 ? 'Piattaforma $rawPlatform · chip $rawChip (raw)' : 'Identificativi non confermati';
            break;
          case 'dexReadUiVersion':
            final ui = data?['value'];
            valueLabel = ui is String && ui.trim().isNotEmpty ? ui.trim() : 'Versione non disponibile';
            break;
          case 'dexReadDfu':
            final value = data?['value'];
            valueLabel = value is String && value.isNotEmpty ? 'Risposta: $value' : 'Stato sconosciuto';
            break;
          case 'dexReadScreen':
            final w = data?['w'], h = data?['h'];
            valueLabel = w is int && h is int && w > 0 && h > 0 ? '$w × $h px' : 'Dimensioni non confermate';
            break;
          case 'dexReadAi':
            final type = data?['type'];
            valueLabel = switch (type) {0 => 'Non supportata', 1 => 'DaGPT', 2 => 'AI Watch', 3 => 'DaGPT + AI Watch', _ => 'Sconosciuta'};
            if (type is int && type > 0 && type <= 3 && data?['stream'] == true) valueLabel += ' · streaming';
            break;
        }
      }
      setState(() { capabilities[label] = valueLabel; status = 'Lettura terminata: $label'; });
    } on TimeoutException {
      if (mounted && token == generation && connected) setState(() {
        capabilities[label] = 'Nessuna risposta (timeout)';
        nativeProbeBlocked = true;
        status = 'Disconnetti e riconnetti prima di un altro test';
      });
    } on PlatformException catch (e) {
      if (mounted && token == generation) setState(() {
        capabilities[label] = 'Errore: ${e.code}';
        nativeProbeBlocked = true;
        status = 'Disconnetti e riconnetti prima di un altro test';
      });
    } catch (_) {
      if (mounted && token == generation) setState(() { nativeProbeBlocked = true; status = 'Verifica interrotta: riconnetti'; });
    } finally {
      if (mounted && token == generation && connected) setState(() { busy = false; });
    }
  }
  Future<void> disconnect({String reason = 'Disconnesso'}) async {
    if (closing) return;
    deadline?.cancel(); generation++;
    closing = true;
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
    if (mounted) setState(() { status = confirmed ? reason : 'Disconnessione non verificata: riprova'; busy = false; requested = !confirmed; if (confirmed) activeAddress = null; firmware = null; battery = null; platform = null; });
  }
  @override
  void dispose() {
    deadline?.cancel(); generation++;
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
      if (connected) OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : readInformation, child: const Text('Rileggi informazioni')),
      if (connected) FilledButton(onPressed: busy || nativeProbeBlocked ? null : testLink, child: const Text('Verifica stabilità (20 s)')),
      if (connected && platform == 6) ...[
        FilledButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('AI nativa', 'dexReadAi'), child: const Text('Verifica AI nativa')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('Schermo', 'dexReadScreen'), child: const Text('Verifica schermo')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('DFU (stato)', 'dexReadDfu'), child: const Text('Verifica DFU')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('Piattaforma / chip (raw)', 'dexReadPlatform'), child: const Text('Leggi piattaforma / chip')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('Versione risorse UI', 'dexReadUiVersion'), child: const Text('Leggi versione UI')),
        if (nativeProbeBlocked) const Text('Il test precedente non ha risposto. Disconnetti, poi riconnetti al P114 per proseguire.', style: TextStyle(color: Colors.orangeAccent)),
      ],
      const SizedBox(height: 24),
      ListTile(title: const Text('Firmware'), trailing: Text(firmware ?? '—')),
      ListTile(title: const Text('Piattaforma'), trailing: Text(platform == null ? '—' : platform == 6 ? 'Jieli (6)' : '$platform')),
      ListTile(title: const Text('Batteria'), trailing: Text(batteryText)),
      for (final item in capabilities.entries) ListTile(title: Text(item.key), subtitle: Text(item.value)),
      const SizedBox(height: 16),
      const Text('Diagnostica in sola lettura. Non contiene comandi di aggiornamento firmware. La verifica del canale OTA e del recupero del P114 è separata.', style: TextStyle(color: Colors.white60)),
    ])),
  );
}
