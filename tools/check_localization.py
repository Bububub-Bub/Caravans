import json
import sys
from pathlib import Path

def unique_pairs(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"повторяющийся ключ: {key}")
        result[key] = value
    return result

def main():
    path = Path("data/loc_ru.json")
    try:
        data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_pairs)
        if not isinstance(data, dict) or not data:
            raise ValueError("ожидается непустой JSON-объект")
        bad = [
            key for key, value in data.items()
            if not key or not isinstance(value, str) or not value.strip()
        ]
        if bad:
            raise ValueError(f"пустые или некорректные значения: {bad[:10]}")
    except (OSError, ValueError) as error:
        sys.exit(f"{path}: {error}")
    print(f"{path}: ok, {len(data)} ключей")

if __name__ == "__main__":
    main()
