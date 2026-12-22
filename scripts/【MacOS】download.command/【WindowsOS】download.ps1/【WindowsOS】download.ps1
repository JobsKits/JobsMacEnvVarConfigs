#requires -Version 5.1
<#
【WindowsOS】download.ps1 | Jobs 网页媒体下载
Created by Jobs on 2026年12月14日，星期一.
运行：双击 download.cmd 粘贴网页，也可在终端传入 URL 和 yt-dlp 选项。
影响：确认后按需补齐工具，访问网页，逐个保存下载。Ctrl+C 保留已完成文件。
#>
# BEGIN JOBS_TERMINAL_STYLE_V1 - session-only colors; no profile or registry changes.
# 创建当前控制台的配色快照与能力状态。
function New-JobsTerminalStyleState {
    if ($PSVersionTable.PSVersion.Major -lt 5) { return @{ JobsTerminalPlainFallback = $true; Before = @{} } }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT -or $Host.Name -ne 'ConsoleHost') { return $null }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $null }
    if ((Test-Path Env:NO_COLOR) -or $env:TERM -ieq 'dumb' -or $env:PLAIN_OUTPUT -eq '1') { return $null }
    foreach ($key in [Environment]::GetEnvironmentVariables().Keys) {
        if ([string]$key -match '^(?i:SOURCE_?TREE)') { return $null }
    }
    if (-not ('Jobs.TerminalStyleV1.Native' -as [type])) {
        try {
        Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
namespace Jobs.TerminalStyleV1 {
    public static class Native {
        [StructLayout(LayoutKind.Explicit, Size=20, CharSet=CharSet.Unicode)]
        public struct InputRecord {
            [FieldOffset(0)] public ushort Kind;
            [FieldOffset(4)] public int Down;
            [FieldOffset(8)] public ushort Repeat;
            [FieldOffset(10)] public ushort Key;
            [FieldOffset(12)] public ushort Scan;
            [FieldOffset(14)] public char Character;
            [FieldOffset(16)] public uint Modifiers;
        }
        [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
        [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
        [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint mode);
        [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint mode);
        [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint milliseconds);
        [DllImport("kernel32.dll")] static extern bool GetNumberOfConsoleInputEvents(IntPtr h, out uint count);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool ReadConsoleInputW(IntPtr h, [Out] InputRecord[] records, uint count, out uint read);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, ExactSpelling=true)] static extern bool WriteConsoleInputW(IntPtr h, InputRecord[] records, uint count, out uint written);
        const string OwnerName = "JOBS_TERMINAL_STYLE_WINDOWS_OWNER";
        static readonly string[] Keys = { "10", "11", "4;0", "4;1", "4;2", "4;3", "4;4", "4;5", "4;6", "4;7", "4;8", "4;9", "4;10", "4;11", "4;12", "4;13", "4;14", "4;15" };
        static readonly string[] Hex = { "000000", "ff5f56", "5fd787", "ffd75f", "5fafff", "d787ff", "5fd7ff", "eeeeee", "9e9e9e", "ff8787", "87ffaf", "ffff87", "87bfff", "ffafff", "afffff", "ffffff" };
        static readonly Regex Reply = new Regex("\\x1b\\](?<key>10|11|4;[0-9]{1,2});(?<rgb>rgb:[0-9a-f]{1,4}/[0-9a-f]{1,4}/[0-9a-f]{1,4})(?:\\x07|\\x1b\\\\)", RegexOptions.IgnoreCase);
        public sealed class State {
            public IntPtr Input, Output;
            public uint OutputMode;
            public ConsoleColor Foreground, Background;
            public Dictionary<string,string> Original, Applied;
            public string Owner, PreviousOwner, Recovery;
            public bool Active, ModeChanged, Fallback;
            public Dictionary<string,string> EnvironmentBefore = new Dictionary<string,string>();
        }
        static string Escape(string key, string value) { return "\x1b]" + key + ";" + value + "\x07"; }
        static string Rgb(string hex) { return "rgb:" + hex.Substring(0,2) + "/" + hex.Substring(2,2) + "/" + hex.Substring(4,2); }
        static string Normal(string rgb) {
            string[] parts = rgb.Substring(4).Split('/');
            for (int n=0; n<3; n++) {
                int maximum = (1 << (4 * parts[n].Length)) - 1;
                int value = Convert.ToInt32(parts[n],16);
                parts[n] = ((value * 65535L + maximum/2) / maximum).ToString("x4");
            }
            return String.Join("/",parts);
        }
        // Preserve unrelated key/window records instead of consuming user input during color queries.
        static Dictionary<string,string> Query(State state) {
            uint pending;
            if (!GetNumberOfConsoleInputEvents(state.Input,out pending) || pending != 0) { return null; }
            StringBuilder commands = new StringBuilder();
            foreach (string key in Keys) { commands.Append(Escape(key,"?")); }
            Console.Write(commands.ToString());
            List<InputRecord> records = new List<InputRecord>();
            List<int> characterIndices = new List<int>();
            StringBuilder text = new StringBuilder();
            Dictionary<string,string> result = new Dictionary<string,string>();
            Stopwatch timer = Stopwatch.StartNew();
            try {
                while (timer.ElapsedMilliseconds < 600) {
                    if (result.Count == Keys.Length && GetNumberOfConsoleInputEvents(state.Input,out pending) && pending == 0) { break; }
                    if (WaitForSingleObject(state.Input,20) != 0) { continue; }
                    InputRecord[] item = new InputRecord[1]; uint read;
                    if (!ReadConsoleInputW(state.Input,item,1,out read) || read != 1) { break; }
                    int index = -1;
                    if (item[0].Kind == 1 && item[0].Character != '\0') {
                        if (item[0].Down != 0) { index = text.Length; text.Append(item[0].Character); }
                        else if (text.Length != 0 && text[text.Length-1] == item[0].Character) { index = text.Length-1; }
                    }
                    records.Add(item[0]); characterIndices.Add(index);
                    foreach (Match match in Reply.Matches(text.ToString())) {
                        string key = match.Groups["key"].Value;
                        if (Array.IndexOf(Keys,key) >= 0) { result[key] = match.Groups["rgb"].Value; }
                    }
                }
            } finally {
                bool[] used = new bool[text.Length];
                foreach (Match match in Reply.Matches(text.ToString())) {
                    for (int n=match.Index; n<match.Index+match.Length; n++) { used[n] = true; }
                }
                List<InputRecord> replay = new List<InputRecord>();
                for (int n=0; n<records.Count; n++) {
                    int index = characterIndices[n];
                    if (index < 0 || !used[index]) { replay.Add(records[n]); }
                }
                if (replay.Count != 0) {
                    uint written;
                    if (!WriteConsoleInputW(state.Input,replay.ToArray(),(uint)replay.Count,out written) || written != replay.Count) {
                        Console.Error.WriteLine("[Jobs] Could not replay terminal input; color protection is unavailable.");
                        result.Clear();
                    }
                }
            }
            return result.Count == Keys.Length ? result : null;
        }
        static void Plain(State state) {
            foreach (string key in new string[] { "NO_COLOR", "PLAIN_OUTPUT", "FORCE_COLOR", "CLICOLOR", "ANSI_COLORS_DISABLED" }) {
                state.EnvironmentBefore[key] = Environment.GetEnvironmentVariable(key);
                Environment.SetEnvironmentVariable(key, key == "FORCE_COLOR" || key == "CLICOLOR" ? "0" : "1");
            }
            state.Fallback = true;
        }
        public static void Enter(State state) {
            try {
                state.Input = GetStdHandle(-10); state.Output = GetStdHandle(-11);
                uint inputMode;
                if (!GetConsoleMode(state.Input,out inputMode) || !GetConsoleMode(state.Output,out state.OutputMode)) { Plain(state); return; }
                IntPtr window = GetConsoleWindow();
                if (window == IntPtr.Zero) { Plain(state); return; }
                string identity = window.ToInt64().ToString("x");
                state.PreviousOwner = Environment.GetEnvironmentVariable(OwnerName);
                if (!String.IsNullOrEmpty(state.PreviousOwner)) {
                    string[] owner = state.PreviousOwner.Split(':');
                    int pid; long started;
                    if (owner.Length == 3 && owner[0] == identity && Int32.TryParse(owner[1],out pid) && Int64.TryParse(owner[2],out started)) {
                        try { if (Process.GetProcessById(pid).StartTime.ToUniversalTime().Ticks == started) { return; } } catch {}
                    }
                }
                state.Foreground = Console.ForegroundColor; state.Background = Console.BackgroundColor;
                if ((state.OutputMode & 4) == 0) {
                    if (!SetConsoleMode(state.Output,state.OutputMode | 4)) { Plain(state); return; }
                    state.ModeChanged = true;
                }
                state.Original = Query(state);
                if (state.Original == null) { Restore(state); Plain(state); return; }
                state.Applied = new Dictionary<string,string>();
                state.Applied["10"] = "rgb:ff/ff/ff"; state.Applied["11"] = "rgb:00/00/00";
                for (int n=0; n<16; n++) { state.Applied["4;"+n] = Rgb(Hex[n]); }
                StringBuilder restore = new StringBuilder();
                foreach (string key in Keys) { restore.Append(Escape(key,state.Original[key])); }
                string encoded = Convert.ToBase64String(Encoding.UTF8.GetBytes(restore.ToString()));
                state.Recovery = Path.Combine(Path.GetTempPath(),"JobsTerminalStyle-"+Process.GetCurrentProcess().Id+"-"+Guid.NewGuid().ToString("N")+".ps1");
                string manual = "# Restore only the session colors saved by this Jobs script.\r\n"+
                    "if ([Console]::IsOutputRedirected) { throw 'Run in the original console.' }\r\n"+
                    "Add-Type -Namespace Jobs -Name RecoveryConsole -MemberDefinition '[System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern System.IntPtr GetStdHandle(int n); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool GetConsoleMode(System.IntPtr h, out uint m); [System.Runtime.InteropServices.DllImport(\"kernel32.dll\")] public static extern bool SetConsoleMode(System.IntPtr h, uint m);'\r\n"+
                    "$h = [Jobs.RecoveryConsole]::GetStdHandle(-11); [uint32]$m = 0\r\n"+
                    "if (-not [Jobs.RecoveryConsole]::GetConsoleMode($h, [ref]$m)) { throw 'Run in the original console.' }\r\n"+
                    "try {\r\nif (-not [Jobs.RecoveryConsole]::SetConsoleMode($h, ($m -bor 4))) { throw 'Cannot enable terminal recovery.' }\r\n"+
                    "[Console]::Write([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('"+encoded+"')))\r\n"+
                    "[Console]::ForegroundColor = [ConsoleColor]"+((int)state.Foreground)+"\r\n"+
                    "[Console]::BackgroundColor = [ConsoleColor]"+((int)state.Background)+"\r\n"+
                    "[Console]::Write([string][char]27 + '[39;49m')\r\n"+
                    "} finally { [void][Jobs.RecoveryConsole]::SetConsoleMode($h, $m) }\r\n";
                File.WriteAllText(state.Recovery,manual,new UTF8Encoding(false));
                state.Owner = identity+":"+Process.GetCurrentProcess().Id+":"+Process.GetCurrentProcess().StartTime.ToUniversalTime().Ticks;
                Environment.SetEnvironmentVariable(OwnerName,state.Owner);
                state.Active = true;
                foreach (string key in Keys) { Console.Write(Escape(key,state.Applied[key])); }
                Console.ForegroundColor = ConsoleColor.White; Console.BackgroundColor = ConsoleColor.Black;
                Dictionary<string,string> check = Query(state);
                foreach (string key in Keys) {
                    if (check == null || Normal(check[key]) != Normal(state.Applied[key])) { Restore(state); Plain(state); return; }
                }
            } catch (Exception error) {
                Restore(state); Plain(state);
                Console.Error.WriteLine("[Jobs] Terminal style unavailable: " + error.Message);
            }
        }
        public static void Restore(State state) {
            if (state == null) { return; }
            try {
                if (state.Active) {
                    Dictionary<string,string> current = Query(state);
                    bool complete = current != null;
                    if (current != null) {
                        bool restoreForeground = Console.ForegroundColor == ConsoleColor.White && Normal(current["10"]) == Normal(state.Applied["10"]) && Normal(current["4;15"]) == Normal(state.Applied["4;15"]);
                        bool restoreBackground = Console.BackgroundColor == ConsoleColor.Black && Normal(current["11"]) == Normal(state.Applied["11"]) && Normal(current["4;0"]) == Normal(state.Applied["4;0"]);
                        foreach (string key in Keys) {
                            if (Normal(current[key]) == Normal(state.Applied[key])) { Console.Write(Escape(key,state.Original[key])); }
                            else if (Normal(current[key]) != Normal(state.Original[key])) {
                                complete = false; Console.Error.WriteLine("[Jobs] Kept a concurrent color change: " + key);
                            }
                        }
                        if (restoreForeground) { Console.ForegroundColor = state.Foreground; Console.Write("\x1b[39m"); }
                        if (restoreBackground) { Console.BackgroundColor = state.Background; Console.Write("\x1b[49m"); }
                    }
                    if (complete) {
                        Dictionary<string,string> check = Query(state);
                        foreach (string key in Keys) { if (check == null || Normal(check[key]) != Normal(state.Original[key])) { complete = false; } }
                    }
                    if (complete) { File.Delete(state.Recovery); }
                    else { Console.Error.WriteLine("[Jobs] Color restore needs review. Manual recovery: powershell -NoProfile -File \""+state.Recovery+"\""); }
                }
            } catch (Exception error) {
                Console.Error.WriteLine("[Jobs] Color restore failed: "+error.Message+"; recovery: "+state.Recovery);
            } finally {
                if (state.Owner != null && Environment.GetEnvironmentVariable(OwnerName) == state.Owner) { Environment.SetEnvironmentVariable(OwnerName,state.PreviousOwner); }
                state.Active = false;
                uint currentMode;
                if (state.ModeChanged && GetConsoleMode(state.Output,out currentMode) && currentMode == (state.OutputMode | 4)) { SetConsoleMode(state.Output,state.OutputMode); }
                state.ModeChanged = false;
                if (state.Fallback) {
                    foreach (KeyValuePair<string,string> pair in state.EnvironmentBefore) {
                        string applied = pair.Key == "FORCE_COLOR" || pair.Key == "CLICOLOR" ? "0" : "1";
                        if (Environment.GetEnvironmentVariable(pair.Key) == applied) { Environment.SetEnvironmentVariable(pair.Key,pair.Value); }
                    }
                    state.Fallback = false;
                }
            }
        }
    }
}
'@
        } catch {
            [Console]::Error.WriteLine('[Jobs] Terminal style setup failed; using plain output: ' + $_.Exception.Message)
            return @{ JobsTerminalPlainFallback = $true; Before = @{} }
        }
    }
    return New-Object Jobs.TerminalStyleV1.Native+State
}
# Guard setup is optional; failure keeps business behavior and the user's original terminal settings.
function Start-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in @('NO_COLOR', 'PLAIN_OUTPUT', 'FORCE_COLOR', 'CLICOLOR', 'ANSI_COLORS_DISABLED')) {
            $State.Before[$key] = [Environment]::GetEnvironmentVariable($key)
            [Environment]::SetEnvironmentVariable($key, $(if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }))
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Enter($State) }
}
# A finally block also runs for script exit and Ctrl+C; direct .NET calls avoid stopped pipelines.
function Stop-JobsTerminalStyle {
    param($State)
    if ($State -is [Collections.IDictionary] -and $State.Contains('JobsTerminalPlainFallback')) {
        foreach ($key in $State.Before.Keys) {
            $applied = if (@('FORCE_COLOR', 'CLICOLOR') -contains $key) { '0' } else { '1' }
            if ([Environment]::GetEnvironmentVariable($key) -ceq $applied) { [Environment]::SetEnvironmentVariable($key, $State.Before[$key]) }
        }
        return
    }
    if ($null -ne $State) { [Jobs.TerminalStyleV1.Native]::Restore($State) }
}
# END JOBS_TERMINAL_STYLE_V1
# 将与 Mac 入口共用的两个插件写入 yt-dlp 本轮专用目录。
function New-JobsPluginDirectory {
    param([string]$Work)
    $plugins = Join-Path $Work 'plugins'
    $package = Join-Path (Join-Path $plugins 'jobs-download') 'yt_dlp_plugins'
    $staging = Join-Path $package 'postprocessor'
    $extractor = Join-Path $package 'extractor'
    [void][IO.Directory]::CreateDirectory($staging)
    [void][IO.Directory]::CreateDirectory($extractor)
    $utf8 = [Text.UTF8Encoding]::new($false)
    $stagingCode = @'
import atexit
import hashlib
import os
import re
import shutil
import signal
import tempfile
from pathlib import Path

from yt_dlp.postprocessor.common import PostProcessor
from yt_dlp.postprocessor.ffmpeg import FFmpegPostProcessor
from yt_dlp.utils import DEFAULT_OUTTMPL, ExtractorError, sanitize_filename


class JobsDownloadStagingPP(PostProcessor):
    def __init__(self, downloader):
        super().__init__(downloader)
        self.output_path = downloader.get_output_path
        self.stages = {}
        self.work = Path(os.environ['JOBS_DOWNLOAD_WORK'])
        self.filename = downloader._prepare_filename
        downloader._prepare_filename = self.group_filename
        self.groups = {}
        for method in ('to_screen', 'to_stderr'):
            setattr(downloader, method, self.redacted(getattr(downloader, method)))
        self.registry = self.work / 'stages'
        downloader.get_output_path = self.staged_output_path
        signal.signal(signal.SIGINT, self.interrupt)

    @staticmethod
    def redacted(write):
        def display(message, *args, **kwargs):
            message = re.sub(r'(https?://)[^/\s]+@', r'\1', message)
            return write(re.sub(r'(https?://[^\s?#]+)[?#]\S+', r'\1', message), *args, **kwargs)
        return display

    def group_filename(self, info, *, outtmpl=None, tmpl_type=None):
        name = self.filename(info, outtmpl=outtmpl, tmpl_type=tmpl_type)
        if not name or name == '-' or outtmpl is not None or not info.get('playlist_index'):
            return name
        count = info.get('n_entries') or info.get('playlist_count')
        if count == 1:
            return name
        if not self.groups:
            (self.work / 'grouped').touch()
        # Custom templates (including absolute paths) own their complete location.
        default = DEFAULT_OUTTMPL['default']
        if self.get_param('outtmpl')['default'] not in (default, default.replace(' ', '-')):
            return name
        if tmpl_type and self.get_param('outtmpl').get(tmpl_type):
            return name
        title = info.get('playlist_title') or info.get('playlist') or 'Videos'
        source = info.get('playlist_webpage_url') or info.get('playlist_id') or title
        if source not in self.groups:
            label = sanitize_filename(str(title), restricted=self.get_param('restrictfilenames')).strip(' .') or 'Videos'
            key = hashlib.sha256(str(source).encode()).hexdigest()[:8]
            folder = f'{label[:48]} [{key}]'
            target = self.output_path(filename=folder)
            if os.path.islink(target) or (os.path.lexists(target) and not os.path.isdir(target)):
                raise OSError('媒体目录已被文件或符号链接占用')
            self.groups[source] = folder
            self.to_screen(f'同页多项保存到 {target}')
        return os.path.join(self.groups[source], f"{info['playlist_index']:03d} - {name}")

    @staticmethod
    def remove_stage(stage, identity):
        try:
            if not os.path.islink(stage) and os.path.samestat(os.stat(stage), identity):
                shutil.rmtree(stage)
        except FileNotFoundError:
            pass

    @staticmethod
    def interrupt(signum, _frame):
        # yt-dlp catches KeyboardInterrupt during live streams and saves the clip.
        raise SystemExit(128 + signum)

    def staged_output_path(self, dir_type='', filename=None):
        if dir_type != 'temp' or not filename or self.get_param('simulate'):
            return self.output_path(dir_type, filename)

        # yt-dlp normally ignores its temp path for absolute output templates.
        destination = os.path.abspath(self.output_path(filename=filename))
        directory, name = os.path.split(destination)
        if directory not in self.stages:
            os.makedirs(directory, exist_ok=True)
            temp_dir = os.path.dirname(os.path.abspath(self.output_path('temp', filename)))
            if temp_dir != directory:
                os.makedirs(temp_dir, exist_ok=True)
                if os.stat(temp_dir).st_dev != os.stat(directory).st_dev:
                    temp_dir = directory
            stage = tempfile.mkdtemp(prefix='.jobs-download.', dir=temp_dir)
            try:
                identity = os.stat(stage)
                atexit.register(self.remove_stage, stage, identity)
                record = os.fsencode(stage) + f'\0{identity.st_dev}:{identity.st_ino}\0'.encode()
                with open(self.registry, 'ab', buffering=0) as registry:
                    registry.write(record)
            except BaseException:
                os.rmdir(stage)
                raise
            self.stages[directory] = stage
        return os.path.join(self.stages[directory], name)

    def run(self, info):
        # 自定义参数可以指定另一套工具。缺少转封装能力时，在下载前停止。
        if ((info.get('protocol') or '').startswith('m3u8') and info.get('ext') in ('mp4', 'm4a')
                and not any(self.get_param(key) for key in ('simulate', 'skip_download', 'hls_use_mpegts'))
                and self.get_param('fixup') not in ('never', 'ignore', 'warn')):
            tools = FFmpegPostProcessor(self._downloader)
            if not tools.available or not tools.probe_available:
                raise ExtractorError('HLS 转封装需要 FFmpeg 和 ffprobe，请检查 --ffmpeg-location。', expected=True)
        return [], info
'@
    $extractorCode = @'
"""Extend only yt-dlp's generic HTML extractor. Site extractors and direct media stay native."""
import contextlib
import hashlib
import html
import inspect
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse as urlparse
from html.parser import HTMLParser
from pathlib import Path

from yt_dlp.extractor.generic import GenericIE
from yt_dlp.networking import Request
from yt_dlp.networking.exceptions import RequestError
from yt_dlp.postprocessor.ffmpeg import FFmpegPostProcessor
from yt_dlp.utils import ExtractorError, determine_ext, mimetype2ext, unsmuggle_url

VIDEO = {'mp4', 'm4v', 'webm', 'mov', 'mkv', 'flv', 'avi', 'ogv', '3gp'}
STREAM = {'m3u8', 'mpd'}
MIME = {'application/vnd.apple.mpegurl': 'm3u8', 'application/x-mpegurl': 'm3u8',
        'application/dash+xml': 'mpd', 'audio/mpegurl': 'm3u8'}
SIGNATURE = re.compile(r'(?i)^(?:token|signature|sig|expires?|e|x-amz-.+|x-goog-.+|policy|key-pair-id)=')


def media_key(url):
    # Keep content selectors (e.g. ?id=2) intact. Only compare without expiring credentials.
    url, _ = unsmuggle_url(url, {})
    parts = urlparse.urlsplit(url)
    query = '&'.join(item for item in parts.query.split('&') if not SIGNATURE.match(item))
    return parts._replace(fragment='', query=query).geturl()


class PageMedia(HTMLParser):
    def __init__(self, url):
        super().__init__()
        self.url = self.base = url
        self.items = {}
        self.declared = set()
        self.video = None
        self.script = False
        self.dynamic = False
        self.login = False

    def add(self, value, referer=None, mime='', *, player=False, declared=False, group=None):
        if not isinstance(value, str) or not value.strip() or len(value) > 32768:
            return
        try:
            url = urlparse.urljoin(self.base, value.strip()).split('#', 1)[0]
            parts = urlparse.urlsplit(url)
            if parts.scheme not in ('http', 'https') or not parts.hostname or parts.username:
                return
            if url == self.url or re.search(r'[\x00-\x1f<>\\{}]', url):
                return
            ext = determine_ext(url, None)
            mime = mime.partition(';')[0].lower()
            if ext in ('ts', 'm4s', 'cmfv', 'cmfa', 'm4a', 'vtt') or re.search(
                    r'(?i)/(?:seg(?:ment)?|chunk|frag(?:ment)?|init)[-_\d.][^/]*\.mp4$', parts.path):
                return
            if ext not in VIDEO | STREAM:
                ext = MIME.get(mime) or (mimetype2ext(mime) if mime.startswith('video/') else None)
                if not ext and player and '.' not in parts.path.split('/')[-1]:
                    ext = 'mp4'
            if ext not in VIDEO | STREAM:
                return
            key = media_key(url)
        except ValueError:
            return
        if player or declared:
            self.declared.add(key)
        target = group if group is not None else self.items.setdefault(key, {})
        target[key] = (url, referer or self.url, ext)

    def handle_starttag(self, tag, attrs):
        data = {k: v for k, v in attrs if v}
        if tag == 'base' and 'href' in data:
            with contextlib.suppress(ValueError):
                self.base = urlparse.urljoin(self.url, data['href'])
        if tag in ('script', 'iframe') or any(attr.startswith('on') for attr in data):
            self.dynamic = True
        if tag == 'script':
            self.script = True
        if tag == 'video':
            self.video = {}
        if tag == 'video' or (tag == 'source' and self.video is not None):
            self.add(data.get('src'), mime=data.get('type', ''), player=True, group=self.video)
        elif tag == 'meta' and data.get('property', data.get('name', '')).lower() in (
                'og:video', 'og:video:url', 'og:video:secure_url', 'twitter:player:stream'):
            self.add(data.get('content'), declared=True)
        elif tag in ('a', 'embed', 'object', 'iframe', 'link'):
            self.add(data.get({'a': 'href', 'link': 'href', 'object': 'data'}.get(tag, 'src')), declared=True)
        for attr, value in data.items():
            if attr.startswith('data-'):
                if value.startswith(('{', '[')):
                    self.script_urls(value)
                else:
                    self.add(value, declared=tag in ('video', 'source'),
                             group=self.video if tag in ('video', 'source') else None)

    def handle_endtag(self, tag):
        if tag == 'video':
            if self.video:
                self.items[next(iter(self.video))] = self.video
            self.video = None
        if tag == 'script':
            self.script = False

    def handle_data(self, text):
        if self.script:
            self.script_urls(text)

    def script_urls(self, text):
        # Read quoted player configuration, including escaped JSON. Never execute it here.
        text = re.sub(r'\\(?:u00|x)(2f|3a|3f|3d|26)', lambda m: chr(int(m[1], 16)),
                      text.replace(r'\/', '/'), flags=re.I)
        for match in re.finditer(r"""["'`]([^"'`<>\s\\]{1,32768})["'`]""", text):
            value = match[1]
            if '.' in value and not re.match(r'^(?:[?#]|\.[a-z0-9]+$)', value, re.I):
                self.add(html.unescape(value))


def browser_path():
    override = os.environ.get('JOBS_DOWNLOAD_BROWSER')
    if override:
        return override if os.path.isabs(override) and os.path.isfile(override) else None
    if os.name == 'nt':
        for location in ('PROGRAMFILES', 'PROGRAMFILES(X86)', 'LOCALAPPDATA'):
            if location not in os.environ:
                continue
            for program in ('Microsoft/Edge/Application/msedge.exe', 'Google/Chrome/Application/chrome.exe',
                            'Chromium/Application/chrome.exe'):
                path = Path(os.environ[location]) / program
                if path.is_file():
                    return str(path)
    else:
        for name in ('Google Chrome', 'Microsoft Edge', 'Chromium'):
            for root in (Path('/Applications'), Path.home() / 'Applications'):
                path = root / f'{name}.app/Contents/MacOS/{name}'
                if path.is_file():
                    return str(path)
        return shutil.which('chromium') or shutil.which('google-chrome')


# Inspect the live DOM in each frame, including open shadow roots. Do not click page controls.
SNAPSHOT = r"""(() => {
  const media = [], roots = [document];
  for (const root of roots) {
    for (const node of root.querySelectorAll('*')) {
      if (node.shadowRoot) roots.push(node.shadowRoot);
      if (node.tagName === 'IFRAME') node.loading = 'eager';
      if (node.tagName !== 'VIDEO') continue;
      if (node.loading === 'lazy') node.loading = 'eager';
      media.push([node.currentSrc, node.src, ...Array.from(node.querySelectorAll('source'), s => s.src)]);
      if (node.paused && !node.ended) {
        node.muted = true;
        node.play().catch(() => {});
      }
    }
  }
  return {url: location.href, media,
    login: /登录后开始学习|学习页需要登录|sign in to (watch|continue)/i.test(document.body?.innerText || '')};
})()"""


def observe(ws, page, login):
    """Watch only this new browser's page and its frame targets, never an existing profile."""
    serial = 0
    contexts, pending, responses = set(), set(), {}
    targets, referrers = {}, {}
    started = last_match = next_poll = time.monotonic()
    deadline = started + (180 if login else 16)
    root = None
    ready = False
    scroll_step = 0

    def send(method, session=None, **params):
        nonlocal serial
        serial += 1
        msg = {'id': serial, 'method': method, 'params': params}
        if session:
            msg['sessionId'] = session
        ws.send(json.dumps(msg))
        return serial

    def watch(session):
        send('Network.enable', session)
        send('Runtime.enable', session)
        send('Target.setAutoAttach', session, autoAttach=True, waitForDebuggerOnStart=False, flatten=True)

    send('Browser.setDownloadBehavior', behavior='deny')
    listing = send('Target.getTargets')
    attach = None
    while time.monotonic() < deadline:
        now = time.monotonic()
        if now >= next_poll:
            next_poll = now + 0.6
            # Traverse one page height in auto mode for IntersectionObserver-based players.
            if root and ready and not login and scroll_step < 5:
                scroll_step += 1
                send('Runtime.evaluate', root, expression=(
                    f'window.scrollTo(0, (document.documentElement.scrollHeight - innerHeight) * {scroll_step}/5)'))
            for session, context in list(contexts):
                pending.add(send('Runtime.evaluate', session, contextId=context, expression=SNAPSHOT,
                                 returnByValue=True, timeout=1500))
            if (ready and not page.login and (responses or targets) and (login or scroll_step == 5)
                    and now - last_match > 3 and now - started > 5):
                break
            if page.login and not login and now - started > 5:
                break
        try:
            msg = json.loads(ws.recv(timeout=0.4))
        except TimeoutError:
            continue
        event, params = msg.get('method'), msg.get('params', {})
        session, mid, result = msg.get('sessionId'), msg.get('id'), msg.get('result', {})
        if mid == listing:
            target = next((t for t in result['targetInfos'] if t['type'] == 'page'), None)
            if not target:
                time.sleep(0.1)
                listing = send('Target.getTargets')
                continue
            attach = send('Target.attachToTarget', targetId=target['targetId'], flatten=True)
        elif mid is not None and mid == attach:
            root = result['sessionId']
            watch(root)
            send('Page.enable', root)
            send('Page.navigate', root, url=page.url)
        elif event == 'Target.attachedToTarget' and params['targetInfo']['type'] == 'iframe':
            watch(params['sessionId'])
        elif event == 'Page.loadEventFired' and session == root:
            ready = True
        elif event == 'Runtime.executionContextCreated':
            ctx = params['context']
            if ctx.get('auxData', {}).get('isDefault'):
                contexts.add((session, ctx['id']))
        elif event == 'Runtime.executionContextsCleared' or event == 'Target.detachedFromTarget':
            closed = params.get('sessionId', session)
            contexts = {pair for pair in contexts if pair[0] != closed}
            if event == 'Target.detachedFromTarget' and closed == root and login:
                raise SystemExit(130)
        elif event == 'Runtime.executionContextDestroyed':
            contexts.discard((session, params['executionContextId']))
        elif event == 'Network.requestWillBeSent':
            req = params['request']
            if req.get('method') == 'GET':
                referrers[session, params['requestId']] = (
                    req.get('headers', {}).get('Referer') or params.get('documentURL'))
        elif event == 'Network.responseReceived':
            response = params['response']
            ref = referrers.pop((session, params['requestId']), None)
            if not ref or not 200 <= response['status'] < 300:
                continue
            mime = response['mimeType'].lower()
            if mime.startswith(('text/html', 'application/json', 'image/')):
                continue
            if mime in MIME or (params['type'] in ('Media', 'Fetch', 'XHR', 'Other')
                                and (mime.startswith('video/') or determine_ext(response['url']) in VIDEO | STREAM)):
                before = len(responses)
                page.add(response['url'], ref, mime, group=responses)
                if len(responses) > before:
                    last_match = now
        elif mid in pending:
            pending.discard(mid)
            snap = result.get('result', {}).get('value')
            if not snap or not snap['url'].startswith(('http://', 'https://')):
                continue
            if session == root:
                page.login = snap['login']
            for values in snap['media']:
                group = {}
                for value in values:
                    page.add(value, snap['url'], player=True, group=group)
                if group:
                    key = next(iter(group))
                    if key not in targets:
                        last_match = now
                    targets[key] = group
    if login and page.login:
        raise ExtractorError('登录或播放等待超时，请重新运行。', expected=True)
    for key, group in targets.items():
        for item in group:
            if item in responses:
                group[item] = responses[item]
        page.items[key] = group
    for key, value in responses.items():
        page.items.setdefault(key, {key: value})


def render(ie, page, login):
    program = browser_path()
    if not program:
        if login:
            raise ExtractorError('请先安装 Chrome、Edge 或 Chromium，或设置 JOBS_DOWNLOAD_BROWSER。', expected=True)
        ie.report_warning('找不到 Chrome、Edge 或 Chromium，已跳过动态扫描。可设置 JOBS_DOWNLOAD_BROWSER 指向浏览器可执行文件。')
        return
    try:
        from websockets.sync.client import connect
        from websockets.exceptions import ConnectionClosed
    except ImportError:
        if login:
            raise ExtractorError('登录窗口需要包含 websockets.sync 的完整版 yt-dlp。', expected=True)
        ie.report_warning('当前 yt-dlp 缺少 websockets.sync，动态扫描需要完整版 yt-dlp。')
        return
    profile = Path(tempfile.mkdtemp(prefix='browser-', dir=os.environ['JOBS_DOWNLOAD_WORK']))
    args = [program, f'--user-data-dir={profile}', '--remote-debugging-port=0', '--no-first-run',
            '--no-default-browser-check', '--disable-background-networking', '--mute-audio', 'about:blank']
    if login:
        ie.to_screen('请在临时浏览器窗口登录并播放目标视频，最多等待 180 秒。关闭窗口或 Ctrl+C 取消。')
    else:
        args.insert(1, '--headless=new')
        if sys.platform == 'darwin':
            # The disposable public-page scanner has no need for the user's keychain.
            args.insert(1, '--use-mock-keychain')
        ie.to_screen('正在用临时浏览器检查播放器、内嵌页面和媒体请求…')
    proc = subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        port_file = profile / 'DevToolsActivePort'
        for _ in range(100):
            if port_file.is_file() or proc.poll() is not None:
                break
            time.sleep(0.1)
        port, path = port_file.read_text().splitlines()[:2]
        opts = {'proxy': None} if 'proxy' in inspect.signature(connect).parameters else {}
        with connect(f'ws://127.0.0.1:{int(port)}{path}', open_timeout=4, close_timeout=1, **opts) as ws:
            try:
                observe(ws, page, login)
            except ConnectionClosed:
                if login:
                    raise SystemExit(130)
                raise
            finally:
                with contextlib.suppress(Exception):
                    ws.send(json.dumps({'id': 0, 'method': 'Browser.close'}))
    finally:
        try:
            proc.wait(timeout=2)
        except subprocess.TimeoutExpired:
            proc.terminate()
            try:
                proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()


# The user's tab is read-only. Never run the temporary browser's playback or navigation code here.
TAB_MEDIA = r"""(() => {
  const media = [], roots = [document];
  for (const root of roots) {
    for (const node of root.querySelectorAll('*')) {
      if (node.shadowRoot) roots.push(node.shadowRoot);
      if (node.tagName === 'VIDEO') {
        media.push([node.currentSrc, node.src, ...Array.from(node.querySelectorAll('source'), s => s.src)]);
      }
    }
  }
  const resources = performance.getEntriesByType('resource')
    .filter(r => /^(video|fetch|xmlhttprequest|other)$/.test(r.initiatorType)
      && (/^video\//.test(r.contentType || '') || /mpegurl|dash\+xml/i.test(r.contentType || '')
          || /\.(?:mp4|m4v|mov|webm|mpd|m3u8)(?:[?#]|$)/i.test(r.name)))
    .map(r => [r.name, r.contentType || '']);
  return {url: location.href, title: document.title, media, resources};
})()"""


def active_browsers():
    if os.name == 'nt':
        if not os.environ.get('LOCALAPPDATA'):
            return
        base = Path(os.environ['LOCALAPPDATA'])
        folders = ('Google/Chrome/User Data', 'Microsoft/Edge/User Data', 'Chromium/User Data')
    else:
        base = Path.home() / 'Library/Application Support'
        folders = ('Google/Chrome', 'Microsoft Edge', 'Chromium')
    for name, folder in zip(('Chrome', 'Edge', 'Chromium'), folders):
        metadata = base / folder / 'DevToolsActivePort'
        try:
            if metadata.is_symlink() or not metadata.is_file():
                continue
            with metadata.open(encoding='ascii') as file:
                port, _, path = file.read(256).partition('\n')
                path = path.strip() or '/devtools/browser'
            if 0 < int(port) < 65536 and re.fullmatch(r'/devtools/browser(?:/[a-zA-Z0-9-]+)?', path):
                yield name, f'ws://127.0.0.1:{int(port)}{path}'
        except (ValueError, OSError):
            continue


def read_tab(ie, ws, page):
    serial = 0

    def call(method, session=None, **params):
        nonlocal serial
        serial += 1
        message = {'id': serial, 'method': method, 'params': params}
        if session:
            message['sessionId'] = session
        ws.send(json.dumps(message))
        deadline = time.monotonic() + 4
        while True:
            reply = json.loads(ws.recv(timeout=max(0, deadline - time.monotonic())))
            if reply.get('id') == serial:
                if 'error' in reply:
                    raise RuntimeError(method)
                return reply['result']

    matches = [t for t in call('Target.getTargets')['targetInfos']
               if t['type'] == 'page' and t['url'] == page.url]
    if not matches:
        return False
    (Path(os.environ['JOBS_DOWNLOAD_WORK']) / 'current-tab').touch()
    if len(matches) != 1:
        raise ExtractorError('发现多个同网址标签页，请只保留要下载的那一个后重试。', expected=True)
    target = matches[0]['targetId']
    session = call('Target.attachToTarget', targetId=target, flatten=True)['sessionId']
    ie.to_screen('已连接同网址标签页。若视频尚未加载，请在原页面播放。')
    deadline = time.monotonic() + (45 if sys.stdin and sys.stdin.isatty() else 10)
    settled = None
    while time.monotonic() < deadline:
        tree = call('Page.getFrameTree', session)['frameTree']
        frames = [tree]
        before = len(page.items)
        for frame in frames:
            frames.extend(frame.get('childFrames', []))
            try:
                world = call('Page.createIsolatedWorld', session, frameId=frame['frame']['id'],
                             worldName='JobsDownloadMedia')
                reply = call('Runtime.evaluate', session, contextId=world['executionContextId'],
                             expression=TAB_MEDIA, returnByValue=True, timeout=1500)
                snap = reply['result']['value']
            except (KeyError, RuntimeError):
                if frame is tree:
                    raise
                continue
            if frame is tree:
                if snap['url'] != page.url:
                    raise ExtractorError('原标签页已跳转，请复制当前完整网址后再试。', expected=True)
                page.title = snap['title']
            if not snap['url'].startswith(('http://', 'https://')):
                continue
            for values in snap['media']:
                group = {}
                for value in values:
                    page.add(value, snap['url'], player=True, group=group)
                if group:
                    page.items[next(iter(group))] = group
            for value, mime in snap['resources']:
                page.add(value, snap['url'], mime)
        if len(page.items) > before:
            settled = time.monotonic() + 2
        if settled and time.monotonic() >= settled:
            break
        time.sleep(0.5)
    if call('Target.getTargetInfo', targetId=target)['targetInfo']['url'] != page.url:
        raise ExtractorError('原标签页已跳转，请核对网址后重试。', expected=True)
    if not page.items:
        raise ExtractorError('当前标签页尚未发现可下载的媒体，请在原页面播放后重试。', expected=True)
    return True


TAB_HELP = ('请保留已登录的标签页，复制地址栏完整网址。在 Chrome 的 chrome://inspect/#remote-debugging '
            '启用远程调试，允许本次连接，再用 download --current-tab "网页地址"。')


def current_page(ie, url, required):
    # The browser owns the permission dialog and settings. Never launch or restart it here.
    browsers = list(active_browsers())
    if (required and not browsers and sys.stdin and sys.stdin.isatty()
            and sys.stderr and sys.stderr.isatty() and not ie.get_param('simulate')):
        ie.to_screen('请保留课程标签页，在 Chrome 的 chrome://inspect/#remote-debugging 启用远程调试。')
        prompt = '启用后按回车重新连接，Ctrl+C 取消：'
        if 'NO_COLOR' not in os.environ and os.environ.get('TERM') not in (None, '', 'dumb'):
            prompt = f'\033[1;31m{prompt}\033[0m'
        print(prompt, end='', file=sys.stderr, flush=True)
        if not sys.stdin.readline():
            raise SystemExit(130)
        browsers = list(active_browsers())
    for name, endpoint in browsers:
        try:
            from websockets.sync.client import connect
        except ImportError:
            if not required:
                ie.report_warning('缺少 websockets.sync，无法复用原标签页。')
                return None
            raise ExtractorError('复用标签页需要包含 websockets.sync 的完整版 yt-dlp。', expected=True)
        ie.to_screen(f'正在检查 {name} 中的同网址标签页，请在浏览器中允许本次连接。')
        page = PageMedia(url)
        try:
            options = {'proxy': None} if 'proxy' in inspect.signature(connect).parameters else {}
            with connect(endpoint, open_timeout=25, close_timeout=1, **options) as ws:
                if read_tab(ie, ws, page):
                    return page
        except ExtractorError:
            raise
        except Exception as exc:
            if (Path(os.environ['JOBS_DOWNLOAD_WORK']) / 'current-tab').exists():
                raise ExtractorError('原标签页连接中断。' + TAB_HELP, expected=True) from exc
            ie.report_warning(f'{name} 当前标签页连接不可用 ({type(exc).__name__})')
    if required:
        raise ExtractorError('未连接到唯一匹配的标签页。' + TAB_HELP, expected=True)
    return None


def urls_in(entry):
    for item in [entry, *(entry.get('formats') or [])]:
        for key in ('url', 'manifest_url'):
            if item.get(key):
                yield item[key]
        # A DASH initialization file or segment is not an extra video.
        if item.get('manifest_url') and isinstance(item.get('fragments'), list):
            for fragment in item['fragments']:
                if fragment.get('url'):
                    yield fragment['url']


class JobsWebIE(GenericIE, plugin_name='JobsWeb'):
    @staticmethod
    def _generic_id(url):
        # On extensionless pages yt-dlp may include the decoded query in logs and filenames.
        original = GenericIE._generic_id(url)
        path = re.split(r'[?#]', url, maxsplit=1)[0]
        if path != url and original != GenericIE._generic_id(path):
            return hashlib.sha256(media_key(url).encode()).hexdigest()[:12]
        return original

    def _real_extract(self, url):
        mode = os.environ.get('JOBS_DOWNLOAD_SCAN', 'auto')
        required = mode in ('tab', 'login')
        # Only a URL supplied by the caller can select an open tab, never a site's redirect.
        if required and not url.startswith(('https://', 'http://')):
            raise ExtractorError('标签页模式只接受完整 HTTP(S) 网页地址。', expected=True)
        if required or (mode == 'auto' and url in sys.argv and url.startswith(('https://', 'http://'))
                        and determine_ext(url) not in VIDEO | STREAM):
            page = current_page(self, url, required)
            if page:
                title = page.title or self._generic_title(url)
                entries = self.media_entries(page, [], title)
                if not entries:
                    raise ExtractorError('当前标签页没有可用的视频格式。', expected=True)
                if len(entries) == 1:
                    return entries[0]
                return self.playlist_result(entries, self._generic_id(url), title)
        return super()._real_extract(url)

    def _extract_embeds(self, url, webpage, *, urlh=None, info_dict=None):
        # Only extend a real HTML response; some site extractors delegate fragments to Generic.
        if not urlh or not urlh.url.startswith(('https://', 'http://')):
            return super()._extract_embeds(url, webpage, urlh=urlh, info_dict=info_dict or {})
        page = PageMedia(urlh.url)
        with contextlib.suppress(ValueError, AssertionError):
            page.feed(webpage)
            page.close()
        try:
            native = list(super()._extract_embeds(url, webpage, urlh=urlh, info_dict=info_dict or {}))
        except ExtractorError as exc:
            self.report_warning(f'内置网页解析未完成，继续检查播放器 ({type(exc).__name__})')
            native = []

        mode = os.environ.get('JOBS_DOWNLOAD_SCAN', 'auto')
        if mode == 'fresh' or (mode == 'auto' and page.dynamic):
            login = mode == 'fresh'
            try:
                render(self, page, login)
            except ExtractorError:
                raise
            except Exception as exc:
                if login:
                    raise ExtractorError('临时浏览器已关闭或无法连接，请重新运行。', expected=True) from exc
                self.report_warning(f'动态扫描未完成 ({type(exc).__name__})，继续使用已解析的地址。')

        title = (info_dict or {}).get('title') or self._generic_title(url)
        return self.media_entries(page, native, title)

    def is_test_clip(self, source, referer):
        """只探测附带的微型 MP4。读取不全或无法判断时保留该项。"""
        limit = 8192
        probe = FFmpegPostProcessor(self._downloader).probe_executable
        if not probe:
            return False
        try:
            request = Request(source, headers={'Referer': referer, 'Range': f'bytes=0-{limit}'},
                              extensions={'timeout': 4})
            with self._downloader.urlopen(request) as response:
                if response.status == 206:
                    size = int(response.headers.get('Content-Range', '').split('/')[-1])
                else:
                    size = int(response.headers.get('Content-Length', '0'))
                if not 0 < size <= limit:
                    return False
                data = response.read(size + 1)
            if len(data) != size or data[4:8] != b'ftyp':
                return False
            # ffprobe 只解析管道里的 MP4，不能跟随外部地址。
            result = subprocess.run([
                probe, '-v', 'error', '-protocol_whitelist', 'pipe', '-f', 'mov',
                '-show_entries', 'stream=codec_type,width,height:format=duration', '-of', 'json', 'pipe:0',
            ], input=data, capture_output=True, timeout=4, check=True)
            info = json.loads(result.stdout)
            video, = info['streams']
            return (video['codec_type'] == 'video' and 0 < video['width'] <= 320
                    and 0 < video['height'] <= 240 and 0 < float(info['format']['duration']) <= 2)
        except (RequestError, OSError, subprocess.SubprocessError, ValueError, TypeError, KeyError):
            return False

    def media_entries(self, page, native, title):
        entries, seen, candidates = [], set(), {}
        for entry in native:
            urls = list(urls_in(entry))
            if urls and all(u.startswith(('blob:', 'data:')) for u in urls):
                continue
            keys = {media_key(u) for u in urls}
            if keys and keys <= seen:
                continue
            # Separate HTML5 extractors also derive their own IDs from the full page URL.
            if re.search(r'[?#]', str(entry.get('id', ''))):
                entry['id'] = f'{self._generic_id(page.url)}-{len(entries) + 1}'
            entries.append(entry)
            seen.update(keys)
        for group in page.items.values():
            if seen.intersection(group):
                seen.update(group)
                continue
            key = next(iter(group))
            vid = hashlib.sha256(key.encode()).hexdigest()[:12]
            formats, subtitles = [], {}
            for source, referer, ext in group.values():
                headers = {'Referer': referer}
                if ext not in STREAM:
                    formats.append({'url': source, 'ext': ext, 'http_headers': headers})
                    continue
                if ext == 'm3u8':
                    fmts, subs = self._extract_m3u8_formats_and_subtitles(source, vid, headers=headers, fatal=False)
                    # 媒体清单可能没有 ext。yt-dlp 依赖成品扩展名触发 TS 转封装。
                    for fmt in fmts:
                        if not fmt.get('ext') or fmt['ext'] == 'm3u8':
                            fmt['ext'] = 'm4a' if fmt.get('vcodec') == 'none' else 'mp4'
                else:
                    fmts, subs = self._extract_mpd_formats_and_subtitles(source, vid, headers=headers, fatal=False)
                formats.extend(fmts)
                self._merge_subtitles(subs, target=subtitles)
            if not formats:
                self.report_warning('播放清单没有可用格式，已跳过。')
                continue
            entry = {'id': vid, 'title': title, 'formats': formats, 'subtitles': subtitles,
                     'http_headers': {'Referer': next(iter(group.values()))[1]}}
            entries.append(entry)
            # 不预读独立播放器、显式链接、多清晰度组或临时签名地址。
            if len(group) == 1 and key not in page.declared:
                source, referer, ext = group[key]
                if ext == 'mp4' and source == key:
                    candidates[vid] = (source, referer)
            seen.update(group)
            seen.update(media_key(u) for u in urls_in(entry))
        if candidates and '1' not in self._configuration_arg('keep_short', ie_key='generic') and any(
                (fmt.get('protocol') or '').startswith('m3u8')
                and fmt.get('vcodec') != 'none' and not fmt.get('has_drm')
                for entry in entries for fmt in entry.get('formats') or []):
            skipped = {vid for vid, args in candidates.items() if self.is_test_clip(*args)}
            if skipped:
                self.to_screen(f'同页有 HLS 视频，跳过 {len(skipped)} 个疑似播放器测试用的微型无声片段')
                entries = [entry for entry in entries if entry.get('id') not in skipped]
        if not entries and page.login:
            # Leave a non-sensitive marker so auto mode won't submit this URL to another service.
            (Path(os.environ['JOBS_DOWNLOAD_WORK']) / 'login-required').touch()
            raise ExtractorError('页面提示登录后才能播放。' + TAB_HELP, expected=True)
        if not entries:
            self.report_warning('未发现可下载的视频。请在原标签页点击播放，再用 --current-tab 重试。')
        else:
            self.to_screen(f'识别到 {len(entries)} 个媒体项目')
        return entries
'@
    [IO.File]::WriteAllText((Join-Path $staging 'jobs_download_staging.py'), $stagingCode, $utf8)
    [IO.File]::WriteAllText((Join-Path $extractor 'jobs_web.py'), $extractorCode, $utf8)
    return $plugins
}
# 显示常用调用与控制项，帮助页不要求确认或安装工具。
function Show-JobsUsage {
    Write-Host @'
download.cmd [--backend auto|yt-dlp|cobalt] [--current-tab|--new-browser-login|--no-browser-scan] URL [yt-dlp 选项]
download.cmd --current-tab "https://ducafecat.com/course/flutter-getx-starter-kit/0-introduction"
download.cmd --yt-dlp -P "D:\Videos" URL
download.cmd --cobalt [--cobalt-api 地址] [--audio|--mute] URL

无参数时提示粘贴网页或媒体地址。单条直接保存，多条默认放进同一个目录。
交互下载每轮结束后可直接粘贴下一个网址，沿用首次选项。网址为空或无效会重复询问，按 Ctrl+C 退出。
--current-tab 或 --browser-login 只读复用已授权且完整网址唯一匹配的标签页，未命中即停止。
在 Chrome 打开 chrome://inspect/#remote-debugging 启用调试并允许本次连接。
--new-browser-login 显式打开独立临时窗口，登录并播放后自动探测，最多等待 180 秒。
--no-browser-scan 关闭动态浏览器探测。--no-cookies-from-browser 禁用浏览器 Cookie。
-P 选择保存位置，-o 指定完整输出模板。Ctrl+C 取消并保留已完成项目。
默认先运行 yt-dlp。仅单一网址且未分组、未登录的普通失败才尝试配置的 cobalt。
'@
}
# 将前端专用参数与原样转交 yt-dlp 的参数分开，保留未知参数的顺序。
function Get-JobsOptions {
    param([string[]]$Arguments)
    $options = @{
        Backend = $env:JOBS_DOWNLOAD_BACKEND
        Api = $env:JOBS_DOWNLOAD_COBALT_API
        Key = $env:JOBS_DOWNLOAD_COBALT_KEY
        Mode = $env:JOBS_DOWNLOAD_COBALT_MODE
        Quality = $env:JOBS_DOWNLOAD_COBALT_QUALITY
        Audio = $env:JOBS_DOWNLOAD_COBALT_AUDIO_FORMAT
        Processing = $env:JOBS_DOWNLOAD_COBALT_LOCAL_PROCESSING
        Scan = $env:JOBS_DOWNLOAD_SCAN
        Forward = [Collections.Generic.List[string]]::new()
        Url = ''
    }
    foreach ($pair in @{ Backend='auto'; Mode='auto'; Quality='max'; Audio='best'; Processing='disabled'; Scan='auto' }.GetEnumerator()) {
        if (-not $options[$pair.Key]) { $options[$pair.Key] = $pair.Value }
    }
    $keys = @{
        '--backend'='Backend'; '--download-backend'='Backend'
        '--cobalt-api'='Api'; '--cobalt-key'='Key'; '--cobalt-quality'='Quality'
        '--cobalt-video-quality'='Quality'; '--cobalt-audio-format'='Audio'
        '--cobalt-local-processing'='Processing'
    }
    $literal = $false
    for ($i = 0; $i -lt $Arguments.Count; $i++) {
        $item = $Arguments[$i]
        if ($literal) { $options.Forward.Add($item); continue }
        $parts = $item -split '=', 2
        $key = $keys[$parts[0]]
        if ($key) {
            if ($parts.Count -eq 2) { $value = $parts[1] }
            else { $i++; $value = $Arguments[$i] }
            if (-not $value) { throw [ArgumentException]::new("请补充 $($parts[0]) 的值。") }
            $options[$key] = $value
            continue
        }
        switch -CaseSensitive ($item) {
            '--' { $literal = $true }
            '--yt-dlp' { $options.Backend = 'yt-dlp' }
            '--cobalt' { $options.Backend = 'cobalt' }
            '--mute' { $options.Mode = 'mute' }
            '--audio' { $options.Mode = 'audio' }
            '--no-browser-scan' { $options.Scan = 'off' }
            '--current-tab' { $options.Scan = 'tab' }
            '--browser-login' { $options.Scan = 'tab' }
            '--new-browser-login' { $options.Scan = 'fresh' }
            default { $options.Forward.Add($item) }
        }
    }
    if ($options.Backend -eq 'ytdlp') { $options.Backend = 'yt-dlp' }
    if ($options.Backend -notin 'auto','yt-dlp','cobalt') {
        throw [ArgumentException]::new('后端仅支持 auto、yt-dlp、cobalt。')
    }
    if ($options.Scan -eq 'login') { $options.Scan = 'tab' }
    if ($options.Scan -notin 'tab','fresh','off','auto') {
        throw [ArgumentException]::new('JOBS_DOWNLOAD_SCAN 支持 auto、off、tab、fresh，旧值 login 等同 tab。')
    }
    $options.Scan = $options.Scan.ToLowerInvariant()
    if ($options.Scan -in 'tab','fresh' -and $options.Backend -eq 'cobalt') {
        throw [ArgumentException]::new('当前标签和独立登录模式需要 yt-dlp，请移除 --cobalt。')
    }
    if (-not $options.Api -and $env:JOBS_DOWNLOAD_ALLOW_PUBLIC_COBALT -eq '1') {
        $options.Api = 'https://api.cobalt.tools/'
    }
    return $options
}
# 仅交互控制台着色，保留重定向、纯文本和 Sourcetree 的原始输出。
function Test-JobsDownloadColor {
    if ($Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or
        (Test-Path Env:NO_COLOR) -or $env:PLAIN_OUTPUT -eq '1' -or $env:TERM -eq 'dumb' -or
        ($env:OS -ne 'Windows_NT' -and !$env:TERM) -or $env:IS_SOURCETREE_RUNTIME -eq '1') { return $false }
    return -not ([Environment]::GetEnvironmentVariables().Keys -match '^SOURCE_?TREE')
}
# 仅渲染提示，输入仍由调用方读取；旧宿主使用原生红色。
function Write-JobsDownloadPrompt([string]$Text) {
    if (!(Test-JobsDownloadColor)) { [Console]::Write($Text); return }
    if ($Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal) {
        [Console]::Write([string][char]27 + '[1;31m' + $Text + [char]27 + '[0m')
    } else {
        Write-Host $Text -ForegroundColor Red -NoNewline
    }
}
# 错误保留标准错误通道，独立重定向时同样不写控制码。
function Write-JobsDownloadError([string]$Text) {
    if ((Test-JobsDownloadColor) -and ![Console]::IsErrorRedirected -and
        $Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal) {
        $Text = [string][char]27 + '[1;31m' + $Text + [char]27 + '[0m'
    }
    [Console]::Error.WriteLine($Text)
}
# 自述前不落盘，确认后才处理输入及依赖。
function Confirm-JobsDownload {
    $intro = @(
        'download · 下载有权保存的网页视频或媒体直链，默认保存到当前目录。'
        '可复用已授权的浏览器标签页。使用 cobalt 时会向配置的 API 提交网址。'
        '缺少 yt-dlp 或 FFmpeg 时通过 WinGet 补装。Ctrl+C 停止，保留已完成文件。'
    )
    $color = Test-JobsDownloadColor
    foreach ($line in $intro) {
        if ($color) { Write-Host $line -ForegroundColor Green } else { Write-Host $line }
    }
    if ([Console]::IsInputRedirected) { throw '请在交互终端确认后下载。' }
    do {
        $answer = Read-JobsDownloadLine '按回车继续，Ctrl+C 取消：'
        if ($null -eq $answer) { throw [OperationCanceledException]::new() }
    } while ($answer.Length -gt 0)
}
# 读取单行文本，不经命令解释器展开粘贴内容。
function Read-JobsDownloadLine {
    param([string]$Prompt)
    # Windows 原生行编辑保留控制台的粘贴、退格和输入法行为。
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        Write-JobsDownloadPrompt $Prompt
        return [Console]::ReadLine()
    }
    # 非 Windows 的 pwsh 在 ReadLine 中可能挂起 Ctrl+C，只在读入期间处理控制键。
    $before = [Console]::TreatControlCAsInput
    $line = [Text.StringBuilder]::new()
    try {
        [Console]::TreatControlCAsInput = $true
        Write-JobsDownloadPrompt $Prompt
        while ($true) {
            $key = [Console]::ReadKey($true)
            if ($key.KeyChar -eq [char]3) { throw [OperationCanceledException]::new() }
            if ($key.KeyChar -in [char]4,[char]26) { return }
            if ($key.Key -eq 'Enter') { return $line.ToString() }
            if ($key.Key -eq 'Backspace' -and $line.Length) {
                $start = [Globalization.StringInfo]::ParseCombiningCharacters($line.ToString())[-1]
                $columns = $Host.UI.RawUI.LengthInBufferCells($line.ToString($start, $line.Length - $start))
                $line.Length = $start
                [Console]::Write(("`b `b" * $columns))
            } elseif (-not [char]::IsControl($key.KeyChar) -or $key.KeyChar -eq [char]9) {
                [void]$line.Append($key.KeyChar)
                [Console]::Write($key.KeyChar)
            }
        }
    } finally {
        [Console]::TreatControlCAsInput = $before
        [Console]::WriteLine()
    }
}
# 首次与续下共用相同校验，只清理两端空白，保留签名的原始编码。
function Read-JobsHttpUrl {
    param([string]$Prompt)
    while ($true) {
        $item = Read-JobsDownloadLine $Prompt
        # 空字符串是用户按了回车，只有输入流结束才返回空值。
        if ($null -eq $item) { return }
        $item = $item.Trim()
        $parsed = $null
        if ($item -match '^https?://[^/?#\s\p{Cc}]+[^\s\p{Cc}]*$' -and
            $item -notmatch '["<>\\]' -and [Uri]::TryCreate($item, 'Absolute', [ref]$parsed) -and $parsed.Host) {
            return $item
        }
        Write-JobsDownloadError ('地址无效，请输入一个完整的 HTTP(S) 地址。')
    }
}
# 从透传参数中识别唯一来源，无参数时等待首次输入。
function Read-JobsUrl {
    param($Options)
    if (-not $Options.Forward.Count) {
        $item = Read-JobsHttpUrl '请输入 HTTP(S) 网页或媒体地址，按 Ctrl+C 退出：'
        if ($null -eq $item) { throw [OperationCanceledException]::new() }
        $Options.Forward.Add($item)
    }
    # Referer、代理或多个目标都可能是网址，无法唯一确定来源时不转交第三方。
    $urls = @($Options.Forward -match '^https?://\S+$')
    if ($urls.Count -eq 1) { $Options.Url = $urls[0] }
    elseif ($Options.Backend -eq 'cobalt') { throw [ArgumentException]::new('cobalt 只接受一个 HTTP(S) 网址。') }
}
# 探测能加载插件的 yt-dlp 或带 ffprobe 的 FFmpeg，跳过损坏的候选。
function Find-JobsDownloadTool {
    param([string]$Name)
    $program = $Name
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) { $program += '.exe' }
    $candidates = @(Get-Command $program -CommandType Application -All -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty Source)
    if ($env:LOCALAPPDATA) { $candidates += Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Links\$program" }
    if ($env:ProgramFiles) { $candidates += Join-Path $env:ProgramFiles "WinGet\Links\$program" }
    foreach ($candidate in $candidates) {
        if (-not [IO.File]::Exists($candidate)) { continue }
        try {
            if ($Name -eq 'yt-dlp') {
                $version = & $candidate --ignore-config --version 2>$null
                if ($LASTEXITCODE -ne 0 -or -not $version) { continue }
                $usage = (& $candidate --ignore-config --help 2>$null) -join ' '
                if ($LASTEXITCODE -or $usage -notmatch '--plugin-dirs' -or $usage -notmatch '--use-postprocessor') { continue }
            } else {
                $probe = Join-Path ([IO.Path]::GetDirectoryName($candidate)) ($program -replace 'ffmpeg','ffprobe')
                if (-not [IO.File]::Exists($probe)) { continue }
                & $candidate -version *> $null
                if ($LASTEXITCODE) { continue }
                & $probe -version *> $null
                if ($LASTEXITCODE) { continue }
            }
            return $candidate
        } catch { continue }
    }
}
# 仅对必需且缺失的依赖执行一次 WinGet 安装并复检，避免自动升级其它软件。
function Resolve-JobsDownloadTool {
    param([string]$Name, [string]$Package)
    $tool = Find-JobsDownloadTool $Name
    if ($tool) { return $tool }
    $manager = Get-Command 'winget.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $manager) { throw "找不到可用的 $Name。请安装 Microsoft 应用安装程序，或将 $Package 加入 PATH。" }
    & $manager.Source --version *> $null
    if ($LASTEXITCODE) { throw "无法运行 WinGet，未补装 $Package。" }
    $style = @{}
    if (Test-JobsDownloadColor) { $style.ForegroundColor = 'Yellow' }
    Write-Host @style "缺少可用的 $Name，从 WinGet 源 winget 安装 $Package。"
    & $manager.Source install --id $Package --exact --source winget | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "WinGet 安装 $Package 失败，退出码 $LASTEXITCODE。" }
    if ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) {
        $paths = @([Environment]::GetEnvironmentVariable('Path','Machine'), [Environment]::GetEnvironmentVariable('Path','User'))
        foreach ($folder in (($paths -join ';') -split ';')) {
            if ($folder -and ($env:Path -split ';') -notcontains $folder) { $env:Path += ';' + $folder }
        }
    }
    $tool = Find-JobsDownloadTool $Name
    if (-not $tool) { throw "$Package 安装后未通过复检，请检查 PATH 和该程序依赖。" }
    return $tool
}
# 防止显示参数中的签名、密码及查询串。
function Show-JobsSource {
    param([string]$Label, [string]$Source)
    $parsed = $null
    if ([Uri]::TryCreate($Source, 'Absolute', [ref]$parsed) -and $parsed.Scheme -in 'http','https') {
        $url = '{0}://{1}{2}' -f $parsed.Scheme, $parsed.Authority, $parsed.AbsolutePath
        if ((Test-JobsDownloadColor) -and $Host.UI.PSObject.Properties['SupportsVirtualTerminal'] -and $Host.UI.SupportsVirtualTerminal) {
            [Console]::WriteLine("$Label | " + [char]27 + '[32;4m' + $url + [char]27 + '[0m')
        } else {
            Write-Host "$Label | $url"
        }
    }
}
# 将网页和原媒体参数交给同一个 yt-dlp 进程，保留其标准输出与退出码。
function Invoke-JobsYtDlp {
    param($Options, [string]$Work)
    $program = Resolve-JobsDownloadTool 'yt-dlp' 'yt-dlp.yt-dlp'
    $defaults = @()
    if ($Options.Scan -eq 'tab') { $defaults += '--force-generic-extractor' }
    if ($Options.Forward.Count -eq 1 -and $Options.Url) {
        $ffmpeg = Resolve-JobsDownloadTool 'ffmpeg' 'Gyan.FFmpeg'
        $defaults += @('--ffmpeg-location', [IO.Path]::GetDirectoryName($ffmpeg))
    }
    $plugins = New-JobsPluginDirectory $Work
    $forward = $Options.Forward.ToArray()
    $env:JOBS_DOWNLOAD_WORK = $Work
    $env:JOBS_DOWNLOAD_SCAN = $Options.Scan
    & $program @defaults @forward --plugin-dirs $plugins --use-postprocessor 'JobsDownloadStaging:when=video'
    $script:DownloadCode = $LASTEXITCODE
}
# 仅接受 HTTP(S) 网络资源，禁止把远端响应作为本机路径使用。
function Assert-JobsNetworkUrl {
    param([string]$Source)
    $parsed = $null
    if (-not [Uri]::TryCreate($Source, 'Absolute', [ref]$parsed) -or
        $parsed.Scheme -notin 'http','https' -or -not $parsed.Host -or $parsed.UserInfo) {
        throw [ArgumentException]::new('cobalt 需要没有内嵌凭据的 HTTP(S) 地址。')
    }
}
# 清理远端文件名，过滤设备名和非媒体后缀。
function Get-JobsMediaFilename {
    param($Media, [int]$Index)
    $name = ([string]$Media.filename -replace '[<>:"/\\|?*\x00-\x1f]', '_').Trim(' ','.')
    if (-not $name -or $name -match '^(CON|NUL|AUX|PRN|COM\d|LPT\d)(\.|$)') {
        $ext = [IO.Path]::GetExtension(([uri]$Media.url).AbsolutePath)
        if ($ext -notmatch '^\.[a-z0-9]{1,8}$') {
            $ext = switch ($Media.type) {
                'photo' { '.jpg' }
                'gif' { '.gif' }
                'audio' { '.m4a' }
                'video' { '.mp4' }
                default { '.bin' }
            }
        }
        $name = 'cobalt-{0:D2}{1}' -f $Index, $ext
    }
    if ($name -notmatch '\.(mp4|m4[av]|mkv|webm|mov|avi|mp3|ogg|opus|wav|flac|aac|jpe?g|webp|png|gif|avif|bin)$') {
        $name += '.bin'
    }
    return $name
}
# 文件完整落在目标卷后再无覆盖发布，失败和中断只删除本轮临时文件。
function Save-JobsMedia {
    param($Media, [int]$Index, [string]$Directory)
    Assert-JobsNetworkUrl $Media.url
    $name = Get-JobsMediaFilename $Media $Index
    $part = Join-Path $Directory ('.jobs-download-' + [Guid]::NewGuid().ToString('N') + '.part')
    Show-JobsSource "cobalt [$Index]" $Media.url
    try {
        Invoke-WebRequest -Uri $Media.url -UseBasicParsing -OutFile $part -ErrorAction Stop
        if ([IO.FileInfo]::new($part).Length -eq 0) { throw '没有收到媒体内容。' }
        $target = Join-Path $Directory $name
        $stem = [IO.Path]::GetFileNameWithoutExtension($name)
        $ext = [IO.Path]::GetExtension($name)
        for ($i = 1; Test-Path -LiteralPath $target; $i++) {
            $target = Join-Path $Directory "$stem ($i)$ext"
        }
        [IO.File]::Move($part, $target)
        $style = @{}
        if (Test-JobsDownloadColor) { $style.ForegroundColor = 'Green' }
        Write-Host @style "已保存 $target"
    } finally {
        [IO.File]::Delete($part)
    }
}
# 仅将原始输入提交给显式配置的 cobalt，所有 picker 项放在本轮独立目录。
function Invoke-JobsCobalt {
    param($Options)
    if (-not $Options.Api) { throw [ArgumentException]::new('请设置 JOBS_DOWNLOAD_COBALT_API，或通过 --cobalt-api 指定 API。') }
    Assert-JobsNetworkUrl $Options.Url
    Assert-JobsNetworkUrl $Options.Api
    Show-JobsSource 'cobalt API' $Options.Api
    $headers = @{ Accept = 'application/json' }
    if ($env:JOBS_DOWNLOAD_COBALT_AUTHORIZATION) {
        $headers.Authorization = $env:JOBS_DOWNLOAD_COBALT_AUTHORIZATION
    } elseif ($Options.Key) {
        $headers.Authorization = 'Api-Key ' + $Options.Key
    }
    $body = @{
        url = $Options.Url
        downloadMode = $Options.Mode
        videoQuality = $Options.Quality
        audioFormat = $Options.Audio
        filenameStyle = 'pretty'
        localProcessing = $Options.Processing
    } | ConvertTo-Json -Compress
    $request = @{
        Uri = $Options.Api
        ContentType = 'application/json'
        Method = 'POST'
        Headers = $headers
        Body = [Text.Encoding]::UTF8.GetBytes($body)
        UseBasicParsing = $true
        MaximumRedirection = 0
        ErrorAction = 'Stop'
    }
    try { $response = Invoke-RestMethod @request }
    catch { throw 'cobalt API 请求失败，请检查地址、凭据及网络。' }
    switch ($response.status) {
        { $_ -in 'redirect','tunnel' } { $items = @($response) }
        'picker' {
            $items = @($response.picker | Where-Object { $_ })
            if ($response.audio) {
                $items += @{ url=$response.audio; type='audio'; filename=$response.audioFilename }
            }
        }
        'local-processing' { throw 'cobalt 要求本地合并，请改用 --yt-dlp。' }
        default { throw 'cobalt 未返回可下载的媒体。' }
    }
    if (-not $items.Count) { throw 'cobalt 返回了空列表。' }
    $directory = (Get-Location).ProviderPath
    if ($items.Count -gt 1) {
        $directory = Join-Path $directory ('cobalt-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
        [void](New-Item -ItemType Directory -Path $directory -ErrorAction Stop)
    }
    $script:DownloadCode = 0
    for ($i = 0; $i -lt $items.Count; $i++) {
        try { Save-JobsMedia $items[$i] ($i + 1) $directory }
        catch [OperationCanceledException] { throw }
        catch [Management.Automation.PipelineStoppedException] { throw }
        catch {
            $script:DownloadCode = 1
            Write-JobsDownloadError ("cobalt 第 $($i+1) 项下载失败，请检查来源和可用空间。")
        }
    }
}
# 登录、分组及取消均禁止切换后端，避免重复下载或转交登录页面。
function Invoke-JobsDownload {
    param($Options)
    Show-JobsSource '下载来源' $Options.Url
    Write-Host ('当前目录 | ' + (Get-Location).ProviderPath)
    if ($Options.Backend -eq 'cobalt') { Invoke-JobsCobalt $Options; return }
    $oldWork = $env:JOBS_DOWNLOAD_WORK
    $oldScan = $env:JOBS_DOWNLOAD_SCAN
    $oldPath = $env:PATH
    $work = Join-Path ([IO.Path]::GetTempPath()) ('jobs-download-' + [Guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $work -ErrorAction Stop)
    try {
        Invoke-JobsYtDlp $Options $work
        if ($script:DownloadCode -eq -1073741510) { $script:DownloadCode = 130 }
        if ($script:DownloadCode -in 0,129,130,143 -or $Options.Scan -in 'tab','fresh') { return }
        if ([IO.File]::Exists((Join-Path $work 'grouped')) -or
            [IO.File]::Exists((Join-Path $work 'current-tab')) -or
            [IO.File]::Exists((Join-Path $work 'login-required'))) { return }
        if ($Options.Backend -eq 'auto' -and $Options.Api -and $Options.Url) {
            if (Test-JobsDownloadColor) {
                Write-Host 'yt-dlp 失败，退出码 ' -NoNewline
                Write-Host $script:DownloadCode -NoNewline -ForegroundColor Red
                Write-Host '。尝试已配置的 cobalt。'
            } else {
                Write-Host "yt-dlp 失败，退出码 $script:DownloadCode。尝试已配置的 cobalt。"
            }
            Invoke-JobsCobalt $Options
        }
    } finally {
        [Environment]::SetEnvironmentVariable('JOBS_DOWNLOAD_WORK', $oldWork)
        [Environment]::SetEnvironmentVariable('JOBS_DOWNLOAD_SCAN', $oldScan)
        [Environment]::SetEnvironmentVariable('PATH', $oldPath)
        if ([IO.Directory]::Exists($work) -and -not ([IO.File]::GetAttributes($work) -band [IO.FileAttributes]::ReparsePoint)) {
            # Chrome 在 Windows 释放配置文件可能稍有延迟。
            for ($retry = 0; $retry -lt 4; $retry++) {
                try {
                    [IO.Directory]::Delete($work, $true)
                    break
                } catch [IO.IOException] {
                    if ($retry -eq 3) { throw "暂存目录仍被占用，关闭本轮临时浏览器后请清理 $work" }
                    [Threading.Thread]::Sleep(250)
                }
            }
        }
    }
}
# 跳过批量、查询和可能把登录信息或自定义请求头带到其它站点的调用。
function Get-JobsRepeatIndex {
    param($Options)
    if (-not $Options.Url) { return -1 }
    $skip = 'batch-file|load-info-json|version|simulate|skip-download|list-formats|list-subs|get-url|dump-json|dump-single-json|print|print-to-file|update|update-to'
    $private = 'add-headers?|username|password|video-password|ap-username|ap-password|twofactor|referer|proxy|exec|exec-before-download'
    foreach ($item in $Options.Forward) {
        if ($item -cmatch '^-[ausFpOgJUj]' -or $item -cmatch "^--($skip|$private)(=|$)" -or $item -ceq '-') {
            return -1
        }
    }
    return $Options.Forward.IndexOf($Options.Url)
}
# 只修改已定位的网址实参，每轮通过原下载流程独立创建和清理暂存。
function Invoke-JobsDownloadSession {
    param($Options, [int]$Index)
    while ($true) {
        try {
            Invoke-JobsDownload $Options
        } catch [OperationCanceledException] {
            throw
        } catch [Management.Automation.PipelineStoppedException] {
            throw
        } catch {
            $script:DownloadCode = if ($_.Exception -is [ArgumentException]) { 2 } else { 1 }
            Write-JobsDownloadError ('download 失败 | ' + $_.Exception.Message)
        }
        if ($script:DownloadCode -in 129,130,143) { return }
        $next = Read-JobsHttpUrl '是否继续下载？粘贴下一个 URL 后回车，按 Ctrl+C 退出：'
        if ($null -eq $next) { return }
        $Options.Forward[$Index] = $next
        $Options.Url = $next
    }
}
# 仅交互主入口可以续下，点加载、重定向和无法确认目标的调用保持单轮。
function Start-JobsDownload {
    param([string[]]$Arguments, [switch]$Interactive)
    $options = Get-JobsOptions $Arguments
    Read-JobsUrl $options
    if ($Interactive -and -not [Console]::IsInputRedirected -and
        -not [Console]::IsOutputRedirected -and -not [Console]::IsErrorRedirected) {
        $index = Get-JobsRepeatIndex $options
        if ($index -ge 0) {
            Invoke-JobsDownloadSession $options $index
            return
        }
    }
    Invoke-JobsDownload $options
}
# 集中编排确认与下载。
function Main {
    Confirm-JobsDownload # 确认前不联网、不安装、不创建文件。
    Start-JobsDownload -Arguments $args -Interactive # 复用首次选项，逐轮下载并回收暂存。
}
# 点加载仅暴露函数，便于在隔离环境完成回归。
if ($MyInvocation.InvocationName -ne '.') {
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $false
    $script:DownloadCode = 1
    $terminalState = $null
    try {
        if ($args -ccontains '--help' -or $args -ccontains '-h') { Show-JobsUsage; exit 0 }
        $terminalState = New-JobsTerminalStyleState
        Start-JobsTerminalStyle $terminalState
        Main @args
        exit $script:DownloadCode
    } catch [OperationCanceledException] {
        exit 130
    } catch [ArgumentException] {
        Write-JobsDownloadError ($_.Exception.Message)
        exit 2
    } catch {
        Write-JobsDownloadError ('download 失败 | ' + $_.Exception.Message)
        exit 1
    } finally {
        Stop-JobsTerminalStyle $terminalState
    }
}
