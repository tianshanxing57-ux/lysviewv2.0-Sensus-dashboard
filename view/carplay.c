/* carplay.c - the phone's CarPlay picture in full view, from the unit's own programs.
 *
 * The unit's DiPO.exe talks to the iPhone. It tells the phone how large the picture may be, puts the H.264 it gets into shared memory
 * (the "ring"), from where the unit's player takes it, and hands touches on. The menu tells it with one call what is on the screen.
 * So nothing of that is done again here. This
 *   1. writes a larger picture size (the unit has 748 x 480) to where DiPO.exe takes it from when an iPhone connects,
 *   2. makes the menu's call "CarPlay is on the screen" while Lysview is in full view, so that the phone sends its picture,
 *   3. reads along in the ring, gives the pictures to a decoder of our own (video.c), and keeps large ones from the unit's player, and
 *   4. tells DiPO.exe where the picture is, and which finger is meant for it.
 * Everything is in memory: when the unit restarts, it is as it was. No file or setting of the unit is changed.
 *
 * All places and names below were read out of the programs of an IHU 3.2. Before anything is written, the code of the running DiPO.exe
 * is compared with those by a checksum; with any other, this does nothing. */
#include "unit.h"
#include "h264.h"

volatile int carplay_link, carplay_size, carplay_live, carplay_x, carplay_y, carplay_w, carplay_h;
static volatile int wanted, full, was_full, new_size, presses, ending;      /* from the page. ending 1: the app is being closed, 2: all is put back */

/* ---- DiPO.exe's memory. It is always loaded at 0x10000 ---- */
enum { CODE = 0x1E000, CODE_BYTES = 0x1A000 };         /* the functions that were read */
#define CODE_SUM 0x4971FD1Fu
enum {
  STATUS = 0xC2ADC,                                    /* what the menu last said is on the screen, see SAID_ */
  CLIENT = 0xD038C,                                    /* -> +0x3C -> the settings, +0x60: width, height, both in mm, features, pictures a second.
                                                        * -> +0x2C -> its screen, +0x10: pictures a second, ?, width, height, both in mm */
  UI_IMPORT = 0xBF124, UI_AT = 0x730E8, SCREENS_AT = 0xA24FC,      /* where it has the address of dipo_command_request_ui; that in DipoClient.dll; -> that one's list of screens */
  SESSION = 0xD0390,                                   /* 3, 4: an iPhone is connected with CarPlay */
  ASK_KIND = 0xD0398,                                  /* what to open on the phone; 0: what was open last */
  SCREEN = 0xD03A8,                                    /* -> +0x1C: whose the screen is, see OWNER_ */
  INPUT = 0xD03AC,                                     /* -> +8: the touch thread; +0xC: x, y, w, h of the picture; +0x38: touches are wanted */
  ASK = 0xD03B9, ASK_NOT = 0xD03BC, STREAM = 0xD03ED   /* bytes: ask the phone for its screen; but do not; a picture stream runs */
};
enum { SAID_CAMERA, SAID_CALL, SAID_MEDIA, SAID_CARPLAY, SAID_OFF, SAID_POPUP, SAID_OTHER };
enum { OWNER_CAR = 0, OWNER_PHONE = 3 };               /* 1, 2: lent to the car; 4: the phone's for a while */

static HANDLE dipo;
static u32 dipo_id;
static HANDLE (*open_process)(DWORD, BOOL, DWORD);
static BOOL (*read_memory)(HANDLE, const void *, void *, DWORD, DWORD *), (*write_memory)(HANDLE, void *, const void *, DWORD, DWORD *);

static int peek(u32 at, void *to, u32 n)
{
  DWORD got = 0;
  return read_memory(dipo, (const void *)at, to, n, &got) && got == n;
}
static u32 word(u32 at) { u32 v = 0; return peek(at, &v, 4) ? v : 0; }
static int poke(u32 at, const void *from, u32 n)
{
  DWORD put = 0;
  if (write_memory(dipo, (void *)at, from, n, &put) && put == n) return 1;
  LOGE("[car] writing %u bytes at %x failed, error %u", n, at, GetLastError());
  return 0;
}
static int poke_word(u32 at, u32 v) { return poke(at, &v, 4); }

typedef struct { DWORD size, usage, id, heap, module, threads, parent; LONG priority; DWORD flags; wchar_t exe[260]; DWORD base, key; } process_entry;

/* which programs run: gives DiPO.exe's number, and tells the log who has come and gone */
static u32 programs(void)
{
  static HANDLE (*snapshot)(DWORD, DWORD);
  static BOOL (*done)(HANDLE), (*first)(HANDLE, void *), (*next)(HANDLE, void *);
  static process_entry p;
  static struct { u32 id; int there; wchar_t exe[32]; } have[96];
  static int n, before;
  static const wchar_t name[] = L"dipo.exe";
  u32 id = 0;
  int i;
  if (!snapshot) {
    HANDLE t = dll_load("toolhelp.dll"), core = dll_load("coredll.dll");
    open_process = dll_function(core, "OpenProcess"); read_memory = dll_function(core, "ReadProcessMemory"); write_memory = dll_function(core, "WriteProcessMemory");
    done = dll_function(t, "CloseToolhelp32Snapshot"); first = dll_function(t, "Process32First"); next = dll_function(t, "Process32Next");
    snapshot = dll_function(t, "CreateToolhelp32Snapshot");
  }
  if (!snapshot || !done || !first || !next || !open_process || !read_memory || !write_memory) return 0;
  HANDLE h = snapshot(2 | 0x40000000, 0);              /* programs, without their heaps */
  if (h == INVALID_HANDLE_VALUE) return 0;
  for (i = 0; i < n; i++) have[i].there = 0;
  p.size = sizeof p;
  for (int ok = first(h, &p); ok; ok = next(h, &p)) {
    for (i = 0; name[i] && (p.exe[i] | 32) == (name[i] | 32); i++) ;
    if (!name[i] && !p.exe[i]) id = p.id;
    for (i = 0; i < n && have[i].id != p.id; i++) ;
    if (i == 96) continue;
    if (i == n) {
      n++; have[i].id = p.id;
      for (int k = 0; k < 32; k++) if (!(have[i].exe[k] = k < 31 ? p.exe[k] : 0)) break;
      if (before) LOG("[unit] %S has started", have[i].exe);
    }
    have[i].there = 1;
  }
  done(h);
  for (i = 0; i < n; ) if (have[i].there) i++; else { LOG("[unit] %S has ended", have[i].exe); have[i] = have[--n]; }
  before = 1;
  return id;
}

