/* online.c - lets the page's own questions out to the internet (qml/Online.qml), and tells it where the car is. On the window's thread.
 *
 * The page asks with Qt's XMLHttpRequest. Before that the unit has to know the site (unit.cpp), this program needs leave from
 * the unit's firewall (../web/firewall.c), and Qt needs to know who may vouch for a site (certificates.c). Only the sites below can be asked.
 *
 * The position comes from the unit's QtVictoriaIF.dll (QVICIFLocation), read out of that library: the listener's second function gets latitude and
 * longitude (or the other way round), three short numbers, eight bytes, and the satellites. Read only, and never written into the log. */
#include "unit.h"
#include "site.h"

static const char *const sites[] = { "", "api.open-meteo.com", "geocoding-api.open-meteo.com", "datacenter-web.eastmoney.com" };
int online_granted;                                       /* the site the page may ask now, 0: none */
char online_at[32];
u16 online_kept[160];                                     /* what the page wants remembered: the town, the fuel */
u16 online_chosen[160];                                   /* the owner's choices for the page */
u16 online_fuel[160];                                     /* the last fuel prices that came */
static int wanted, given;
static site_block *b;
static volatile int prepared;

static DWORD prepare(void *unused)                     /* takes a moment, so not on the window's thread */
{
  static wchar_t path[300];
  const char *why = "";
  (void)unused;
  int rules = firewall_open();
  wsprintfW(path, L"%sapp\\ca.pem", g_base);
  int n = certificates(path, &why);
  LOG("[online] the unit's firewall: %x; %d certificates %s", rules, n, why);
  STORE(prepared, 1);
  return 0;
}

void online_ask(int site)                                 /* 0: done */
{
  if (site < 0 || site >= (int)(sizeof sites / sizeof *sites)) return;
  wanted = site;
  if (!site || site != given) online_granted = 0;
  else online_granted = LOAD(b->site_told) == b->site_asked ? site : 0;
}

void online_beat(void)
{
  static int begun;
  if (!wanted) {
    if (given) unit_end();
    given = online_granted = 0;
    return;
  }
  if (!begun) { begun = 1; thread_start("internet", prepare, 0, 0, 251); }
  if (!LOAD(prepared)) return;
  if (!b) b = ihu_alloc(sizeof *b);
  if (!b) return;
  if (!given) { memset(b, 0, sizeof *b); if (!unit_start(b)) { given = online_granted = wanted; return; } }      /* it is tried all the same */
  if (given != wanted) {
    given = wanted; online_granted = 0;
    fmt(b->site, sizeof b->site, "%s", sites[given]);
    STORE(b->site_asked, b->site_asked + 1);
  }
  unit_beat();
  if (LOAD(b->site_told) == b->site_asked) online_granted = given;
}

/* ---- what the page wants remembered: 0 begins, characters, -1 ends. ---- */
static struct { const wchar_t *file; u16 *text, next[160]; int n; } notes[3] = { { L"town", online_kept, { 0 }, 0 }, { L"choices", online_chosen, { 0 }, 0 }, { L"fuel", online_fuel, { 0 }, 0 } };
static wchar_t *kept_file(int which) { static wchar_t w[300]; wsprintfW(w, L"%s%s", g_data, notes[which].file); return w; }
void online_keep(int which, int c)
{
  u16 *text = notes[which].next;
  int *n = &notes[which].n;
  if (!c) *n = 0;
  else if (c > 0) { if (*n < 159) text[(*n)++] = (u16)c; }
  else {
    DWORD got = 0;
    text[*n] = 0;
    memcpy(notes[which].text, text, sizeof notes[which].next);
    HANDLE f = CreateFileW(kept_file(which), GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if (f != INVALID_HANDLE_VALUE) { WriteFile(f, text, (DWORD)*n * 2, &got, 0); CloseHandle(f); }
    LOG("[online] the %s: %s", which == 2 ? "fuel prices" : which ? "choices" : "town", got == (DWORD)*n * 2 ? "kept" : "not kept");
  }
}
void online_start(void)
{
  for (int i = 0; i < 3; i++) {
    DWORD got = 0;
    HANDLE f = CreateFileW(kept_file(i), GENERIC_READ, FILE_SHARE_READ, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
    if (f == INVALID_HANDLE_VALUE) continue;
    if (!ReadFile(f, notes[i].text, 158 * 2, &got, 0)) got = 0;
    notes[i].text[got / 2] = 0;
    CloseHandle(f);
  }
}

/* ---- the car's position ---- */
static volatile int place[2], more[5];
static volatile u32 times;
static void nothing(void *self) { (void)self; }
static void on_place(void *self, int first, int second, int c, int d, int e, int f, const void *satellites, unsigned count)      /* on a thread of the library's */
{
  (void)self; (void)satellites;
  place[0] = first; place[1] = second;
  more[0] = c; more[1] = d; more[2] = e; more[3] = f; more[4] = (int)count;
  __atomic_fetch_add(&times, 1, __ATOMIC_RELEASE);
}
static void *const calls[] = { nothing, on_place };
static void *const *listener = calls;                  /* as a C++ object looks: a pointer to its functions */

/* Once a second. Begins when a town was chosen, as before that nobody needs it. No car has shown yet that this works: hence the mark data\where-try, made
 * before the library is asked and gone after 20 seconds. A start that finds it leaves the position alone, and the town stands for it. */
void place_beat(void)
{
  static int state;                                    /* 0: not yet, 1: asked, 2: well, -1: not to be had */
  static u32 since, told;
  static wchar_t mark[300];
  if (state < 0 || !online_kept[0]) return;
  if (!state) {
    state = -1;
    wsprintfW(mark, L"%swhere-try", g_data);
    if (GetFileAttributesW(mark) != 0xFFFFFFFFu) { LOG("[place] left alone: the program ended when it asked for the car's position"); return; }
    HANDLE f = CreateFileW(mark, GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if (f == INVALID_HANDLE_VALUE) return;
    CloseHandle(f);
    HANDLE lib = dll_load("QtVictoriaIF.dll");
    void *(*instance)(void) = dll_function(lib, "?GetInstance@QVICIFLocation@@SAPAV1@XZ");
    void (*init)(void *) = dll_function(lib, "?Initialize@QVICIFLocation@@QAAXXZ");
    int (*listen)(void *, void *) = dll_function(lib, "?SetOnEventCallback@QVICIFLocation@@QAA_NPAVAbstractQVICIFLocationCallback@@@Z");
    int (*ask)(void *, int) = dll_function(lib, "?RequestGNSSData@QVICIFLocation@@QBA_N_N@Z");
    if (!instance || !init || !listen || !ask) { DeleteFileW(mark); return; }
    void *o = instance();
    init(o);                                           /* does nothing where Qt has done it already */
    int heard = listen(o, &listener) & 0xFF, asked = heard ? ask(o, 1) & 0xFF : 0;
    LOG("[place] the car's position is asked for: %d %d", heard, asked);
    since = GetTickCount(); state = 1;
  }
  if (state == 1 && GetTickCount() - since > 20000) { DeleteFileW(mark); state = 2; LOG("[place] %u times in 20 seconds", LOAD(times)); }
  u32 n = LOAD(times);
  if (!n || (told && GetTickCount() - told < 10000)) return;
  if (!told) LOG("[place] it comes: %d, with it %x %x %x %x, %d satellites", place[0] && place[1], more[0], more[1], more[2], more[3], more[4]);
  told = GetTickCount() | 1;
  fmt(online_at, sizeof online_at, "%d %d", place[0], place[1]);
}
