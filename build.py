#!/usr/bin/env python3
"""Lysview - builds the car app.

  python build.py            build/pkg: the app folder as it sits on the unit
  python build.py usb <XX>   the same, then build/usb: the VBF for a USB stick. XX: two capital letters,
                             higher than any that were installed before
  python build.py ihu30 [usb <XX>]     the same for Lysview on an IHU 3.0 (ihu30/), in build/ihu30
  python build.py ihu30 fake           build/ihu30/fake/pkg, for ihu30/tests/test_unit.py: a stand-in takes the place of ihu30/view/graph30.c
  python build.py carplay [usb <XX>]   the same for Lysview CarPlay (carplay/), in build/carplay

Needs `pip install ziglang pillow certifi`."""
import glob
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import certifi
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "ihu"))
import manifest  # noqa: E402
import toolchain  # noqa: E402

SDK = os.path.join(HERE, "ihu", "openihu")
WHICH = sys.argv[1] if sys.argv[1:2] in (["carplay"], ["ihu30"]) else ""      # "": Lysview for an IHU 3.2
ONLY = WHICH == "carplay"                                 # Lysview CarPlay: the window and CarPlay of view/, nothing else
IHU30 = WHICH == "ihu30"                                  # Lysview for an IHU 3.0: a program of its own, for another processor
APP = os.path.join(HERE, WHICH) if WHICH else HERE
FAKE = sys.argv[1:] == ["ihu30", "fake"]
OUT = os.path.join(HERE, "build", *[WHICH] * bool(WHICH), *["fake"] * FAKE)
PKG = os.path.join(OUT, "pkg")
CONF = manifest.read_conf(os.path.join(APP, "app.conf"))


def compile_all(cc, flags, sources, objdir):
    """compiles all of them, several at a time; returns the objects"""
    def one(src):
        obj = os.path.join(objdir, os.path.splitext(os.path.basename(src))[0] + ".o")
        r = subprocess.run(cc + flags + ["-c", "-o", obj, src], capture_output=True, text=True)
        return obj, r.returncode, r.stderr.strip()
    with ThreadPoolExecutor(os.cpu_count() or 4) as pool:
        done = list(pool.map(one, sources))
    for _, _, said in done:
        if said: print(said)
    if any(bad for _, bad, _ in done):
        sys.exit("FAILED")
    return [obj for obj, _, _ in done]


def program():
    """Lysview.exe, the window, and Auto.exe, Android Auto"""
    tc = toolchain.Ihu(SDK, OUT)
    view, web = os.path.join(HERE, "view"), os.path.join(HERE, "web")
    tc.imports("coredll", [os.path.join(SDK, "spec", "coredll.spec"), os.path.join(view, "coredll_more.spec")])
    flags = tc.cflags + ["-Wall", "-Wextra", "-Wframe-larger-than=3900", "-I" + os.path.join(HERE, "ihu", "libc"), "-ffile-prefix-map=%s=." % HERE, '-DAPP_VERSION="%s"' % CONF["VersionName"], '-DAPP_NAME="%s"' % CONF["ApplicationName"]]
    if ONLY:
        tc.cxx_imports("qt", os.path.join(view, "qt.imports"))
        objdir = os.path.join(OUT, "view")
        shutil.rmtree(objdir, ignore_errors=True); os.makedirs(objdir)
        flags += ["-DCARPLAY_ONLY", "-I" + view]
        parts = lambda *names: [os.path.join(view, n) for n in names]
        objects = compile_all(tc.cc, flags, parts("carplay.c", "h264.c", "screen.c", "start.c", "util.c", "video.c") + [os.path.join(APP, "none.c")], objdir) + compile_all(tc.cxx, flags + tc.cxxflags, parts("main.cpp", "shell.cpp"), objdir)
        return [tc.link(CONF["ViewProcess"], objects, ["coredll", "qt"])]
    tc.cxx_imports("qt", os.path.join(view, "qt.imports"))
    objdir = os.path.join(OUT, "view")
    shutil.rmtree(objdir, ignore_errors=True)
    os.makedirs(objdir)
    c = compile_all(tc.cc, flags, sorted(glob.glob(view + "/*.c")) + [os.path.join(web, "firewall.c"), os.path.join(web, "certificates.c")], objdir)      # web/: letting a question out
    cxx = compile_all(tc.cxx, flags + tc.cxxflags, sorted(glob.glob(view + "/*.cpp")), objdir)
    return [tc.link(CONF["ViewProcess"], c + cxx, ["coredll", "qt"]), auto_program()]


