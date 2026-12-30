#!/usr/bin/env python3
"""Runs matrix_bench.dart on any Android phone, whatever it lets adb read.

    matrix.py run <out> <serial> <package> key=value...     one launch
    matrix.py shots <out> <serial> <package> key=value...   screenshots
    matrix.py show <out>...                                 tables of grid runs
    matrix.py journey <out>...      runs of app=journey beside each other

Build the app once a backend (auto, opengles or vulkan) and install it; it
stands beside the gallery as it.whynotmake.apple_liquid_glass_example.bench.auto:

    ORG_GRADLE_PROJECT_benchBackend=auto flutter build apk --profile \\
        -t lib/bench/matrix_bench.dart

The keys are those of the benches: grid_bench.dart, app_bench.dart
(app=journey) and mode_shots.dart. Flat against fake glass, 8 pairs of 1 s:

    matrix.py run out/flat-fake <serial> <package> a=flat b=fake

`show` and `journey` read traces with the `perfetto` Python package.

A run holds the app's own report, the CPU ticks of the app's threads every
0.5 s and a Perfetto trace. What the trace holds of the GPU depends on the
phone: GPU work periods of the app and the clock (Android 12+ kernels that
report them), or Impeller's own GL timer (`trace=1`, OpenGL ES builds only,
which costs the app some CPU: time the CPU in another run).
"""
import json
import math
import os
import re
import statistics
import subprocess
import sys
import threading
import time
import urllib.request


class Phone:
    def __init__(self, serial):
        self.serial = serial

    def adb(self, *a, timeout=120):
        return subprocess.run(['adb', '-s', self.serial, *a],
                              capture_output=True, text=True, errors='replace',
                              timeout=timeout).stdout

    def sh(self, command, timeout=120):
        return self.adb('shell', command, timeout=timeout)

    def battery(self):
        out = self.sh('dumpsys battery')
        found = {}
        for key in ('level', 'temperature'):
            m = re.search(rf'^\s*{key}: (\d+)', out, re.M)
            found[key] = int(m.group(1)) if m else None
        return found

    def configure(self, pairs):
        parts, props = list(pairs), []
        for _ in range(3):
            chunk = []
            while parts and len(';'.join(chunk + parts[:1])) <= 91:
                chunk.append(parts.pop(0))
            props.append(';'.join(chunk) or 'x=0')
        if parts:
            sys.exit(f'config too long: {parts}')
        for name, value in zip(('cfg', 'cfg2', 'cfg3'), props):
            self.sh(f"setprop debug.bench.{name} '{value}'")


def config(pkg):
    return f'''buffers {{ size_kb: 65536 fill_policy: RING_BUFFER }}
write_into_file: true
file_write_period_ms: 2000
data_sources {{ config {{ name: "android.power" android_power_config {{
  battery_poll_ms: 500 battery_counters: BATTERY_COUNTER_CURRENT }} }} }}
data_sources {{ config {{ name: "android.surfaceflinger.frametimeline" }} }}
data_sources {{ config {{ name: "linux.ftrace" ftrace_config {{
  ftrace_events: "power/gpu_work_period"
  ftrace_events: "power/gpu_frequency"
 atrace_categories: "view" atrace_categories: "gfx"
  atrace_apps: "{pkg}" }} }} }}
duration_ms: 1800000
'''


