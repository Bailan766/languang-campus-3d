"""Download genuine CC0 1K/2K PBR textures & 2K HDRI from Poly Haven (CC0 Public Domain) into tex_work/.

Usage:
  python3 fetch_cc0_pbr.py <tex_work_dir>

Downloads (graceful fallback on any network error):
  - red_brick_03                       -> tex/brick_{color,normal,roughness}.png
  - concrete_pavers_02                 -> tex/paving_{color,normal,roughness}.png
  - asphalt_02                         -> tex/asphalt_{color,normal,roughness}.png
  - aerial_grass_rock                  -> tex/grass_{color,normal,roughness}.png
  - plastered_wall                     -> tex/plaster_{color,normal,roughness}.png
  - wood_planks                        -> tex/wood_{color,normal,roughness}.png
  - kloofendal_48d_partly_cloudy_puresky (2k hdr) -> sky_hdri_2k.hdr
"""
import io
import json
import sys
import urllib.request
from pathlib import Path

from PIL import Image


HEADERS = {"User-Agent": "LanguangCampus3D-Builder/5.0"}

PBR_ASSETS = {
    "brick":   "red_brick_03",
    "paving":  "concrete_pavers_02",
    "asphalt": "asphalt_02",
    "grass":   "aerial_grass_rock",
    "plaster": "plastered_wall",
    "wood":    "wood_planks",
}
HDRI_ASSET = "kloofendal_48d_partly_cloudy_puresky"


def _fetch_bytes(url: str, timeout: int = 25) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def _pick_map_url(data: dict, key: str, res_order=("1k", "2k")) -> str | None:
    block = data.get(key)
    if not isinstance(block, dict):
        return None
    for res in res_order:
        rdict = block.get(res)
        if not isinstance(rdict, dict):
            continue
        for fmt in ("jpg", "png"):
            fdict = rdict.get(fmt)
            if isinstance(fdict, dict) and "url" in fdict:
                return fdict["url"]
    return None


def main() -> None:
    tex_work = Path(sys.argv[1] if len(sys.argv) > 1 else "tex_work").resolve()
    tex_dir = tex_work / "tex"
    tex_dir.mkdir(parents=True, exist_ok=True)

    ok_sets = 0
    for pack, asset_id in PBR_ASSETS.items():
        try:
            meta = json.loads(_fetch_bytes(f"https://api.polyhaven.com/files/{asset_id}", timeout=15))
            maps = {
                "color":     _pick_map_url(meta, "Diffuse"),
                "normal":    _pick_map_url(meta, "nor_gl"),
                "roughness": _pick_map_url(meta, "Rough"),
            }
            saved_here = 0
            for suffix, url in maps.items():
                if not url:
                    continue
                raw = _fetch_bytes(url, timeout=30)
                img = Image.open(io.BytesIO(raw)).convert("RGB")
                if img.size != (1024, 1024):
                    img = img.resize((1024, 1024), Image.Resampling.LANCZOS)
                out_p = tex_dir / f"{pack}_{suffix}.png"
                img.save(out_p, "PNG", optimize=True)
                saved_here += 1
            print(f"[PolyHaven CC0] {asset_id} -> {pack} ({saved_here}/3 1024px maps)")
            ok_sets += 1
        except Exception as exc:
            print(f"[PolyHaven CC0] Fallback for {asset_id}: {exc}")

    # 2K Realistic Daylight Sky HDRI
    try:
        meta = json.loads(_fetch_bytes(f"https://api.polyhaven.com/files/{HDRI_ASSET}", timeout=15))
        hdr_url = meta.get("hdri", {}).get("2k", {}).get("hdr", {}).get("url")
        if hdr_url:
            hdr_bytes = _fetch_bytes(hdr_url, timeout=45)
            (tex_work / "sky_hdri_2k.hdr").write_bytes(hdr_bytes)
            print(f"[PolyHaven CC0] Downloaded {HDRI_ASSET} 2K HDRI ({len(hdr_bytes)/1024/1024:.2f} MB)")
    except Exception as exc:
        print(f"[PolyHaven CC0] Sky HDRI fallback: {exc}")

    print(f"Finished Poly Haven CC0 fetch ({ok_sets}/{len(PBR_ASSETS)} PBR sets).")


if __name__ == "__main__":
    main()
