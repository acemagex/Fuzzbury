# Uses Fuzzbury on a Raspberry Pi's desktop as somebody would who has never had one: pastes the line, answers the
# questions, plays, pulls the plug, looks for the icon and the menu, and takes it away again.
# pi.sh starts it inside the system, as root, so that it can end everything at once. All it does, it does as "friend".
#
# The desktop runs without a screen, and wayvnc, the Pi's own remote control, holds the mouse and the keyboard.
# What it finds out comes from pictures of the screen and from the files on the disk, never from the game itself.
import contextlib, os, pty, pwd, re, select, signal, socket, struct, subprocess, sys, time

SYSTEM, LINE = sys.argv[1:3]
OUT = "/test/out"
FRIEND = pwd.getpwnam("friend")
HOME = FRIEND.pw_dir
RUNTIME = f"/run/user/{FRIEND.pw_uid}"
PETS = HOME + "/.local/share/fuzzbury"
GROUPS = os.getgrouplist("friend", FRIEND.pw_gid)
AS_FRIEND = dict(user=FRIEND.pw_uid, group=FRIEND.pw_gid, extra_groups=GROUPS, cwd=HOME)
BASE = dict(HOME=HOME, USER="friend", LOGNAME="friend", SHELL="/bin/bash", PATH="/usr/local/bin:/usr/bin:/bin:/usr/games",
            LANG="en_GB.UTF-8", TERM="xterm", XDG_RUNTIME_DIR=RUNTIME)
began = time.time()
problems = []
desktop = None  # what a program that is started from the desktop finds around it


def say(*words):
    print(f"[{time.time() - began:5.1f}]", *words)


def wait(what, look, seconds=40):
    until = time.time() + seconds
    while time.time() < until:
        found = look()
        if found:
            return found
        time.sleep(0.25)
    raise AssertionError(f"waited {seconds} s in vain: {what}")


@contextlib.contextmanager
def part(what):
    """A part that fails doesn't keep the ones after it from being tried."""
    say("---", what)
    try:
        yield
    except Exception as problem:
        problems.append(what)
        say("PROBLEM:", repr(problem))
        picture(f"problem-{len(problems)}")


def ask(*command, env=None):
    r = subprocess.run(command, env=env or desktop, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60, **AS_FRIEND)
    return r.stdout.decode(errors="replace").strip()


def start(command, log, env):
    return subprocess.Popen(command, env=env, stdin=subprocess.DEVNULL, stdout=open(f"{OUT}/{log}", "ab"), stderr=subprocess.STDOUT,
                            start_new_session=True, **AS_FRIEND)


def processes(name=None):
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            called, state = re.match(r"\d+ \((.*)\) (\S)", open(f"/proc/{pid}/stat").read(), re.S).groups()
            if os.stat("/proc/" + pid).st_uid == FRIEND.pw_uid and state != "Z" and (not name or called == name[:15]):
                yield int(pid)
        except OSError:
            pass


# ---- The desktop ----

class Remote:
    """The mouse and the keyboard, over the protocol that remote controls speak (RFC 6143)."""

    def __init__(self, port=5907):
        start(["wayvnc", "--config=/dev/null", "127.0.0.1", str(port)], "wayvnc.txt", desktop)

        def connect():
            try:
                return socket.create_connection(("127.0.0.1", port), 5)
            except OSError:
                return None
        self.line = wait("wayvnc answers", connect)
        self.get(12)
        self.line.sendall(b"RFB 003.008\n")
        kinds = self.get(self.get(1)[0])
        assert 1 in kinds, f"wayvnc lets nobody in: {kinds}"
        self.line.sendall(b"\x01")
        assert self.get(4) == b"\0\0\0\0"
        self.line.sendall(b"\x01")
        head = self.get(24)
        self.get(struct.unpack(">I", head[20:])[0])

    def get(self, n):
        got = b""
        while len(got) < n:
            more = self.line.recv(n - len(got))
            assert more, "wayvnc hung up"
            got += more
        return got

    def mouse(self, x, y, down=0):
        self.line.sendall(struct.pack(">BBHH", 5, down, int(x), int(y)))
        time.sleep(0.08)

    def click(self, x, y, times=1):
        self.mouse(x - 3, y)
        self.mouse(x, y)
        for _ in range(times):
            self.mouse(x, y, 1)
            self.mouse(x, y)
        time.sleep(0.6)

    def key(self, *symbols):
        for s in symbols:
            s = ord(s) if isinstance(s, str) else s
            for down in (1, 0):
                self.line.sendall(struct.pack(">BBHI", 4, down, 0, s))
                time.sleep(0.05)


