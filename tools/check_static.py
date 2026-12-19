#!/usr/bin/env python3
"""Static checks for the AutoHotkey v2 sources (AutoHotkey can't run on Linux).

Checks per file: balanced braces/brackets, functions that assign a name used as a global
without declaring it (assume-local mistakes), and calls to functions that exist nowhere.
Names AutoHotkey itself provides (ComCall, SoundSetVolume, ...) show up under
"unknown call names"; only names that look like ours are a problem.

Usage:  python tools/check_static.py
"""
import re,sys,glob,os
new_flags = []
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
files=sorted(glob.glob(os.path.join(root,"src","*.ahk")))   # src/embedded/* is generated base64: not checked
def strip(s):
    out=[];i=0;n=len(s);
    while i<n:
        c=s[i]
        if c in '"\'':
            q=c;j=i+1
            while j<n:
                if s[j]=='`': j+=2;continue
                if s[j]==q:
                    if j+1<n and s[j+1]==q: j+=2;continue
                    break
                if s[j]=='\n': break
                j+=1
            out.append(q+q);i=j+1;continue
        if c==';' and (i==0 or s[i-1] in ' \t\n'):
            while i<n and s[i]!='\n': i+=1
            continue
        out.append(c);i+=1
    return "".join(out)
src={f:strip(open(f,encoding="utf-8-sig").read()) for f in files}
allt="\n".join(src.values())
# balance
for f,t in src.items():
    unbal=[ (a+b,t.count(a),t.count(b)) for a,b in ["()","[]","{}"] if t.count(a)!=t.count(b)]
    print(os.path.basename(f), unbal or "balanced")
    if unbal: new_flags.append(f"unbalanced brackets in {os.path.basename(f)}: {unbal}")
# function defs
fdef=re.compile(r'^(\w+)\(([^)]*)\)\s*(\{|=>)',re.M)
funcs={}
for f,t in src.items():
    for m in fdef.finditer(t):
        nm=m.group(1)
        if nm.lower() in ("if","while","for","loop","switch","catch","try"): continue
        if nm.lower() in funcs:
            print("DUP FUNC",nm); new_flags.append(f"function defined twice: {nm}")
        funcs[nm.lower()]=(f,m)
# globals: top-level assignments
glob_={}
for f,t in src.items():
    depth=0
    for line in t.split("\n"):
        if depth==0 and not fdef.match(line):     # a default parameter (f(x := 1) {) is not a global
            for m in re.finditer(r'(?:^|,)\s*(\w+)\s*:=',line):
                glob_[m.group(1).lower()]=m.group(1)
        depth+=line.count("{")-line.count("}")
for g in glob_:
    if g in funcs:
        print("NAME CLASH var/func",g); new_flags.append(f"a variable and a function share the name {g}")
# per function checks
flags_before=len(new_flags)
for f,t in src.items():
    for m in fdef.finditer(t):
        nm=m.group(1)
        if nm.lower() in ("if","while","for","loop","switch","catch","try"): continue
        params=set(re.findall(r'\w+',re.sub(r'\*|:=\s*[^,)]*','',m.group(2))))
        if m.group(3)=="=>":
            continue
        # body by brace matching
        i=m.end()-1;d=0;j=i
        while j<len(t):
            if t[j]=='{': d+=1
            elif t[j]=='}':
                d-=1
                if d==0: break
            j+=1
        body=t[i:j+1]
        decl=set()
        for gm in re.finditer(r'^\s*global\b(.*)$',body,re.M):
            for v in re.findall(r'\w+',re.sub(r':=.*','',gm.group(1))): decl.add(v.lower())
        # locals declared
        for lm in re.finditer(r'^\s*(?:local|static)\b(.*)$',body,re.M):
            for v in re.findall(r'\w+',lm.group(1)): decl.add(v.lower())
        assigns=[am.group(1) for am in re.finditer(r'(?<![\w.%])(\w+)\s*(:=|\.=|\+=|-=|\*=|//=|/=|\|=|&=|\^=|<<=|>>=|\+\+|--)',body)]
        assigns+=[am.group(2) for am in re.finditer(r'(\+\+|--)(\w+)',body)]
        for v in assigns:
            if v.lower() in glob_ and v.lower() not in decl and v not in params:
                print(f"  ASSUME-LOCAL? {nm}: assigns '{v}' without global decl")
                new_flags.append(f"{nm} assigns '{v}' without 'global {v}'")
