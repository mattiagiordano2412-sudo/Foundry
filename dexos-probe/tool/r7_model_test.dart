import '../lib/r7_held.dart';
void check(bool v) { if (!v) throw StateError('R7 held-model assertion'); }
void main() {
  final hash = List.filled(64, 'a').join();
  final h = HeldUfwImport.decode({'state':'held','bytes':1388832,'sha256':hash,'permitsTransfer':true});
  check(h.state=='held' && h.bytes==1388832 && h.sha256==hash && !h.permitsTransfer);
  for(final state in ['cancelled','timeout','invalid','complete','success']) {
    final x=HeldUfwImport.decode({'state':state,'bytes':1,'sha256':hash});
    check(!x.permitsTransfer && x.bytes==null);
  }
  for(final n in [-1,0,HeldUfwImport.maxBytes+1,1.0,'1',null]) {
    check(HeldUfwImport.decode({'state':'held','bytes':n,'sha256':hash}).state=='invalid');
  }
  for(final x in [null,'',List.filled(64, 'Z').join(),List.filled(63, 'a').join(),List.filled(65, 'a').join()]) {
    check(HeldUfwImport.decode({'state':'held','bytes':1,'sha256':x}).state=='invalid');
  }
  check(nativeOtaState(0)==HeldNativeOtaState.uploading);
  check(nativeOtaState(1)==HeldNativeOtaState.completedUnverified);
  check(nativeOtaState(2)==HeldNativeOtaState.failed);
  check(nativeOtaState(99)==HeldNativeOtaState.unknown);
  final gate = HeldImportGate();
  final first = gate.begin()!;
  check(gate.busy && gate.begin() == null && gate.accepts(first) && gate.activeTicket == first);
  final cancel = gate.cancelPending()!;
  check(!gate.accepts(first) && !gate.finish(first) && gate.begin() == null && gate.activeTicket == first);
  check(gate.finish(cancel) && !gate.busy && gate.activeTicket == null);
  final second = gate.begin()!;
  check(second != first && !gate.finish(first) && gate.finish(second));
  final third = gate.begin()!; gate.invalidate();
  check(!gate.accepts(third) && !gate.busy);
  print('R7 held import and distinct raw states PASS');
}
