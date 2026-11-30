#!/usr/bin/env python3
"""Read-only inspector for branches inside a Claude Code session file (.jsonl).
  session_branches.py branches <file> <trunk-leaf-timestamp-snippet> [since]
      List branches diverging from the trunk: start/end timestamps, entry count, models, cwd, first user message.
  session_branches.py chain <file> <leaf-timestamp-snippet> [since] [max-chars]
      Print messages along that branch: user (U), system/cross-session (S), and assistant text (A)."""
import collections
import json
import sys


def load(path):
    nodes = {}
    with open(path, errors="replace") as fh:
        for line in fh:
            try:
                d = json.loads(line)
            except ValueError:
                continue
            u = d.get("uuid")
            if not u:
                continue
            m = d.get("message") or {}
            c = m.get("content")
            text, tool = "", "toolUseResult" in d
            if isinstance(c, str):
                text = c
            elif isinstance(c, list):
                text = "\n".join(x.get("text", "") for x in c if isinstance(x, dict) and x.get("type") == "text")
                tool = tool or any(isinstance(x, dict) and x.get("type") == "tool_result" for x in c)
            nodes[u] = {
                "ts": d.get("timestamp") or "",
                "type": d.get("type"),
                "parent": d.get("parentUuid") or d.get("logicalParentUuid"),
                "model": m.get("model"),
                "text": text,
                "tool": tool,
                "meta": bool(d.get("isMeta")),
                "side": bool(d.get("isSidechain")),
                "cwd": d.get("cwd") or "",
            }
    return nodes


def chain(nodes, u):
    out, seen = [], set()
    while u in nodes and u not in seen:
        seen.add(u)
        out.append(u)
        u = nodes[u]["parent"]
    return out[::-1]


def leaf_at(nodes, leaves, piece):
    hits = [u for u in leaves if piece in nodes[u]["ts"]]
    if len(hits) != 1:
        sys.exit(f"Timestamp snippet {piece!r} matched {len(hits)} leaves (expected 1)")
    return hits[0]


def said(n):
    return n["type"] == "user" and not n["tool"] and n["text"].strip()


def main():
    cmd, path, piece = sys.argv[1], sys.argv[2], sys.argv[3]
    since = sys.argv[4] if len(sys.argv) > 4 else ""
    nodes = load(path)
    parents = {n["parent"] for n in nodes.values()}
    leaves = [u for u in nodes if u not in parents]
    trunk = chain(nodes, leaf_at(nodes, leaves, piece))
    if cmd == "chain":
        width = int(sys.argv[5]) if len(sys.argv) > 5 else 500
        for u in trunk:
            n = nodes[u]
            if n["ts"] < since or not n["text"].strip() or n["tool"]:
                continue
            t = " ".join(n["text"].split())
            if n["type"] == "user":
                kind = "S" if (
                    n["meta"]
                    or t.startswith(("<paseo-system>", "<system-reminder>", "[SYSTEM NOTIFICATION", "<task-notification>", "<cross-session"))
                    or "<paseo-system>" in t[:80]
                ) else "U"
                print(f"{kind} {n['ts'][5:16]}  {t[:width if kind == 'U' else min(width, 260)]}")
            elif n["type"] == "assistant" and len(t) >= 160:
                print(f"A {n['ts'][5:16]}  {t[:width]}")
        return
    on = set(trunk)
    seen = {}
    for u in leaves:
        if nodes[u]["ts"] < since:
            continue
        c = chain(nodes, u)
        i = next((k for k, x in enumerate(c) if x not in on), None)
        if i is None:
            continue
        b = c[i:]
        if b[0] not in seen or len(b) > len(seen[b[0]]):
            seen[b[0]] = b
    print(f"Trunk: {len(trunk)} entries (through {nodes[trunk[-1]]['ts'][5:19]}); off-trunk branches since {since or 'start'}: {len(seen)}")
    for b in sorted(seen.values(), key=lambda b: nodes[b[0]]["ts"]):
        models = collections.Counter(nodes[x]["model"] for x in b if nodes[x]["model"])
        cwd = collections.Counter(nodes[x]["cwd"] for x in b if nodes[x]["cwd"]).most_common(1)
        first = next((" ".join(nodes[x]["text"].split()) for x in b if said(nodes[x]) and not nodes[x]["meta"]), "")
        if "</system-reminder>" in first:
            first = first.rsplit("</system-reminder>", 1)[1].strip()
        print(
            f"{nodes[b[0]]['ts'][5:16]} -> {nodes[b[-1]]['ts'][5:16]}  {len(b):5d} entries  "
            f"{'sidechain ' if nodes[b[0]]['side'] else ''}"
            f"{dict(models.most_common(2))}  {cwd[0][0][-38:] if cwd else ''}  | {first[:70]}"
        )


if __name__ == "__main__":
    main()