class GlTimer:
    """Impeller's GPU time of each OpenGL ES frame, read off the app's own
    timeline through its VM service: it needs no tracing rights on the phone.

    Only a build that names the opengles backend times its frames: the engine
    drops EnableOpenGLGPUTracing where it picks the backend itself."""

    def __init__(self, phone):
        self.phone, self.found, self.stopped = phone, {}, False
        self.thread = threading.Thread(target=self._poll, daemon=True)
        self.thread.start()

    def _get(self, method):
        with urllib.request.urlopen(f'{self.base}/{method}', timeout=20) as r:
            return json.load(r)['result']

    def _poll(self):
        while not self.stopped:
            log = self.phone.adb('logcat', '-d', '-v', 'raw', '-s', 'flutter')
            url = re.findall(r'http://127\.0\.0\.1:(\d+)/(\S*?)/', log)
            if url:
                break
            time.sleep(0.5)
        else:
            return
        port = self.phone.adb('forward', 'tcp:0', f'tcp:{url[-1][0]}').strip()
        self.base = f'http://127.0.0.1:{port}/{url[-1][1]}'
        try:
            self._get('setVMTimelineFlags?recordedStreams=[Embedder]')
            while not self.stopped:
                before = time.time()
                wall = float(self.phone.sh('date +%s.%N'))
                micros = self._get('getVMTimelineMicros')['timestamp']
                # The clock is read half way between the two calls.
                half = (time.time() - before) / 2
                shift = wall - micros / 1e6 + half / 2
                for e in self._get('getVMTimeline')['traceEvents']:
                    if e['name'] == 'GPUTracer' and e.get('ph') == 'C':
                        value = next(iter(e['args'].values()))
                        self.found[e['ts']] = (e['ts'] / 1e6 + shift,
                                               float(value))
                time.sleep(3)
        except Exception as error:
            if not self.stopped:
                print('gl timer:', error, flush=True)
        self.phone.adb('forward', '--remove', f'tcp:{port}')

    def save(self, path):
        self.stopped = True
        self.thread.join(25)
        json.dump(sorted(self.found.values()), open(path, 'w'))


def run(out, serial, pkg, pairs):
    phone = Phone(serial)
    options = dict(p.split('=', 1) for p in pairs)
    os.makedirs(out, exist_ok=True)
    limit = float(os.environ.get('COOL_C', '36'))
    waited = 0
    while (phone.battery()['temperature'] or 0) / 10 > limit and waited < 600:
        time.sleep(15)
        waited += 15
    before = phone.battery()
    phone.configure(p for p in pairs if not p.startswith('trace='))
    phone.sh('input keyevent KEYCODE_WAKEUP')
    phone.sh(f'am force-stop {pkg}')
    uid = re.search(r'uid:(\d+)', phone.sh(f'pm list packages -U {pkg}'))
    phone.adb('logcat', '-c')
    # Streamed, not read back at the end: a driver that complains every frame
    # pushes the app's lines out of the phone's buffer.
    logcat = subprocess.Popen(
        ['adb', '-s', serial, 'logcat', '-v', 'raw', '-s', 'flutter'],
        stdout=open(f'{out}/log.txt', 'w'), stderr=subprocess.DEVNULL)

    def read_log():
        return open(f'{out}/log.txt', errors='replace').read()
    trace = f'/data/misc/perfetto-traces/{os.path.basename(out)}.pftrace'
    pf = None
    sdk = int(phone.sh('getprop ro.build.version.sdk'))
    if sdk >= 31:
        phone.sh(f'rm -f {trace}')
        local = f'{out}/trace.cfg'
        open(local, 'w').write(config(pkg))
        phone.adb('push', local, '/data/local/tmp/matrix.cfg')
        pf = phone.sh('cat /data/local/tmp/matrix.cfg | perfetto --txt -c - '
                      f'-o {trace} --background').split()[-1]
        time.sleep(1.5)
    clock = phone.sh('date +%s.%N; cat /proc/uptime').split()
    phone.sh(f'am start -W -n {pkg}/it.whynotmake.apple_liquid_glass_example'
             '.MainActivity')
    timer = GlTimer(phone) if options.get('trace') == '1' else None
    # An app that died at once leaves no pid, and /proc/ alone never goes away.
    app = phone.sh(f'pidof {pkg}').strip() or 'none'
    script = (f'while [ -d /proc/{app} ]; do echo "@ $(date +%s.%N)"; '
              f'cat /proc/{app}/stat /proc/{app}/task/*/stat 2>/dev/null; '
              'sleep 0.5; done > /data/local/tmp/matrix_ticks.txt\n')
    open(f'{out}/ticks.sh', 'w').write(script)
    phone.adb('push', f'{out}/ticks.sh', '/data/local/tmp/matrix_ticks.sh')
    phone.sh('nohup sh /data/local/tmp/matrix_ticks.sh > /dev/null 2>&1 &')
    log, status, end = '', 'timeout', time.time() + 2700
    while time.time() < end:
        time.sleep(4)
        log = read_log()
        if 'GLASS_BENCH done' in log:
            status = 'ok'
            break
        if not phone.sh(f'pidof {pkg}').strip():
            status = 'died'
            break
    logcat.terminate()
    crash = phone.adb('logcat', '-d', '-b', 'crash', '-v', 'time')
    if timer:
        timer.save(f'{out}/gl.json')
    if pf:
        phone.sh(f'kill -TERM {pf}')
        time.sleep(3)
        phone.adb('pull', trace, f'{out}/trace.pftrace')
        phone.sh(f'rm -f {trace}')
    phone.adb('pull', '/data/local/tmp/matrix_ticks.txt', f'{out}/ticks.txt')
    mem = phone.sh(f'dumpsys meminfo {pkg}')
    phone.sh(f'am force-stop {pkg}')
    open(f'{out}/crash.txt', 'w').write(crash)
    open(f'{out}/meminfo.txt', 'w').write(mem)
    json.dump({'serial': serial, 'package': pkg, 'options': options,
               'status': status, 'before': before, 'after': phone.battery(),
               'uid': uid and uid.group(1), 'cooled_s': waited,
               'boot_epoch': float(clock[0]) - float(clock[1])},
              open(f'{out}/run.json', 'w'), indent=1)
    print(out, status, flush=True)