# Auto.exe, from auto/: the lists and flags are those of Android Auto+'s build.py
BR_FLAGS = "-w -DBR_USE_WIN32_RAND=0 -DBR_USE_WIN32_TIME=0 -DBR_USE_UNIX_TIME=0 -DBR_USE_URANDOM=0 -DBR_USE_GETENTROPY=0 -DBR_LE_UNALIGNED=0 -DBR_BE_UNALIGNED=0".split()
FF_FLAGS = "-w -std=c11 -fno-math-errno -fbuiltin -ffunction-sections -fdata-sections -DHAVE_AV_CONFIG_H -mfpu=neon".split()
FF_C = "cabac golomb h2645_parse h2645_vui h2645data h264_cabac h264_cavlc h264_direct h264_loopfilter h264_mb h264_parse h264_picture h264_ps h264_refs h264_slice " \
       "h264chroma h264data h264dec h264dsp h264idct h264pred h264qpel mathtables refstruct startcode vlc videodsp".split()
FF_ARM = "h264chroma_init_arm.c h264cmc_neon.S h264dsp_init_arm.c h264dsp_neon.S h264idct_neon.S h264pred_init_arm.c h264pred_neon.S h264qpel_init_arm.c " \
         "h264qpel_neon.S hpeldsp_neon.S videodsp_armv5te.S videodsp_init_arm.c videodsp_init_armv5te.c".split()
FF_ARM30 = "h264chroma_init_arm.c h264pred_init_arm.c h264qpel_init_arm.c videodsp_init_arm.c videodsp_init_armv5te.c h264cmc_neon.S h264dsp_neon.S h264idct_neon.S " \
           "h264pred_neon.S h264qpel_neon.S hpeldsp_neon.S neon.S videodsp_armv5te.S".split()


# FFmpeg's H.264 decoder for the IHU 3.0; ihu30/tests uses these too
FF, PORT30 = os.path.join(HERE, "auto", "third_party", "ffmpeg"), os.path.join(HERE, "ihu30", "h264")
SOURCES30 = [os.path.join(FF, "libavcodec", n + ".c") for n in FF_C] + [os.path.join(FF, "libavutil", n) for n in ("log2_tab.c", "reverse.c")] + \
            [os.path.join(FF, "libavcodec", "arm", n) for n in FF_ARM30] + [os.path.join(PORT30, n) for n in ("deblock.c", "h264.c", "arm.S", "cabac_arm.S", "mem.S")]
FLAGS30 = "-w -ffunction-sections -fdata-sections -DHAVE_AV_CONFIG_H -mfpu=neon".split() + \
          ["-I" + os.path.join(PORT30, "libc"), "-I" + os.path.join(HERE, "ihu", "libc"), "-I" + PORT30, "-I" + FF, "-include", os.path.join(PORT30, "libc", "port.h")]


