#!/usr/bin/env python3
"""Registers every file under Ambienty/Sounds in the Xcode project as an On-Demand Resource
(one tag per file, named after the file without its extension) and regenerates
Ambienty/Models/SoundFileSizes.swift.

Synchronized folders can't carry ODR tags, so Sounds is excluded from the synchronized group and
listed explicitly. Re-run this after adding, renaming or removing a sound:
    python3 scripts/sync-sound-tags.py              # sounds download on demand, except ALWAYS_BUNDLED
    python3 scripts/sync-sound-tags.py --bundle-all # every sound bundled in the app
With --bundle-all also set `SoundStore.usesOnDemandResources = false`.
"""

# Sounds the default mixes (PresetStore.starters) play: they must work offline from the first launch
ALWAYS_BUNDLED = {"waterfall", "birds", "rain", "vinyl"}
import hashlib, os, re, sys

on_demand = "--bundle-all" not in sys.argv
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
proj = os.path.join(root, "Ambienty.xcodeproj/project.pbxproj")
sounds_dir = os.path.join(root, "Ambienty/Sounds")
EXT = {".wav": "audio.wav", ".mp3": "audio.mp3", ".m4a": "audio.mp4a-adts", ".caf": "audio.caf"}

def oid(seed):
    return "5D" + hashlib.md5(seed.encode()).hexdigest()[:22].upper()

folders = {}
for d in sorted(os.listdir(sounds_dir)):
    full = os.path.join(sounds_dir, d)
    if os.path.isdir(full):
        files = sorted(f for f in os.listdir(full) if os.path.splitext(f)[1] in EXT)
        if files: folders[d] = files
loose = sorted(f for f in os.listdir(sounds_dir)
               if os.path.isfile(os.path.join(sounds_dir, f)) and os.path.splitext(f)[1] in EXT)
if loose:
    sys.exit(f"Move these into a folder first: {loose}")

text = open(proj).read()
# Drop everything this script wrote earlier
text = re.sub(r"\t\t5D[0-9A-F]{22} /\* [^*]* \*/ = \{isa = PBXBuildFile;[^\n]*\n", "", text)
text = re.sub(r"\t\t5D[0-9A-F]{22} /\* [^*]* \*/ = \{isa = PBXFileReference;[^\n]*\n", "", text)
text = re.sub(r"\t\t5D[0-9A-F]{22} /\* [^*]* \*/ = \{\n\t\t\tisa = PBXGroup;.*?\n\t\t\};\n", "", text, flags=re.S)
text = re.sub(r"\t\t\t\t5D[0-9A-F]{22} /\* [^*]* \*/,\n", "", text)
text = re.sub(r"\t\t\t\tSounds/[^\n]*,\n", "", text)

build, refs, groups, phase, exceptions = [], [], [], [], []
sub_ids = []
sizes = {}
for folder, files in folders.items():
    kids = []
    for f in files:
        rel = f"{folder}/{f}"
        name, ext = os.path.splitext(f)
        ref, bf = oid("ref" + rel), oid("bf" + rel)
        refs.append(f"\t\t{ref} /* {f} */ = {{isa = PBXFileReference; lastKnownFileType = {EXT[ext]}; path = {f}; sourceTree = \"<group>\"; }};\n")
        tags = "settings = {ASSET_TAGS = (" + name + ", ); }; " if on_demand and name not in ALWAYS_BUNDLED else ""
        build.append(f"\t\t{bf} /* {f} in Resources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {f} */; {tags}}};\n")
        phase.append(f"\t\t\t\t{bf} /* {f} in Resources */,\n")
        exceptions.append(f"\t\t\t\tSounds/{rel},\n")
        kids.append(f"\t\t\t\t{ref} /* {f} */,\n")
        sizes[f] = os.path.getsize(os.path.join(sounds_dir, folder, f))
    gid = oid("group" + folder)
    sub_ids.append(f"\t\t\t\t{gid} /* {folder} */,\n")
    groups.append(f"\t\t{gid} /* {folder} */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n{''.join(kids)}\t\t\t);\n\t\t\tpath = {folder};\n\t\t\tsourceTree = \"<group>\";\n\t\t}};\n")
sounds_gid = oid("group-Sounds")
groups.append(f"\t\t{sounds_gid} /* Sounds */ = {{\n\t\t\tisa = PBXGroup;\n\t\t\tchildren = (\n{''.join(sub_ids)}\t\t\t);\n\t\t\tname = Sounds;\n\t\t\tpath = Ambienty/Sounds;\n\t\t\tsourceTree = \"<group>\";\n\t\t}};\n")

def insert_after(marker, block):
    global text
    i = text.index(marker) + len(marker)
    text = text[:i] + block + text[i:]

insert_after("/* Begin PBXBuildFile section */\n", "".join(build))
insert_after("/* Begin PBXFileReference section */\n", "".join(refs))
insert_after("/* Begin PBXGroup section */\n", "".join(groups))
# Sounds group under the project's main group
text = text.replace("\t\t\t\t6A0000042E20000100A00001 /* Shared */,\n\t\t\t\t628084DB2DFF045D00D02BCB /* Products */,",
                    f"\t\t\t\t6A0000042E20000100A00001 /* Shared */,\n\t\t\t\t{sounds_gid} /* Sounds */,\n\t\t\t\t628084DB2DFF045D00D02BCB /* Products */,")
# Resources phase of the app target
text = re.sub(r"(628084D82DFF045D00D02BCB /\* Resources \*/ = \{\n\t\t\tisa = PBXResourcesBuildPhase;\n\t\t\tbuildActionMask = 2147483647;\n\t\t\tfiles = \(\n)",
              lambda m: m.group(1) + "".join(phase), text)
# Keep the synchronized group from also picking the files up
text = text.replace("\t\t\t\tInfo.plist,\n\t\t\t);\n\t\t\ttarget = 628084D92DFF045D00D02BCB",
                    "\t\t\t\tInfo.plist,\n" + "".join(exceptions) + "\t\t\t);\n\t\t\ttarget = 628084D92DFF045D00D02BCB", 1)
open(proj, "w").write(text)

lines = "".join(f'    "{k}": {v},\n' for k, v in sorted(sizes.items()))
open(os.path.join(root, "Ambienty/Models/SoundFileSizes.swift"), "w").write(
    "// Generated by scripts/sync-sound-tags.py: size in bytes of every sound file, which is\n"
    "// known before an On-Demand Resource is downloaded.\n"
    f"let soundFileSizes: [String: Int64] = [\n{lines}]\n")
print(f"{len(sizes)} sounds tagged")