def shots(out, serial, pkg, pairs):
    phone = Phone(serial)
    os.makedirs(out, exist_ok=True)
    folder = f'/sdcard/Android/data/{pkg}/files'
    phone.configure([*pairs, *([f'out={folder}'] if 'images=1' in pairs
                               else [])])
    phone.sh("setprop debug.bench.ack none")
    phone.sh('input keyevent KEYCODE_WAKEUP')
    phone.sh(f'am force-stop {pkg}')
    phone.adb('logcat', '-c')
    phone.sh(f'am start -W -n {pkg}/it.whynotmake.apple_liquid_glass_example'
             '.MainActivity')
    seen, status, last = set(), 'timeout', time.time()
    while time.time() - last < 90:
        log = phone.adb('logcat', '-d', '-v', 'raw', '-s', 'flutter')
        for name in re.findall(r'^SHOT (\S+)$', log, re.M):
            if name in seen:
                continue
            seen.add(name)
            last = time.time()
            with open(f'{out}/{name}.png', 'wb') as f:
                f.write(subprocess.run(
                    ['adb', '-s', serial, 'exec-out', 'screencap', '-p'],
                    capture_output=True).stdout)
            phone.sh(f'setprop debug.bench.ack {name}')
        if 'SHOT_DONE' in log:
            status = 'ok'
            break
        if not phone.sh(f'pidof {pkg}').strip():
            status = 'died'
            break
        time.sleep(0.3)
    open(f'{out}/log.txt', 'w').write(log)
    open(f'{out}/crash.txt', 'w').write(
        phone.adb('logcat', '-d', '-b', 'crash', '-v', 'time'))
    if 'images=1' in pairs:
        os.makedirs(f'{out}/image', exist_ok=True)
        phone.adb('pull', f'{folder}/.', f'{out}/image')
        phone.sh(f'rm -f {folder}/*.png')
    phone.sh(f'am force-stop {pkg}')
    print(out, status, len(seen), 'shots', flush=True)


# --- reading a run -------------------------------------------------------