def switch_on(size="1280x720"):
    """Starts the Pi's own desktop session, as after its start."""
    global desktop, remote
    # What a real start finds empty.
    for name in ("gvfs", "doc"):
        subprocess.run(["umount", "--lazy", f"{RUNTIME}/{name}"], stderr=subprocess.DEVNULL)
    subprocess.run(["rm", "-rf", RUNTIME, "/tmp/.X11-unix", *(f"/tmp/{n}" for n in os.listdir("/tmp") if n.startswith(".X"))])
    os.makedirs(RUNTIME, 0o700)
    os.chown(RUNTIME, FRIEND.pw_uid, FRIEND.pw_gid)
    os.makedirs("/tmp/.X11-unix", 0o1777, exist_ok=True)
    os.chmod("/tmp/.X11-unix", 0o1777)
    session = "/usr/bin/labwc-pi"
    # A screen that nobody sees, drawn by the processor.
    unseen = dict(BASE, WLR_BACKENDS="headless", WLR_RENDERER="pixman", WLR_LIBINPUT_NO_DEVICES="1", LIBGL_ALWAYS_SOFTWARE="1",
                  XDG_SESSION_TYPE="wayland")
    start(["dbus-run-session", "--", session], "session.txt", unseen)
    files = lambda: next(iter([*processes("pcmanfm-pi"), *processes("pcmanfm")]), None)
    pid = wait("the desktop is up", files, 60)
    time.sleep(2)
    around = open(f"/proc/{pid}/environ", "rb").read().decode(errors="replace").split("\0")
    desktop = dict(line.split("=", 1) for line in around if "=" in line)
    name = wait("a screen", lambda: re.search(r"^(\S+)", ask("wlr-randr"), re.M)).group(1)
    say("screen", name, size, ask("wlr-randr", "--output", name, "--custom-mode", size))
    remote = Remote()
    time.sleep(3)


def pull_the_plug():
    """Everything ends at once, and nobody gets to say goodbye."""
    for _ in range(5):
        for pid in processes():
            os.kill(pid, signal.SIGKILL)
        time.sleep(0.3)
    assert not list(processes())


def picture(name):
    if desktop:
        open(f"{OUT}/{name}.png", "wb").close()
        os.chown(f"{OUT}/{name}.png", FRIEND.pw_uid, FRIEND.pw_gid)
        said = ask("grim", f"{OUT}/{name}.png")
        say("picture", name, said)


