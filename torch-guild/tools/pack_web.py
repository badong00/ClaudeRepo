"""웹 빌드를 HTML 파일 하나로 묶는다. 서버 없이 그 파일만 열면 게임이 된다.

사용: python3 tools/pack_web.py [결과 파일]
필요: Godot 웹 내보내기 템플릿 (편집기 > 템플릿 내보내기 관리)
"""
import base64, gzip, os, re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WEB = ROOT / "build" / "web"
GODOT = os.environ.get("GODOT", "godot")


def main() -> None:
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build" / "torch-guild.html"
    WEB.mkdir(parents=True, exist_ok=True)
    (ROOT / "build" / ".gdignore").touch()
    run = subprocess.run([GODOT, "--headless", "--path", str(ROOT), "--export-release", "Web", str(WEB / "index.html")],
                         capture_output=True, text=True, timeout=100)
    if not (WEB / "index.pck").exists() or "SCRIPT ERROR" in run.stdout + run.stderr:
        sys.exit(run.stdout[-1500:] + run.stderr[-1500:])
    html = (WEB / "index.html").read_text("utf-8")
    files = {p.name: p.read_bytes() for p in WEB.iterdir() if p.suffix in (".wasm", ".pck") or p.name.endswith("worklet.js")}
    blobs = "\n".join(f'<script type="text/plain" data-file="{n}">{base64.b64encode(gzip.compress(d, 9)).decode()}</script>' for n, d in files.items())
    # 게임이 파일을 받으려 할 때, 이 문서 안에 넣어 둔 내용을 대신 준다.
    shim = """<script>
(() => {
  const kind = n => n.endsWith('.wasm') ? 'application/wasm' : n.endsWith('.js') ? 'text/javascript' : 'application/octet-stream';
  const name = u => String(u && u.url || u).split(/[?#]/)[0].split('/').pop();
  const open = async n => {
    const el = document.querySelector(`script[data-file="${n}"]`);
    if (!el) return null;
    const raw = Uint8Array.from(atob(el.textContent), c => c.charCodeAt(0));
    const body = new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip')));
    return new Blob([await body.arrayBuffer()], {type: kind(n)});
  };
  const real = window.fetch.bind(window);
  window.fetch = async (u, o) => {
    const b = await open(name(u));
    return b ? new Response(b, {status: 200, headers: {'Content-Type': b.type}}) : real(u, o);
  };
  if (window.AudioWorklet) {
    const add = AudioWorklet.prototype.addModule;
    AudioWorklet.prototype.addModule = async function (u, o) {
      const b = await open(name(u));
      // 파일로 열면 blob: 주소가 막히므로 data: 주소로 준다
      return add.call(this, b ? 'data:text/javascript;charset=utf-8,' + encodeURIComponent(await b.text()) : u, o);
    };
  }
})();
</script>"""
    js = (WEB / "index.js").read_text("utf-8").replace("</script", "<\\/script")
    html, n = re.subn(r'<script src="index\.js"></script>', lambda _: f"{blobs}\n{shim}\n<script>{js}</script>", html)
    assert n == 1, "index.html 모양이 바뀌었습니다"
    html = re.sub(r'<link[^>]+rel="(?:icon|apple-touch-icon)"[^>]*>', "", html)
    html = re.sub(r'src="index\.png"', 'src="data:,"', html)
    out.write_text(html, "utf-8")
    print(f"{out}  {out.stat().st_size / 1e6:.1f}MB")


if __name__ == "__main__":
    main()