QUERY = {
    # The raw events: the parsed slices are off by a constant where the driver
    # stamps by a clock Perfetto guesses wrong (Mali on the MT6878).
    'work': "select extract_arg(arg_set_id, 'start_time_ns') as s, "
            "extract_arg(arg_set_id, 'end_time_ns') as e, "
            "extract_arg(arg_set_id, 'total_active_duration_ns') as d "
            "from ftrace_event where name = 'gpu_work_period' and "
            "extract_arg(arg_set_id, 'uid') = {uid}",
    'freq': "select c.ts, c.value from counter c join counter_track t on "
            "c.track_id = t.id where t.type = 'gpu_frequency' order by c.ts",
    'current': "select c.ts, c.value from counter c join counter_track t on "
               "c.track_id = t.id where t.name = 'batt.current_ua'",
    'jank': "select ts, dur, jank_type, present_type from "
            "actual_frame_timeline_slice s join process p using (upid) "
            "where p.uid = {uid} or p.name like '{pkg}%'",
}


def trace_of(out, meta):
    path = f'{out}/trace.pftrace'
    if not os.path.exists(path):
        return {}
    from perfetto.trace_processor import TraceProcessor, TraceProcessorConfig
    tp = TraceProcessor(trace=path, config=TraceProcessorConfig(
        ingest_ftrace_in_raw=True))
    found = {}
    for key, sql in QUERY.items():
        try:
            found[key] = [tuple(row.__dict__.values()) for row in tp.query(
                sql.format(uid=meta['uid'], pkg=meta['package'][:15]))]
        except Exception as error:  # a table an older phone does not fill
            found[key] = []
            found[f'{key}_error'] = str(error)[:200]
    tp.close()
    return found


def ticks_of(out):
    """(time, {thread: ticks}) every half second."""
    rows, stamp, per, pid = [], None, {}, None
    if not os.path.exists(f'{out}/ticks.txt'):
        return rows
    for line in open(f'{out}/ticks.txt', errors='replace'):
        line = line.strip()
        if line.startswith('@ '):
            if stamp is not None and per:
                rows.append((stamp, per))
            stamp, per, pid = float(line[2:]), {}, None
        elif ')' in line:
            tid = line.split(' ', 1)[0]
            name = line[line.index('(') + 1:line.rindex(')')]
            rest = line[line.rindex(')') + 2:].split()
            cpu = int(rest[11]) + int(rest[12])
            if pid is None:
                pid, per['app'] = tid, cpu
            elif tid == pid:
                per['ui'] = cpu
            elif name.endswith('.raster'):
                per['raster'] = per.get('raster', 0) + cpu
    return rows


def ci(diffs):
    if len(diffs) < 2:
        return math.nan
    return 2 * statistics.stdev(diffs) / math.sqrt(len(diffs))


def windows_of(log):
    marks = [(m[1], m[2], float(m[4])) for m in re.finditer(
        r'GLASS_BENCH_AB (\S+) ([AB]) (\d+) ([\d.]+)', log)]
    ends = {m[1]: float(m[2]) for m in re.finditer(
        r'GLASS_BENCH_AB_END (\S+) ([\d.]+)', log)}
    for i, (cell, arm, t) in enumerate(marks):
        same = i + 1 < len(marks) and marks[i + 1][0] == cell
        stop = marks[i + 1][2] if same else ends.get(cell)
        if stop:
            yield cell, arm, t + 0.2, stop


