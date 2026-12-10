#!/usr/bin/env python3
"""Build the flat sentence list used by the "listen to every sentence" mode.

Usage:
  python3 tools/build_listening_sentences.py            # write the JSON only
  python3 tools/build_listening_sentences.py --audio    # also generate clips

Sources, in lesson order: dialogue lines, speaking phrases, vocabulary
examples. Every pair carries its CEFR level so the app can filter A1..C2.
Audio is keyed exactly like the app: md5("<lang>:<text>")[:12].
"""
import asyncio
import glob
import json
import os
import sys
import tempfile

from gen_audio import VOICES, audio_key, opus_from_mp3, synth

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COURSE = os.path.join(ROOT, "app", "assets", "course", "levels")
OUT = os.path.join(ROOT, "app", "assets", "listening", "sentences.json")
AUDIO = os.path.join(ROOT, "app", "assets", "audio")
LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")
SPOKEN = {}


def collect():
    rows = []
    seen = set()
    files = sorted(glob.glob(os.path.join(COURSE, "*.json")))
    for path in files:
        with open(path, encoding="utf-8") as fh:
            lesson = json.load(fh)
        level = lesson.get("level", "")
        if level not in LEVELS:
            continue
        lesson_id = lesson.get("id", os.path.basename(path)[:-5])
        chunks = []
        for line in lesson.get("dialogue", {}).get("lines", []):
            chunks.append(line)
        for phrase in lesson.get("speaking", {}).get("phrases", []):
            chunks.append(phrase)
        for word in lesson.get("vocabulary", []):
            example = word.get("example") or {}
            if example:
                chunks.append(example)
        for item in chunks:
            pt = (item.get("es") or "").strip()
            en = (item.get("en") or "").strip()
            ar = (item.get("ar") or "").strip()
            if not pt or not en:
                continue
            key = (pt, en)
            if key in seen:
                continue
            seen.add(key)
            rows.append(
                {"level": level, "lesson": lesson_id, "es": pt, "en": en, "ar": ar}
            )
    return rows


async def generate(rows):
    pending = []
    for row in rows:
        for lang, text in (("es", row["es"]), ("en", row["en"])):
            target = os.path.join(AUDIO, audio_key(text, lang))
            if not os.path.exists(target):
                pending.append((lang, text, target))
    print(f"audio clips to generate: {len(pending)}", flush=True)
    sem = asyncio.Semaphore(4)
    done = 0
    failed = []

    async def one(lang, text, target):
        nonlocal done
        async with sem:
            fd, tmp = tempfile.mkstemp(suffix=".mp3", dir="/tmp")
            os.close(fd)
            for attempt in range(3):
                try:
                    await synth(edge_tts, SPOKEN.get(text, text), lang, tmp)
                    opus_from_mp3(tmp, target)
                    done += 1
                    if done % 100 == 0:
                        print(f"  {done}/{len(pending)}", flush=True)
                    break
                except Exception as exc:  # noqa: BLE001 - one bad clip must not stop the run
                    if attempt == 2:
                        failed.append((lang, text, exc.__class__.__name__))
                    else:
                        await asyncio.sleep(1.0)
            if os.path.exists(tmp):
                os.remove(tmp)

    import edge_tts

    await asyncio.gather(*(one(*item) for item in pending))
    print(f"done: {done}  failed: {len(failed)}", flush=True)
    for item in failed[:10]:
        print("  FAIL", item, flush=True)


def main():
    rows = collect()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump({"sentences": rows}, fh, ensure_ascii=False, indent=0)
        fh.write("\n")
    counts = {level: sum(1 for r in rows if r["level"] == level) for level in LEVELS}
    print(f"sentences: {len(rows)}  {counts}")
    print(f"wrote {OUT}")
    if "--audio" in sys.argv:
        asyncio.run(generate(rows))


if __name__ == "__main__":
    main()
