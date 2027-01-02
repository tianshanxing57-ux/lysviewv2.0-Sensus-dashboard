/* unit.cpp - what the page's questions need from the unit's QtVictoriaIF.dll. Nothing here runs before one is asked.
 *
 * A site: the unit's firewall lets a connection out only when a program with a tile has registered the host with the network framework
 * (QVICIFStreamCore), one at a time. The calls and their order are written up in docs/internet.md. */
#include "view.h"
#include "site.h"

struct text { const char *p; unsigned n; };              /* QVICIF_Common_String, handed over by address */
enum { ACCEPTED = 1, START = 0, STOP = 1, NO_WORD_MS = 2000 };

static site_block *b;
static void *core;                                       /* holds a registration, or 0 */
static void *(*instance)();
static int (*set_on)(void *, void *, unsigned short), (*set_off)(void *), (*connect)(void *, text *, unsigned short, int, text *), (*control)(void *, int);
static u32 seen, since;
static volatile int word;                                /* 0: none yet, 1: granted, 2: refused */
static bool waiting;

static void nothing(void *, int, int) {}
static void on_status(void *, int status, const void *, unsigned) { if (!word) word = status ? 2 : 1; }
#define N (void *)nothing
static void *const stream_calls[] = { N, N, (void *)on_status, N };
#undef N
static void *const *stream_listener = stream_calls;     /* as a C++ object looks: a pointer to its functions */

static void release()
{
  if (core) { control(core, STOP); set_off(core); }
  core = 0; waiting = false;
}
static void answer(bool ok, const char *how)
{
  LOG("[unit] a site: %s", how);
  waiting = false;
  b->site_ok = ok;
  STORE(b->site_told, seen);
}

extern "C" int unit_start(void *block)
{
  static bool tried;
  b = (site_block *)block;
  seen = 0;
  if (!tried) {
    tried = true;
    HANDLE m = dll_load("QtVictoriaIF.dll");
    *(void **)&instance = dll_function(m, "?GetInstance@QVICIFStreamCore@@SAPAV1@XZ");
    *(void **)&set_on = dll_function(m, "?SetOnEventCallback@QVICIFStreamCore@@QAA_NPAVAbstractQVICIFStreamCoreCallback@@G@Z");
    *(void **)&set_off = dll_function(m, "?SetOffEventCallback@QVICIFStreamCore@@QAA_NXZ");
    *(void **)&connect = dll_function(m, "?RequestStreamConnection@QVICIFStreamCore@@QBA?AW4QVICIF_RES_TYPE@1@UQVICIF_Common_String@@GW4QVICIF_STREAM_TYPE@1@0@Z");
    *(void **)&control = dll_function(m, "?RequestStreamControl@QVICIFStreamCore@@QBA?AW4QVICIF_RES_TYPE@1@W4QVICIF_CONTROL_TYPE@1@@Z");
  }
  return instance && set_on && set_off && connect && control;
}

extern "C" void unit_beat(void)
{
  u32 asked = LOAD(b->site_asked);
  if (asked != seen) {
    char url[300];
    seen = asked;
    release();
    word = 0;
    b->site[255] = 0;
    text at = { url, (unsigned)fmt(url, sizeof url, "https://%s:443/", b->site) }, none = { "", 0 };
    void *c = instance && set_on && set_off && connect && control ? instance() : 0;
    if (!c || !(set_on(c, &stream_listener, 100) & 0xFF)) { answer(false, "the unit's network framework cannot be had"); return; }
    core = c;
    if (connect(c, &at, 1, 0, &none) != ACCEPTED || control(c, START) != ACCEPTED) { release(); answer(false, "not accepted"); return; }
    since = GetTickCount();
    waiting = true;
  }
  if (!waiting) return;
  if (word == 2) { release(); answer(false, "refused"); }
  else if (word) answer(true, "granted");
  else if (GetTickCount() - since >= NO_WORD_MS) answer(true, "accepted, and no word after that");      /* which is what a car did for SPAppstore, and it worked */
}
extern "C" void unit_end(void) { if (control) release(); }

/* the page's own questions (online.c) go straight out: Qt would ask the unit's proxy, which denies every site, as was found out in a car */
extern "C" void online_road(void *engine)
{
  static bool done;
  if (done) return;
  done = true;
  HANDLE qml = dll_load("Qt5Qml.dll"), net = dll_load("Qt5Network.dll");
  void *(*manager)(void *), *(*proxy)(void *, int, const QString *, unsigned, const QString *, const QString *);
  void (*set)(void *, const void *), (*reach)(void *, int);
  *(void **)&manager = dll_function(qml, "?networkAccessManager@QQmlEngine@@QBAPAVQNetworkAccessManager@@XZ");
  *(void **)&proxy = dll_function(net, "??0QNetworkProxy@@QAA@W4ProxyType@0@ABVQString@@G11@Z");
  *(void **)&set = dll_function(net, "?setProxy@QNetworkAccessManager@@QAAXABVQNetworkProxy@@@Z");
  *(void **)&reach = dll_function(net, "?setNetworkAccessible@QNetworkAccessManager@@QAAXW4NetworkAccessibility@1@@Z");
  if (!manager || !proxy || !set || !reach) return;
  void *m = manager(engine), *none = 0;
  QString empty = QString::fromWCharArray((const ushort_t *)L"", 0);
  proxy(&none, 2, &empty, 0, &empty, &empty);            /* NoProxy */
  set(m, &none);
  reach(m, 1);                                           /* Accessible */
  LOG("[online] the page asks without the unit's proxy");
}
