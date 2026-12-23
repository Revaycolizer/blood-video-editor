#!/usr/bin/env python3
# Spike workaround for Blood 0.0.19 ui on Linux, user-space only (nothing installed system-wide):
#  1. drop -fno-gnu-inline-asm (ui's shell_linux.c emits .deplibs notes with __asm__)
#  2. add a user-space wgpu-native v29 (headers via -isystem, lib dir, rpath) instead of /usr/local
#  3. clang 18 has no C23 #embed (wgpu_linux.c needs it): compile a shadow copy whose
#     shaders_wgsl.h is generated with xxd -i
#  4. strip the out-of-package paths from the -MF dependency file (Blood refuses them)
import os, subprocess, sys, shutil
T = os.environ.get("SPIKE_TMP", os.path.expanduser("~/pipeline/blood-video-editor/scratch/tmp"))
W = T + "/wgpu"
S = T + "/shadow"
args = [a for a in sys.argv[1:] if a != "-fno-gnu-inline-asm"]
ORIG = None
if "--" in args:
    i = args.index("--")
    src = args[i + 1] if i + 1 < len(args) else ""
    if src.endswith("/linux/wgpu_linux.c"):
        d = os.path.dirname(src)
        os.makedirs(S, exist_ok=True)
        ORIG = d
        shutil.copyfile(src, S + "/wgpu_linux.c")
        data = subprocess.check_output(["xxd", "-i", d + "/shaders.wgsl.inc"]).decode()
        body = data[data.index("{") + 1: data.rindex("}")]
        open(S + "/shaders_wgsl.h", "w").write(
            "#pragma once\nstatic const char ui_shaders_wgsl[] = {\n" + body + ",\n    0\n};\n")
        args[i + 1] = S + "/wgpu_linux.c"
extra = ["-isystem", W + "/include", "-L" + W + "/lib", "-Wl,-rpath," + W + "/lib", "-Wno-unused-command-line-argument"]
rc = subprocess.call(["clang-18"] + extra + args, stderr=open(T + "/cc-err.log", "a"))
if "-MF" in args:
    dep = args[args.index("-MF") + 1]
    if os.path.exists(dep):
        txt = open(dep).read()
        if ORIG:
            txt = txt.replace(S + "/wgpu_linux.c", ORIG + "/wgpu_linux.c").replace(S + "/shaders_wgsl.h", ORIG + "/shaders_wgsl.h")
        out = "\n".join(l for l in txt.split("\n") if W not in l)
        open(dep, "w").write(out)
sys.exit(rc)