static int known(void)
{
  static u32 part[1024];
  u32 sum = 0x811C9DC5u;
  for (u32 at = CODE; at < CODE + CODE_BYTES; at += sizeof part) {
    if (!peek(at, part, sizeof part)) { LOGE("[car] DiPO.exe cannot be read at %x, error %u", at, GetLastError()); return LINK_CLOSED; }
    for (int i = 0; i < 1024; i++) sum = (sum ^ part[i]) * 0x01000193u;
  }
  if (sum == CODE_SUM) return LINK_READY;
  LOGE("[car] this DiPO.exe is another one: %x. Nothing is changed", sum);
  return LINK_OTHER;
}

/* ---- the call that the menu makes. The menu's programs call each other through shared memory: a number of the function and its
 * arguments go into the callee's queue, and two events are set: one for a callee that is in a call already, one that wakes it. After the
 * answer it waits, without a limit, for the first event once more, and does nothing else until then: no iPhone, no touches, no menu.
 * Shared memory of theirs has its size in front, 4 bytes. ---- */
typedef struct { u32 bytes, room, put, got, state, data[4]; } queue;
enum { QUEUE_ROOM = 0x10400, FREE = 0, CALLED = 1, DONE = 4 };      /* 2: it runs, 3: its answer did not fit */
static volatile queue *calls;
static HANDLE calls_lock, calls_event, calls_wake;

static void *shared(const wchar_t *name)               /* only if it is there already */
{
  HANDLE h = CreateFileMappingW(INVALID_HANDLE_VALUE, 0, PAGE_READWRITE, 0, 0x100, name);
  if (h && GetLastError() != 183) { CloseHandle(h); h = 0; }
  void *p = h ? MapViewOfFile(h, 2, 0, 0, 0) : 0;
  if (!p) LOGE("[car] there is no shared memory %S", name);
  return p;
}

static int find_calls(void)
{
  static wchar_t w[80];
  const u8 *list = shared(L"UI_FUNCDB_SHAREDINFO_MEMORY");
  if (!list) return 0;
  list += 4;
  int n = *(const int *)(list + 0x80), i, mine = -1;
  for (i = 0; i < n && i < 40; i++) {
    u32 id = *(const u32 *)(list + 0x2888 + 4 * i);
    if (id == dipo_id) mine = i;
  }
  if (mine >= 0) {
    const wchar_t *wake = (const wchar_t *)(list + 0x1488 + 128 * mine);
    LOG("[car] called as %d: %S, woken by %S", mine, (const wchar_t *)(list + 0x88 + 128 * mine), wake);
    calls_wake = CreateEventW(0, 0, 0, wake);
  }
  UnmapViewOfFile(list - 4);
  if (mine < 0) { LOGE("[car] DiPO.exe is not among the %d programs that can be called", n); return 0; }
  wsprintfW(w, L"UI_FUNCDB_QUEUE_FUNCTION_%02d", mine);
  volatile queue *q = shared(w);
  if (!q) return 0;
  if (q->room != QUEUE_ROOM) { LOGE("[car] its queue has another form: %x %x", q->bytes, q->room); return 0; }
  wsprintfW(w, L"UI_FUNCDB_QUEUE_SYNC_FUNCTION_%02d", mine);
  calls_lock = CreateMutexW(0, 0, w);
  wsprintfW(w, L"UI_FUNCDB_SERVER_FUNCWAIT_%02d", mine);
  calls_event = CreateEventW(0, 0, 0, w);
  if (!calls_lock || !calls_event || !calls_wake) return 0;
  calls = q;
  return 1;
}

/* function 0: what is on the screen now. The menu fills the queue without its lock, so one that has just changed is left alone. */
static int say(u32 what)
{
  if (!calls && !find_calls()) return 0;
  for (int i = 0; i < 100; i++) {
    u32 put = calls->put, state = calls->state;
    Sleep(5);
    if (state != FREE || calls->state != FREE || calls->put != put || WaitForSingleObject(calls_lock, 200)) continue;
    int ours = calls->state == FREE && calls->put == put;
    if (ours) {
      calls->got = 0; calls->data[0] = 0; calls->data[1] = what; calls->put = 8;
      __sync_synchronize();
      calls->state = CALLED;
      SetEvent(calls_event); SetEvent(calls_wake);
    }
    ReleaseMutex(calls_lock);
    if (!ours) continue;
    u32 t = GetTickCount();
    while (calls->state < 3 && GetTickCount() - t < 2000) Sleep(1);
    state = calls->state;
    WaitForSingleObject(calls_lock, 1000);             /* it has the lock until it has cleared the event for the wait after its answer */
    calls->state = FREE;
    ReleaseMutex(calls_lock);
    SetEvent(calls_event);
    if (state == DONE) LOG("[car] said that %u is on the screen, done after %u ms", what, GetTickCount() - t);
    else LOGE("[car] said that %u is on the screen, but no answer: %u", what, state);
    return state == DONE;
  }
  LOGE("[car] its queue does not get free: %u", calls->state);
  return 0;
}

/* ---- what is going on in DiPO.exe ---- */
enum { RATE = 60 };                                    /* pictures a second */
static struct { u32 settings, told, screen, input, session, status, owner, stream; } is;
static const u32 unit_size[6] = { 748, 480, 134, 86, 8, 60 }, our_size[6] = { FULL_W, FULL_H, 134, 153, 8, 60 };      /* 748 pixels are 134 mm */


