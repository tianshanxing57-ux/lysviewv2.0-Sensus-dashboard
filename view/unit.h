/* unit.h - what the files of Lysview share. Everything here is C; the window is C++ (shell.cpp). */
#pragma once
#include <ihu/ihu.h>
#include "util.h"
#ifdef __cplusplus
extern "C" {
#endif
#define APP_FOLDER L"Lysview"                        /* on a USB stick */

/* ---- start.c ---- */
void first_start(void);                                /* first of all */
void picture_run(void);                                /* the thread that brings the owner's own picture of the car from a USB stick */
extern volatile int own_picture;                       /* 1: data has the owner's own picture of the car, from a stick */
extern const wchar_t *g_data;                          /* "...\0x000000B9\data\" */
extern wchar_t g_base[260];                            /* "...\0x000000B9\" */

typedef struct { int cs[8]; } lock;                    /* CRITICAL_SECTION */
#define lock_init(l) InitializeCriticalSection(l)
#define lock_in(l) EnterCriticalSection(l)
#define lock_out(l) LeaveCriticalSection(l)
HANDLE thread_start(const char *name, DWORD (*fn)(void *), void *arg, DWORD stack, int priority);     /* 251: normal; smaller is more urgent */
void *dll_function(HANDLE dll, const char *name);
HANDLE dll_load(const char *name);
extern void *(*copy_fast)(void *, const void *, size_t);    /* the unit's own memcpy */
void touch_stack(int pages);                           /* before a function with large frames runs on a thread */

/* ---- carplay.c ---- */
enum { FULL_X = 10, FULL_Y = 56, FULL_W = 748, FULL_H = 856 };       /* the place an app gets in full view */
enum { LINK_OTHER = -2, LINK_CLOSED, LINK_NONE, LINK_READY, LINK_PHONE };
enum { LIVE_NO_DECODER = -4, LIVE_NO_PICTURE, LIVE_NO_ANSWER, LIVE_NO_RING, LIVE_NO, LIVE_ASKED, LIVE_YES };
extern volatile int carplay_link;                      /* the unit's CarPlay program: not the one we know, cannot be reached, not found yet, there, there with an iPhone */
extern volatile int carplay_size;                      /* 0: the unit's own; 1: ours from the next connection on; 2: ours; 3: the unit's own from the next connection on */
extern volatile int carplay_busy;                      /* the menu shows the camera, a call or a message, or the screen is off */
extern volatile int carplay_camera;                    /* it shows the camera */
extern volatile int carplay_live;                      /* below 0: why it ended */
extern volatile int carplay_x, carplay_y, carplay_w, carplay_h;      /* where the picture is. carplay_w 0: there is none */
void carplay_start(void);
extern volatile int look_state;                        /* 0: light or dark as the car has it, 1: light, 2: dark */
void look_set(int look);                               /* remembers it for the next starts */
extern volatile int accent_state;                      /* the colour of the page's buttons, see qml/Theme.qml */
void accent_set(int which);
void keep_mark(const wchar_t *name, int on);           /* a file of that name in data, or none */
int has_mark(const wchar_t *name);
void carplay_resize(int on);                           /* 0: back to the unit's own size. Remembered for the next starts */
void carplay_show(int on);                             /* it is shown whenever the app is in full view, until 0 or until it fails */
void carplay_full(int on);                             /* whether the app is in full view */
void carplay_press(void);                              /* a finger has come down on the picture */
void carplay_end(void);                                /* before the program ends: the unit's own size again */

void set_start_codes(u8 *p, u32 n);                    /* in place of each unit's length */

/* ---- video.c ---- */
extern volatile int video_failed;                      /* 1: the decoder cannot be had */
extern volatile unsigned video_pictures;               /* how many have been decoded */
extern void (*volatile video_came)(void);              /* called for each of them, on the decoder's thread; 0: nobody wants to know */
void video_start(int width, int height, int crop_x, int crop_y, int crop_w, int crop_h);     /* a new stream */
void video_push(const u8 *p, u32 n, u32 ts, int config);
int video_room(void);                                  /* how many more video_push takes now */
void video_stop(void);
void copy_large(u8 *to, const u8 *from, u32 n);        /* memory that is not cached, a multiple of 4 */
void video_drawn(void);                                /* the picture that video_take gave has been drawn: for the log */
/* the newest picture: planes of w x h bytes and w/2 x h/2 pairs; 0: none. Drawing thread only; it stays valid until the next call. */
const u8 *video_take(const u8 **uv, int *w, int *h, int *fresh);

/* ---- screen.c ---- */
int screen_start(void);
enum { SCREEN_PHONE, SCREEN_ANDROID };
void screen_place(int x, int y, int w, int h, int whose);
void screen_draw(void);
extern volatile unsigned screen_drawn;

/* ---- android.c ---- */
enum { ANDROID_ENDED = -1, ANDROID_OFF, ANDROID_ON, ANDROID_ENDS };      /* ENDED: by itself; ENDS: it closes things, up to eight seconds */
extern volatile int android_state;
void android_set(int on);                              /* remembered for the next starts */
void android_beat(void);                               /* five times a second */
void android_show(int on);                             /* whether its picture is wanted on the screen */
void android_command(int what, int value);             /* ../auto/link.h: LINK_... */
unsigned android_pictures(void);                       /* how many so far */
const u8 *android_take(const u8 **uv, int *w, int *h, int *fresh);      /* as video_take */
void android_end(void);

/* ---- car.c ---- */
typedef struct { int any, known, unit[3], value[4]; u8 now[14], normal[14]; } car_facts;      /* any: the car has said something; known: `normal` is what it says while all is shut. The rest: car.c */
extern car_facts car_is;
extern char car_says[220];                             /* numbers for qml/Car.qml, "": the unit has no such library */
void car_beat(void);
void car_normal(void);
/* ---- unit.cpp ---- */
int unit_start(void *block);                           /* site_block (site.h); 0: no site can be registered */
void unit_beat(void);
/* ---- online.c ---- */
int firewall_open(void);                               /* ../web/firewall.c */
int certificates(const wchar_t *path, const char **why);      /* ../web/certificates.c */
extern int online_granted;
extern char online_at[32];                                /* the car's position as the unit has it, "": not known */
extern u16 online_kept[160], online_chosen[160], online_fuel[160];
void online_start(void);
void online_ask(int site);
void online_beat(void);
void online_road(void *engine);                        /* unit.cpp */
void online_keep(int which, int c);                    /* 0 the town, 1 the choices, 2 the fuel prices */
void place_beat(void);

void unit_end(void);                                   /* gives the site back */
#ifdef __cplusplus
}
#endif