def our_icon():
    """Where our icon is on the screen: its light green, with the dog's ears inside. The largest one."""
    data = subprocess.run(["grim", "-t", "ppm", "-"], env=desktop, stdout=subprocess.PIPE, **AS_FRIEND).stdout
    head = re.match(rb"P6\s+(\d+)\s+(\d+)\s+255\s", data)
    w, h, px = int(head[1]), int(head[2]), data[head.end():]
    near = lambda x, y, c, by: all(abs(px[(y * w + x) * 3 + i] - c[i]) <= by for i in range(3))
    counts = {}
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            kind = 0 if near(x, y, (0xdc, 0xf5, 0xe2), 5) else 1 if near(x, y, (0xa8, 0x7a, 0x63), 14) else None
            if kind is not None:
                for cell in {(x // 24, y // 24), ((x + 12) // 24 - 0.5, (y + 12) // 24 - 0.5)}:
                    counts.setdefault(cell, [0, 0])[kind] += 1
    good = [(min(c[0], c[1] * 4), cell) for cell, c in counts.items() if c[0] >= 12 and c[1] >= 4]
    if not good:
        return None
    cx, cy = max(good)[1]
    spots = [(x, y) for y in range(max(0, int(cy * 24) - 40), min(h, int(cy * 24) + 64), 2) for x in range(max(0, int(cx * 24) - 40), min(w, int(cx * 24) + 64), 2)
             if near(x, y, (0xdc, 0xf5, 0xe2), 5) or near(x, y, (0xa8, 0x7a, 0x63), 14)]
    return sum(x for x, _ in spots) // len(spots), sum(y for _, y in spots) // len(spots)


# ---- The game ----

def window():
    found = ask("xdotool", "search", "--onlyvisible", "--name", "^Fuzzbury$").split()
    if not found or not found[-1].isdigit():
        return None
    place = dict(re.findall(r"^(\w+)=(\d+)$", ask("xdotool", "getwindowgeometry", "--shell", found[-1]), re.M))
    return {k: int(place[k]) for k in ("X", "Y", "WIDTH", "HEIGHT")} if "WIDTH" in place else None


def tap(x, y):
    w = window()
    remote.click(w["X"] + x, w["Y"] + y)
    time.sleep(0.8)


def look_into_the_menu(name):
    known = []
    for where, _, names in os.walk(HOME + "/.cache/menus"):
        known += [[x for x in open(f"{where}/{n}").read().split("\n") if "uzzbury" in x or "love" in x] for n in names]
    dirs = ["/usr/share/applications", "/usr/local/share/applications", "/usr/local/share", HOME + "/.local/share/applications", HOME + "/Desktop"]
    inodes = {os.stat(d).st_ino: d for d in dirs if os.path.exists(d)}
    for pid in [*processes("menu-cached"), *processes("pcmanfm")]:
        watched = []
        for fd in os.listdir(f"/proc/{pid}/fdinfo"):
            for ino in re.findall(r"^inotify wd:\w+ ino:(\w+)", open(f"/proc/{pid}/fdinfo/{fd}").read(), re.M):
                watched.append(inodes.get(int(ino, 16), ino))
        say(name, open(f"/proc/{pid}/comm").read().strip(), "watches", watched)
    say(name, "the menu knows", known)


def deeds():
    """How many deeds the newest good copy on the disk holds."""
    best = 0
    for name in ("home-a.txt", "home-b.txt"):
        try:
            best = max(best, sum(int(n) for n in re.findall(r"^hand \S+ deeds (\d+)$", open(f"{PETS}/{name}").read(), re.M)))
        except OSError:
            pass
    return best


def close_the_game():
    for pid in processes("love"):
        os.kill(pid, signal.SIGTERM)
    wait("the game has ended", lambda: not list(processes("love")))


# ---- The line ----

def paste(name, answers, env):
    """Pastes the line into a terminal. `answers` maps the end of a question to what is typed."""
    say("paste, answers:", answers)
    left, said = {SUDO_ASKS: "secret", **answers}, b""
    pid, terminal = pty.fork()
    if pid == 0:
        os.setgroups(GROUPS)
        os.setgid(FRIEND.pw_gid)
        os.setuid(FRIEND.pw_uid)
        os.chdir(HOME)
        os.execvpe("bash", ["bash", "-c", LINE], env)
    until = time.time() + 300
    asked_at = 0
    while time.time() < until:
        if select.select([terminal], [], [], 1)[0]:
            try:
                more = os.read(terminal, 4096)
            except OSError:  # the terminal is empty and nobody is left in it
                break
            if not more:
                break
            said += more
        for question, answer in list(left.items()):
            if said[asked_at:].rstrip().endswith(question.encode()):
                time.sleep(0.5)
                os.write(terminal, answer.encode() + b"\n")
                asked_at = len(said)
                del left[question]
    else:
        os.kill(pid, signal.SIGKILL)
        say("it took too long")
    code = os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1])
    text = said.decode(errors="replace").replace("\r\n", "\n")
    open(f"{OUT}/{name}.txt", "w").write(text)
    print("\n".join("    | " + row for row in text.split("\n")))
    left.pop(SUDO_ASKS, None)  # it remembers the password for some minutes
    assert code == 0, f"the line ended with {code}"
    assert not left, f"never asked: {list(left)}"
    return text


def traces():
    """Everything of the friend's and of the computer's own programs that is called after the game."""
    return sorted(os.path.join(where, n) for top in (HOME, "/usr/local") for where, folders, names in os.walk(top)
                  for n in folders + names if "fuzzbury" in n.lower())


SUDO_ASKS = "password for friend:"
AUTOSTART = "whenever this computer starts? Type y or n, then Enter:"
KEEP = "Keep it so? Type y or n, then Enter:"
AGAIN = 'type "remove" and Enter to take it away:'


