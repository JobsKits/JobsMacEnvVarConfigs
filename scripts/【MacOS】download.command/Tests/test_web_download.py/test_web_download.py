#!/usr/bin/env python3
"""用本机 HTTP 服务和临时目录验证网页下载，传 --yes 运行，Ctrl+C 停止。"""

import errno
import html
import json
import os
from pathlib import Path
import re
import select
import subprocess
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Event, Thread
import time
import unittest


ROOT = Path(__file__).resolve().parents[2]
MAC = ROOT / "【MacOS】download.command"
WINDOWS = ROOT / "【WindowsOS】download.ps1" / "【WindowsOS】download.ps1"
ZSH = [
    "/bin/zsh", "-f", "-c", 'source "$1" || exit $?; shift; LOG_FILE="$PWD/test.log"; download "$@"',
    "test", str(MAC),
]
ZSH_INITIAL = r"""
source "$1" || exit $?
LOG_FILE="$PWD/test.log"
# 保留无参 main 的自述和首次输入，仅在转交下载时注入隔离选项。
functions -c download jobs_test_download || exit 1
download() {
    local download_prepare_allowed=0
    jobs_test_download --no-browser-scan --no-cookies-from-browser --ignore-config \
        --no-cache-dir --no-progress --retries 0 -P "$TEST_OUTPUT" "$@"
}
main
"""
# 在独立子进程中取得控制终端，使写入 PTY 的 Ctrl+C 由终端驱动投递。
ATTACH_TTY = """
import fcntl, os, sys, termios
fcntl.ioctl(0, termios.TIOCSCTTY, 0)
os.execv(sys.argv[1], sys.argv[1:])
"""
POWERSHELL = """
$ErrorActionPreference = 'Stop'
. $env:TEST_ENTRY
# 隔离回归禁止自动安装。
function Resolve-JobsDownloadTool($Name, $Package) {
    $tool = Find-JobsDownloadTool $Name
    if (-not $tool) { throw "缺少 $Name" }
    return $tool
}
Start-JobsDownload (ConvertFrom-Json $env:TEST_ARGUMENTS)
exit $script:DownloadCode
"""
MEDIA = [f"/clip.mp4?v={i}&token=fixture%2Bvalue%2F{i}%3D" for i in range(3)]
STATIC = f'<video preload="none"><source src="{html.escape(MEDIA[0])}"></video>'
DYNAMIC = """
<script>
setTimeout(async () => {
    const video = document.createElement('video')
    video.preload = 'none'
    video.src = (await (await fetch('/player.json')).json()).url
    document.body.appendChild(video)
}, 200)
</script>
"""
BLOB = """
<script>
fetch('/stream?clip=1').then(response => response.blob()).then(blob => {
    const video = document.createElement('video')
    video.src = URL.createObjectURL(blob)
    document.body.appendChild(video)
})
</script>
"""
CONFIG = (
    f'<div data-video="{html.escape(MEDIA[0])}"></div>'
    + '<script type="application/json">'
    + json.dumps({"file": MEDIA[1]}).replace("/", r"\/").replace("&", r"\u0026")
    + "</script>"
)
OPEN_TAB = "/lesson?part=1"
NEXT_PAGE = "/next?lesson=2&token=fixture%2Bvalue%2F2%3D"
TAB_HTML = """
<!doctype html><title>测试登录页</title><body>
<script>
fetch('/once.json').then(r => r.json()).then(({url}) => {
    const video = document.createElement('video')
    video.preload = 'none'
    video.src = url
    document.body.appendChild(video)
    let changed = false
    for (const event of ['play', 'seeking', 'volumechange', 'emptied']) {
        video.addEventListener(event, () => { changed = true })
    }
    setInterval(() => {
        const intact = !changed && video.isConnected && video.paused && !video.muted && !video.currentTime
        fetch(intact ? '/intact' : '/changed', {cache: 'no-store'})
    }, 250)
})
</script>
"""
INTRO = '<div data-file="/intro.mp4"></div>'
FEATURE = '<div data-stream="/feature.m3u8"></div>'
PAGES = {
    "/single": STATIC + STATIC,
    "/dynamic": DYNAMIC,
    "/mixed": STATIC + STATIC + '<iframe src="/frame"></iframe>' + DYNAMIC,
    "/frame": f'<video preload="none" src="{html.escape(MEDIA[1])}"></video>',
    NEXT_PAGE: f'<video preload="none" src="{html.escape(MEDIA[2])}"></video>',
    "/empty": '<a href="/single">下一节</a>',
    "/partial": STATIC + '<video preload="none" src="/broken.mp4"></video>',
    "/blob": BLOB,
    "/config": CONFIG,
    "/hls": '<div data-stream="/list.m3u8"></div>',
    "/player": INTRO + FEATURE,
    "/intro-only": INTRO,
    "/missing-feed": INTRO + '<div data-stream="/missing.m3u8"></div>',
    "/explicit-video": '<video src="/intro.mp4"></video>' + FEATURE,
    "/audible-intro": '<div data-file="/sound.mp4"></div>' + FEATURE,
}