print("assume-local flags:",len(new_flags)-flags_before)
# calls
builtins=set("""if while for loop switch catch try return msgbox tooltip settimer sleep format strlen substr instr strreplace trim ltrim rtrim strupper strlower regexmatch regexreplace isnumber isinteger integer number round floor ceil min max mod abs inifile iniread iniwrite fileexist filegetsize fileopen fileappend fileselect splitpath dircreate envget sysget monitorgetworkarea winexist winactive winclose winmove winrestore winredraw winwait winwaitclose winsetstyle winsetalwaysontop winsettranscolor wingetpos wingetclientpos wingetexstyle mousegetpos postmessage onmessage onexit hotkey hotif gui menu array map object buffer numget numput dllcall soundbeep soundplay run exitapp datediff chr ord isobject isset range strsplit comobject sort ontop controlfocus
""".split())
undef=set()
for f,t in src.items():
    for m in re.finditer(r'(?<![\w.%])(\w+)\(',t):
        nm=m.group(1).lower()
        if nm in funcs or nm in builtins or nm.startswith("a_"): continue
        undef.add(m.group(1))
print("unknown call names:",sorted(undef))
# Built into AutoHotkey (or generated by tools/embed_assets.py): fine. Anything else that is called but
# defined nowhere is a bug, e.g. a helper deleted while it is still used.
AHK_KNOWN = set("""BackgroundB64 HatchWavB64 HeadsUpWavB64 HoneyWavB64 TickWavB64
ComCall ComObjQuery ComValue CoordMode DetectHiddenWindows DirExist Error FileCopy FileCreateShortcut FileDelete FileMove FileRead
GetKeyState IniDelete InputBox KeyWait MonitorGet MonitorGetCount MonitorGetPrimary ProcessGetName Random Send
SendMessage StrGet StrTitle TraySetIcon ControlGetFocus GetKeyName FileGetShortcut GetKeyState InputHook WinGetClass WinGetList WinGetMinMax WinGetTitle WinMinimize
Critical WinSetTransparent WinGetProcessName ProcessExist A_Clipboard ClipWait IsAlpha IsDigit IsXDigit
StrCompare VerCompare FormatTime DateAdd FileGetTime SetWorkingDir String WinActivate""".split())
unknown_bad = sorted(n for n in undef if n not in AHK_KNOWN)
if unknown_bad:
    new_flags.append("calls to functions that exist nowhere: " + ", ".join(unknown_bad))
# A line with an odd number of double quotes outside comments usually means a broken string, which
# stops the whole script from loading. (Continuation sections in ( ) are rare here; none use quotes.)
for f in files + sorted(glob.glob(os.path.join(root, "*.ahk"))):
    for n, line in enumerate(open(f, encoding="utf-8-sig").read().split("\n"), 1):
        code = re.sub(r'"(?:[^"`\n]|`.)*"', '""', line)        # whole strings out
        code = re.sub(r"'(?:[^'`\n]|`.)*'", "''", code)
        code = re.sub(r"(^|\s);.*$", "", code)                  # comments out
        if code.count('"') % 2:
            new_flags.append(f"odd number of quotes: {os.path.basename(f)}:{n}")

# Ahk2Exe reads a comma in a ;@Ahk2Exe- directive as a parameter separator: the compile then fails.
for f in sorted(glob.glob(os.path.join(root, "*.ahk"))):
    for n, line in enumerate(open(f, encoding="utf-8-sig").read().split("\n"), 1):
        if line.startswith(";@Ahk2Exe-") and "," in line:
            new_flags.append(f"comma in an Ahk2Exe directive: {os.path.basename(f)}:{n}")

if new_flags:
    print("FAILED:")
    for flag in new_flags:
        print("  -", flag)
    sys.exit(1)
print("OK")