/* The first iPhone after the unit's start is told the size in the settings, which is then noted down for all that follow. From then on the
 * settings only scale touches, so they have to be what the connected iPhone has.
 * The unit makes a client with a screen of its own for each connection, but its library keeps all of them in a list and tells every iPhone
 * about the first. So that is the one to change: the client's own is another from the second connection on. */
static u32 told_screen(u32 client)
{
  u32 lib = word(UI_IMPORT) - UI_AT, list = lib & 0xFFF ? 0 : word(lib + SCREENS_AT), first = 0;
  if (list && (word(list) & 0xFFFF) == 0x0156 && word(list + 0x1C)) first = word(word(list + 0x20));      /* a list: its kind, how many, them */
  return first ? first : client ? word(client + 0x2C) : 0;
}
static int holds;                                      /* the size that was set last, 1: ours, -1: the unit's. Another app that ends may put back the unit's: then it is set again */
static int size_in(const u32 *v, int n)                /* 1: ours, also with the 30 a second that 0.13.0 may have left there, 0: the unit's, -1: neither */
{
  return !memcmp(v, our_size, 4u * (u32)(n < 5 ? n : 5)) ? 1 : !memcmp(v, unit_size, 4u * (u32)n) ? 0 : -1;
}
static int set_settings(int ours)
{
  const u32 *to = ours ? our_size : unit_size;
  LOG("[car] picture size in the settings: %ux%u", to[0], to[1]);
  return poke(is.settings, to, 5 * 4) && poke_word(is.settings + 20, RATE);
}
static int set_told(int ours)
{
  const u32 *to = ours ? our_size : unit_size;
  LOG("[car] the next iPhone is told %ux%u", to[0], to[1]);
  return poke(is.told + 0x18, to, 16) && poke_word(is.told + 0x10, RATE);
}

static int sizes(void)                                 /* does what the page has asked for; gives carplay_size, or -1: out of reach */
{
  u32 v[6], t[4];
  int wish = new_size ? new_size : holds, alone = is.session <= 1 || !is.told;      /* no iPhone, or none has been told a size yet, though the first may be connecting */
  if (!is.settings || !peek(is.settings, v, sizeof v)) return 0;
  int has = size_in(v, 6), next = is.told && peek(is.told + 0x18, t, sizeof t) ? size_in(t, 4) : has;      /* this iPhone, the next one */
  /* Out of full view and no iPhone there: one that connects now gets the unit's own page, whose decoder fails with the large size (green, or
   * nothing at all). So it is told the unit's size until full view is back. Not before the first full view: the car has just started the app. */
  int away = !new_size && holds > 0 && was_full && !full && (is.session <= 1 || !next);      /* once it is the unit's, also while one connects */
  if (away) wish = -1;
  if (has < 0 || next < 0) {
    if (!new_size) return 0;
    LOGE("[car] not the size that was expected, left alone: %ux%u, %ux%u mm, %x, %u a second; next %d", v[0], v[1], v[2], v[3], v[4], v[5], next);
    return -1;
  }
  if (wish) {
    if (is.told && next != (wish > 0) && !set_told(wish > 0)) return -1;
    if (is.told || is.session <= 1) { if (!away) holds = wish; new_size = 0; }      /* or the first iPhone is just connecting: once more when it is noted down */
    next = wish > 0;
  }
  if (is.told && next && word(is.told + 0x10) != RATE) { LOG("[car] the next iPhone is told %u pictures a second", RATE); if (!poke_word(is.told + 0x10, RATE)) return -1; }
  if (alone && has && next && v[5] != RATE && !poke_word(is.settings + 20, RATE)) return -1;
  int to = alone ? next : carplay_w != FULL_W ? has : carplay_h == FULL_H ? 1 : carplay_h == (int)unit_size[1] ? 0 : has;
  if (to != has && !set_settings(to)) return -1;
  return to ? next ? 2 : 3 : next ? 1 : 0;
}

/* ---- the unit's player: its decoder is set up for 748 x 480. See guard() ---- */
enum { ALL, FIRST, NONE };                             /* what it gets of the stream: all; to be seen by the first picture; nothing */
static volatile int player_gets;
static const volatile u32 *guarded;                    /* once the guard runs: how much is in the ring */

volatile int carplay_busy;                             /* the menu shows the camera, a call or a message, or the screen is off */
volatile int carplay_camera;                           /* it shows the camera */
static int heard;                                      /* the menu has said something else before: 0, the camera's word, is also what stands there at first */

static int look(void)                                  /* 0: DiPO.exe is not there any more */
{
  static u32 told[4] = { 99, 99, 99, 99 };
  u32 client;
  u8 stream = 0;
  if (!peek(CLIENT, &client, 4)) return 0;
  is.settings = client ? word(client + 0x3C) : 0; is.told = told_screen(client);
  if (is.settings) is.settings += 0x60;
  is.screen = word(SCREEN); is.input = word(INPUT);
  is.session = word(SESSION); is.status = word(STATUS); carplay_busy = is.status != SAID_MEDIA && is.status != SAID_CARPLAY && is.status < SAID_OTHER; heard |= is.status != SAID_CAMERA; carplay_camera = heard && is.status == SAID_CAMERA; is.owner = is.screen ? word(is.screen + 0x1C) : 0;
  peek(STREAM, &stream, 1); is.stream = stream;
  if (guarded && !is.stream && (player_gets == ALL || !*guarded)) player_gets = FIRST;
  if (told[0] != is.session || told[1] != is.status || told[2] != is.owner || told[3] != is.stream)
    LOG("[car] iPhone %u, on the screen %u, owner %u, stream %u", told[0] = is.session, told[1] = is.status, told[2] = is.owner, told[3] = is.stream);
  int phone = is.session == 3 || is.session == 4;
  static int refused;                                  /* then the page says that it is out of reach */
  int size = refused ? 0 : sizes();
  if (size < 0) refused = 1;
  if (refused) size = new_size = 0;
  carplay_size = size;
  carplay_link = refused ? LINK_CLOSED : phone ? LINK_PHONE : LINK_READY;
  return 1;
}

