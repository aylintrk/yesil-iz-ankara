#!/usr/bin/env python3
"""Ankara geri dönüşüm / atık noktalarını OpenStreetMap'ten indirip
assets/recycling_points.json dosyasına yazar. Uygulama bu dosyayı içine gömer,
böylece ilk açılışta ve internet yokken de harita dolu gelir.

Kullanım (proje klasöründe):  python3 scripts/fetch_points.py
Sadece Python'un kendi kütüphanelerini kullanır, ek kurulum gerekmez.
Veri: © OpenStreetMap katkıcıları (ODbL).
"""
import json
import sys
import time
import urllib.parse
import urllib.request
from datetime import datetime
from pathlib import Path

BBOX = "39.80,32.60,40.05,33.05"  # güney, batı, kuzey, doğu (Ankara merkez)
QUERY = f"""[out:json][timeout:120];
(
  nwr["amenity"="recycling"]({BBOX});
  nwr["amenity"="waste_transfer_station"]({BBOX});
  nwr["amenity"="waste_disposal"]({BBOX});
  nwr["amenity"="vending_machine"]["vending"~"bottle_return"]({BBOX});
);
out center tags;"""
SERVERS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
]
KIND_LABEL = {
    "centre": "Atık getirme merkezi",
    "bottle_return": "Depozito iade makinesi",
    "disposal": "Atık konteyneri",
    "recycling": "Geri dönüşüm kumbarası",
}


def download():
    for attempt in range(2):
        for url in SERVERS:
            full = url + "?" + urllib.parse.urlencode({"data": QUERY})
            print(f"Sorgulanıyor: {url}")
            try:
                req = urllib.request.Request(full, headers={"User-Agent": "YesilIzAnkara/0.2 (egitim projesi)"})
                with urllib.request.urlopen(req, timeout=180) as r:
                    body = r.read().decode("utf-8").lstrip()
                if not body.startswith("{"):
                    print("  JSON gelmedi (sunucu meşgul olabilir), sıradaki deneniyor…")
                    continue
                return json.loads(body)["elements"]
            except Exception as e:  # noqa: BLE001
                print(f"  olmadı: {e}")
        if attempt == 0:
            print("Tüm sunucular meşgul; 20 sn bekleyip tekrar denenecek…")
            time.sleep(20)
    sys.exit("Hiçbir sunucuya ulaşılamadı. Birkaç dakika sonra tekrar deneyin.")


def convert(e):
    tags = e.get("tags", {})
    lat = e.get("lat", (e.get("center") or {}).get("lat"))
    lon = e.get("lon", (e.get("center") or {}).get("lon"))
    if lat is None or lon is None:
        return None
    a = tags.get("amenity")
    if a == "recycling":
        kind = "centre" if tags.get("recycling_type") == "centre" else "recycling"
    elif a == "vending_machine" and "bottle_return" in tags.get("vending", ""):
        kind = "bottle_return"
    elif a == "waste_transfer_station":
        kind = "centre"
    elif a == "waste_disposal":
        kind = "disposal"
    else:
        return None
    materials = [k.split(":", 1)[1] for k, v in tags.items() if k.startswith("recycling:") and v == "yes"]
    note = " · ".join(x for x in [
        f"İşletici: {tags['operator']}" if "operator" in tags else "",
        f"Saatler: {tags['opening_hours']}" if "opening_hours" in tags else "",
    ] if x)
    return {
        "id": f"osm-{e['type']}-{e['id']}",
        "name": tags.get("name") or tags.get("operator") or tags.get("brand") or KIND_LABEL[kind],
        "kind": kind,
        "lat": round(lat, 7),
        "lon": round(lon, 7),
        "materials": materials,
        "note": note,
    }


def main():
    points = [p for p in (convert(e) for e in download()) if p]
    out = Path(__file__).resolve().parent.parent / "assets" / "recycling_points.json"
    out.parent.mkdir(exist_ok=True)
    out.write_text(json.dumps({
        "fetchedAt": datetime.now().isoformat(timespec="seconds"),
        "source": "OpenStreetMap katkıcıları (ODbL)",
        "points": points,
    }, ensure_ascii=False), encoding="utf-8")
    counts = {}
    for p in points:
        counts[KIND_LABEL[p["kind"]]] = counts.get(KIND_LABEL[p["kind"]], 0) + 1
    print(f"\n{len(points)} nokta yazıldı → {out}")
    for k, v in sorted(counts.items(), key=lambda x: -x[1]):
        print(f"  {k}: {v}")
    print("\nŞimdi: git add . && git commit -m 'Ankara noktaları eklendi' && git push")


if __name__ == "__main__":
    main()
