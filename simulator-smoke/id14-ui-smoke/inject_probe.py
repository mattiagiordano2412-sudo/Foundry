"""Append read-only geometry probe to COPY of production USMTouchView.m."""
from pathlib import Path
import sys
a,b=map(Path,sys.argv[1:]);s=a.read_text()
pos=s.rfind('@end');assert pos>0 and s.count('- (void)rebuildKeys')==1
s=s[:pos]+'''
#if defined(USM_UI_TEST_ONLY)
- (NSArray<NSDictionary*>*)usmTestKeyBoxes {
    [self syncMenuMode];
    NSMutableArray *out=[NSMutableArray arrayWithCapacity:keyCount];
    if(menuShown)return out;
    for(NSUInteger i=0;i<keyCount;i++)[out addObject:@{@"action":@(keys[i].action),@"box":[NSValue valueWithCGRect:keys[i].box]}];
    return out;
}
- (NSInteger)usmTestHitAction:(CGPoint)p {
    [self syncMenuMode];
    if(menuShown||loadingUI||modalUI||startUI)return -1;
    for(NSUInteger i=0;i<keyCount;i++)if(CGRectContainsPoint(keys[i].box,p))return keys[i].action;
    return -1;
}
#endif
'''+s[pos:]
b.write_text(s)
