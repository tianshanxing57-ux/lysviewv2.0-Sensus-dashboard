/* certificates.c - tells Qt who may vouch for a site: Mozilla's list, ca.pem. For the window (../view/online.c).
 *
 * Read here and handed over as bytes: given the path, a car's Qt took nothing from it. The names are looked up at run time, as a name that a
 * unit does not have would keep the whole program from starting. */
#include <ihu/ihu.h>
#include "../view/util.h"

int certificates(const wchar_t *path, const char **why)      /* how many there are now; 0: why not */
{
  struct list { int ref, alloc, begin, end; } *l = 0;
  HANDLE core = LoadLibraryW(L"Qt5Core.dll"), net = LoadLibraryW(L"Qt5Network.dll");
  void *(*bytes)(void *, const char *, int) = core ? (void *)GetProcAddressW(core, L"??0QByteArray@@QAA@PBDH@Z") : 0;
  void *(*from)(void *, const void *, int) = net ? (void *)GetProcAddressW(net, L"?fromData@QSslCertificate@@SA?AV?$QList@VQSslCertificate@@@@ABVQByteArray@@W4EncodingFormat@QSsl@@@Z") : 0;
  void (*add)(const void *) = net ? (void *)GetProcAddressW(net, L"?addDefaultCaCertificates@QSslSocket@@SAXABV?$QList@VQSslCertificate@@@@@Z") : 0;
  if (!bytes || !from || !add) { *why = "Qt has no way to take them"; return 0; }
  HANDLE f = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if (f == INVALID_HANDLE_VALUE) { *why = "ca.pem cannot be opened"; return 0; }
  DWORD size = GetFileSize(f, 0), got = 0;
  void *array = 0;
  char *text = size && size < 0x200000 ? ihu_alloc(size) : 0;
  if (text && ReadFile(f, text, size, &got, 0) && got == size) { bytes(&array, text, (int)size); from(&l, &array, 0); }      /* 0: PEM */
  CloseHandle(f);
  if (text) ihu_free(text);
  int n = l ? l->end - l->begin : 0;
  if (n > 0) add(&l);
  else *why = "none could be read";
  return n;
}