def measure(a, b, trace, ticks, epoch, fps):
    """What the counters hold of one window, per frame."""
    m, frames = {}, fps * (b - a)
    if not frames:
        return m

    def wall(ts):
        return epoch + ts / 1e9
    active = cycles = 0.0
    freq = trace.get('freq') or []
    for ts, te, on in trace.get('work') or []:
        s, e = wall(ts), wall(te)
        if e <= a or s >= b or te <= ts:
            continue
        busy = min(1, (min(e, b) - max(s, a)) / ((te - ts) / 1e9)) * on / 1e9
        active += busy
        if freq:
            at = [v for t, v in freq if t <= ts]
            cycles += busy * (at[-1] if at else freq[0][1]) * 1e3
    if trace.get('work'):
        m['gpu_ms'] = active * 1e3 / frames
        if freq:
            m['gpu_Mcy'] = cycles / 1e6 / frames
    # A query the driver lost reads as a wrapped 64-bit count.
    gl = [v for t, v in trace.get('gl') or [] if a <= t < b and v < 1000]
    if gl:
        m['gl_ms'] = statistics.median(gl)
    inside = [x for x in ticks if a - 0.05 <= x[0] <= b + 0.05]
    if len(inside) >= 2:
        (t0, s0), (t1, s1) = inside[0], inside[-1]
        for key in ('app', 'ui', 'raster'):
            if key in s0 and key in s1:
                m[f'cpu_{key}_ms'] = (
                    (s1[key] - s0[key]) * 10 / (t1 - t0) / fps)
    late = [x for x in trace.get('jank') or []
            if a <= wall(x[0]) < b and x[2] not in ('None', None)]
    if trace.get('jank'):
        m['jank_s'] = len(late) / (b - a)
    return m


def read(out):
    meta = json.load(open(f'{out}/run.json'))
    log = open(f'{out}/log.txt').read()
    cells = {c['cell']: c for c in
             (json.loads(x) for x in re.findall(r'GRID_CELL (\{.*)', log))}
    trace, ticks = trace_of(out, meta), ticks_of(out)
    if os.path.exists(f'{out}/gl.json'):
        trace['gl'] = json.load(open(f'{out}/gl.json'))
    by_cell = {}
    for cell, arm, a, b in windows_of(log):
        if cell not in cells:
            continue
        fps = cells[cell]['fps']['a' if arm == 'A' else 'b'] or 0
        by_cell.setdefault(cell, []).append(
            (arm, measure(a, b, trace, ticks, meta['boot_epoch'], fps)))
    for cell, ms in by_cell.items():
        merged = cells[cell].setdefault('counters', {})
        keys = {k for _, m in ms for k in m}
        for key in sorted(keys):
            pairs = []
            for i in range(0, len(ms) - 1, 2):
                two = {ms[i][0]: ms[i][1], ms[i + 1][0]: ms[i + 1][1]}
                if len(two) == 2 and key in two['A'] and key in two['B']:
                    pairs.append((two['A'][key], two['B'][key]))
            if pairs:
                d = [y - x for x, y in pairs]
                merged[key] = {
                    'a': statistics.mean(x for x, _ in pairs),
                    'b': statistics.mean(y for _, y in pairs),
                    'delta': statistics.mean(d), 'ci': ci(d), 'n': len(d)}
    run_line = re.search(r'GRID_RUN (\{.*)', log)
    result = {**meta, 'support': (re.search(r'GRID_SUPPORT (.*)', log) or
                                  [None, None])[1],
              'app': json.loads(run_line[1]) if run_line else None,
              'cells': list(cells.values())}
    json.dump(result, open(f'{out}/result.json', 'w'), indent=1)
    return result