/* ---- the picture's place, for touches ---- */
static u32 area_was[4];
static void place_touches(const u32 *a)
{
  u32 v[4], thread = word(is.input + 8);
  if (is.input && peek(is.input + 0xC, v, 16) && memcmp(v, a, 16)) {
    if (!area_was[2]) memcpy(area_was, v, 16);
    LOG("[car] touches: from %u,%u %ux%u to %u,%u %ux%u", v[0], v[1], v[2], v[3], a[0], a[1], a[2], a[3]);
    poke(is.input + 0xC, a, 16);
  }
  if (thread && peek(thread + 0xF0, v, 16) && memcmp(v, a, 16)) poke(thread + 0xF0, a, 16);
}

/* ---- taking the screen for the phone, and giving it back ---- */
static int taken;
static const u8 no = 0;
static u32 said;                                       /* what the menu itself said last */

static int wait_status(u32 v)                          /* a call is only noted down; its one thread for all of this comes to it later */
{
  u32 t = GetTickCount();
  for (; GetTickCount() - t < 3000; Sleep(5)) if (word(STATUS) == v) { LOG("[car] %u taken in after %u ms", v, GetTickCount() - t); return 1; }
  LOGE("[car] %u is not taken in", v);
  return 0;
}

/* As the screen is already noted as the phone's, DiPO.exe asks the phone but does not ask the menu to switch to its own CarPlay page,
 * which would end this one. Then its note of what the menu said is put back, so that the menu's next word counts as news. */
static int take(void)
{
  static const u8 yes = 1;
  said = is.status;
  LOG("[car] asking the phone for its screen; the menu said %u", said);
  if (!is.screen || !poke_word(is.screen + 0x1C, OWNER_PHONE)) return 0;
  if (!poke_word(ASK_KIND, 0) || !poke(ASK_NOT, &no, 1) || !poke(ASK, &yes, 1) || !say(SAID_CARPLAY)) { poke(ASK, &no, 1); poke_word(is.screen + 0x1C, is.owner); return 0; }
  taken = 1;
  if (!wait_status(SAID_CARPLAY)) return 0;
  poke_word(STATUS, said);
  is.status = said;
  return 1;
}

static void give_back(void)
{
  if (!taken) return;
  taken = 0;
  is.status = word(STATUS); is.owner = word(is.screen + 0x1C);
  LOG("[car] giving the screen back; the menu said %u, owner %u", is.status, is.owner);
  if (is.status != said || said == SAID_CARPLAY) return;      /* the menu has done it, or its own CarPlay page may be what comes now */
  poke(ASK, &no, 1);                                   /* if it has not asked yet, it must not: the phone's answer would bring up the unit's own CarPlay */
  if (is.owner >= OWNER_PHONE && poke_word(STATUS, SAID_CARPLAY)) {
    if (say(SAID_OTHER) && wait_status(SAID_OTHER)) poke_word(STATUS, said);
  }
}

/* ---- the ring. A record is its length, the data, and zeros up to a multiple of 4; it goes on at the start of the data where it does not
 * fit. Each picture is two records: 8 bytes of time, then H.264. The writer moves `put` on after the length and after the data. */
#define RING 0x70800u
typedef struct { u32 magic, put, got, used, readers, stop; u8 data[RING]; } ring_map;      /* stop: the reader is to end, once it is empty */
static volatile ring_map *ring;
static HANDLE ring_lock, ring_event;
static u8 *picture;
static u32 at, seen, was_behind;                       /* where we are; `put` a round ago: what is before it has surely arrived in memory */
static u32 first_seen, got_before, got_moved;
static int begun, need_key, lost;
static struct { u32 pictures, bytes, keys, most, freed; } count;
static u32 came;                                       /* when the last picture did */
static h264_sps stream_is;

/* The unit's player is set up for 748 x 480 and its decoder fails with anything larger. So larger pictures are taken out before it sees them,
 * and it goes on waiting for its first one, as it does while nothing moves on the phone. Of the threads that wait for the ring's event only the
 * most urgent one is woken: this one. Two signals are not for it and are given back: "stop", for which the player is waited for, and pictures of
 * the unit's own size. read_ring() finds the pictures all the same, as it goes by `put` only. This runs from an iPhone's connection on, as the
 * unit's own CarPlay page may be the one that asks for the pictures. */
static struct { u32 hidden, slipped; } gate;

static int first_is_large(void)                        /* at `got`: 8 bytes of time with their length, a picture's length, its first unit's length, that unit */
{
  u8 b[64];
  h264_sps s;
  for (u32 i = 0; i < sizeof b; i++) b[i] = ring->data[(ring->got + 16 + i) % RING];
  u32 n = (u32)b[0] << 24 | b[1] << 16 | b[2] << 8 | b[3];
  return h264_read_sps(&s, b + 4, n < 60 ? n : 60) && (s.width > (int)unit_size[0] || s.height > (int)unit_size[1]);
}

static DWORD guard(void *unused)
{
  u32 left = 0;                                        /* where `got` was put last */
  (void)unused;
  touch_stack(2);
  for (;;) {
    if (player_gets == ALL) { Sleep(20); continue; }
    DWORD r = WaitForSingleObject(ring_event, 100);
    if (r && r != 258) { LOGE("[ring] its event cannot be waited for: %x", r); player_gets = ALL; continue; }
    r = WaitForSingleObject(ring_lock, 1000);
    if (r && r != 0x80) continue;                      /* 0x80: ours, though another program ended with it */
    if (ring->used) {
      if (player_gets == FIRST) player_gets = !ring->stop && first_is_large() ? NONE : ALL;
      if (player_gets == NONE && ring->got != left) gate.slipped++;
      if (player_gets == NONE && *(volatile u32 *)(ring->data + ring->got % RING) == 8) { ring->got = ring->put; ring->used = 0; gate.hidden++; }
    }
    left = ring->got;
    int others = ring->used || ring->stop;
    if (others) SetEvent(ring_event);
    ReleaseMutex(ring_lock);
    if (others) Sleep(10);                             /* so that it is the other one that waits now */
  }
  return 0;
}

