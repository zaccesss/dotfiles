#!/usr/bin/env python3
"""Transcribe audio and video files to text on this machine. Standard library only.

ffmpeg pulls the sound out of the file and whisper.cpp turns it into a .txt and an .srt beside
the original. Nothing is uploaded. Run `python3 transcribe.py lecture.mp4` to transcribe,
`python3 transcribe.py --get-model` to download the default model or
`python3 transcribe.py --check` for self-tests. `--help` lists the other options.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

WINDOWS = os.name == "nt"
MAC = sys.platform == "darwin"

# short names for the models people actually pick; anything else is passed through, so
# `--model small.en` still finds ggml-small.en.bin
MODEL_ALIASES = {
    "turbo": "large-v3-turbo",
    "large": "large-v3",
}
DEFAULT_MODEL = "turbo"
MODEL_URL = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/{file}"

# whisper.cpp renamed its command line program over time and each package ships a different one
WHISPER_NAMES = ("whisper-cli", "whisper-cpp", "whisper")


class Stop(Exception):
    """An expected failure with a message for the user, never a traceback."""


# ------------------------------------------------------------------ models


def model_file(name):
    return "ggml-%s.bin" % MODEL_ALIASES.get(name, name)


def models_dir(env=None, windows=WINDOWS, home=None):
    env = os.environ if env is None else env
    home = Path.home() if home is None else Path(home)
    if env.get("WHISPER_MODELS"):
        return Path(env["WHISPER_MODELS"])
    if windows:
        return Path(env.get("LOCALAPPDATA") or home / "AppData" / "Local") / "whisper-models"
    return Path(env.get("XDG_CACHE_HOME") or home / ".cache") / "whisper-models"


def can_translate(model):
    # the turbo models were trained without the translation task and write the spoken language
    # back out. the .en models only know English
    name = Path(model).name
    return "turbo" not in name and ".en" not in name


def find_model(name, folder):
    # a path to a model file wins over a short name, which lets a model kept elsewhere still work
    given = Path(name).expanduser()
    if given.suffix == ".bin" and given.is_file():
        return given
    path = Path(folder) / model_file(name)
    if path.is_file():
        return path
    raise Stop(
        "The %s model is not in %s.\nDownload it once with: transcribe --get-model --model %s"
        % (name, folder, name)
    )


def get_model(name, folder):
    folder = Path(folder)
    target = folder / model_file(name)
    if target.is_file():
        print("%s is already in %s" % (target.name, folder))
        return target
    folder.mkdir(parents=True, exist_ok=True)
    url = MODEL_URL.format(file=target.name)
    part = target.with_name(target.name + ".part")
    print("Downloading %s to %s" % (target.name, folder))
    try:
        with urllib.request.urlopen(url) as response, open(part, "wb") as out:
            total = int(response.headers.get("Content-Length") or 0)
            done = 0
            while True:
                block = response.read(1 << 20)
                if not block:
                    break
                out.write(block)
                done += len(block)
                if total:
                    sys.stdout.write("\r  %d of %d MB" % (done >> 20, total >> 20))
                    sys.stdout.flush()
        print()
    except OSError as error:
        part.unlink(missing_ok=True)
        raise Stop("The download failed: %s" % error)
    # the model only takes its real name once it is whole. a cut-off download is never used
    part.replace(target)
    return target


# ------------------------------------------------------------------- tools


def install_hint(tool, windows=WINDOWS, mac=MAC):
    if tool == "ffmpeg":
        if mac:
            return "brew install ffmpeg"
        if windows:
            return "winget install Gyan.FFmpeg"
        return "sudo apt install ffmpeg (or sudo dnf install ffmpeg)"
    if windows:
        return "download whisper.cpp from https://github.com/ggml-org/whisper.cpp/releases and add it to PATH"
    return "brew install whisper-cpp"


def find_tool(names, which=shutil.which):
    for name in names:
        path = which(name)
        if path:
            return path
    return None


def need_tools(which=shutil.which):
    ffmpeg = find_tool(("ffmpeg",), which)
    if not ffmpeg:
        raise Stop("ffmpeg is not installed: %s" % install_hint("ffmpeg"))
    whisper = find_tool(WHISPER_NAMES, which)
    if not whisper:
        raise Stop("whisper.cpp is not installed: %s" % install_hint("whisper"))
    return ffmpeg, whisper


def ffmpeg_command(ffmpeg, source, wav):
    # whisper.cpp reads 16 kHz mono 16-bit wav only; -vn drops the picture from a video
    return [ffmpeg, "-nostdin", "-loglevel", "error", "-y", "-i", str(source),
            "-vn", "-ar", "16000", "-ac", "1", "-c:a", "pcm_s16le", str(wav)]


def whisper_command(whisper, model, wav, base, language, translate=False, prompt=None, vtt=False):
    command = [whisper, "-m", str(model), "-l", language, "-f", str(wav),
               "-otxt", "-osrt", "-of", str(base), "-np"]
    if vtt:
        command.append("-ovtt")
    if translate:
        command.append("-tr")
    if prompt:
        command += ["--prompt", prompt]
    return command


# ------------------------------------------------------------------ output


def output_paths(source, out_dir=None):
    source = Path(source)
    folder = Path(out_dir) if out_dir else source.parent
    return folder / (source.stem + ".txt"), folder / (source.stem + ".srt")


def check_outputs(paths, force):
    existing = [str(path) for path in paths if path.exists()]
    if existing and not force:
        raise Stop("Already there and left alone: %s\nUse --force to replace."
                   % ", ".join(existing))


def srt_lines(srt):
    """The text of each subtitle with the time it starts, as `[00:01:23] words`."""
    lines = []
    for block in re.split(r"\n\s*\n", srt.strip()):
        rows = block.strip().splitlines()
        times = [index for index, row in enumerate(rows) if "-->" in row]
        if not times:
            continue
        start = rows[times[0]].split("-->")[0].strip().split(",")[0]
        words = " ".join(row.strip() for row in rows[times[0] + 1:]).strip()
        if words:
            lines.append("[%s] %s" % (start, words))
    return lines


def clock(seconds):
    seconds = int(round(seconds))
    return "%d min %02d s" % divmod(seconds, 60) if seconds >= 60 else "%d s" % seconds


def transcribe(source, model, tools, language, out_dir, force, translate=False, prompt=None,
               vtt=False, timestamps=False):
    source = Path(source).expanduser()
    if not source.is_file():
        raise Stop("No such file: %s" % source)
    text_path, srt_path = output_paths(source, out_dir)
    vtt_path = text_path.with_suffix(".vtt")
    check_outputs((text_path, srt_path) + ((vtt_path,) if vtt else ()), force)
    text_path.parent.mkdir(parents=True, exist_ok=True)
    ffmpeg, whisper = tools
    started = time.time()
    # the work happens in a temporary folder so a failed run leaves nothing beside the original
    with tempfile.TemporaryDirectory(prefix="transcribe-") as tmp:
        wav = Path(tmp) / "audio.wav"
        base = Path(tmp) / "out"
        found = subprocess.run(ffmpeg_command(ffmpeg, source, wav), capture_output=True, text=True)
        if found.returncode != 0 or not wav.is_file() or wav.stat().st_size < 1024:
            detail = (found.stderr or "").strip().splitlines()[-1:] or ["no audio track"]
            raise Stop("No sound could be read from %s (ffmpeg: %s)" % (source.name, detail[0]))
        print("Transcribing %s" % source.name)
        ran = subprocess.run(
            whisper_command(whisper, model, wav, base, language, translate, prompt, vtt),
            capture_output=True, text=True)
        made_text = base.with_name(base.name + ".txt")
        made_srt = base.with_name(base.name + ".srt")
        made_vtt = base.with_name(base.name + ".vtt")
        if ran.returncode != 0 or not made_text.is_file():
            detail = (ran.stderr or "").strip().splitlines()[-1:] or ["no transcript was written"]
            raise Stop("whisper.cpp failed on %s: %s" % (source.name, detail[0]))
        # whisper.cpp starts every line with a space, which shows up when the text is pasted
        if timestamps and made_srt.is_file():
            lines = srt_lines(made_srt.read_text(encoding="utf-8", errors="replace"))
        else:
            lines = made_text.read_text(encoding="utf-8", errors="replace").splitlines()
        lines = [line.strip() for line in lines]
        text_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        if made_srt.is_file():
            shutil.move(str(made_srt), str(srt_path))
        if vtt and made_vtt.is_file():
            shutil.move(str(made_vtt), str(vtt_path))
    words = len(text_path.read_text(encoding="utf-8", errors="replace").split())
    print("  %s (%d words, %s)" % (text_path, words, clock(time.time() - started)))
    for path in (srt_path, vtt_path):
        if path.is_file() and (path != vtt_path or vtt):
            print("  %s" % path)
    return text_path


# -------------------------------------------------------------------- main


def parse(argv):
    parser = argparse.ArgumentParser(
        prog="transcribe",
        description="Transcribe audio and video files to text on this machine.",
    )
    parser.add_argument("files", nargs="*", help="audio or video files (m4a, mp3, wav, mp4, mov, mkv and more)")
    parser.add_argument("--model", default=DEFAULT_MODEL,
                        help="a whisper.cpp model by name or a path to a .bin file")
    parser.add_argument("--lang", default="en", help="spoken language code such as fr (default: en). auto detects it")
    parser.add_argument("--out", metavar="DIR", help="folder for the .txt and .srt (default: beside each file)")
    parser.add_argument("--force", action="store_true", help="replace a transcript that is already there")
    parser.add_argument("--prompt", metavar="TEXT",
                        help="names and terms to spell correctly, such as \"Ada Lovelace, MOSFET, Kubernetes\"")
    parser.add_argument("--translate", action="store_true",
                        help="write speech in another language out in English, with a model that can translate")
    parser.add_argument("--timestamps", action="store_true", help="start each line of the .txt with its time")
    parser.add_argument("--vtt", action="store_true", help="write a .vtt subtitle file as well")
    parser.add_argument("--get-model", action="store_true", help="download the model and stop")
    parser.add_argument("--check", action="store_true", help="run the self-tests and stop")
    return parser, parser.parse_args(argv)


def main(argv=None):
    parser, args = parse(sys.argv[1:] if argv is None else argv)
    if args.check:
        return check()
    try:
        folder = models_dir()
        if args.get_model:
            get_model(args.model, folder)
            return 0
        if not args.files:
            parser.print_usage()
            return 2
        tools = need_tools()
        model = find_model(args.model, folder)
        if args.translate and not can_translate(model):
            raise Stop("%s cannot translate. Pick another model with --model." % Path(model).name)
        failed = 0
        for name in args.files:
            try:
                transcribe(name, model, tools, args.lang, args.out, args.force, args.translate,
                           args.prompt, args.vtt, args.timestamps)
            except Stop as problem:
                # one bad file in a batch should not stop the others
                print(problem, file=sys.stderr)
                failed += 1
        return 1 if failed else 0
    except Stop as problem:
        print(problem, file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        return 130


# ------------------------------------------------------------- self-tests


def check():
    passed = 0

    def ok(condition, label):
        nonlocal passed
        if not condition:
            print("FAIL: %s" % label)
            sys.exit(1)
        passed += 1

    ok(model_file("turbo") == "ggml-large-v3-turbo.bin", "turbo alias")
    ok(model_file("large") == "ggml-large-v3.bin", "large alias")
    ok(model_file("small.en") == "ggml-small.en.bin", "other names pass through")

    ok(models_dir({}, windows=False, home="/h") == Path("/h/.cache/whisper-models"), "default folder")
    ok(models_dir({"XDG_CACHE_HOME": "/x"}, windows=False, home="/h") == Path("/x/whisper-models"), "XDG folder")
    ok(models_dir({"LOCALAPPDATA": "L"}, windows=True, home="/h") == Path("L") / "whisper-models", "Windows folder")
    ok(models_dir({"WHISPER_MODELS": "/m", "XDG_CACHE_HOME": "/x"}, windows=False) == Path("/m"), "override wins")

    ok(find_tool(("a", "b"), lambda name: "/bin/b" if name == "b" else None) == "/bin/b", "second name found")
    ok(find_tool(("a",), lambda name: None) is None, "missing tool")
    try:
        need_tools(lambda name: None)
        ok(False, "missing ffmpeg stops")
    except Stop as problem:
        ok("ffmpeg is not installed" in str(problem), "missing ffmpeg message")
    try:
        need_tools(lambda name: "/bin/ffmpeg" if name == "ffmpeg" else None)
        ok(False, "missing whisper stops")
    except Stop as problem:
        ok("whisper.cpp is not installed" in str(problem), "missing whisper message")
    ok(install_hint("ffmpeg", windows=True, mac=False).startswith("winget"), "Windows ffmpeg hint")
    ok(install_hint("ffmpeg", windows=False, mac=True) == "brew install ffmpeg", "Mac ffmpeg hint")
    ok("apt" in install_hint("ffmpeg", windows=False, mac=False), "Linux ffmpeg hint")

    command = ffmpeg_command("ffmpeg", "in file.mp4", "a.wav")
    ok(command[-1] == "a.wav" and "-vn" in command and "16000" in command, "ffmpeg command")
    command = whisper_command("whisper-cli", "m.bin", "a.wav", "out", "en")
    ok(command[:5] == ["whisper-cli", "-m", "m.bin", "-l", "en"] and "-osrt" in command, "whisper command")
    ok(not {"-tr", "-ovtt", "--prompt"} & set(command), "no extras unless asked for")
    command = whisper_command("w", "m.bin", "a.wav", "out", "fr", translate=True, prompt="Ada, MOSFET", vtt=True)
    ok({"-tr", "-ovtt"} <= set(command) and command[-2:] == ["--prompt", "Ada, MOSFET"],
       "extras are passed on")

    ok(not can_translate("/m/ggml-large-v3-turbo.bin") and can_translate("/m/ggml-large-v3.bin"),
       "turbo cannot translate")
    ok(not can_translate("/m/ggml-small.en.bin"),
       "English-only models cannot translate")

    srt = "1\n00:00:00,000 --> 00:00:04,500\n Hello there.\n\n2\n00:01:02,250 --> 00:01:05,000\n Two\n lines.\n"
    ok(srt_lines(srt) == ["[00:00:00] Hello there.", "[00:01:02] Two lines."], "times from the subtitles")
    ok(srt_lines("") == [], "no subtitles, no lines")

    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        try:
            find_model("turbo", folder)
            ok(False, "missing model stops")
        except Stop as problem:
            ok("--get-model" in str(problem), "missing model says how to get it")
        (folder / "ggml-small.bin").write_bytes(b"x")
        ok(find_model("small", folder) == folder / "ggml-small.bin", "model by name")
        ok(find_model(str(folder / "ggml-small.bin"), "/nowhere") == folder / "ggml-small.bin", "model by path")

        existing = folder / "done.txt"
        existing.write_text("kept")
        try:
            check_outputs((existing, folder / "done.srt"), force=False)
            ok(False, "existing transcript stops")
        except Stop:
            ok(existing.read_text() == "kept", "existing transcript is kept")
        check_outputs((existing,), force=True)
        ok(True, "force allows a replacement")

        try:
            transcribe(folder / "missing.mp3", folder / "ggml-small.bin", ("ffmpeg", "whisper"), "en", None, False)
            ok(False, "missing file stops")
        except Stop as problem:
            ok("No such file" in str(problem), "missing file message")

    _, args = parse(["a.mp3", "b.mp4", "--model", "small", "--lang", "auto"])
    ok(args.files == ["a.mp3", "b.mp4"] and args.model == "small" and args.lang == "auto", "arguments")
    _, args = parse(["--get-model"])
    ok(args.get_model and args.files == [], "get-model on its own")
    _, args = parse([])
    ok(args.files == [] and args.model == DEFAULT_MODEL and not args.force, "defaults")
    ok(not (args.translate or args.vtt or args.timestamps or args.prompt), "extras are off")

    print("transcribe.py: %d checks passed" % passed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