def main():
    os.makedirs(OUT, exist_ok=True)
    os.chmod(OUT, 0o777)
    print(open("/usr/bin/labwc-pi").read() if os.path.exists("/usr/bin/labwc-pi") else os.listdir("/usr/share/wayland-sessions"))
    switch_on()
    picture("1-before")
    look_into_the_menu("before")

    with part("the line, for the first time"):
        text = paste("line-1-first", {AUTOSTART: "y"}, desktop)
        assert "Done!" in text and SUDO_ASKS in text
        wait("the game opens by itself", window)
        time.sleep(3)
        say("window", window(), "engine", ask("love", "--version"))
        picture("2-first-start")
        print("\n".join("    | " + t for t in traces()))

    with part("a pet"):
        tap(880, 552)  # "adopt": where it is in a window of 960x640 (tests/game/windows.ps1)
        tap(480, 500)
        tap(880, 84)
        had = wait("three deeds on the disk", lambda: deeds() >= 3 and deeds())
        say("deeds on the disk:", had, sorted(os.listdir(PETS)))
        picture("3-pet")

    with part("the menu, right after installing"):
        close_the_game()
        look_into_the_menu("after installing")
        remote.click(25, 18)  # the raspberry
        time.sleep(2)
        picture("4-menu")
        remote.key(0xff1b)
        for way in (["true"], ["touch", "/usr/share/applications"], ["touch", "/usr/share/applications/new.desktop"],
                    ["rm", "/usr/share/applications/new.desktop"], ["pkill", "-u", "friend", "menu-cached"]):
            subprocess.run(way)
            time.sleep(8)
            look_into_the_menu("after " + " ".join(way))
        remote.click(25, 18)
        time.sleep(2)
        picture("4-menu-later")
        remote.key(*"fuzz")
        time.sleep(1.5)
        picture("5-menu-search")
        remote.key(0xff0d)
        wait("the menu starts it", window)

    with part("pull the plug, switch on again"):
        pull_the_plug()
        switch_on()
        wait("the game starts with the desktop", window, 60)
        time.sleep(3)
        tap(480, 500)
        now = wait("the same home goes on", lambda: deeds() > had and deeds())
        assert now == had + 1, f"{had} deeds became {now}"
        picture("6-after-the-plug")

    with part("the icon on the desktop"):
        close_the_game()
        time.sleep(1)
        look_into_the_menu("after the plug")
        remote.click(25, 18)
        time.sleep(2)
        picture("7-menu")
        remote.key(0xff1b)
        time.sleep(1)
        picture("7-desktop")
        spot = our_icon()
        say("our icon is at", spot)
        assert spot, "no icon of ours on the desktop"
        remote.click(*spot, times=2)
        wait("a double click starts it, without a question", window)
        time.sleep(2)
        picture("8-from-the-icon")

    with part("small screens"):
        close_the_game()
        name = re.search(r"^(\S+)", ask("wlr-randr"), re.M).group(1)
        for size in ("800x480", "480x320"):
            ask("wlr-randr", "--output", name, "--custom-mode", size)
            time.sleep(2)
            start(["/usr/local/bin/fuzzbury", "--seconds", "6"], "small.txt", desktop)
            w = wait("a window", window)
            time.sleep(3)
            say(size, window())
            picture("9-" + size)
            w = window()
            wide, high = map(int, size.split("x"))
            assert w["X"] >= 0 and w["Y"] >= 0 and w["X"] + w["WIDTH"] <= wide and w["Y"] + w["HEIGHT"] <= high, f"it reaches over the edge: {w}"
            wait("it ends", lambda: not list(processes("love")))
        print(open(f"{OUT}/small.txt").read())

    with part("the line again: remove"):
        ask("wlr-randr", "--output", re.search(r"^(\S+)", ask("wlr-randr"), re.M).group(1), "--custom-mode", "1280x720")
        had = deeds()
        paste("line-2-remove", {AGAIN: "remove"}, desktop)
        left = traces()
        say("left:", left)
        assert all(t.startswith(PETS) for t in left), "something stayed behind"
        assert deeds() == had, "the pets are not as they were"
        time.sleep(2)
        picture("10-removed")

    with part("the line from another computer, without a screen"):
        text = paste("line-3-from-afar", {AUTOSTART: "n"}, BASE)
        assert "own screen" in text and not window()
        assert not os.path.exists(HOME + "/.config/autostart/fuzzbury.desktop")
        start(["/usr/local/bin/fuzzbury"], "back.txt", desktop)
        wait("a window", window)
        time.sleep(2)
        tap(480, 500)
        assert wait("the pet is back", lambda: deeds() > had and deeds()) == had + 1
        picture("11-back")

    with part("the line once more: a newer version, and autostart after all"):
        paste("line-4-newer", {AGAIN: "", AUTOSTART: "y"}, desktop)
        assert os.path.exists(HOME + "/.config/autostart/fuzzbury.desktop")
        paste("line-5-keep", {AGAIN: "", KEEP: ""}, desktop)
        assert os.path.exists(HOME + "/.config/autostart/fuzzbury.desktop"), "Enter alone must not change it"
    say("all well" if not problems else f"PROBLEMS with: {problems}")


try:
    main()
    if problems:
        print(ask("ps", "-u", "friend", "-o", "pid,stat,etimes,args"))
        print("the game says:", ask("timeout", "20", "/usr/local/bin/fuzzbury", "--mute", "--seconds", "5"))
        print(open(f"{OUT}/session.txt").read()[-3000:])
        sys.exit(1)
finally:
    pull_the_plug()