static int open_ring(void)
{
  if (!ring) {
    volatile ring_map *r = shared(L"DIPOQUEUEMEM");
    if (!r) return 0;
    if (r->magic != 0x11435612) { LOGE("[ring] another form: %x", r->magic); return 0; }
    ring_lock = CreateMutexW(0, 0, L"DIPOQUEUELOCK"); ring_event = CreateEventW(0, 0, 0, L"DIPOQUEUEEVENT");
    if (!(picture = ihu_alloc(RING)) || !ring_lock || !ring_event) return 0;
    ring = r;
    if (thread_start("guard", guard, 0, 0, 100)) guarded = &r->used;
  }
  at = seen = ring->put; was_behind = 0;
  got_before = ring->got; got_moved = GetTickCount();
  begun = 0; first_seen = 0; need_key = 1; lost = 0;
  LOG("[ring] open: put %u, got %u, used %u, %u open it", ring->put, ring->got, ring->used, ring->readers);
  return 1;
}

/* The phone sends each unit with its length in front, 4 bytes, the highest first. The decoder wants start codes, which are as long. */
void set_start_codes(u8 *p, u32 n)
{
  static const u8 code[4] = { 0, 0, 0, 1 };
  u32 i, k;
#define UNIT_BYTES (k = (u32)p[i] << 24 | p[i + 1] << 16 | p[i + 2] << 8 | p[i + 3])
  for (i = 0; n - i > 4 && UNIT_BYTES && k <= n - i - 4; i += 4 + k) ;
  if (i != n) return;                                  /* those are no lengths */
  for (i = 0; i < n; i += 4 + k) { UNIT_BYTES; memcpy(p + i, code, 4); }
}

static void show_picture(u32 n, u32 now)
{
  static int odd;
  h264_info i;
  set_start_codes(picture, n);
  h264_look(&i, picture, n);
  if (!i.starts || i.bad) { if (odd++ < 5) { char h[80]; LOGE("[ring] %u bytes that are no H.264: %s", n, hex_text(h, sizeof h, picture, n, 16)); } return; }
  count.pictures++; count.bytes += n; came = now;
  if (n > count.most) count.most = n;
  if (i.sps) {
    h264_sps s;
    char h[200];
    LOG("[ring] settings in %u bytes, units %x: %s", n, i.types, hex_text(h, sizeof h, i.sps, i.sps_bytes, 40));
    if (!h264_read_sps(&s, i.sps, i.sps_bytes) || s.width > FULL_W || s.height > FULL_H) { LOGE("[ring] a picture of %dx%d cannot be shown", s.width, s.height); return; }
    if (s.width != stream_is.width || s.height != stream_is.height || !carplay_w) {
      stream_is = s;
      LOG("[ring] the phone sends %dx%d, profile %d, level %d", s.width, s.height, s.profile, s.level);
      video_start((s.width + 15) & ~15, (s.height + 15) & ~15, 0, 0, s.width, s.height);      /* whole blocks, of which the last ones are cut off */
      carplay_x = FULL_X + (FULL_W - s.width) / 2; carplay_y = FULL_Y + (FULL_H - s.height) / 2; carplay_h = s.height; carplay_w = s.width;
    }
    need_key = 0;
    if (s.width > (int)unit_size[0] || s.height > (int)unit_size[1]) player_gets = NONE;      /* also where the stream ran before this program did */
  }
  if (i.types & 1 << 5) count.keys++;
  if (need_key) return;                                /* nothing to begin with yet */
  video_push(picture, n, now, i.body == ~0u);          /* settings alone go in front of the next picture */
}

static void read_ring(u32 now)
{
  u32 end = seen, behind = (ring->put - at + RING) % RING;
  seen = ring->put;
  __sync_synchronize();
  if (behind < was_behind) { LOGE("[ring] overtaken by the writer"); at = seen; was_behind = 0; lost = 1; return; }
  if (ring->got != got_before || !ring->used) { got_before = ring->got; got_moved = now; if (first_seen) begun = 1; }
  if (!begun) {                                        /* the unit's player goes first: it gets its decoder before we ask for one */
    was_behind = behind;
    if (behind && !first_seen) { first_seen = now; got_moved = now; LOG("[ring] something comes"); }
    if (!first_seen || now - first_seen < 2000) return;
    LOG("[ring] the unit's player has taken nothing for two seconds");
    begun = 1;
  }
  while (video_room() > 1) {
    if (at == RING && end != RING) at = 0;
    if (at == end || at + 4 == end) break;             /* nothing, or only its length */
    u32 n = *(volatile u32 *)(ring->data + at), from = at + 4, part = RING - from;
    if (!n || n > RING - 8) { LOGE("[ring] a length of %x at %u", n, at); at = seen; lost = 1; break; }
    if (n < part) part = n;
    copy_fast(picture, (const void *)(ring->data + from), part);
    copy_fast(picture + part, (const void *)ring->data, n - part);
    u32 next = part < n ? ((n + 3) & ~3u) - part : from + ((n + 3) & ~3u);
    if ((ring->put - at + RING) % RING < behind) { LOGE("[ring] overtaken by the writer while reading"); at = ring->put; lost = 1; break; }
    behind = (ring->put - next + RING) % RING;
    at = next;
    if (n != 8) show_picture(n, now);
  }
  was_behind = (ring->put - at + RING) % RING;
  if (ring->used > RING / 2 && now - got_moved > 1000 && was_behind < RING / 4 && !WaitForSingleObject(ring_lock, 20)) {
    ring->got = ring->put; ring->used = 0;             /* the unit's player does not read: the writer would wait for it, half a second for each picture */
    SetEvent(ring_event);
    ReleaseMutex(ring_lock);
    if (!count.freed++) LOG("[ring] the unit's player does not read any more: the ring is emptied for it");
    got_moved = now;
  }
}

