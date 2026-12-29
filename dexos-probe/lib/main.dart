import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'r7_held.dart';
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
class _P114Candidate {
  final String uuid; final int platform; final bool systemConnected,canAttach;
  _P114Candidate(Map<dynamic,dynamic> x):uuid=x['uuid'] as String,
    platform=x['platform'] as int,
    systemConnected=x['systemConnected']==true,canAttach=x['canAttach']==true;
}
class _ProbeScreenState extends State<ProbeScreen> {
  final ble = MoYoungBle();
  final found = <String, _P114Candidate>{};
  final subscriptions = <StreamSubscription<dynamic>>[];
  String? selected, activeAddress;
  String status = 'Pronto';
  String? firmware;
  final capabilities = <String, String>{};
  bool nativeProbeBlocked = false;
  static const diagnostics = MethodChannel('method_connection');
  int? battery, platform;
  bool busy = false, connected = false, requested = false;
  bool scanning = false, closing = false, verifying = false;
  int generation = 0;
  final fileGate = HeldImportGate();
  bool get fileInspecting => fileGate.busy;
  HeldUfwImport? heldFile;
  Completer<int?>? batteryWaiter;
  @override
  void initState() {
    super.initState();
    subscriptions.add(ble.connStateEveStm.listen((e) {
      if (!mounted || !requested || closing || !connected) return;
      if (e.connectState == 0 || e.connectState == 4) unawaited(checkLost(generation));
    }, onError: (Object e) { if (mounted && requested && !closing) unawaited(disconnect(reason: 'Errore Bluetooth')); }));
    subscriptions.add(ble.deviceBatteryEveStm.listen((e) {
      final waiter = batteryWaiter;
      if (mounted && connected && requested && !closing && waiter != null && !waiter.isCompleted && e.type == DeviceBatteryType.deviceBattery) {
        waiter.complete(e.deviceBattery);
      }
    }, onError: (Object e) { final w = batteryWaiter; if (w != null && !w.isCompleted) w.completeError(e); }));
  }
  Future<bool> identityLink() async =>
      await diagnostics.invokeMethod<bool>('dexIsP114Link').timeout(const Duration(seconds: 4)) == true;
  Future<void> scan() async {
    if (busy || requested || scanning) return;
    final token = ++generation;
    setState(() { found.clear(); capabilities.clear(); nativeProbeBlocked = false; selected = null; firmware = null; battery = null; platform = null; status = 'Cerco anche il P114 già collegato a iOS…'; busy = true; scanning = true; });
    try {
      final rows = await diagnostics.invokeListMethod<dynamic>('dexFindP114').timeout(const Duration(seconds: 13));
      if (!mounted || token != generation) return;
      final results=<String,_P114Candidate>{};
      for (final row in rows??[]) {
        if(row is! Map) continue;
        final candidate=_P114Candidate(row);
        if(candidate.uuid.isNotEmpty) results[candidate.uuid]=candidate;
      }
      setState(() {
        found.addAll(results); selected=found.length==1?found.keys.single:null;
        scanning=false;busy=false;
        status=found.isEmpty?'P114 BLE non trovato (audio e BLE sono distinti)':found.length>1?'Più P114 rilevati: allontana gli altri':found.values.single.canAttach?'P114 trovato: connetti per verificare':'P114 già collegato a iOS, identità SDK ancora da confermare';
      });
    } catch (_) {
      if (mounted && token==generation) setState(() { scanning=false; busy=false; status='Ricerca non riuscita: verifica il Bluetooth e riprova'; });
    }
  }
  Future<void> connect() async {
    final entry=found[selected];
    if(entry==null||!entry.canAttach||found.length!=1||busy||requested)return;
    final token=++generation;
    setState(() { requested=true;busy=true;activeAddress=null;platform=null;firmware=null;battery=null;nativeProbeBlocked=false;status='Collego la sessione MoYoung al P114 selezionato…'; });
    try {
      final started=await diagnostics.invokeMethod<bool>('dexConnectP114',{'uuid':entry.uuid}).timeout(const Duration(seconds: 5));
      if(started!=true) throw StateError('Connessione non avviata');
      final watch=Stopwatch()..start();
      while(watch.elapsedMilliseconds<16000) {
        if(!mounted||token!=generation||!requested||closing)return;
        final ready=await diagnostics.invokeMethod<bool>('dexReadyP114').timeout(const Duration(seconds:3));
        if(ready==true) {await verifyConnected(token);return;}
        await Future<void>.delayed(const Duration(milliseconds:500));
      }
      if(mounted&&token==generation)await disconnect(reason:'Sessione BLE non pronta; connessione iOS conservata');
    } catch (_) {
      if(mounted&&token==generation)await disconnect(reason:'Connessione app non riuscita; riprova la ricerca');
    }
  }
  Future<void> verifyConnected(int token) async {
    if(verifying||!requested||connected||closing)return;
    verifying=true;
    try {
      final info=await diagnostics.invokeMapMethod<String,dynamic>('dexVerifyP114').timeout(const Duration(seconds:9));
      if(!mounted||token!=generation||!requested||closing)return;
      if(info==null || info['ok']!=true||info['firmware']!='MOY-7114-2.0.4'||info['address'] is! String) {
        await disconnect(reason:'P114 non verificato: connessione iOS conservata');return;
      }
      final address=info['address'] as String;
      if(address.isEmpty||!await identityLink()) {await disconnect(reason:'Identità non confermata');return;}
      if(!mounted||token!=generation||!requested||closing)return;
      setState(() {connected=true;busy=false;activeAddress=address;platform=info['platform'] as int?;firmware=info['firmware'] as String;status='Sessione MoYoung confermata sul P114';});
      unawaited(readInformation(reuseVerified:true));
    } catch (_) {if(mounted&&token==generation)await disconnect(reason:'Identità P114 non verificata');}
    finally {verifying=false;}
  }
  Future<void> checkLost(int token) async {
    try {
      final yes=await identityLink();
      if(!mounted||generation!=token||closing||yes)return;
      await disconnect(reason:'Sessione BLE interrotta; connessione iOS conservata');
    } catch (_) {if(mounted&&generation==token&&!closing)await disconnect(reason:'Sessione BLE non verificata');}
  }
  Future<void> readInformation({bool reuseVerified=false}) async {
    if (!connected || !requested || busy || closing) return;
    final token = generation;
    final knownVersion=firmware;
    setState(() { busy = true; battery = null; firmware = null; status = 'Lettura versione e batteria…'; });
    Completer<int?>? waiter;
    try {
      final verified = reuseVerified ? null : await diagnostics.invokeMapMethod<String,dynamic>('dexVerifyP114').timeout(const Duration(seconds: 9));
      final version = reuseVerified && await identityLink() ? knownVersion??'' : verified?['ok']==true ? verified!['firmware'] as String : '';
      if (!mounted || token != generation || !connected) return;
      if (version.trim().isEmpty) throw StateError('Versione vuota');
      setState(() { firmware = version; });
      waiter = Completer<int?>(); batteryWaiter = waiter;
      final batteryFuture = waiter.future.timeout(const Duration(seconds: 8));
      // Await both the SDK request and the corresponding asynchronous response.
      final result = await Future.wait<int?>([ble.queryDeviceBattery.timeout(const Duration(seconds: 8)).then<int?>((_) => null), batteryFuture]);
      if (!mounted || token != generation || !connected) return;
      if (!await identityLink() || result[1] == null || result[1]! < 0) throw StateError('Batteria non ricevuta');
      setState(() { battery = result[1]; status = 'Lettura completata'; busy = false; });
    } catch (_) { if (mounted && token == generation) setState(() { busy = false; nativeProbeBlocked=true; status = 'Lettura incompleta: termina la sessione prima di riprovare'; }); }
    finally { if (identical(batteryWaiter, waiter)) batteryWaiter = null; }
  }
  Future<void> testLink() async {
    if (!connected || !requested || busy || closing || activeAddress == null) return;
    final token = generation;
    final watch = Stopwatch()..start();
    setState(() { busy = true; status = 'Verifica stabilità: 0/20 s'; });
    try {
      while (watch.elapsedMilliseconds < 20000) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted || token != generation || !connected || closing) return;
        if (!await identityLink()) {
          if (mounted && token == generation) await disconnect(reason: 'Connessione persa durante il test');
          return;
        }
        if (!mounted || token != generation || !connected) return;
        setState(() { status = 'Verifica stabilità: ${watch.elapsed.inSeconds.clamp(0,20)}/20 s'; });
      }
      // A fresh device query, not merely the cached native connection state.
      final verified = await diagnostics.invokeMapMethod<String,dynamic>('dexVerifyP114').timeout(const Duration(seconds: 9));
      final version = verified?['ok']==true ? verified!['firmware'] as String : '';
      if (!mounted || token != generation || !connected) return;
      if (version.trim().isEmpty) throw StateError('Versione non ricevuta');
      setState(() { busy = false; firmware = version; status = 'MoYoung: collegamento attivo per 20 s'; });
    } catch (_) { if (mounted && token == generation) await disconnect(reason: 'Test di stabilità non riuscito'); }
  }
  Future<void> readOEMRelease() async {
    if (!mounted || !connected || !requested || busy || closing || nativeProbeBlocked || fileInspecting || activeAddress == null || platform != 6 || firmware != 'MOY-7114-2.0.4') return;
    final token = generation;
    final id = activeAddress!;
    final consent = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Controllo firmware ufficiale'),
      content: const Text('Invia a MoYoung la versione del P114 e il suo indirizzo Bluetooth per chiedere se esiste un aggiornamento ufficiale. Nessun file verrà scaricato o installato.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annulla')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Consenti questa richiesta'))],
    ));
    if (consent != true || !mounted || token != generation || activeAddress != id || !connected || busy || closing || nativeProbeBlocked || fileInspecting) return;
    const label = 'Release OEM';
    setState(() { busy = true; capabilities.remove(label); status = 'Verifica release ufficiale (sola lettura)…'; });
    try {
      if (!await identityLink()) throw StateError('Connessione non confermata');
      final data = await diagnostics.invokeMapMethod<String,dynamic>('dexReadOEMRelease', {'address':id,'consent':true}).timeout(const Duration(seconds:18));
      if (!mounted || token != generation || activeAddress != id || !connected || closing) return;
      final state = data?['state'];
      final error = data?['error'];
      var summary = 'Non confermata ($state)';
      if (state == 'releaseReturned' && error == 0) {
        final version = data?['version']; final ui = data?['uiVersion']; final md5 = data?['md5'];
        summary = 'Versione: $version · MCU ${data?['mcu']} · Tipo ${data?['type']} · UI $ui · MD5 $md5\nPacchetto indicato: ${data?['packageURLPresent']==true ? 'sì' : 'no'} · Note: ${data?['releaseNotesPresent']==true ? 'sì' : 'no'} · Metadati TP: ${data?['tpMetadataPresent']==true ? 'sì' : 'no'}. Nessuna installazione autorizzata.';
      } else if (state == 'noReleaseReturned' && error == 0) {
        summary = 'Nessuna release restituita dal servizio. Non prova che il firmware sia aggiornato.';
      } else if (state == 'sdkError') {
        summary = 'Errore OEM/SDK ($error): aggiornamento non verificato';
      }
      setState(() { capabilities[label] = summary; status = 'Verifica release terminata; nessun download'; if (state == 'timeout' || state == 'stale' || state == 'blocked') nativeProbeBlocked = true; });
    } catch (_) {
      if (mounted && token == generation) setState(() { capabilities[label] = 'Verifica incompleta (nessuna conclusione)'; status = 'Termina la sessione prima di riprovare'; nativeProbeBlocked = true; });
    } finally { if (mounted && token == generation && connected) setState(() { busy = false; }); }
  }
  Future<void> readCapability(String label, String method) async {
    if (!connected || !requested || busy || closing || nativeProbeBlocked || activeAddress == null || platform != 6) return;
    final token = generation;
    final id = activeAddress!;
    setState(() { busy = true; capabilities.remove(label); status = 'Verifica: $label'; });
    try {
      if (!await identityLink()) {
        await disconnect(reason: 'Connessione persa');
        return;
      }
      final data = await diagnostics.invokeMapMethod<String, dynamic>(method, (method == 'dexReadPlatform' || method == 'dexReadUiVersion' || method == 'dexReadAi') ? {'address': id} : null).timeout(const Duration(seconds: 10));
      if (!mounted || token != generation || !connected || closing) return;
      if (method == 'dexReadAi' && (data?['state'] != 'response' || activeAddress != id)) {
        final state = data?['state'];
        setState(() {
          capabilities[label] = state == 'timeout' ? 'Nessuna risposta dal P114 (timeout)' : 'Non confermata ($state)';
          nativeProbeBlocked = true;
          status = 'Termina la sessione prima di riprovare';
        });
        return;
      }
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
            valueLabel = switch (type) {0 => 'Nessuna funzione dichiarata dal P114', 1 => 'DaGPT dichiarata (attivazione non verificata)', 2 => 'Solo AI Watch (quadrante)', 3 => 'DaGPT + AI Watch dichiarate (attivazione non verificata)', _ => 'Modalità sconosciuta'};
            if (type is int && type > 0 && type <= 3 && data?['stream'] == true) valueLabel += ' · streaming';
            break;
        }
      }
      setState(() { capabilities[label] = valueLabel; status = 'Lettura terminata: $label'; });
    } on TimeoutException {
      if (mounted && token == generation && connected) setState(() {
        capabilities[label] = 'Nessuna risposta (timeout)';
        nativeProbeBlocked = true;
        status = 'Termina la sessione e riaprila prima di un altro test';
      });
    } on PlatformException catch (e) {
      if (mounted && token == generation) setState(() {
        capabilities[label] = 'Errore: ${e.code}';
        nativeProbeBlocked = true;
        status = 'Termina la sessione e riaprila prima di un altro test';
      });
    } catch (_) {
      if (mounted && token == generation) setState(() { nativeProbeBlocked = true; status = 'Verifica interrotta: riconnetti'; });
    } finally {
      if (mounted && token == generation && connected) setState(() { busy = false; });
    }
  }
  Future<void> disconnect({String reason = 'Sessione terminata; collegamento iOS conservato'}) async {
    if (closing) return;
    generation++;closing=true;
    final w=batteryWaiter;batteryWaiter=null;if(w!=null&&!w.isCompleted)w.complete(null);
    if(mounted)setState((){connected=false;busy=true;status='Termino la sessione app…';});
    bool confirmed=false;
    try {confirmed=await diagnostics.invokeMethod<bool>('dexEndP114Session').timeout(const Duration(seconds:4))==true;}catch(_){}
    closing=false;
    if(mounted)setState((){status=confirmed?reason:'Chiusura app non confermata: riprova';busy=false;requested=!confirmed;if(confirmed)activeAddress=null;firmware=null;battery=null;platform=null;});
  }
  Future<void> inspectUfw() async {
    final token = fileGate.begin();
    if (token == null) return;
    setState(() { heldFile = null; });
    HeldUfwImport result;
    try {
      result = HeldUfwImport.decode(await diagnostics.invokeMethod<Object?>('dexInspectUfw', {'ticket': token}).timeout(const Duration(seconds: 65)));
    } catch (_) {
      if (!fileGate.accepts(token)) return;
      try { await diagnostics.invokeMethod<bool>('dexCancelUfwInspection', {'ticket': token}).timeout(const Duration(seconds: 4)); } catch (_) {}
      result = const HeldUfwImport('timeout');
    }
    if (mounted && fileGate.finish(token)) setState(() { heldFile = result; });
  }
  Future<void> cancelFileInspection() async {
    final origin = fileGate.activeTicket;
    final token = fileGate.cancelPending();
    if (token == null) return;
    try { await diagnostics.invokeMethod<bool>('dexCancelUfwInspection', {'ticket': origin}).timeout(const Duration(seconds: 4)); } catch (_) {}
    if (mounted && fileGate.finish(token)) setState(() { heldFile = const HeldUfwImport('cancelled'); });
  }
  @override
  void dispose(){
    generation++;
    if (fileInspecting) unawaited(diagnostics.invokeMethod<bool>('dexCancelUfwInspection', {'ticket': fileGate.activeTicket}).then<void>((_) {}, onError: (Object _, StackTrace __) {}));
    fileGate.invalidate();
    final w=batteryWaiter;batteryWaiter=null;if(w!=null&&!w.isCompleted)w.complete(null);
    if(requested)unawaited(diagnostics.invokeMethod<bool>('dexEndP114Session').then<void>((_) {},onError:(Object _,StackTrace __){}));
    for(final s in subscriptions){unawaited(s.cancel());}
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
        title: Text('P114 · ${masked(entry.uuid)}'),
        subtitle: Text(entry.systemConnected ? (entry.canAttach?'Già collegato a iOS · identità SDK nota':'Già collegato a iOS · identità SDK non ancora nota') : 'BLE rilevato · piattaforma ${entry.platform}'),
        value: entry.uuid, groupValue: selected,
        onChanged: busy || requested ? null : (v) => setState(() => selected = v)),
      FilledButton(onPressed: busy || requested ? null : scan, child: const Text('Cerca P114')),
      OutlinedButton(onPressed: busy || requested || selected == null || found.length != 1 || found[selected]?.canAttach != true ? null : connect, child: const Text('Connetti')),
      if (found.length == 1 && !found.values.single.canAttach) const Text('Il P114 è visibile a iOS, ma non è ancora nota la sua identità BLE. Serve una prima rilevazione in cui trasmette il proprio indirizzo SDK; non verrà indovinato.', style: TextStyle(color: Colors.orangeAccent)),
      if (requested) OutlinedButton(onPressed: closing ? null : () => disconnect(), child: const Text('Termina sessione app')),
      if (connected) OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : readInformation, child: const Text('Rileggi informazioni')),
      if (connected) FilledButton(onPressed: busy || nativeProbeBlocked ? null : testLink, child: const Text('Verifica stabilità (20 s)')),
      if (connected && platform == 6) ...[
        FilledButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('AI nativa', 'dexReadAi'), child: const Text('Verifica AI nativa')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked || fileInspecting || firmware != 'MOY-7114-2.0.4' ? null : readOEMRelease, child: const Text('Verifica release OEM (consenso)')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('Schermo', 'dexReadScreen'), child: const Text('Verifica schermo')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('DFU (stato)', 'dexReadDfu'), child: const Text('Verifica DFU')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('Piattaforma / chip (raw)', 'dexReadPlatform'), child: const Text('Leggi piattaforma / chip')),
        OutlinedButton(onPressed: busy || nativeProbeBlocked ? null : () => readCapability('Versione risorse UI', 'dexReadUiVersion'), child: const Text('Leggi versione UI')),
        if (nativeProbeBlocked) const Text('Il test precedente non ha risposto. Termina la sessione e riaprila; se persiste, riapri l’app.', style: TextStyle(color: Colors.orangeAccent)),
      ],
      const SizedBox(height: 24),
      ListTile(title: const Text('Firmware'), trailing: Text(firmware ?? '—')),
      ListTile(title: const Text('Piattaforma'), trailing: Text(platform == null ? '—' : platform == 6 ? 'Jieli (6)' : '$platform')),
      ListTile(title: const Text('Batteria'), trailing: Text(batteryText)),
      for (final item in capabilities.entries) ListTile(title: Text(item.key), subtitle: Text(item.value)),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: fileInspecting ? null : inspectUfw, child: const Text('Ispeziona file UFW (sola lettura)')),
      if (fileInspecting) OutlinedButton(onPressed: cancelFileInspection, child: const Text('Annulla ispezione')),
      if (heldFile != null) ListTile(title: const Text('File UFW · NON INSTALLABILE'), subtitle: Text(heldFile!.state == 'held' ? '${heldFile!.bytes} byte\nSHA256 ${heldFile!.sha256}\nIn attesa di qualificazione OEM' : 'Ispezione ${heldFile!.state}')),
      const Text('Diagnostica in sola lettura. Non contiene comandi di aggiornamento firmware. La verifica del canale OTA e del recupero del P114 è separata.', style: TextStyle(color: Colors.white60)),
    ])),
  );
}