class PageHandler(BaseHTTPRequestHandler):
    """只提供测试页面，拒绝签名或来源不匹配的媒体请求。"""

    def log_message(self, *args):
        """避免 HTTP 日志回显查询串。"""

    def do_GET(self):
        """动态地址只经 JSON 返回，页面源码没有完整链接。"""
        self.server.requests.append(self.path)
        if self.path in PAGES:
            body = f"<!doctype html><title>测试课程</title><body>{PAGES[self.path]}</body>"
            self.reply("text/html; charset=utf-8", body.encode())
        elif self.path.startswith("/lesson?"):
            # 区别普通源码请求与浏览器真正的页面导航。
            if self.headers.get("Sec-Fetch-Dest") == "document":
                self.server.navigations.append(self.path)
            first = self.path == OPEN_TAB and self.server.requests.count(OPEN_TAB) == 1
            body = TAB_HTML if first else "<title>登录</title><body>学习页需要登录。</body>"
            self.reply("text/html; charset=utf-8", body.encode())
        elif self.path == "/once.json" and self.server.requests.count(self.path) == 1:
            self.reply("application/json", json.dumps({"url": MEDIA[2]}).encode())
        elif self.path == "/intact":
            self.server.heartbeat.set()
            self.reply("text/plain", b"ok")
        elif self.path == "/player.json":
            self.reply("application/json", json.dumps({"url": MEDIA[2]}).encode())
        elif self.path == "/stream?clip=1" and self.headers.get("Referer") == self.server.origin + "/blob":
            self.reply("video/mp4", self.server.videos[1])
        elif self.path == "/list.m3u8":
            self.reply("application/vnd.apple.mpegurl",
                       b"#EXTM3U\n#EXT-X-TARGETDURATION:1\n#EXTINF:0.4,\npart.ts\n#EXT-X-ENDLIST\n")
        elif self.path == "/part.ts":
            self.reply("video/mp2t", self.server.segment)
        elif self.path in self.server.player:
            mime = {".m3u8": "application/vnd.apple.mpegurl", ".ts": "video/mp2t", ".mp4": "video/mp4"}
            self.reply(mime[Path(self.path).suffix], self.server.player[self.path])
        elif self.path in MEDIA:
            index = MEDIA.index(self.path)
            allowed = (("/single", "/mixed", "/partial", "/config"),
                       ("/frame", "/config"), ("/dynamic", "/mixed", OPEN_TAB, NEXT_PAGE))[index]
            if self.headers.get("Referer") not in [self.server.origin + path for path in allowed]:
                self.send_error(403)
                return
            self.reply("video/mp4", self.server.videos[index])
        elif self.path == "/broken.mp4":
            self.reply("video/mp4", self.server.videos[0], truncate=True)
        else:
            self.send_error(404)

    def reply(self, mime, data, truncate=False):
        """断流夹具声明完整长度，实际只发少量字节。"""
        self.send_response(200)
        self.send_header("Content-Type", mime)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data[:80] if truncate else data)


def make_video(color):
    """生成可独立解码的短片，后续按内容而非文件名区分视频。"""
    return subprocess.check_output([
        "ffmpeg", "-nostdin", "-v", "error", "-f", "lavfi",
        "-i", f"color=c={color}:s=32x32:r=5:d=0.4", "-c:v", "libx264",
        "-movflags", "frag_keyframe+empty_moov", "-f", "mp4", "pipe:1",
    ])