static u32 free_memory(void)                           /* in MB, of the whole unit */
{
  static void (*status)(u32 *);
  u32 m[8] = { sizeof m };
  if (!status) status = dll_function(dll_load("coredll.dll"), "GlobalMemoryStatus");
  if (status) status(m);
  return m[3] >> 20;
}

/* ---- the size is remembered: data\\full is there once the full size was chosen. It is then set as soon as the unit has started the app, as
 * the iPhone connects at about the same time. data\\full-try is there for the first minute of that: if a start finds it, the last one ended
 * badly, and this one leaves the size alone. ---- */
enum { SETTLE_MS = 60000 };
static u32 trying;                                     /* since when; 0: not */
static const wchar_t *kept(const wchar_t *name) { static wchar_t w[8][300]; static int n; int i = __sync_fetch_and_add(&n, 1) & 7; wsprintfW(w[i], L"%s%s", g_data, name); return w[i]; }      /* from several threads */
static int there(const wchar_t *name) { return GetFileAttributesW(kept(name)) != 0xFFFFFFFFu; }
static int leave_mark(const wchar_t *name)
{
  HANDLE h = CreateFileW(kept(name), GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if (h == INVALID_HANDLE_VALUE) { LOGE("[car] %S cannot be written, error %u", name, GetLastError()); return 0; }
  CloseHandle(h);
  return 1;
}
volatile int look_state;
static const wchar_t *const LOOK[2] = { L"look-light", L"look-dark" };
void look_set(int look) { for (int i = 0; i < 2; i++) if (look == i + 1) leave_mark(LOOK[i]); else DeleteFileW(kept(LOOK[i])); look_state = look; }
int has_mark(const wchar_t *name) { return there(name); }
void keep_mark(const wchar_t *name, int on) { if (on) leave_mark(name); else DeleteFileW(kept(name)); }
enum { ACCENTS = 5 };
volatile int accent_state;
static const wchar_t *const ACCENT[ACCENTS] = { 0, L"accent-1", L"accent-2", L"accent-3", L"accent-4" };
void accent_set(int which) { for (int i = 1; i < ACCENTS; i++) keep_mark(ACCENT[i], which == i); accent_state = which < ACCENTS ? which : 0; }
static void choices_remembered(void)
{
  look_state = there(LOOK[0]) ? 1 : there(LOOK[1]) ? 2 : 0;
  for (int i = 1; i < ACCENTS; i++) if (there(ACCENT[i])) accent_state = i;
}
static void remembered(void)
{
  if (!there(L"full")) return;
  if (there(L"full-try")) { LOG("[car] the last start ended within a minute, so the size is left alone this time"); DeleteFileW(kept(L"full-try")); return; }
  if (!leave_mark(L"full-try")) return;
  trying = GetTickCount() | 1;                         /* perhaps one ahead of the clock */
  new_size = 1;
  LOG("[car] the full size was chosen before");
}

/* ---- the thread that does all this ---- */
static void end_live(int how)
{
  LOG("[car] end (%d): %u pictures, %u key pictures, %u kB, the largest %u bytes, emptied %u times; decoded %u, drawn %u", how, count.pictures, count.keys, count.bytes >> 10, count.most, count.freed, video_pictures, screen_drawn);
  if (gate.hidden) LOG("[ring] the unit's player: %u pictures kept from it, %u times it was faster", gate.hidden, gate.slipped);
  gate.hidden = gate.slipped = 0;
  give_back();
  if (area_was[2]) place_touches(area_was);
  video_stop();
  carplay_w = 0; memset(&stream_is, 0, sizeof stream_is); memset(&count, 0, sizeof count);
  carplay_live = how;
}

/* how many pictures a second come, are decoded and are drawn, every five seconds: whether the decoder and the screen keep up */
static void speed(u32 now)
{
  static u32 from, came_then, decoded_then, drawn_then;
  static int least;
  int room = video_room();
  u32 t = now - from;
  if (!from || t > 8000 || count.pictures < came_then) { from = now | 1; came_then = count.pictures; decoded_then = video_pictures; drawn_then = screen_drawn; least = room; return; }
  if (room < least) least = room;
  if (t < 5000) return;
  LOG("[speed] a second: %u came, %u decoded, %u drawn; the decoder's queue had at least %d places free", (count.pictures - came_then) * 1000 / t, (video_pictures - decoded_then) * 1000 / t, (screen_drawn - drawn_then) * 1000 / t, least);
  from = now | 1; came_then = count.pictures; decoded_then = video_pictures; drawn_then = screen_drawn; least = room;
}

static DWORD worker(void *unused)
{
  u32 looked = 0, listed = 0, changed = 0, since = 0, tries = 0, decoded = 0, decoded_at = 0, given = 0, reported = 0;
  int ready = 0, state = 0, lent = 0;                  /* lent: the menu took the screen from our picture */
  (void)unused;
  touch_stack(8);
  for (;; Sleep(ready ? 4 : 100)) {
    u32 now = GetTickCount();
    if (trying && (ending || (int)(now - trying) > SETTLE_MS)) { trying = 0; DeleteFileW(kept(L"full-try")); }
    if (ending) {                                      /* the unit's own CarPlay page comes next, perhaps: it needs the unit's size */
      if (ready && carplay_size && look()) { if (is.told) set_told(0); set_settings(0); }
      ending = 2;
      if (state) end_live(LIVE_NO);
      return 0;
    }
    if (ready && now - listed > 2000) { listed = now; programs(); }
    int go = wanted && full;
    if (now - looked >= (state || lent || go || !ready ? 40u : 250u)) {      /* go: an iPhone that connects is to be met before the menu opens its own page */
      looked = now;
      static u32 searched;
      if (!ready) {
        if (searched && now - searched < 2000) continue;
        searched = now | 1;
        if (carplay_link < 0 || !(dipo_id = programs())) continue;
        dipo = open_process(0, 0, dipo_id);
        if (!dipo) dipo = open_process(0x1F0FFF, 0, dipo_id);
        LOG("[car] DiPO.exe is process %x, handle %x, error %u", dipo_id, (u32)dipo, dipo ? 0 : GetLastError());
        carplay_link = dipo ? known() : LINK_CLOSED;
        ready = carplay_link > 0;
        continue;
      }
      if (!look()) {
        LOGE("[car] DiPO.exe has ended");
        calls = 0; taken = 0; ready = 0; carplay_busy = carplay_camera = heard = 0; area_was[2] = 0; player_gets = ALL; carplay_link = LINK_NONE; carplay_size = holds = 0;      /* its handle stays open: the other thread may be using it */
        if (state) { state = 0; end_live(LIVE_NO); }
        continue;
      }
    }
    if (!ready) continue;
    static int opened;
    if (!opened && carplay_link == LINK_PHONE) { opened = 1; open_ring(); }
    /* After the camera or a call the menu says "CarPlay" where the phone's sound plays. DiPO.exe then lets the phone have its screen again
     * without being asked, and as it notes the screen as the car's, it would make the menu open its own CarPlay page, which ends this one and
     * stays black. So it is noted as the phone's, as in take(), and the new stream, which begins with a key picture, is simply shown. This
     * also where the camera has pushed the app aside: it comes back (shell.cpp, comeBack). */
    if (lent && !taken && is.status == SAID_CARPLAY && is.owner == OWNER_CAR && is.screen && poke_word(is.screen + 0x1C, OWNER_PHONE)) {
      LOG("[car] the phone gets its screen back by itself: noted before the menu is asked for its own page");
      is.owner = OWNER_PHONE;
    }
    if (!state) {
      if (!carplay_busy && is.status != SAID_CARPLAY) lent = 0;
      if (!go) { if (carplay_live > 0) carplay_live = LIVE_NO; continue; }
      if (carplay_link != LINK_PHONE) continue;
      LOG("[car] CarPlay is to be shown; size %d", carplay_size);
      tries = 0; changed = now - 1000; taken = 0;
      carplay_live = LIVE_ASKED;
      if (!open_ring()) { wanted = 0; end_live(LIVE_NO_RING); continue; }
      state = 1;
    }
    if (!go || carplay_link != LINK_PHONE) { LOG("[car] %s", !wanted ? "stopped" : !full ? "not in full view any more" : "the iPhone is gone"); state = 0; end_live(LIVE_NO); continue; }

    if (taken && is.status != said) {                  /* the menu shows something else: a call, the camera, a message. It has taken the screen back itself */
      LOG("[car] the menu now says %u, it said %u", is.status, said);
      taken = 0; tries = 0; changed = now; lent = lent || carplay_busy;
    }
    if (!taken && lent && is.status == SAID_CARPLAY && is.owner == OWNER_PHONE && is.stream && !need_key && !lost) {      /* see above */
      LOG("[car] the picture is here again");
      taken = 1; said = SAID_CARPLAY; since = now; decoded = video_pictures; decoded_at = now; given = count.pictures;
    }
    /* if the menu said "CarPlay" last and this page is there all the same for three seconds, that is out of date */
    if (!taken && (is.status == SAID_MEDIA || is.status == SAID_OTHER ? now - changed > 500 : is.status == SAID_CARPLAY && now - changed > 3000)) {
      if (is.status == SAID_CARPLAY && is.stream && is.owner >= OWNER_PHONE) {      /* a stream whose beginning is gone: it has to end first */
        LOG("[car] the phone sends already: from the beginning, please");
        lent = 0; changed = now;
        if (tries++ < 3 && say(SAID_OTHER) && wait_status(SAID_OTHER)) continue;
      }
      if (tries++ >= 3 || !take()) { LOGE("[car] given up after %u tries", tries); int how = tries > 3 ? LIVE_NO_PICTURE : LIVE_NO_ANSWER; wanted = 0; state = 0; end_live(how); continue; }
      since = decoded_at = GetTickCount(); decoded = video_pictures; need_key = 1; lost = 0; given = count.pictures;
      continue;
    }
    if (is.status == SAID_CAMERA || is.status == SAID_CALL) changed = now;      /* half a second after it ends */
    read_ring(now);
    if (!taken) continue;
    speed(now);

    if (video_pictures != decoded) { decoded = video_pictures; decoded_at = now; given = count.pictures; carplay_live = LIVE_YES; if (now - since > 5000) tries = 0; }
    if (carplay_w) {
      const u32 a[4] = { (u32)carplay_x, (u32)carplay_y, (u32)carplay_w, (u32)carplay_h };
      if (looked == now) { place_touches(a); if (is.input && !word(is.input + 0x38)) poke_word(is.input + 0x38, 1); }
    }
    if (now - reported > (now - since < 20000 ? 1000u : 10000u)) {
      reported = now;
      LOGD("[ring] %u pictures, %u kB, the largest %u; decoded %u, drawn %u; used %u, %u kept from the unit's player; %u MB free", count.pictures, count.bytes >> 10, count.most, video_pictures, screen_drawn, ring->used, gate.hidden, free_memory());
    }
    if (video_failed) { wanted = 0; state = 0; end_live(LIVE_NO_DECODER); continue; }
    if (is.owner == OWNER_CAR && decoded_at != since && now - since > 1500) { LOG("[car] the phone has given the screen back"); wanted = 0; state = 0; end_live(LIVE_NO); continue; }
    /* it begins anew where a key picture is needed: the phone sends one only at the start */
    const char *why = lost ? "a piece is missing" : decoded_at != since && !is.stream && is.owner == OWNER_PHONE ? "the stream has ended, though nobody else wants the screen" : decoded_at == since && now - since > 12000 ? "no picture came" : count.pictures - given > 20 && now - decoded_at > 3000 ? "pictures come, but none can be decoded" : 0;
    if (why) {
      LOGE("[car] once more: %s; the last picture came %u ms ago, %u MB free", why, now - came, free_memory());
      give_back(); changed = now; carplay_w = 0; carplay_live = LIVE_ASKED;
    }
  }
  return 0;
}

/* ---- fingers. DiPO.exe gets all touches itself, keeps the last 60 of them, and passes on those of one finger: which, the menu tells it, by the
 * number of the finger and the time from when it counts. We take both from what it keeps. ---- */
typedef struct { u32 finger, time, down, x, y; } touch;

/* IPILib needs its one IPI_ExternalInterface in the process and does not look whether it is there; the Store makes it in the same way
 * (core/platform/unit_ihu.c). 0.3.1 did not, and ended at the first tap. */
static int (*finger_call(void))(BYTE, const u32 *, u32)
{
  static u32 room[512];                                /* 0x600 bytes are enough for it */
  HANDLE ipi = dll_load("IPILib.dll");
  void *(*have)(void) = dll_function(ipi, "?GetInstance@IPI_ExternalInterface@@KAPAV1@XZ");
  void (*make)(void *) = dll_function(ipi, "??_FIPI_ExternalInterface@@QAAXXZ");
  int (*name)(BYTE, const u32 *, u32) = dll_function(ipi, "?NotifyTouchEvent@IPI_DiPO@@SA?AW4IPI_RESULT@@EPAKK@Z");
  if (!have || !make || !name) return 0;
  if (!have()) make(room);
  LOG("[touch] IPILib's object: %x", (u32)have());
  return have() ? name : 0;
}

/* The times are the lowest 16 bits of the unit's clock and begin anew every 65.5 seconds: here they are made whole. 0.3.2 compared them as they
 * are, and took no touch any more after that. */
static u32 whole(u32 time) { u32 now = GetTickCount() + 1000; return now - (u16)(now - time); }
static int apart(u32 a, u32 b) { int d = (int)(a - b); return d < 0 ? -d : d; }

/* A touch is passed on when the page says that it was pressed. The unit does not tell the page of every swipe, so one that begins on the
 * picture is passed on without that; a tap is not, as it may be meant for something of the unit's over the picture. */
static DWORD fingers(void *unused)
{
  static touch t[64];
  int (*name_finger)(BYTE, const u32 *, u32) = 0;
  int done = 0, waits = 0, tried = 0;
  u32 before = 0, named_at = 0;
  (void)unused;
  touch_stack(4);
  for (;; Sleep(carplay_live == LIVE_YES ? 8 : 200)) {
    u32 k[4] = { 0 }, thread, now = GetTickCount();
    int n = 0, i, from = -1;
    if (carplay_live == LIVE_YES && !tried++) name_finger = finger_call();
    if (carplay_live != LIVE_YES || !name_finger) { waits = 0; done = presses; continue; }
    int pressed = done != presses;
    thread = word(is.input + 8);
    if (thread && peek(thread + 0x100, k, 16) && !k[0]) {
      n = (int)(k[3] - k[2]) / (int)sizeof(touch);
      if (n < 1 || n > 64 || !peek(k[2], t, (u32)n * sizeof(touch))) n = 0;
    }
    if (k[0]) { done = presses; waits = 0; continue; } /* one is being passed on, and all further ones of that number */
    for (i = n - 1; i >= 0 && t[i].finger == t[n - 1].finger && (!before || (int)(whole(t[i].time) - before) > 0); i--) {
      if (t[i].down) from = i; else if (from >= 0) break;      /* the touch before, of the same number */
    }
    if (from >= 0 && (int)(now - whole(t[from].time)) > 1500) from = -1;      /* an old one, that was not for the picture */
    int swipe = 0;
    if (from >= 0 && !pressed && now - named_at > 100) {       /* until then DiPO.exe may still have what was just passed on */
      const touch *f = &t[from];
      for (i = from + 1; i < n; i++) if (t[i].down && apart(t[i].x, f->x) + apart(t[i].y, f->y) > 24) swipe = 1;
      /* what is outside the picture is kept as "up, in its corner": this one came in from there */
      if (from && !f[-1].down && f[-1].x == (u32)carplay_x && f[-1].y == (u32)carplay_y && whole(f->time) - whole(f[-1].time) < 60) swipe = 0;
    }
    if (from < 0 || (!pressed && !swipe)) {
      if (pressed && ++waits > 50) {
        LOGD("[touch] a press that DiPO.exe does not have; %d kept, the last one %u ms ago, clock %u", n, n ? now - whole(t[n - 1].time) : 0, now);
        done = presses; waits = 0;
      }
      continue;
    }
    before = whole(t[n - 1].time); named_at = now; done = presses; waits = 0;
    /* shortcut: of a touch during which the 16 bits begin anew, what came after that and before this call is left out; matters once in thousands */
    int e = name_finger(1, &t[from].finger, t[from].time);
    LOGD("[touch] finger %u from %u at %u,%u: %d; %d kept%s", t[from].finger, t[from].time, t[from].x, t[from].y, e, n, swipe ? "; a swipe that the page was not told of" : "");
  }
  return 0;
}

void carplay_start(void) { choices_remembered(); remembered(); thread_start("carplay", worker, 0, 128 * 1024, 249); thread_start("fingers", fingers, 0, 0, 249); }
void carplay_resize(int on) { if (on) leave_mark(L"full"); else DeleteFileW(kept(L"full")); new_size = on ? 1 : -1; }
void carplay_show(int on) { if (on && carplay_live < 0) carplay_live = LIVE_NO; wanted = on; }
void carplay_full(int on) { full = on; if (on) was_full = 1; }
void carplay_press(void) { presses++; }
void carplay_end(void) { ending = 1; for (int i = 0; i < 100 && ending != 2; i++) Sleep(20); }