def program30():
    """Lysview.exe and Web.exe for an IHU 3.0. Its Cortex-A9 cannot divide and has no VFPv4: what is made for a 3.2 restarts it"""
    tc = toolchain.Ihu(SDK, OUT, "cortex_a9", "vfpv3-d16")
    view, web = os.path.join(HERE, "ihu30", "view"), os.path.join(HERE, "ihu30", "web")
    tc.imports("coredll", [os.path.join(SDK, "spec", "coredll.spec"), os.path.join(view, "coredll_more.spec")])
    base = tc.cflags + ["-ffile-prefix-map=%s=." % HERE]
    flags = base + ["-Wall", "-Wextra", "-Wframe-larger-than=3900", "-I" + os.path.join(HERE, "ihu", "libc"), "-I" + os.path.join(HERE, "web"), '-DAPP_VERSION="%s"' % CONF["VersionName"]]
    def objects(name, cc, flags, files):
        folder = os.path.join(OUT, name)
        shutil.rmtree(folder, ignore_errors=True); os.makedirs(folder)
        return compile_all(cc, flags, files, folder)
    decoder = objects("ff", tc.cc, base + FLAGS30, SOURCES30)
    exes = []
    for exe, folder, libs, more, rest in ((CONF["ViewProcess"], view, "qt", [], decoder), ("Web.exe", web, "webqt", [os.path.join(view, "util.c"), os.path.join(view, "rt_div.c")], [])):
        tc.cxx_imports(libs, os.path.join(folder, "qt.imports"))
        name = os.path.basename(folder)
        c = [os.path.join(HERE, "ihu30", "tests", "fake_graph30.c") if FAKE and f.endswith("graph30.c") else f for f in sorted(glob.glob(folder + "/*.c"))]
        exes.append(tc.link(exe, objects(name, tc.cc, flags, c + more) + objects(name + "-cpp", tc.cxx, flags + tc.cxxflags, sorted(glob.glob(folder + "/*.cpp"))) + rest, ["coredll", libs]))
    return exes


def auto_program():
    """Auto.exe, Android Auto: a program of its own, under a licence of its own"""
    auto, out = os.path.join(HERE, "auto"), os.path.join(OUT, "auto")
    br, ff, port = (os.path.join(auto, *p) for p in (("third_party", "bearssl"), ("third_party", "ffmpeg"), ("port", "h264")))
    lib = os.path.join(ff, "libavcodec")
    tc = toolchain.Ihu(SDK, out)
    tc.imports("coredll", [os.path.join(SDK, "spec", "coredll.spec"), os.path.join(auto, "port", "coredll_auto.spec")])
    base = tc.cflags + ["-ffile-prefix-map=%s=." % HERE]
    own = base + ["-Wall", "-Wextra", "-Wframe-larger-than=3900", '-DAPP_VERSION="3.1.0"'] + ["-I" + d for d in (os.path.join(HERE, "ihu", "libc"), auto, os.path.join(auto, "core"), os.path.join(br, "inc"))]
    decoder = [os.path.join(lib, n + ".c") for n in FF_C] + [os.path.join(ff, "libavutil", n) for n in ("log2_tab.c", "reverse.c")] + \
              [os.path.join(lib, "arm", n) for n in FF_ARM] + [os.path.join(port, n) for n in ("h264.c", "arm.S")]
    source, neon = os.path.join(auto, "src"), os.path.join(auto, "src", "convert.c")
    objects = []
    for name, flags, files in (
            ("br", base + BR_FLAGS + ["-I" + os.path.join(HERE, "ihu", "libc"), "-I" + os.path.join(br, "inc"), "-I" + os.path.join(br, "src")], glob.glob(os.path.join(br, "src", "**", "*.c"), recursive=True)),
            ("ff", base + FF_FLAGS + ["-I" + port, "-I" + os.path.join(port, "libc"), "-I" + ff], decoder),
            ("core", own, glob.glob(os.path.join(auto, "core", "*.c"))),
            ("neon", own + ["-mfpu=neon"], [neon]),
            ("src", own, set(glob.glob(os.path.join(source, "*.c"))) - {neon})):
        folder = os.path.join(out, name)
        if name in ("br", "ff") and os.path.isdir(folder) and len(glob.glob(folder + "/*.o")) == len(files):      # other people's code: once
            objects += sorted(glob.glob(folder + "/*.o")); continue
        shutil.rmtree(folder, ignore_errors=True)
        os.makedirs(folder)
        objects += compile_all(tc.cc, flags, sorted(files), folder)
    return tc.link("Auto.exe", objects, ["coredll"])