def show(outs):
    for out in outs:
        if not os.path.exists(f'{out}/run.json'):
            continue
        r = read(out)
        app = r['app'] or {}
        print(f"\n## {os.path.basename(out)}: {app.get('a')} -> {app.get('b')},"
              f" {app.get('refresh')} Hz, {r['support']}, {r['status']},"
              f" errors {app.get('errors')},"
              f" {r['before']['temperature'] / 10}->"
              f"{r['after']['temperature'] / 10} C")
        print(f"{'cell':20} {'fps A':>6} {'B':>6} |{'ui A':>6} {'B':>6}"
              f" {'p95B':>6} |{'rast A':>6} {'B':>6} {'p95B':>6} |{'gpu A':>6}"
              f" {'B':>6} {'+-':>5} |{'Mcy A':>6} {'B':>6} |{'cpu A':>6} {'B':>6} |{'proxyA':>6}"
              f" {'B':>6}")

        def f(v):
            return f'{v:6.2f}' if isinstance(v, (int, float)) and \
                not math.isnan(v) else '     -'
        for c in r['cells']:
            k = c.get('counters', {})
            gpu = k.get('gpu_ms') or k.get('gl_ms') or {}
            cpu = k.get('cpu_app_ms') or {}
            proxy = c.get('proxy') or {}
            mcy = k.get('gpu_Mcy') or {}
            print(f"{c['cell']:20} {f(c['fps']['a'])} {f(c['fps']['b'])} |"
                  f"{f(c['build_ms']['a'])} {f(c['build_ms']['b'])}"
                  f" {f(c['build_p95_ms']['b'])} |{f(c['raster_ms']['a'])}"
                  f" {f(c['raster_ms']['b'])} {f(c['raster_p95_ms']['b'])} |"
                  f"{f(gpu.get('a'))} {f(gpu.get('b'))} {f(gpu.get('ci'))} |"
                  f"{f(mcy.get('a'))} {f(mcy.get('b'))} |"
                  f"{f(cpu.get('a'))} {f(cpu.get('b'))} |"
                  f"{f(proxy.get('a_ms'))} {f(proxy.get('b_ms'))}")


def journey(outs):
    """Each step of the gallery's journey, one group of columns a run: frames
    a second, UI and raster p50, raster p90, and per frame the GPU ms (its
    megacycles where the trace has the clock) and the app's CPU ms."""
    runs, steps = [], []
    for out in outs:
        meta = json.load(open(f'{out}/run.json'))
        log = open(f'{out}/log.txt').read()
        trace, ticks = trace_of(out, meta), ticks_of(out)
        if os.path.exists(f'{out}/gl.json'):
            trace['gl'] = json.load(open(f'{out}/gl.json'))
        found = {}
        for text in re.findall(r'GLASS_BENCH_WINDOW (\{.*)', log):
            w = json.loads(text)
            a, b = w['wall_start'], w['wall_end']
            fps = w['frames'] / (b - a)
            found[w['scene']] = {
                **w, 'fps': fps, 'counters': measure(
                    a, b, trace, ticks, meta['boot_epoch'], fps)}
            if w['scene'] not in steps:
                steps.append(w['scene'])
        skipped = re.findall(r'APP_BENCH_SKIP (.*)', log)
        json.dump({**meta, 'steps': found, 'skipped': skipped},
                  open(f'{out}/result.json', 'w'), indent=1)
        runs.append(found)
        print(f"{os.path.basename(out)}: {meta['status']}, {len(found)} steps,"
              f" skipped {skipped}")
    print(' ' * 26 + ''.join(f'| {os.path.basename(o)[-42:]:42} ' for o in outs))
    print(f"{'step':26}" + (f"|{'fps':>6}{'ui':>6}{'rast':>6}{'p90':>6}"
                            f"{'gpu':>6}{'Mcy':>6}{'cpu':>7} ") * len(outs))
    for step in steps:
        row = f'{step[:25]:26}'
        for found in runs:
            w = found.get(step)
            if not w or not w['frames']:
                row += '|' + ('no frames' if w else '-').rjust(43) + ' '
                continue
            c = w['counters']
            values = [w['fps'], w['build_p50'], w['raster_p50'],
                      w['raster_p90'], c.get('gpu_ms', c.get('gl_ms')),
                      c.get('gpu_Mcy')]
            row += '|' + ''.join(
                '     -' if v is None else f'{v:6.1f}' for v in values)
            cpu = c.get('cpu_app_ms')
            row += ('      -' if cpu is None else f'{cpu:7.1f}') + ' '
        print(row)


if __name__ == '__main__':
    command, *rest = sys.argv[1:]
    if command in ('run', 'shots'):
        {'run': run, 'shots': shots}[command](*rest[:3], rest[3:])
    elif command == 'journey':
        journey(rest)
    else:
        show(rest)
