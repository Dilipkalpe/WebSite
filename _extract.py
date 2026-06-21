import json

path = r"C:\Users\PLC\.cursor\projects\c-Users-PLC-Desktop-Web\agent-transcripts\83f76bee-3c88-4f2d-b810-78950f188f0a\83f76bee-3c88-4f2d-b810-78950f188f0a.jsonl"
with open(path, "r", encoding="utf-8") as f:
    for i, line in enumerate(f, 1):
        if i == 60:
            data = json.loads(line)
            for item in data["message"]["content"]:
                if item.get("type") == "tool_use" and item.get("name") == "Write":
                    with open(r"C:\Users\PLC\Desktop\Web\index_restore_base.html", "w", encoding="utf-8") as out:
                        out.write(item["input"]["contents"])
                    print("OK", len(item["input"]["contents"]))
            break