def make_player_media():
    """制作两条仅音轨不同的微型 MP4，以及含两个 TS 分片的有声正片。"""
    with tempfile.TemporaryDirectory(prefix="播放器素材 ") as temp:
        root = Path(temp)
        ffmpeg = ["ffmpeg", "-nostdin", "-v", "error", "-f", "lavfi"]
        for name in ("intro.mp4", "sound.mp4"):
            audio = [] if name == "intro.mp4" else [
                "-f", "lavfi", "-i", "sine=d=1.133333:r=8000", "-c:a", "aac", "-b:a", "12k",
            ]
            subprocess.run([
                *ffmpeg, "-i", "color=c=black:s=320x240:r=30:d=1.133333",
                *audio, "-c:v", "libx264", root / name,
            ], check=True, timeout=10)
        subprocess.run([
            *ffmpeg, "-i", "color=c=orange:s=160x90:r=10:d=8", "-f", "lavfi", "-i", "sine=d=8",
            "-c:v", "libx264", "-g", "40", "-c:a", "aac", "-f", "hls", "-hls_time", "4",
            root / "feature.m3u8",
        ], check=True, timeout=10)
        return {f"/{path.name}": path.read_bytes() for path in root.iterdir()}


class WebDownloadTests(unittest.TestCase):
    powershell = False

    @classmethod
    def setUpClass(cls):
        """仅绑定 IPv4 回环地址，由系统选取空闲端口。"""
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), PageHandler)
        cls.addClassCleanup(cls.server.server_close)
        cls.server.origin = f"http://127.0.0.1:{cls.server.server_port}"
        cls.server.videos = [make_video(color) for color in ("red", "green", "blue")]
        cls.server.player = make_player_media()
        cls.server.segment = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", "pipe:0", "-c", "copy", "-f", "mpegts", "pipe:1",
        ], input=cls.server.videos[0])
        worker = Thread(target=cls.server.serve_forever, daemon=True)
        worker.start()
        cls.addClassCleanup(worker.join)
        cls.addClassCleanup(cls.server.shutdown)

    def setUp(self):
        """每项从新的工作目录运行，隔离旧文件、日志和下载配置。"""
        tmp = tempfile.TemporaryDirectory(prefix="网页下载 回归 ")
        self.addCleanup(tmp.cleanup)
        self.work = Path(tmp.name)
        self.output = self.work / "目标 目录"
        self.output.mkdir()
        self.server.requests = []
        self.server.navigations = []
        self.server.heartbeat = Event()
        self.env = {
            "PATH": os.environ["PATH"], "HOME": str(self.work), "TMPDIR": str(self.work),
            "LANG": "en_US.UTF-8", "NO_COLOR": "1", "JOBS_MAC_ENV_SOURCE_MODE": "1",
            "NO_PROXY": "127.0.0.1",
        }

    def download(self, page, *options, success=True):
        """加载真实命令，关闭用户配置、Cookie 导入与依赖安装。"""
        env = self.env.copy()
        arguments = [
            "--no-cookies-from-browser", "--ignore-config", "--no-cache-dir",
            "--retries", "0", "--no-progress", "-P", str(self.output), *options, self.server.origin + page,
        ]
        if self.powershell:
            env.update(TEST_ENTRY=str(WINDOWS), TEST_ARGUMENTS=json.dumps(arguments),
                       XDG_CACHE_HOME=str(self.work / "cache"), XDG_CONFIG_HOME=str(self.work / "config"))
            command = ["pwsh", "-NoProfile", "-NonInteractive", "-Command", POWERSHELL]
        else:
            command = [*ZSH, *arguments]
        result = subprocess.run(
            command, cwd=self.work, env=env, stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=60,
        )
        self.assertEqual(result.returncode == 0, success, result.stdout)
        if not success and "--current-tab" in options:
            self.assertRegex(result.stdout, "标签页|当前页", result.stdout)
        else:
            self.assertIn(page, self.server.requests, result.stdout)
        self.assertNotIn("fixture%2Bvalue", result.stdout)
        self.assertNotIn("fixture+value", result.stdout)
        return self.finished_files()

    def finished_files(self):
        """每轮退出后检查敏感参数和未完成的文件均未残留。"""
        log = self.work / "test.log"
        if log.exists():
            self.assertNotIn("fixture%2Bvalue", log.read_text())
            self.assertNotIn("fixture+value", log.read_text())
        self.assertFalse(list(self.work.rglob(".jobs-download.*")))
        self.assertFalse(list(self.work.glob("jobs-download[.-]*")))
        self.assertFalse(list(self.work.rglob("*.part*")))
        files = [path for path in self.output.rglob("*") if path.is_file()]
        for path in files:
            self.assertNotIn("fixture%2Bvalue", str(path.relative_to(self.output)))
            self.assertNotIn("fixture+value", str(path.relative_to(self.output)))
        return files

    def test_signed_page(self):
        """下载保留网页签名，普通输出和文件名均不应带上签名。"""
        files = self.download(NEXT_PAGE, "--no-browser-scan")
        self.assertEqual([path.read_bytes() for path in files], [self.server.videos[2]])

    def continue_session(self, page, replies, expected=130, initial=()):
        """按真实提示逐次发送地址或控制键，校验退出码、日志和暂存清理。"""
        if self.powershell:
            self.skipTest("连续输入在 zsh PTY 中验证")
        master, slave = os.openpty()
        terminal = os.fdopen(master, "wb", buffering=0)
        self.addCleanup(terminal.close)
        command = [sys.executable, "-B", "-c", ATTACH_TTY]
        steps = []
        if page is None:
            command.extend(["/bin/zsh", "-f", "-c", ZSH_INITIAL, "test", str(MAC)])
            steps.append(("按回车继续", b"\r"))
            steps.extend(("请输入 HTTP(S) 网页或媒体地址", line) for line in initial)
        else:
            command.extend([
                *ZSH, self.server.origin + page, "--no-browser-scan", "--no-cookies-from-browser",
                "--ignore-config", "--no-cache-dir", "--no-progress", "--retries", "0", "-P", str(self.output),
            ])
        steps.extend(("是否继续下载", line) for line in replies)
        try:
            proc = subprocess.Popen(
                command, cwd=self.work, env=dict(self.env, TERM="xterm-256color", TEST_OUTPUT=str(self.output)),
                stdin=slave, stdout=slave, stderr=slave, start_new_session=True,
            )
        finally:
            os.close(slave)
        screen = bytearray()
        count = 0
        deadline = time.monotonic() + 50
        try:
            while time.monotonic() < deadline:
                if not select.select([master], [], [], 0.25)[0]:
                    if proc.poll() is not None:
                        break
                    continue
                try:
                    chunk = os.read(master, 16384)
                except OSError as exc:
                    if exc.errno != errno.EIO:
                        raise
                    break
                if not chunk:
                    break
                screen.extend(chunk)
                if count >= len(steps):
                    self.assertNotIn("是否继续下载".encode(), screen, "退出后再次要求输入")
                elif steps[count][0].encode() in screen:
                    reply = steps[count][1]
                    count += 1
                    if reply is None:
                        terminal.close()
                        break
                    terminal.write(reply)
                    screen.clear()
            else:
                self.fail(f"等待连续下载超时，已响应 {count}/{len(steps)} 次提示")
            # Python 以负数表示信号终止，换算成调用方 Shell 看到的 128 + 信号号。
            code = proc.wait(timeout=5)
            # 关闭主端可能让 read 先返回 EOF、I/O 错误，或者直接收到 SIGHUP。
            allowed = (0, 1, 129) if terminal.closed else (expected,)
            self.assertIn(code if code >= 0 else 128 - code, allowed, screen.decode(errors="replace"))
            self.assertEqual(count, len(steps), screen.decode(errors="replace"))
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()
        return self.finished_files()

    def test_continue_initial(self):
        """无参自述后，首次地址也应持续重问，直到有效输入。"""
        initial = [b"\r"] * 10 + [b"   \r", b"bad url\r", (self.server.origin + NEXT_PAGE + "\r").encode()]
        files = self.continue_session(None, [b"\r", b"\x03"], initial=initial)
        self.assertEqual([p for p in self.server.requests if p in PAGES], [NEXT_PAGE])
        self.assertEqual([path.read_bytes() for path in files], [self.server.videos[2]])

    def test_continue_paste(self):
        """多轮空行、纯空格和非法输入只重问，后续两次下载沿用原目录。"""
        files = self.continue_session("/single", [b"\r"] * 10 + [
            b"   \r", b"invalid link\r", b"http://\r",
            (self.server.origin + NEXT_PAGE + "\r").encode(), b"\r",
            (self.server.origin + "/frame\r").encode(), b"\x03",
        ])
        self.assertEqual([p for p in self.server.requests if p in PAGES], ["/single", NEXT_PAGE, "/frame"])
        self.assertEqual({path.parent for path in files}, {self.output})
        self.assertCountEqual([path.read_bytes() for path in files], self.server.videos)

    def test_continue_recover(self):
        """失败后同样持续重问，直到收到有效地址或停止信号。"""
        files = self.continue_session("/empty", [
            b"\r", b"\r", b"   \r", "非法地址\r".encode(),
            (self.server.origin + "/single\r").encode(), b"\x03",
        ])
        self.assertEqual([p for p in self.server.requests if p in PAGES], ["/empty", "/single"])
        self.assertEqual([path.read_bytes() for path in files], [self.server.videos[0]])

    def test_continue_cancel(self):
        """继续提示处 Ctrl+C 不应丢失上一轮已保存的视频。"""
        files = self.continue_session("/single", [b"\x03"])
        self.assertEqual(self.server.requests.count("/single"), 1)
        self.assertEqual([path.read_bytes() for path in files], [self.server.videos[0]])

    def test_continue_eof(self):
        """真实输入流结束后保留本轮失败码，避免继续空转。"""
        self.assertFalse(self.continue_session("/empty", [b"\x04"], expected=1))
        self.assertEqual(self.server.requests.count("/empty"), 1)

    def test_continue_hangup(self):
        """关闭终端主端后脚本结束，已完成的文件继续保留。"""
        files = self.continue_session("/single", [None])
        self.assertEqual(self.server.requests.count("/single"), 1)
        self.assertEqual([path.read_bytes() for path in files], [self.server.videos[0]])

    def check_open_tab(self, page, *options):
        """仅向测试进程公开临时 Chrome 的调试端口，退出时回收自建实例。"""
        profile = self.work / "Library/Application Support/Google/Chrome"
        chrome = Path("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
        owner = self.work / "独立浏览器"
        owner.mkdir()
        proc = subprocess.Popen([
            chrome, "--headless", "--use-mock-keychain", "--no-first-run", "--no-default-browser-check", "--disable-sync",
            "--disable-background-networking", "--remote-debugging-port=0", f"--user-data-dir={profile}",
            self.server.origin + OPEN_TAB,
        ], cwd=self.work, env=dict(self.env, HOME=str(owner)), stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            if not self.server.heartbeat.wait(15):
                counts = [self.server.requests.count(path) for path in (OPEN_TAB, "/once.json", "/changed")]
                self.fail(f"测试标签页未就绪，退出码 {proc.poll()}，页面、播放器接口、状态变化请求数 {counts}")
            self.assertTrue((profile / "DevToolsActivePort").is_file())
            self.assertNotIn(MEDIA[2], self.server.requests)
            files = self.download(page, *options, success=page == OPEN_TAB)
            self.server.heartbeat.clear()
            self.assertTrue(self.server.heartbeat.wait(4), "原标签页已失效或播放状态变化")
            self.assertIsNone(proc.poll())
            self.assertNotIn("/changed", self.server.requests)
            self.assertEqual(self.server.navigations, [OPEN_TAB])
            self.assertEqual([p for p in self.server.requests if p.startswith("/lesson?")], [OPEN_TAB])
            self.assertEqual(self.server.requests.count("/once.json"), 1)
            if page == OPEN_TAB:
                self.assertEqual(len(files), 1)
                self.assertEqual(files[0].parent, self.output)
                self.assertEqual(files[0].read_bytes(), self.server.videos[2])
            else:
                self.assertFalse(files)
                self.assertNotIn(MEDIA[2], self.server.requests)
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()

    def test_current_tab(self):
        """显式使用已有标签页读取一次性动态源。"""
        self.check_open_tab(OPEN_TAB, "--current-tab")

    def test_auto_current_tab(self):
        """默认模式优先复用匹配的标签页。"""
        self.check_open_tab(OPEN_TAB)

    def test_browser_login_alias(self):
        """兼容旧选项，仍只读复用已打开的页面。"""
        self.check_open_tab(OPEN_TAB, "--browser-login")

    def test_missing_tab(self):
        """路径相同、查询不同不能误用现有页面的媒体。"""
        self.check_open_tab("/lesson?part=2", "--current-tab")

    def test_single(self):
        """同源重复标签只产生一个文件，直接写入目标目录。"""
        files = self.download("/single", "--no-browser-scan")
        self.assertEqual(len(files), 1)
        self.assertEqual(files[0].parent, self.output)
        self.assertEqual(files[0].read_bytes(), self.server.videos[0])

    def test_mixed(self):
        """静态、内嵌与延迟视频都保留，且全部在同一子目录。"""
        files = self.download("/mixed")
        self.assertIn("/player.json", self.server.requests)
        self.assertEqual(len(files), 3, files)
        self.assertEqual({path.parent for path in files}, {files[0].parent})
        self.assertEqual(files[0].parent.parent, self.output)
        self.assertCountEqual([path.read_bytes() for path in files], self.server.videos)

    def test_dynamic(self):
        """初始 HTML 无源时也能发现一个签名地址。"""
        files = self.download("/dynamic")
        self.assertEqual(len(files), 1)
        self.assertEqual(files[0].parent, self.output)
        self.assertEqual(files[0].read_bytes(), self.server.videos[2])

    def test_scan_disabled(self):
        """禁用浏览器后不得执行页面脚本。"""
        self.assertFalse(self.download("/dynamic", "--no-browser-scan", success=False))
        self.assertNotIn("/player.json", self.server.requests)

    def test_blob(self):
        """DOM 只含 blob 时从实际响应类型恢复无扩展名的源。"""
        files = self.download("/blob")
        self.assertEqual(len(files), 1)
        self.assertEqual(files[0].parent, self.output)
        self.assertEqual(files[0].read_bytes(), self.server.videos[1])

    def test_config_template(self):
        """静态属性和转义配置解析出的多项遵循显式模板。"""
        files = self.download("/config", "--no-browser-scan", "-o", "指定/%(playlist_index)02d.%(ext)s")
        self.assertCountEqual(files, [self.output / "指定" / name for name in ("01.mp4", "02.mp4")])
        self.assertCountEqual([path.read_bytes() for path in files], self.server.videos[:2])

    def test_direct(self):
        """带签名直链保留 yt-dlp 原生行为与显式来源。"""
        files = self.download(MEDIA[0], "--referer", self.server.origin + "/single")
        self.assertEqual(len(files), 1)
        self.assertEqual(files[0].parent, self.output)
        self.assertEqual(files[0].read_bytes(), self.server.videos[0])

    def check_hls_mp4(self, path, *, feature=False):
        """同时检查后缀、容器和解码，避免 TS 改名后通过测试。"""
        self.assertEqual(path.suffix, ".mp4")
        info = json.loads(subprocess.check_output([
            "ffprobe", "-v", "error", "-show_entries", "format=format_name,duration", "-of", "json", path,
        ], timeout=10))["format"]
        self.assertIn("mp4", info["format_name"].split(","))
        if feature:
            self.assertAlmostEqual(float(info["duration"]), 8, delta=0.2)
        audio = ["-map", "0:a:0"] if feature else []
        subprocess.run(["ffmpeg", "-v", "error", "-xerror", "-i", path,
                        "-map", "0:v:0", *audio, "-f", "null", "-"], check=True, timeout=10)

    def test_hls(self):
        """只保存可解码的 HLS 成品，分片不应独立落盘。"""
        files = self.download("/hls", "--no-browser-scan")
        self.assertIn("/part.ts", self.server.requests)
        self.assertEqual(len(files), 1)
        self.assertEqual(files[0].parent, self.output)
        self.check_hls_mp4(files[0])

    def test_hls_placeholder(self):
        """同页还有微型无声占位时，只在目标目录保存有声正片。"""
        files = self.download("/player", "--no-browser-scan")
        self.assertEqual(len(files), 1, files)
        self.assertEqual(files[0].parent, self.output)
        self.check_hls_mp4(files[0], feature=True)

    def test_hls_missing_ffmpeg(self):
        """显式指定的工具目录不存在时，转封装失败不能留下伪装成 MP4 的 TS。"""
        files = self.download("/hls", "--no-browser-scan", "--ffmpeg-location",
                              str(self.work / "不存在的工具目录"), success=False)
        self.assertFalse(files)

    def test_single_short(self):
        """页面仅提供微型无声短片时仍应原样下载。"""
        files = self.download("/intro-only", "--no-browser-scan")
        self.assertEqual([path.read_bytes() for path in files], [self.server.player["/intro.mp4"]])

    def test_hls_missing(self):
        """清单请求失败时，不能仅凭链接后缀排除唯一可用的短片。"""
        files = self.download("/missing-feed", "--no-browser-scan")
        self.assertIn("/missing.m3u8", self.server.requests)
        self.assertEqual([path.read_bytes() for path in files], [self.server.player["/intro.mp4"]])

    def test_direct_short(self):
        """明确传入的微型 MP4 直链不能被过滤。"""
        files = self.download("/intro.mp4", "--no-browser-scan")
        self.assertEqual([path.read_bytes() for path in files], [self.server.player["/intro.mp4"]])

    def check_short_with_hls(self, page, short, *options):
        """两条独立视频应同目录归档，短片内容原样保留。"""
        files = self.download(page, "--no-browser-scan", *options)
        self.assertEqual(len(files), 2, files)
        self.assertEqual(files[0].parent, files[1].parent)
        self.assertEqual(files[0].parent.parent, self.output)
        clip, feature = sorted(files, key=lambda path: path.stat().st_size)
        self.assertEqual(clip.read_bytes(), self.server.player[short])
        self.check_hls_mp4(feature, feature=True)

    def test_hls_keep_short(self):
        """显式保留微型无声短片时，应与正片一起归档。"""
        self.check_short_with_hls("/player", "/intro.mp4", "--extractor-args", "generic:keep_short=1")

    def test_hls_explicit_video(self):
        """有独立 video 标签的短片应与 HLS 一起保留。"""
        self.check_short_with_hls("/explicit-video", "/intro.mp4")

    def test_hls_audible_short(self):
        """即使体积和时长很小，也应保留有音轨的短片。"""
        self.assertLessEqual(len(self.server.player["/sound.mp4"]), 8192)
        self.check_short_with_hls("/audible-intro", "/sound.mp4")

    def test_explicit_template(self):
        """尊重调用方指定的输出路径。"""
        files = self.download("/single", "--no-browser-scan", "-o", "指定/片头.%(ext)s")
        self.assertEqual(files, [self.output / "指定" / "片头.mp4"])

    def test_empty(self):
        """无视频时不跟随普通页面链接，也不报告成功。"""
        self.assertFalse(self.download("/empty", "--no-browser-scan", success=False))
        self.assertNotIn("/single", self.server.requests)

    def test_partial(self):
        """第二个视频断流后仅保留第一个成品。"""
        files = self.download("/partial", "--no-browser-scan", success=False)
        self.assertIn("/broken.mp4", self.server.requests)
        self.assertEqual(len(files), 1)
        self.assertEqual(files[0].read_bytes(), self.server.videos[0])

    def test_plugins_match(self):
        """双端内嵌的两个插件应逐行相同，允许换行符差异。"""
        mac = MAC.read_text(encoding="utf-8")
        windows = WINDOWS.read_text(encoding="utf-8-sig")
        plugins = re.findall(r"\$(?:staging|extractor)Code = @'\n(.*?)\n'@", windows, re.S)
        self.assertEqual(len(plugins), 2)
        for plugin in plugins:
            self.assertTrue(plugin and f"\n{plugin}\n" in mac, plugin.splitlines()[:1])


if __name__ == "__main__":
    print("test_web_download.py 在临时目录运行本机网页下载回归，日志只留在本轮。按 Ctrl+C 停止。", flush=True)
    if "--yes" not in sys.argv:
        sys.exit("传入 --yes 确认启动本机 HTTP 服务、FFmpeg 和下载工具。")
    sys.argv.remove("--yes")
    if "--powershell" in sys.argv:
        WebDownloadTests.powershell = True
        sys.argv.remove("--powershell")
    unittest.main()