def icon(side, share):
    """the app: art/icon.png, which is art/icon.svg as a browser draws it. share: how much of the canvas it takes"""
    inner = round(side * share)
    canvas = Image.new("RGBA", (side, side))
    canvas.paste(Image.open(os.path.join(HERE if IHU30 else APP, "art", "icon.png")).convert("RGBA").resize((inner, inner), Image.LANCZOS), ((side - inner) // 2,) * 2)
    return canvas


def package():
    exes = program30() if IHU30 else program()
    shutil.rmtree(PKG, ignore_errors=True)
    shutil.copytree(os.path.join(APP, "qml"), os.path.join(PKG, "qml"))
    for name, side, share in (("app_pane", 84, 0.68), ("icon", 84, 0.68), ("mini", 80, 0.8), ("tile_icon", 176, 0.8)):
        icon(side, share).save(os.path.join(PKG, name + ".png"))
    if IHU30: shutil.copytree(os.path.join(APP, "art", "icons"), os.path.join(PKG, "qml"), dirs_exist_ok=True)
    for path in [] if WHICH else glob.glob(os.path.join(HERE, "art", "icons", "*.png")):      # white, and dark for the day
        line, name = Image.open(path).convert("RGBA"), os.path.basename(path)[:-4]
        line.save(os.path.join(PKG, "qml", name + ".png"))
        day = Image.new("RGBA", line.size, "#14161a"); day.putalpha(line.getchannel("A")); day.save(os.path.join(PKG, "qml", name + "-day.png"))
    for exe in exes:
        shutil.copy(exe, PKG)
    if not WHICH:
        shutil.copytree(os.path.join(HERE, "auto", "assets"), os.path.join(PKG, "auto"))
    if not ONLY:
        shutil.copy(certifi.where(), os.path.join(PKG, "ca.pem"))      # Mozilla's list of who may vouch for a web site
    os.makedirs(os.path.join(PKG, "licenses"))
    shutil.copy(os.path.join(HERE, "LICENSE"), os.path.join(PKG, "licenses", "GPL-2.0.txt"))
    shutil.copy(os.path.join(HERE, "ihu", "openihu", "LICENSE"), os.path.join(PKG, "licenses", "openihu.txt"))
    shutil.copy(os.path.join(APP, "NOTICE.txt"), os.path.join(PKG, "licenses"))
    if IHU30: shutil.copy(os.path.join(HERE, "auto", "third_party", "ffmpeg", "COPYING.LGPLv2.1"), os.path.join(PKG, "licenses", "ffmpeg.txt"))
    if not WHICH:
        shutil.copy(os.path.join(HERE, "auto", "LICENSE"), os.path.join(PKG, "licenses", "GPL-3.0 (Auto.exe).txt"))
        shutil.copy(os.path.join(HERE, "auto", "THIRD-PARTY.md"), os.path.join(PKG, "licenses", "Auto.exe third party.md"))
    for part, name in () if WHICH else (("bearssl", "LICENSE.txt"), ("ffmpeg", "COPYING.LGPLv2.1"), ("ffmpeg", "CREDITS")):
        shutil.copy(os.path.join(HERE, "auto", "third_party", part, name), os.path.join(PKG, "licenses", part + "-" + name))
    manifest.write_manifest(CONF, os.path.join(PKG, "ManifestFile.ini"))
    print("package folder %s (%d kB)" % (PKG, sum(os.path.getsize(f) for f in glob.glob(PKG + "/**/*.*", recursive=True)) // 1024))


def usb(letters):
    """build/usb: the one file for a USB stick, with the app and its icons"""
    out = os.path.join(OUT, "usb")
    shutil.rmtree(out, ignore_errors=True)
    subprocess.check_call([sys.executable, os.path.join(HERE, "ihu", "vbf.py"), "pack", PKG, out, "--sw-version", letters, "--app-version", CONF["VersionName"]])


if __name__ == "__main__":
    args = sys.argv[2:] if WHICH else sys.argv[1:]
    if args and not FAKE and not (len(args) == 2 and args[0] == "usb" and re.fullmatch("[A-Z]{2}", args[1])):
        sys.exit(__doc__)
    package()
    if args and not FAKE: usb(args[1])
