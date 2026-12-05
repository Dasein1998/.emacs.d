"""Build or search the local quick-note embedding cache outside Emacs."""

import hashlib
import json
import math
import os
from pathlib import Path
import re
import sys
import tempfile
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


HEADER = re.compile(r"^(\d{8}T\d{6})(?:[ \t]+|$)", re.MULTILINE)


def notes_from(source):
    text = source.read_text(encoding="utf-8-sig")
    headers = list(HEADER.finditer(text))
    notes = {}
    for i, header in enumerate(headers):
        end = headers[i + 1].start() if i + 1 < len(headers) else len(text)
        body = text[header.end():end].strip()
        if body:
            notes[header[1]] = body, hashlib.sha256(body.encode()).hexdigest()
    return notes


def save_cache(path, cache):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as output:
            json.dump(cache, output, separators=(",", ":"))
        os.replace(name, path)
    finally:
        Path(name).unlink(missing_ok=True)


def embed(texts, endpoint, model, provider):
    headers = {"Content-Type": "application/json"}
    if provider != "ollama":
        key = os.environ["NOTE_SEMANTIC_API_KEY"]
        headers["Authorization"] = f"Bearer {key}"
    request = Request(endpoint, json.dumps({"model": model, "input": texts}).encode(),
                      headers=headers)
    with urlopen(request, timeout=45) as response:
        payload = json.load(response)
    if provider == "ollama":
        vectors = payload["embeddings"]
    else:
        items = sorted(payload["data"], key=lambda item: item["index"])
        if [item["index"] for item in items] != list(range(len(texts))):
            raise ValueError("Invalid embedding indexes")
        vectors = [item["embedding"] for item in items]
    if len(vectors) != len(texts) or not all(
        vector and all(isinstance(value, (int, float)) for value in vector)
        for vector in vectors
    ):
        raise ValueError("Invalid vectors")
    return vectors


def update(path, notes, cache, endpoint, model, provider):
    pending = [(key, body, digest) for key, (body, digest) in notes.items()
               if cache.get(key, [None])[0] != digest]
    unsaved = False
    try:
        for start in range(0, len(pending), 16):
            batch = pending[start:start + 16]
            vectors = embed([body for _, body, _ in batch], endpoint, model, provider)
            for (key, _, digest), vector in zip(batch, vectors):
                cache[key] = [digest, vector]
            unsaved = True
            if (start // 16 + 1) % 8 == 0:
                save_cache(path, cache)
                unsaved = False
    finally:
        if unsaved:
            save_cache(path, cache)
    return {"updated": len(pending)}


def search(notes, cache, timestamp, limit="5"):
    valid = {key: cache[key][1] for key, (_, digest) in notes.items()
             if key in cache and cache[key][0] == digest}
    if timestamp not in valid:
        return {"needs_index": True}
    query = valid.pop(timestamp)
    query_norm = math.sqrt(sum(x * x for x in query))
    scores = []
    if query_norm:
        for key, vector in valid.items():
            if len(vector) != len(query):
                continue
            norm = math.sqrt(sum(x * x for x in vector))
            if norm:
                score = sum(x * y for x, y in zip(query, vector)) / (query_norm * norm)
                scores.append((score, key))
    scores.sort(reverse=True)
    return {"matches": [[key, notes[key][0].splitlines()[0]]
                        for _, key in scores[:int(limit)]],
            "pending": len(notes) - len(valid) - 1}


def main():
    mode, source, cache_path, *args = sys.argv[1:]
    path = Path(cache_path)
    notes = notes_from(Path(source))
    if mode == "list":
        return {"notes": [[key, body.splitlines()[0]]
                          for key, (body, _) in notes.items()]}
    cache = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    return search(notes, cache, *args) if mode == "search" else update(
        path, notes, cache, *args
    )


if __name__ == "__main__":
    try:
        result = main()
    except HTTPError as error:
        result = {"error": f"HTTP {error.code}"}
    except (URLError, TimeoutError):
        result = {"error": "network error or timeout"}
    except (OSError, ValueError, KeyError) as error:
        result = {"error": type(error).__name__}
    print(json.dumps(result, ensure_ascii=True))
