/* ============================================================================
 * AERO-OS HD v3.0 — Hardened Native Linux Runtime, GTK3, X11 EWMH & Antivirus
 * - Random 128-bit salted 50,000-round SHA-256 auth + constant-time compare
 * - Uncloseable lock screen (blocks Alt+F4 delete-event)
 * - Shell-injection-free execvp() helpers for wallpaper & AERO compiler
 * - Complete native Linux `use antivirus` / `use security` engine (`aero_av_*`)
 * ============================================================================ */
#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <arpa/inet.h>
#include <netinet/in.h>

#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <X11/Xutil.h>

#include <gtk/gtk.h>
#include <gdk/gdkx.h>
#include <gdk/gdkkeysyms.h>
#include <glib-unix.h>

extern void aero_user_main(void);

static int g_argc = 0;
static char **g_argv = NULL;

int main(int argc, char **argv) {
    g_argc = argc;
    g_argv = argv;
    signal(SIGCHLD, SIG_IGN);
    aero_user_main();
    return 0;
}

/* ============================================================================
 * 1. Core AERO Language Runtime Primitives (Linux x86_64)
 * ============================================================================ */
void *aero_alloc(int64_t size) {
    if (size <= 0) size = 8;
    return calloc(1, (size_t)size);
}

typedef struct { void *data; int64_t len; int64_t cap; } AeroArray;

void *aero_arr_new(int64_t elem_size, int64_t cap) {
    if (cap < 4) cap = 4;
    if (elem_size < 1) elem_size = 8;
    AeroArray *a = (AeroArray *)calloc(1, sizeof(AeroArray));
    a->data = calloc((size_t)cap, (size_t)elem_size);
    a->len = 0; a->cap = cap;
    return a;
}

static void aero_arr_grow(AeroArray *a, int64_t elem_size) {
    if (a->len >= a->cap) {
        int64_t ncap = a->cap < 4 ? 8 : a->cap * 2;
        a->data = realloc(a->data, (size_t)(ncap * elem_size));
        a->cap = ncap;
    }
}

void aero_arr_push_i64(void *arr, int64_t v) { AeroArray *a = (AeroArray *)arr; aero_arr_grow(a, 8); ((int64_t *)a->data)[a->len++] = v; }
void aero_arr_push_i32(void *arr, int32_t v) { AeroArray *a = (AeroArray *)arr; aero_arr_grow(a, 4); ((int32_t *)a->data)[a->len++] = v; }
void aero_arr_push_f64(void *arr, double v)  { AeroArray *a = (AeroArray *)arr; aero_arr_grow(a, 8); ((double *)a->data)[a->len++] = v; }
void aero_arr_push_ptr(void *arr, void *v)   { AeroArray *a = (AeroArray *)arr; aero_arr_grow(a, sizeof(void *)); ((void **)a->data)[a->len++] = v; }

const char *aero_str_concat(const char *a, const char *b) {
    if (!a) a = "";
    if (!b) b = "";
    size_t la = strlen(a), lb = strlen(b);
    char *r = (char *)malloc(la + lb + 1);
    memcpy(r, a, la);
    memcpy(r + la, b, lb + 1);
    return r;
}

bool aero_str_eq(const char *a, const char *b) { return strcmp(a ? a : "", b ? b : "") == 0; }
int64_t aero_str_len(const char *s) { return s ? (int64_t)strlen(s) : 0; }

const char *aero_str_from_i64(int64_t v) { char *b = (char *)malloc(32); snprintf(b, 32, "%lld", (long long)v); return b; }
const char *aero_str_from_f64(double v)  { char *b = (char *)malloc(48); snprintf(b, 48, "%.2f", v); return b; }
const char *aero_str_from_bool(int32_t v){ return v ? "true" : "false"; }

const char *aero_str_trim(const char *s) {
    if (!s) return "";
    while (*s && isspace((unsigned char)*s)) s++;
    size_t len = strlen(s);
    while (len > 0 && isspace((unsigned char)s[len - 1])) len--;
    char *out = (char *)malloc(len + 1);
    memcpy(out, s, len);
    out[len] = '\0';
    return out;
}

void aero_print_str(const char *s) { puts(s ? s : ""); fflush(stdout); }
void aero_print_i64(int64_t v)     { printf("%lld\n", (long long)v); fflush(stdout); }
void aero_print_f64(double v)      { printf("%g\n", v); fflush(stdout); }
void aero_print_bool(int32_t v)    { puts(v ? "true" : "false"); fflush(stdout); }

/* ============================================================================
 * 2. Stateful Slot Storage, Hardened Auth & Safe Process Helpers
 * ============================================================================ */
static uint64_t g_slots_u64[512];
static char *g_slots_str[128];

uint64_t rt_get(int32_t slot) { return (slot >= 0 && slot < 512) ? g_slots_u64[slot] : 0; }
void rt_set(int32_t slot, uint64_t val) { if (slot >= 0 && slot < 512) g_slots_u64[slot] = val; }
const char *rt_get_str(int32_t slot) { return (slot >= 0 && slot < 128 && g_slots_str[slot]) ? g_slots_str[slot] : ""; }
void rt_set_str(int32_t slot, const char *val) {
    if (slot < 0 || slot >= 128) return;
    free(g_slots_str[slot]);
    g_slots_str[slot] = strdup(val ? val : "");
}

int32_t rt_argc(void) { return g_argc; }
const char *rt_argv(int32_t idx) { return (idx >= 0 && idx < g_argc && g_argv[idx]) ? g_argv[idx] : ""; }

bool rt_str_empty(const char *s) {
    if (!s) return true;
    while (*s) { if (!isspace((unsigned char)*s)) return false; s++; }
    return true;
}

bool rt_str_contains_ci(const char *hay, const char *needle) {
    if (!needle || !*needle) return true;
    if (!hay || !*hay) return false;
    return strcasestr(hay, needle) != NULL;
}

bool rt_file_exists(const char *path) {
    if (!path || !*path) return false;
    struct stat st;
    return stat(path, &st) == 0;
}

const char *rt_read_file(const char *path) {
    if (!path) return "";
    FILE *f = fopen(path, "rb");
    if (!f) return "";
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    if (sz < 0) { fclose(f); return ""; }
    if (sz > 512 * 1024) sz = 512 * 1024;
    fseek(f, 0, SEEK_SET);
    char *buf = (char *)malloc((size_t)sz + 1);
    size_t n = fread(buf, 1, (size_t)sz, f);
    buf[n] = '\0';
    fclose(f);
    return buf;
}

bool rt_write_file(const char *path, const char *content) {
    if (!path || !content) return false;
    char *dup = strdup(path);
    char *slash = strrchr(dup, '/');
    if (slash && slash != dup) { *slash = '\0'; g_mkdir_with_parents(dup, 0755); }
    free(dup);
    FILE *f = fopen(path, "wb");
    if (!f) return false;
    fwrite(content, 1, strlen(content), f);
    fclose(f);
    return true;
}

void rt_remove_file(const char *path) { if (path && *path) unlink(path); }

const char *rt_home_path(const char *rel) {
    const char *h = getenv("HOME");
    if (!h) h = "/home/aero";
    size_t n = strlen(h) + strlen(rel ? rel : "") + 4;
    char *out = (char *)malloc(n);
    snprintf(out, n, "%s/%s", h, rel ? rel : "");
    return out;
}

void rt_spawn_cmd(const char *cmdline) {
    if (!cmdline || !*cmdline) return;
    pid_t p = fork();
    if (p == 0) {
        setsid();
        execl("/bin/sh", "sh", "-c", cmdline, (char *)NULL);
        _exit(127);
    }
}

/* Safe argv-based spawning with ZERO shell interpolation! */
static void spawn_argv(char *const argv[]) {
    pid_t p = fork();
    if (p == 0) {
        setsid();
        execvp(argv[0], argv);
        _exit(127);
    }
}

void rt_apply_wallpaper_safe(const char *path) {
    if (!path || strncmp(path, "/usr/share/aero-os/wallpapers/", 30) != 0) return;
    if (strstr(path, "..") != NULL) return;
    if (!rt_file_exists(path)) return;
    char *a1[] = {"feh", "--bg-fill", (char *)path, NULL};
    spawn_argv(a1);
    char wp_arg[512];
    snprintf(wp_arg, sizeof(wp_arg), "--set-wallpaper=%s", path);
    char *a2[] = {"pcmanfm", wp_arg, "--wallpaper-mode=crop", NULL};
    spawn_argv(a2);
}

const char *rt_exec_aero_file(const char *ar_path) {
    if (!ar_path || !*ar_path) return "Gecersiz dosya yolu.";
    int pipefd[2];
    if (pipe(pipefd) != 0) return "Pipe hatasi.";
    pid_t p = fork();
    if (p == 0) {
        close(pipefd[0]);
        dup2(pipefd[1], STDOUT_FILENO);
        dup2(pipefd[1], STDERR_FILENO);
        close(pipefd[1]);
        char *argv[] = {"/usr/local/bin/aero", (char *)ar_path, NULL};
        execv("/usr/local/bin/aero", argv);
        _exit(127);
    }
    close(pipefd[1]);
    size_t cap = 4096, len = 0;
    char *buf = (char *)malloc(cap);
    ssize_t n;
    while ((n = read(pipefd[0], buf + len, cap - len - 1)) > 0) {
        len += (size_t)n;
        if (len + 512 >= cap) {
            cap *= 2;
            if (cap > 256 * 1024) break;
            buf = (char *)realloc(buf, cap);
        }
    }
    close(pipefd[0]);
    waitpid(p, NULL, 0);
    buf[len] = '\0';
    return buf;
}

const char *rt_exec_capture(const char *cmdline) {
    if (!cmdline) return "";
    FILE *fp = popen(cmdline, "r");
    if (!fp) return "Komut calistirilamadi.";
    size_t cap = 4096, len = 0;
    char *buf = (char *)malloc(cap);
    size_t n;
    while ((n = fread(buf + len, 1, cap - len - 1, fp)) > 0) {
        len += n;
        if (len + 512 >= cap) {
            cap *= 2;
            if (cap > 256 * 1024) break;
            buf = (char *)realloc(buf, cap);
        }
    }
    buf[len] = '\0';
    pclose(fp);
    return buf;
}

/* ============================================================================
 * 2b. Hardened 128-bit Random-Salt + 50,000-Round Stretched SHA-256 Auth!
 * ============================================================================ */
static void stretched_sha256(const char *salt_hex, const char *pw, char out_hex[65]) {
    uint8_t digest[32];
    gsize dlen = 32;
    GChecksum *ck = g_checksum_new(G_CHECKSUM_SHA256);
    g_checksum_update(ck, (const guchar *)"AERO-OS-KDF-V3:", 15);
    g_checksum_update(ck, (const guchar *)salt_hex, (gssize)strlen(salt_hex));
    g_checksum_update(ck, (const guchar *)":", 1);
    g_checksum_update(ck, (const guchar *)pw, (gssize)strlen(pw));
    g_checksum_get_digest(ck, digest, &dlen);
    g_checksum_free(ck);

    /* 50,000 stretching iterations to defeat brute-force cracking */
    for (int i = 0; i < 50000; i++) {
        GChecksum *it = g_checksum_new(G_CHECKSUM_SHA256);
        g_checksum_update(it, digest, 32);
        g_checksum_update(it, (const guchar *)salt_hex, (gssize)strlen(salt_hex));
        dlen = 32;
        g_checksum_get_digest(it, digest, &dlen);
        g_checksum_free(it);
    }
    static const char hx[] = "0123456789abcdef";
    for (int i = 0; i < 32; i++) {
        out_hex[i * 2]     = hx[(digest[i] >> 4) & 0xF];
        out_hex[i * 2 + 1] = hx[digest[i] & 0xF];
    }
    out_hex[64] = '\0';
}

static bool const_time_eq(const char *a, const char *b) {
    size_t la = strlen(a), lb = strlen(b);
    if (la != lb) return false;
    unsigned char diff = 0;
    for (size_t i = 0; i < la; i++) diff |= (unsigned char)(a[i] ^ b[i]);
    return diff == 0;
}

void rt_set_password(const char *pw) {
    const char *ap = rt_home_path(".config/aero-os/auth.sha");
    if (!pw || !*pw) { unlink(ap); return; }

    unsigned char raw_salt[16];
    int fd = open("/dev/urandom", O_RDONLY);
    if (fd >= 0) {
        if (read(fd, raw_salt, 16) != 16) {
            for (int i = 0; i < 16; i++) raw_salt[i] = (unsigned char)(rand() & 0xFF);
        }
        close(fd);
    }
    static const char hx[] = "0123456789abcdef";
    char salt_hex[33];
    for (int i = 0; i < 16; i++) {
        salt_hex[i * 2]     = hx[(raw_salt[i] >> 4) & 0xF];
        salt_hex[i * 2 + 1] = hx[raw_salt[i] & 0xF];
    }
    salt_hex[32] = '\0';

    char hash_hex[65];
    stretched_sha256(salt_hex, pw, hash_hex);

    char record[140];
    snprintf(record, sizeof(record), "v3:%s:%s\n", salt_hex, hash_hex);
    rt_write_file(ap, record);
    chmod(ap, 0600);

    /* Sync Linux user password via allowlisted least-privilege sys helper */
    FILE *p = popen("doas /usr/local/sbin/aero-sys-helper set-aero-pw", "w");
    if (p) {
        fprintf(p, "%s\n", pw);
        pclose(p);
    }
}

void rt_clear_password(void) { unlink(rt_home_path(".config/aero-os/auth.sha")); }
bool rt_has_password(void)   { return rt_file_exists(rt_home_path(".config/aero-os/auth.sha")); }

bool rt_verify_password(const char *pw) {
    const char *ap = rt_home_path(".config/aero-os/auth.sha");
    if (!rt_file_exists(ap)) return true;
    const char *stored = aero_str_trim(rt_read_file(ap));
    if (strncmp(stored, "v3:", 3) == 0 && strlen(stored) >= 3 + 32 + 1 + 64) {
        char salt_hex[33];
        memcpy(salt_hex, stored + 3, 32);
        salt_hex[32] = '\0';
        const char *expected = stored + 3 + 32 + 1;
        char cand[65];
        stretched_sha256(salt_hex, pw ? pw : "", cand);
        return const_time_eq(expected, cand);
    }
    /* Backward compatibility with v2 single-round hash */
    char *in = g_strdup_printf("AERO-OS-HD-SALT-2026::%s", pw ? pw : "");
    char *hex = g_compute_checksum_for_string(G_CHECKSUM_SHA256, in, -1);
    bool ok = const_time_eq(stored, hex);
    g_free(in); g_free(hex);
    return ok;
}

const char *rt_get_profile_user(void) {
    const char *txt = rt_read_file(rt_home_path(".config/aero-os/profile.json"));
    const char *k = strstr(txt, "\"user\":");
    if (!k) return "Youd";
    k = strchr(k + 7, '"');
    if (!k) return "Youd";
    k++;
    const char *e = strchr(k, '"');
    if (!e || e == k) return "Youd";
    size_t n = (size_t)(e - k);
    if (n > 48) n = 48;
    char *out = (char *)malloc(n + 1);
    memcpy(out, k, n);
    out[n] = '\0';
    return out;
}

const char *rt_get_lan_ip(void) {
    static char ipbuf[64];
    ipbuf[0] = '\0';
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) return "";
    struct sockaddr_in dst;
    memset(&dst, 0, sizeof(dst));
    dst.sin_family = AF_INET; dst.sin_port = htons(80);
    inet_pton(AF_INET, "8.8.8.8", &dst.sin_addr);
    if (connect(fd, (struct sockaddr *)&dst, sizeof(dst)) == 0) {
        struct sockaddr_in local;
        socklen_t slen = sizeof(local);
        if (getsockname(fd, (struct sockaddr *)&local, &slen) == 0)
            inet_ntop(AF_INET, &local.sin_addr, ipbuf, sizeof(ipbuf));
    }
    close(fd);
    return ipbuf;
}

const char *rt_get_ram_str(void) {
    static char rambuf[64];
    FILE *f = fopen("/proc/meminfo", "r");
    if (!f) return "RAM";
    long total = 0, avail = 0; char line[128];
    while (fgets(line, sizeof(line), f)) {
        if (strncmp(line, "MemTotal:", 9) == 0) sscanf(line + 9, "%ld", &total);
        else if (strncmp(line, "MemAvailable:", 13) == 0) sscanf(line + 13, "%ld", &avail);
    }
    fclose(f);
    snprintf(rambuf, sizeof(rambuf), "RAM %ld/%ld MB", (total - avail) / 1024, total / 1024);
    return rambuf;
}

const char *rt_get_clock_str(void) { static char c[64]; time_t n = time(NULL); struct tm t; localtime_r(&n, &t); strftime(c, sizeof(c), "%H:%M\n%d.%m.%Y", &t); return c; }
const char *rt_get_big_clock_str(void) { static char c[64]; time_t n = time(NULL); struct tm t; localtime_r(&n, &t); strftime(c, sizeof(c), "%H:%M:%S", &t); return c; }
const char *rt_get_date_str(void) { static char c[64]; time_t n = time(NULL); struct tm t; localtime_r(&n, &t); strftime(c, sizeof(c), "%d.%m.%Y", &t); return c; }

const char *rt_hw_cpu(void) {
    static char model[128] = "x86_64 Virtual CPU";
    FILE *f = fopen("/proc/cpuinfo", "r");
    if (!f) return model;
    char line[256];
    while (fgets(line, sizeof(line), f)) {
        if (strncmp(line, "model name", 10) == 0) {
            char *c = strchr(line, ':');
            if (c) {
                c++; while (*c == ' ' || *c == '\t') c++;
                char *nl = strchr(c, '\n'); if (nl) *nl = '\0';
                snprintf(model, sizeof(model), "%.120s", c);
                break;
            }
        }
    }
    fclose(f);
    return model;
}
int32_t rt_hw_cores(void) { long n = sysconf(_SC_NPROCESSORS_ONLN); return n > 0 ? (int32_t)n : 1; }
const char *rt_hw_disk(void) {
    static char buf[96]; struct statvfs st;
    if (statvfs("/", &st) != 0) return "12.0 GB SATA VDI";
    double tot = (double)st.f_blocks * (double)st.f_frsize / (1024.0 * 1024.0 * 1024.0);
    double avail = (double)st.f_bavail * (double)st.f_frsize / (1024.0 * 1024.0 * 1024.0);
    snprintf(buf, sizeof(buf), "%.1f GB Toplam  /  %.1f GB Bos (/dev/sda2)", tot, avail);
    return buf;
}
const char *rt_hw_uptime(void) {
    static char buf[64]; FILE *f = fopen("/proc/uptime", "r");
    if (!f) return "0 dk";
    double up = 0; fscanf(f, "%lf", &up); fclose(f);
    long s = (long)up;
    snprintf(buf, sizeof(buf), "%ld saat %ld dk %ld sn", s / 3600, (s % 3600) / 60, s % 60);
    return buf;
}

int32_t rt_get_boot_timeout(void) {
    const char *txt = rt_read_file("/boot/extlinux.conf");
    const char *p = strstr(txt, "TIMEOUT ");
    if (!p) return 5;
    int t = atoi(p + 8);
    return t > 0 ? t / 10 : 5;
}

void rt_set_boot_timeout(int32_t sec) {
    if (sec < 1) sec = 1;
    if (sec > 30) sec = 30;
    char sbuf[16]; snprintf(sbuf, sizeof(sbuf), "%d", sec);
    char *argv[] = {"doas", "/usr/local/sbin/aero-sys-helper", "set-timeout", sbuf, NULL};
    spawn_argv(argv);
}

int32_t rt_get_animations(void) { return rt_file_exists(rt_home_path(".config/aero-os/no_anim")) ? 0 : 1; }
void rt_set_animations(int32_t enabled) {
    const char *p = rt_home_path(".config/aero-os/no_anim");
    if (enabled) { unlink(p); rt_spawn_cmd("pkill -x picom 2>/dev/null; sleep 0.2; picom --config ~/.config/picom.conf -b"); }
    else { rt_write_file(p, "1\n"); rt_spawn_cmd("pkill -x picom 2>/dev/null"); }
}

static char *g_wps[64];
static int32_t g_wp_count = 0;
static int cmp_strptr(const void *a, const void *b) { return strcmp(*(const char *const *)a, *(const char *const *)b); }

int32_t rt_scan_wallpapers(const char *dir) {
    for (int i = 0; i < g_wp_count; i++) free(g_wps[i]);
    g_wp_count = 0;
    DIR *d = opendir(dir); if (!d) return 0;
    struct dirent *de;
    while ((de = readdir(d)) != NULL && g_wp_count < 64) {
        size_t l = strlen(de->d_name);
        if (l > 4 && strcmp(de->d_name + l - 4, ".jpg") == 0) {
            char full[512]; snprintf(full, sizeof(full), "%s/%s", dir, de->d_name);
            g_wps[g_wp_count++] = strdup(full);
        }
    }
    closedir(d);
    if (g_wp_count > 1) qsort(g_wps, (size_t)g_wp_count, sizeof(char *), cmp_strptr);
    return g_wp_count;
}
const char *rt_get_wallpaper(int32_t idx) { return (idx >= 0 && idx < g_wp_count) ? g_wps[idx] : ""; }

/* ============================================================================
 * 3. Native Linux `use antivirus` / `use security` Engine (`aero_av_*`)
 * ============================================================================ */
typedef struct { char name[64]; char pat[128]; size_t plen; char sev[16]; } AvSig;
typedef struct { char name[64]; char sha256[65]; } AvHashIoc;
typedef struct { char path[512]; char rule[96]; char sev[16]; char hash[65]; } AvFinding;

static AvSig g_av_sigs[64];
static int g_av_sig_cnt = 0;
static AvHashIoc g_av_iocs[64];
static int g_av_ioc_cnt = 0;
static AvFinding g_av_findings[256];
static int g_av_find_cnt = 0;
static int64_t g_av_scanned = 0;
static bool g_av_inited = false;

static void av_add_sig_internal(const char *name, const char *pat, const char *sev) {
    if (g_av_sig_cnt >= 64) return;
    AvSig *s = &g_av_sigs[g_av_sig_cnt++];
    snprintf(s->name, sizeof(s->name), "%s", name);
    snprintf(s->pat, sizeof(s->pat), "%s", pat);
    s->plen = strlen(s->pat);
    snprintf(s->sev, sizeof(s->sev), "%s", sev);
}

static void av_init_defaults(void) {
    if (g_av_inited) return;
    g_av_inited = true;
    char eicar[80];
    snprintf(eicar, sizeof(eicar), "%s%s", "X5O!P%@AP[4\\PZX54(P^)7CC)7}$", "EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*");
    av_add_sig_internal("EICAR.Test.Signature", eicar, "CRITICAL");
    av_add_sig_internal("Shell.ReverseTCP.Bash", "/dev/tcp/", "CRITICAL");
    av_add_sig_internal("Shell.Reverse.NetcatExec", "nc -e /bin/", "CRITICAL");
    av_add_sig_internal("Shell.Reverse.Interactive", "bash -i >&", "CRITICAL");
    av_add_sig_internal("Dropper.PipeToShell", "| sh -s", "HIGH");
    av_add_sig_internal("Obfuscation.Base64PipeSh", "base64 -d | sh", "HIGH");
    av_add_sig_internal("Obfuscation.Base64PipeBash", "base64 -d | bash", "HIGH");
    av_add_sig_internal("CredHarvest.ShadowRead", "cat /etc/shadow", "HIGH");
    av_add_sig_internal("Persistence.CronHijack", "crontab -l; echo", "MEDIUM");
    av_add_sig_internal("PrivEsc.SuidBitAbuse", "chmod u+s /bin/sh", "CRITICAL");

    snprintf(g_av_iocs[0].name, sizeof(g_av_iocs[0].name), "EICAR.Test.SHA256");
    snprintf(g_av_iocs[0].sha256, sizeof(g_av_iocs[0].sha256), "275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f");
    g_av_ioc_cnt = 1;
}

static char *sha256_bytes_alloc(const uint8_t *buf, size_t len) {
    gchar *hx = g_compute_checksum_for_data(G_CHECKSUM_SHA256, buf, (gsize)len);
    char *copy = strdup(hx ? hx : "");
    g_free(hx);
    return copy;
}

static double calc_entropy(const uint8_t *buf, size_t len) {
    if (len == 0) return 0.0;
    uint64_t cnt[256] = {0};
    for (size_t i = 0; i < len; i++) cnt[buf[i]]++;
    double e = 0.0, dlen = (double)len;
    for (int i = 0; i < 256; i++) {
        if (cnt[i] > 0) {
            double p = (double)cnt[i] / dlen;
            e -= p * log2(p);
        }
    }
    return e;
}

static uint8_t *read_file_bytes(const char *path, size_t *out_len) {
    *out_len = 0;
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    if (sz < 0 || sz > 8 * 1024 * 1024) { fclose(f); return NULL; }
    fseek(f, 0, SEEK_SET);
    uint8_t *b = (uint8_t *)malloc((size_t)sz + 1);
    size_t n = fread(b, 1, (size_t)sz, f);
    b[n] = 0;
    fclose(f);
    *out_len = n;
    return b;
}

static bool scan_buffer_internal(const uint8_t *buf, size_t len, char *out_rule, size_t rsz, char *out_sev, size_t ssz, char *out_hash) {
    av_init_defaults();
    char *hx = sha256_bytes_alloc(buf, len);
    snprintf(out_hash, 65, "%s", hx);
    free(hx);

    for (int i = 0; i < g_av_ioc_cnt; i++) {
        if (strcasecmp(out_hash, g_av_iocs[i].sha256) == 0) {
            snprintf(out_rule, rsz, "%s", g_av_iocs[i].name);
            snprintf(out_sev, ssz, "CRITICAL");
            return true;
        }
    }
    for (int i = 0; i < g_av_sig_cnt; i++) {
        if (g_av_sigs[i].plen > 0 && len >= g_av_sigs[i].plen && memmem(buf, len, g_av_sigs[i].pat, g_av_sigs[i].plen) != NULL) {
            snprintf(out_rule, rsz, "%s", g_av_sigs[i].name);
            snprintf(out_sev, ssz, "%s", g_av_sigs[i].sev);
            return true;
        }
    }
    /* High-entropy packed ELF/PE heuristic */
    bool is_exec = (len >= 4 && memcmp(buf, "\x7F" "ELF", 4) == 0) || (len >= 2 && buf[0] == 'M' && buf[1] == 'Z');
    if (is_exec && len >= 4096) {
        double ent = calc_entropy(buf, len);
        if (ent >= 7.65) {
            snprintf(out_rule, rsz, "Heuristic.HighEntropyPacked(%.2f)", ent);
            snprintf(out_sev, ssz, "MEDIUM");
            return true;
        }
    }
    return false;
}

const char *aero_av_sha256_file(const char *path) {
    size_t len = 0;
    uint8_t *b = read_file_bytes(path, &len);
    if (!b) return "";
    char *hx = sha256_bytes_alloc(b, len);
    free(b);
    return hx;
}

double aero_av_entropy_file(const char *path) {
    size_t len = 0;
    uint8_t *b = read_file_bytes(path, &len);
    if (!b) return 0.0;
    double e = calc_entropy(b, len);
    free(b);
    return e;
}

const char *aero_av_scan_file(const char *path) {
    size_t len = 0;
    uint8_t *b = read_file_bytes(path, &len);
    if (!b) return "ERROR:UNREADABLE";
    char rule[96], sev[16], hash[65];
    bool hit = scan_buffer_internal(b, len, rule, sizeof(rule), sev, sizeof(sev), hash);
    free(b);
    if (!hit) return "CLEAN";
    char *res = (char *)malloc(160);
    snprintf(res, 160, "THREAT:%s:%s", sev, rule);
    return res;
}

bool aero_av_add_signature(const char *name, const char *pat) {
    av_init_defaults();
    if (!name || !*name || !pat || !*pat || g_av_sig_cnt >= 64) return false;
    av_add_sig_internal(name, pat, "HIGH");
    return true;
}

bool aero_av_add_hash_ioc(const char *name, const char *sha256) {
    av_init_defaults();
    if (!name || !*name || !sha256 || strlen(sha256) != 64 || g_av_ioc_cnt >= 64) return false;
    snprintf(g_av_iocs[g_av_ioc_cnt].name, 64, "%s", name);
    snprintf(g_av_iocs[g_av_ioc_cnt].sha256, 65, "%s", sha256);
    g_av_ioc_cnt++;
    return true;
}

int64_t aero_av_signature_count(void) { av_init_defaults(); return (int64_t)(g_av_sig_cnt + g_av_ioc_cnt); }

static void av_walk_dir(const char *dir, int depth) {
    if (depth > 5 || g_av_scanned >= 3000 || g_av_find_cnt >= 256) return;
    DIR *d = opendir(dir);
    if (!d) return;
    struct dirent *de;
    while ((de = readdir(d)) != NULL && g_av_scanned < 3000 && g_av_find_cnt < 256) {
        if (strcmp(de->d_name, ".") == 0 || strcmp(de->d_name, "..") == 0) continue;
        if (strcmp(de->d_name, ".aero-quarantine") == 0 || strcmp(de->d_name, ".cache") == 0 ||
            strcmp(de->d_name, "proc") == 0 || strcmp(de->d_name, "sys") == 0 || strcmp(de->d_name, "dev") == 0) continue;
        char full[512];
        snprintf(full, sizeof(full), "%s/%s", dir, de->d_name);
        struct stat st;
        if (lstat(full, &st) != 0 || S_ISLNK(st.st_mode)) continue;
        if (S_ISDIR(st.st_mode)) {
            av_walk_dir(full, depth + 1);
        } else if (S_ISREG(st.st_mode) && st.st_size <= 4 * 1024 * 1024) {
            /* Skip our own OS source dir so signature strings inside aero_linux_rt.c are never false positives */
            if (strncmp(full, "/usr/src/aero-os", 16) == 0) continue;
            g_av_scanned++;
            size_t len = 0;
            uint8_t *b = read_file_bytes(full, &len);
            if (b) {
                char rule[96], sev[16], hash[65];
                if (scan_buffer_internal(b, len, rule, sizeof(rule), sev, sizeof(sev), hash)) {
                    AvFinding *f = &g_av_findings[g_av_find_cnt++];
                    snprintf(f->path, sizeof(f->path), "%s", full);
                    snprintf(f->rule, sizeof(f->rule), "%s", rule);
                    snprintf(f->sev, sizeof(f->sev), "%s", sev);
                    snprintf(f->hash, sizeof(f->hash), "%s", hash);
                }
                free(b);
            }
        }
    }
    closedir(d);
}

int64_t aero_av_scan_dir(const char *dir) {
    av_init_defaults();
    g_av_find_cnt = 0;
    g_av_scanned = 0;
    if (dir && *dir) av_walk_dir(dir, 0);
    return (int64_t)g_av_find_cnt;
}

int64_t aero_av_scanned_count(void) { return g_av_scanned; }
int64_t aero_av_finding_count(void) { return (int64_t)g_av_find_cnt; }
const char *aero_av_finding_path(int64_t i)     { return (i >= 0 && i < g_av_find_cnt) ? g_av_findings[i].path : ""; }
const char *aero_av_finding_rule(int64_t i)     { return (i >= 0 && i < g_av_find_cnt) ? g_av_findings[i].rule : ""; }
const char *aero_av_finding_severity(int64_t i) { return (i >= 0 && i < g_av_find_cnt) ? g_av_findings[i].sev : ""; }
const char *aero_av_finding_hash(int64_t i)     { return (i >= 0 && i < g_av_find_cnt) ? g_av_findings[i].hash : ""; }

const char *aero_av_quarantine(const char *path) {
    if (!path || !*path) return "";
    size_t len = 0;
    uint8_t *b = read_file_bytes(path, &len);
    if (!b) return "";
    const char *qdir = rt_home_path(".aero-quarantine");
    g_mkdir_with_parents(qdir, 0700);
    char id[48];
    snprintf(id, sizeof(id), "Q%lld_%d", (long long)time(NULL), rand() % 9000 + 1000);
    char *hx = sha256_bytes_alloc(b, len);
    /* XOR lock payload so it is inert and non-executable */
    for (size_t i = 0; i < len; i++) b[i] ^= 0xA5;
    char vpath[512], mpath[512];
    snprintf(vpath, sizeof(vpath), "%s/%s.vault", qdir, id);
    snprintf(mpath, sizeof(mpath), "%s/%s.meta", qdir, id);
    FILE *vf = fopen(vpath, "wb");
    if (!vf) { free(b); free(hx); return ""; }
    fwrite(b, 1, len, vf); fclose(vf);
    chmod(vpath, 0600);
    char meta[768];
    snprintf(meta, sizeof(meta), "path=%s\nhash=%s\nsize=%zu\n", path, hx, len);
    rt_write_file(mpath, meta);
    chmod(mpath, 0600);
    unlink(path);
    free(b); free(hx);
    return strdup(id);
}

static char g_qids[64][64];
static int g_qid_cnt = 0;
static void refresh_qids(void) {
    g_qid_cnt = 0;
    DIR *d = opendir(rt_home_path(".aero-quarantine"));
    if (!d) return;
    struct dirent *de;
    while ((de = readdir(d)) != NULL && g_qid_cnt < 64) {
        size_t l = strlen(de->d_name);
        if (l > 5 && strcmp(de->d_name + l - 5, ".meta") == 0) {
            size_t stem = l - 5;
            if (stem > 60) stem = 60;
            memcpy(g_qids[g_qid_cnt], de->d_name, stem);
            g_qids[g_qid_cnt][stem] = '\0';
            g_qid_cnt++;
        }
    }
    closedir(d);
}

int64_t aero_av_quarantine_count(void) { refresh_qids(); return (int64_t)g_qid_cnt; }
const char *aero_av_quarantine_id(int64_t idx) { refresh_qids(); return (idx >= 0 && idx < g_qid_cnt) ? g_qids[idx] : ""; }

const char *aero_av_quarantine_entry(int64_t idx) {
    refresh_qids();
    if (idx < 0 || idx >= g_qid_cnt) return "";
    char mpath[512];
    snprintf(mpath, sizeof(mpath), "%s/%s.meta", rt_home_path(".aero-quarantine"), g_qids[idx]);
    const char *txt = rt_read_file(mpath);
    char orig[256] = "?", hash[24] = "?";
    const char *p = strstr(txt, "path=");
    if (p) { p += 5; const char *nl = strchr(p, '\n'); size_t n = nl ? (size_t)(nl - p) : strlen(p); if (n > 250) n = 250; memcpy(orig, p, n); orig[n] = 0; }
    const char *h = strstr(txt, "hash=");
    if (h) { h += 5; snprintf(hash, sizeof(hash), "%.16s", h); }
    char *out = (char *)malloc(384);
    snprintf(out, 384, "%s  |  %s  |  sha256:%s...", g_qids[idx], orig, hash);
    return out;
}

bool aero_av_quarantine_restore(const char *id) {
    if (!id || !*id || strchr(id, '/') || strstr(id, "..")) return false;
    const char *qdir = rt_home_path(".aero-quarantine");
    char vpath[512], mpath[512];
    snprintf(vpath, sizeof(vpath), "%s/%s.vault", qdir, id);
    snprintf(mpath, sizeof(mpath), "%s/%s.meta", qdir, id);
    const char *txt = rt_read_file(mpath);
    const char *p = strstr(txt, "path=");
    if (!p) return false;
    p += 5;
    const char *nl = strchr(p, '\n');
    char orig[512]; size_t n = nl ? (size_t)(nl - p) : strlen(p);
    if (n >= sizeof(orig)) n = sizeof(orig) - 1;
    memcpy(orig, p, n); orig[n] = '\0';
    size_t len = 0;
    uint8_t *b = read_file_bytes(vpath, &len);
    if (!b) return false;
    for (size_t i = 0; i < len; i++) b[i] ^= 0xA5;
    FILE *of = fopen(orig, "wb");
    if (!of) { free(b); return false; }
    fwrite(b, 1, len, of); fclose(of);
    free(b);
    unlink(vpath); unlink(mpath);
    return true;
}

bool aero_av_quarantine_delete(const char *id) {
    if (!id || !*id || strchr(id, '/') || strstr(id, "..")) return false;
    const char *qdir = rt_home_path(".aero-quarantine");
    char vpath[512], mpath[512];
    snprintf(vpath, sizeof(vpath), "%s/%s.vault", qdir, id);
    snprintf(mpath, sizeof(mpath), "%s/%s.meta", qdir, id);
    bool ok = (unlink(vpath) == 0);
    unlink(mpath);
    return ok;
}

const char *aero_av_verify_manifest(const char *manifest_path) {
    const char *txt = rt_read_file(manifest_path);
    if (rt_str_empty(txt)) return "UYARI: Bütünlük manifesti bulunamadi";
    int ok = 0, total = 0;
    char bad[256] = "";
    char *dup = strdup(txt);
    char *saveptr = NULL;
    for (char *ln = strtok_r(dup, "\n", &saveptr); ln; ln = strtok_r(NULL, "\n", &saveptr)) {
        char hx[80], fp[256];
        if (sscanf(ln, "%64s %255s", hx, fp) == 2) {
            total++;
            const char *actual = aero_av_sha256_file(fp);
            if (strcasecmp(actual, hx) == 0) ok++;
            else {
                if (strlen(bad) + strlen(fp) + 4 < sizeof(bad)) {
                    strcat(bad, fp); strcat(bad, " ");
                }
            }
        }
    }
    free(dup);
    char *res = (char *)malloc(384);
    if (ok == total && total > 0) snprintf(res, 384, "DOGRULANDI (%d/%d sistem binary SHA-256 temiz)", ok, total);
    else snprintf(res, 384, "UYARI (%d/%d temiz | Degisen: %s)", ok, total, bad);
    return res;
}

static int read_sysctl_int(const char *path) {
    const char *t = rt_read_file(path);
    return rt_str_empty(t) ? -1 : atoi(t);
}

const char *aero_av_audit_system(void) {
    int kptr  = read_sysctl_int("/proc/sys/kernel/kptr_restrict");
    int dmesg = read_sysctl_int("/proc/sys/kernel/dmesg_restrict");
    int aslr  = read_sysctl_int("/proc/sys/kernel/randomize_va_space");
    int syn   = read_sysctl_int("/proc/sys/net/ipv4/tcp_syncookies");
    int syml  = read_sysctl_int("/proc/sys/fs/protected_symlinks");
    bool fw   = rt_file_exists("/etc/nftables.nft");
    bool xsec = rt_file_exists("/etc/X11/xorg.conf.d/10-security.conf");
    bool helper = rt_file_exists("/usr/local/sbin/aero-sys-helper");
    bool pw   = rt_has_password();
    const char *man = aero_av_verify_manifest("/etc/aero-os/integrity.sha256");

    /* Count listening TCP sockets from /proc/net/tcp (state 0A = LISTEN) */
    int listen_cnt = 0;
    FILE *tf = fopen("/proc/net/tcp", "r");
    if (tf) {
        char ln[256];
        fgets(ln, sizeof(ln), tf); /* skip header */
        while (fgets(ln, sizeof(ln), tf)) {
            unsigned int st = 0;
            if (sscanf(ln, "%*d: %*x:%*x %*x:%*x %x", &st) == 1 && st == 0x0A) listen_cnt++;
        }
        fclose(tf);
    }

    char *out = (char *)malloc(2048);
    snprintf(out, 2048,
        "=== AERO-OS HD v3.0 CANLI GUVENLIK DENETIMI ===\n\n"
        "[%s] Guvenlik Duvari (nftables Default-Deny Inbound)\n"
        "[%s] X11 Kilit Ekrani Korumasi (DontVTSwitch / DontZap / Alt+F4 Engel)\n"
        "[%s] En Az Yetki (doas.conf Kisitli + aero-sys-helper Aktif)\n"
        "[%s] Cekirdek ASLR Rastgele Bellek (randomize_va_space = %d)\n"
        "[%s] Cekirdek Adres Gizleme (kptr_restrict = %d, dmesg_restrict = %d)\n"
        "[%s] Ag SYN-Flood & Symlink Korumasi (syncookies=%d, symlinks=%d)\n"
        "[%s] Acilis Sifre Korumasi (v3 128-bit Random Salt + 50k SHA-256)\n"
        "[INFO] Acik Dinleyen TCP Port Sayisi: %d (0 = disariya kapali)\n"
        "[BÜTÜNLÜK] %s\n",
        fw ? "OK" : "UYARI",
        xsec ? "OK" : "UYARI",
        helper ? "OK" : "UYARI",
        aslr == 2 ? "OK" : "UYARI", aslr,
        (kptr >= 1 && dmesg >= 1) ? "OK" : "UYARI", kptr, dmesg,
        (syn == 1 && syml == 1) ? "OK" : "UYARI", syn, syml,
        pw ? "AKTIF" : "SIFRESIZ (Sihirbazdan acabilirsin)",
        listen_cnt,
        man
    );
    return out;
}

bool aero_av_write_eicar_test(const char *path) {
    if (!path || !*path) return false;
    char eicar[80];
    snprintf(eicar, sizeof(eicar), "%s%s", "X5O!P%@AP[4\\PZX54(P^)7CC)7}$", "EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*");
    return rt_write_file(path, eicar);
}

/* ============================================================================
 * 4. Native X11 EWMH Open-Windows Tracker
 * ============================================================================ */
typedef struct { Window xid; char title[64]; char icon[128]; bool active; bool minimized; } XWinInfo;
static XWinInfo g_xwins[32];
static int32_t g_xwin_cnt = 0;
static uint64_t g_xwin_sig = 0;

static int x11_ignore_err(Display *d, XErrorEvent *e) { (void)d; (void)e; return 0; }

static void map_class_to_icon(const char *cls, char *out, size_t n) {
    if (!cls) { snprintf(out, n, "application-x-executable"); return; }
    if (strcasestr(cls, "firefox")) snprintf(out, n, "firefox");
    else if (strcasestr(cls, "pcmanfm")) snprintf(out, n, "/usr/share/aero-os/icons/folder.png");
    else if (strcasestr(cls, "terminal")) snprintf(out, n, "/usr/share/aero-os/icons/terminal.png");
    else if (strcasestr(cls, "audacious")) snprintf(out, n, "/usr/share/aero-os/icons/music.png");
    else if (strcasestr(cls, "aero-studio")) snprintf(out, n, "/usr/share/aero-os/icons/studio.png");
    else if (strcasestr(cls, "aero-av")) snprintf(out, n, "/usr/share/aero-os/icons/shield.png");
    else if (strcasestr(cls, "libreoffice") || strcasestr(cls, "soffice")) snprintf(out, n, "libreoffice-startcenter");
    else if (strcasestr(cls, "geany")) snprintf(out, n, "geany");
    else if (strcasestr(cls, "gimp")) snprintf(out, n, "gimp");
    else if (strcasestr(cls, "mousepad")) snprintf(out, n, "org.xfce.mousepad");
    else if (strcasestr(cls, "galculator")) snprintf(out, n, "galculator");
    else snprintf(out, n, "application-x-executable");
}

int32_t rx11_poll_windows(void) {
    GdkDisplay *gd = gdk_display_get_default(); if (!gd) return 0;
    Display *dpy = GDK_DISPLAY_XDISPLAY(gd); if (!dpy) return 0;

    XErrorHandler old_h = XSetErrorHandler(x11_ignore_err);
    Window root = DefaultRootWindow(dpy);
    Atom a_list   = XInternAtom(dpy, "_NET_CLIENT_LIST", False);
    Atom a_active = XInternAtom(dpy, "_NET_ACTIVE_WINDOW", False);
    Atom a_wtype  = XInternAtom(dpy, "_NET_WM_WINDOW_TYPE", False);
    Atom a_dock   = XInternAtom(dpy, "_NET_WM_WINDOW_TYPE_DOCK", False);
    Atom a_desk   = XInternAtom(dpy, "_NET_WM_WINDOW_TYPE_DESKTOP", False);
    Atom a_state  = XInternAtom(dpy, "_NET_WM_STATE", False);
    Atom a_skip   = XInternAtom(dpy, "_NET_WM_STATE_SKIP_TASKBAR", False);
    Atom a_hidden = XInternAtom(dpy, "_NET_WM_STATE_HIDDEN", False);
    Atom a_name   = XInternAtom(dpy, "_NET_WM_NAME", False);
    Atom a_utf8   = XInternAtom(dpy, "UTF8_STRING", False);

    Atom act_type; int act_fmt; unsigned long nitems = 0, bytes_after = 0; unsigned char *prop = NULL;
    Window active_win = 0;
    if (XGetWindowProperty(dpy, root, a_active, 0, 1, False, XA_WINDOW, &act_type, &act_fmt, &nitems, &bytes_after, &prop) == Success && prop) {
        if (nitems > 0) active_win = *(Window *)prop;
        XFree(prop); prop = NULL;
    }

    g_xwin_cnt = 0;
    uint64_t hash = 0xcbf29ce484222325ULL;
    if (XGetWindowProperty(dpy, root, a_list, 0, 64, False, XA_WINDOW, &act_type, &act_fmt, &nitems, &bytes_after, &prop) == Success && prop) {
        Window *wins = (Window *)prop;
        for (unsigned long i = 0; i < nitems && g_xwin_cnt < 16; i++) {
            Window w = wins[i];
            bool skip = false, hidden = false;
            unsigned char *tp = NULL; unsigned long tn = 0;
            if (XGetWindowProperty(dpy, w, a_wtype, 0, 8, False, XA_ATOM, &act_type, &act_fmt, &tn, &bytes_after, &tp) == Success && tp) {
                Atom *ats = (Atom *)tp;
                for (unsigned long j = 0; j < tn; j++) if (ats[j] == a_dock || ats[j] == a_desk) skip = true;
                XFree(tp);
            }
            if (skip) continue;
            unsigned char *sp = NULL; unsigned long sn = 0;
            if (XGetWindowProperty(dpy, w, a_state, 0, 16, False, XA_ATOM, &act_type, &act_fmt, &sn, &bytes_after, &sp) == Success && sp) {
                Atom *ats = (Atom *)sp;
                for (unsigned long j = 0; j < sn; j++) { if (ats[j] == a_skip) skip = true; if (ats[j] == a_hidden) hidden = true; }
                XFree(sp);
            }
            if (skip) continue;
            char title[64] = "Uygulama";
            unsigned char *np = NULL; unsigned long nn = 0;
            if (XGetWindowProperty(dpy, w, a_name, 0, 64, False, a_utf8, &act_type, &act_fmt, &nn, &bytes_after, &np) == Success && np && nn > 0) {
                snprintf(title, sizeof(title), "%.22s", (char *)np); XFree(np);
            } else {
                char *wm_name = NULL;
                if (XFetchName(dpy, w, &wm_name) && wm_name) { snprintf(title, sizeof(title), "%.22s", wm_name); XFree(wm_name); }
            }
            if (strcmp(title, "AERO Panel") == 0 || strcmp(title, "AERO Menu") == 0 || strcmp(title, "AERO Power") == 0) continue;

            XClassHint ch; char ic[128] = "application-x-executable";
            if (XGetClassHint(dpy, w, &ch)) {
                map_class_to_icon(ch.res_class ? ch.res_class : ch.res_name, ic, sizeof(ic));
                if (ch.res_name) XFree(ch.res_name);
                if (ch.res_class) XFree(ch.res_class);
            }
            XWinInfo *slot = &g_xwins[g_xwin_cnt++];
            slot->xid = w;
            snprintf(slot->title, sizeof(slot->title), "%s", title);
            snprintf(slot->icon, sizeof(slot->icon), "%s", ic);
            slot->active = (w == active_win && !hidden);
            slot->minimized = hidden;

            hash ^= (uint64_t)w; hash *= 0x100000001b3ULL;
            hash ^= (uint64_t)(slot->active ? 1 : 0) + (uint64_t)(hidden ? 2 : 0); hash *= 0x100000001b3ULL;
            for (const char *c = title; *c; c++) { hash ^= (unsigned char)*c; hash *= 0x100000001b3ULL; }
        }
        XFree(prop);
    }
    XSetErrorHandler(old_h);
    g_xwin_sig = hash;
    return g_xwin_cnt;
}

uint64_t rx11_win_sig(void) { return g_xwin_sig; }
const char *rx11_win_title(int32_t i) { return (i >= 0 && i < g_xwin_cnt) ? g_xwins[i].title : ""; }
const char *rx11_win_icon(int32_t i)  { return (i >= 0 && i < g_xwin_cnt) ? g_xwins[i].icon : "application-x-executable"; }
bool rx11_win_active(int32_t i)       { return (i >= 0 && i < g_xwin_cnt) ? g_xwins[i].active : false; }
bool rx11_win_minimized(int32_t i)    { return (i >= 0 && i < g_xwin_cnt) ? g_xwins[i].minimized : false; }
uint64_t rx11_win_id(int32_t i)       { return (i >= 0 && i < g_xwin_cnt) ? (uint64_t)g_xwins[i].xid : 0; }

void rx11_win_toggle(uint64_t xid) {
    GdkDisplay *gd = gdk_display_get_default(); if (!gd || xid == 0) return;
    Display *dpy = GDK_DISPLAY_XDISPLAY(gd);
    Window root = DefaultRootWindow(dpy), target = (Window)xid;
    bool is_act = false;
    for (int i = 0; i < g_xwin_cnt; i++)
        if ((uint64_t)g_xwins[i].xid == xid && g_xwins[i].active && !g_xwins[i].minimized) { is_act = true; break; }
    if (is_act) XIconifyWindow(dpy, target, DefaultScreen(dpy));
    else {
        XEvent ev; memset(&ev, 0, sizeof(ev));
        ev.xclient.type = ClientMessage; ev.xclient.window = target;
        ev.xclient.message_type = XInternAtom(dpy, "_NET_ACTIVE_WINDOW", False);
        ev.xclient.format = 32; ev.xclient.data.l[0] = 2; ev.xclient.data.l[1] = CurrentTime;
        XSendEvent(dpy, root, False, SubstructureRedirectMask | SubstructureNotifyMask, &ev);
        XMapRaised(dpy, target);
    }
    XFlush(dpy);
}

/* ============================================================================
 * 5. Thin GTK3 C ABI Bindings (including Alt+F4 delete-event lock blocker!)
 * ============================================================================ */
typedef void (*AeroCb1)(int64_t tag);
typedef int32_t (*AeroTimerCb)(int64_t tag);
typedef void (*AeroSigCb)(void);

typedef struct { AeroCb1 fn; int64_t tag; } CbCtx;
typedef struct { AeroTimerCb fn; int64_t tag; } TimerCtx;

static void tramp_void(GtkWidget *w, gpointer ud) { (void)w; CbCtx *c = (CbCtx *)ud; if (c && c->fn) c->fn(c->tag); }
static gboolean tramp_event(GtkWidget *w, GdkEvent *ev, gpointer ud) { (void)w; (void)ev; CbCtx *c = (CbCtx *)ud; if (c && c->fn) c->fn(c->tag); return FALSE; }
static gboolean block_delete_event(GtkWidget *w, GdkEvent *ev, gpointer ud) { (void)w; (void)ev; (void)ud; return TRUE; }
static gboolean tramp_key_esc(GtkWidget *w, GdkEventKey *ev, gpointer ud) { (void)w; if (ev->keyval == GDK_KEY_Escape) { CbCtx *c = (CbCtx *)ud; if (c && c->fn) c->fn(c->tag); return TRUE; } return FALSE; }
static gboolean tramp_key_enter(GtkWidget *w, GdkEventKey *ev, gpointer ud) { (void)w; if (ev->keyval == GDK_KEY_Return || ev->keyval == GDK_KEY_KP_Enter) { CbCtx *c = (CbCtx *)ud; if (c && c->fn) c->fn(c->tag); return TRUE; } return FALSE; }
static gboolean tramp_key_f10(GtkWidget *w, GdkEventKey *ev, gpointer ud) { (void)w; if (ev->keyval == GDK_KEY_F10) { CbCtx *c = (CbCtx *)ud; if (c && c->fn) c->fn(c->tag); return TRUE; } return FALSE; }
static gboolean tramp_timer(gpointer ud) { TimerCtx *c = (TimerCtx *)ud; return (c && c->fn && c->fn(c->tag) != 0) ? TRUE : FALSE; }
static gboolean tramp_sigusr1(gpointer ud) { AeroSigCb fn = (AeroSigCb)ud; if (fn) fn(); return G_SOURCE_CONTINUE; }

static void on_panel_realize(GtkWidget *w, gpointer ud) {
    int panel_h = GPOINTER_TO_INT(ud);
    GdkWindow *gw = gtk_widget_get_window(w); if (!gw) return;
    int sw = gdk_screen_get_width(gdk_screen_get_default());
    long strut[12] = {0, 0, 0, panel_h, 0, 0, 0, 0, 0, 0, 0, sw - 1};
    gdk_property_change(gw, gdk_atom_intern("_NET_WM_STRUT_PARTIAL", FALSE),
                        gdk_atom_intern("CARDINAL", FALSE), 32, GDK_PROP_MODE_REPLACE, (const guchar *)strut, 12);
}

void agtk_init(void) { gtk_init(&g_argc, &g_argv); }
void agtk_main(void) { gtk_main(); }
void agtk_main_quit(void) { gtk_main_quit(); }
void agtk_load_css(const char *css) {
    GtkCssProvider *prov = gtk_css_provider_new();
    gtk_css_provider_load_from_data(prov, css, -1, NULL);
    gtk_style_context_add_provider_for_screen(gdk_screen_get_default(), GTK_STYLE_PROVIDER(prov), GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    g_object_unref(prov);
}
int32_t agtk_screen_w(void) { return gdk_screen_get_width(gdk_screen_get_default()); }
int32_t agtk_screen_h(void) { return gdk_screen_get_height(gdk_screen_get_default()); }

uint64_t agtk_window_new(const char *title, int32_t w, int32_t h) {
    GtkWidget *win = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    if (title && *title) gtk_window_set_title(GTK_WINDOW(win), title);
    if (w > 0 && h > 0) gtk_window_set_default_size(GTK_WINDOW(win), w, h);
    return (uint64_t)(uintptr_t)win;
}
void agtk_window_center(uint64_t win) { gtk_window_set_position(GTK_WINDOW((GtkWidget *)(uintptr_t)win), GTK_WIN_POS_CENTER); }
void agtk_window_make_dock(uint64_t win, int32_t panel_h) {
    GtkWindow *w = GTK_WINDOW((GtkWidget *)(uintptr_t)win);
    gtk_window_set_decorated(w, FALSE); gtk_window_set_skip_taskbar_hint(w, TRUE);
    gtk_window_set_skip_pager_hint(w, TRUE); gtk_window_set_keep_above(w, TRUE);
    gtk_window_set_type_hint(w, GDK_WINDOW_TYPE_HINT_DOCK); gtk_window_stick(w);
    g_signal_connect(G_OBJECT(w), "realize", G_CALLBACK(on_panel_realize), GINT_TO_POINTER(panel_h));
}
void agtk_window_make_popup(uint64_t win) {
    GtkWindow *w = GTK_WINDOW((GtkWidget *)(uintptr_t)win);
    gtk_window_set_decorated(w, FALSE); gtk_window_set_skip_taskbar_hint(w, TRUE);
    gtk_window_set_skip_pager_hint(w, TRUE); gtk_window_set_keep_above(w, TRUE);
    gtk_window_set_type_hint(w, GDK_WINDOW_TYPE_HINT_DIALOG);
}
void agtk_window_fullscreen(uint64_t win) {
    GtkWindow *w = GTK_WINDOW((GtkWidget *)(uintptr_t)win);
    gtk_window_set_decorated(w, FALSE); gtk_window_set_keep_above(w, TRUE); gtk_window_fullscreen(w);
}
void agtk_window_block_close(uint64_t win) {
    g_signal_connect((GtkWidget *)(uintptr_t)win, "delete-event", G_CALLBACK(block_delete_event), NULL);
}
void agtk_window_move(uint64_t win, int32_t x, int32_t y) { gtk_window_move(GTK_WINDOW((GtkWidget *)(uintptr_t)win), x, y); }
void agtk_window_show_all(uint64_t win) { gtk_widget_show_all((GtkWidget *)(uintptr_t)win); }
void agtk_window_hide(uint64_t win) { gtk_widget_hide((GtkWidget *)(uintptr_t)win); }
void agtk_window_present(uint64_t win) { gtk_window_present(GTK_WINDOW((GtkWidget *)(uintptr_t)win)); }
bool agtk_window_visible(uint64_t win) { return gtk_widget_get_visible((GtkWidget *)(uintptr_t)win) ? true : false; }
void agtk_window_opacity(uint64_t win, int32_t pct) {
    double o = (double)pct / 100.0; if (o < 0.0) o = 0.0; if (o > 1.0) o = 1.0;
    gtk_widget_set_opacity((GtkWidget *)(uintptr_t)win, o);
}

uint64_t agtk_box_new(int32_t vertical, int32_t spacing) { return (uint64_t)(uintptr_t)gtk_box_new(vertical ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, spacing); }
void agtk_box_pack(uint64_t box, uint64_t child, int32_t expand, int32_t fill, int32_t pad) {
    gtk_box_pack_start(GTK_BOX((GtkWidget *)(uintptr_t)box), (GtkWidget *)(uintptr_t)child, expand != 0, fill != 0, (guint)pad);
}
void agtk_box_clear(uint64_t box) {
    GtkContainer *c = GTK_CONTAINER((GtkWidget *)(uintptr_t)box);
    GList *kids = gtk_container_get_children(c);
    for (GList *l = kids; l != NULL; l = l->next) gtk_widget_destroy(GTK_WIDGET(l->data));
    g_list_free(kids);
}
void agtk_container_add(uint64_t parent, uint64_t child) { gtk_container_add(GTK_CONTAINER((GtkWidget *)(uintptr_t)parent), (GtkWidget *)(uintptr_t)child); }
uint64_t agtk_scrolled_new(void) { GtkWidget *sc = gtk_scrolled_window_new(NULL, NULL); gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(sc), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC); return (uint64_t)(uintptr_t)sc; }
uint64_t agtk_scrolled_new_both(void) { GtkWidget *sc = gtk_scrolled_window_new(NULL, NULL); gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(sc), GTK_POLICY_AUTOMATIC, GTK_POLICY_AUTOMATIC); return (uint64_t)(uintptr_t)sc; }
uint64_t agtk_button_new(void) { return (uint64_t)(uintptr_t)gtk_button_new(); }
uint64_t agtk_button_new_label(const char *lbl) { return (uint64_t)(uintptr_t)gtk_button_new_with_label(lbl ? lbl : ""); }
void agtk_button_set_label(uint64_t btn, const char *lbl) { gtk_button_set_label(GTK_BUTTON((GtkWidget *)(uintptr_t)btn), lbl ? lbl : ""); }
void agtk_button_align_left(uint64_t btn) { GtkWidget *ch = gtk_bin_get_child(GTK_BIN((GtkWidget *)(uintptr_t)btn)); if (ch && GTK_IS_LABEL(ch)) gtk_label_set_xalign(GTK_LABEL(ch), 0.0f); }
void agtk_set_tooltip(uint64_t w, const char *tip) { gtk_widget_set_tooltip_text((GtkWidget *)(uintptr_t)w, tip ? tip : ""); }

uint64_t agtk_label_new(const char *txt) { return (uint64_t)(uintptr_t)gtk_label_new(txt ? txt : ""); }
void agtk_label_set_text(uint64_t lbl, const char *txt) { gtk_label_set_text(GTK_LABEL((GtkWidget *)(uintptr_t)lbl), txt ? txt : ""); }
void agtk_label_align_left(uint64_t lbl) { gtk_label_set_xalign(GTK_LABEL((GtkWidget *)(uintptr_t)lbl), 0.0f); }
void agtk_label_wrap(uint64_t lbl) { gtk_label_set_line_wrap(GTK_LABEL((GtkWidget *)(uintptr_t)lbl), TRUE); }

uint64_t agtk_entry_new(const char *placeholder, int32_t is_password) {
    GtkWidget *e = gtk_entry_new();
    if (placeholder && *placeholder) gtk_entry_set_placeholder_text(GTK_ENTRY(e), placeholder);
    if (is_password) gtk_entry_set_visibility(GTK_ENTRY(e), FALSE);
    return (uint64_t)(uintptr_t)e;
}
uint64_t agtk_search_entry_new(const char *placeholder) {
    GtkWidget *e = gtk_search_entry_new();
    if (placeholder && *placeholder) gtk_entry_set_placeholder_text(GTK_ENTRY(e), placeholder);
    return (uint64_t)(uintptr_t)e;
}
const char *agtk_entry_get_text(uint64_t entry) { const char *t = gtk_entry_get_text(GTK_ENTRY((GtkWidget *)(uintptr_t)entry)); return t ? t : ""; }
void agtk_entry_set_text(uint64_t entry, const char *txt) { gtk_entry_set_text(GTK_ENTRY((GtkWidget *)(uintptr_t)entry), txt ? txt : ""); }
void agtk_grab_focus(uint64_t w) { gtk_widget_grab_focus((GtkWidget *)(uintptr_t)w); }

uint64_t agtk_textview_new(int32_t editable) {
    GtkWidget *tv = gtk_text_view_new();
    gtk_text_view_set_editable(GTK_TEXT_VIEW(tv), editable != 0);
    gtk_text_view_set_wrap_mode(GTK_TEXT_VIEW(tv), GTK_WRAP_WORD_CHAR);
    return (uint64_t)(uintptr_t)tv;
}
void agtk_textview_set_text(uint64_t tv, const char *txt) { gtk_text_buffer_set_text(gtk_text_view_get_buffer(GTK_TEXT_VIEW((GtkWidget *)(uintptr_t)tv)), txt ? txt : "", -1); }
const char *agtk_textview_get_text(uint64_t tv) {
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW((GtkWidget *)(uintptr_t)tv));
    GtkTextIter s, e; gtk_text_buffer_get_bounds(buf, &s, &e);
    gchar *txt = gtk_text_buffer_get_text(buf, &s, &e, FALSE);
    char *copy = strdup(txt ? txt : ""); g_free(txt); return copy;
}

uint64_t agtk_combo_new(void) { return (uint64_t)(uintptr_t)gtk_combo_box_text_new(); }
void agtk_combo_add(uint64_t combo, const char *txt) { gtk_combo_box_text_append_text(GTK_COMBO_BOX_TEXT((GtkWidget *)(uintptr_t)combo), txt ? txt : ""); }
void agtk_combo_set_active(uint64_t combo, int32_t idx) { gtk_combo_box_set_active(GTK_COMBO_BOX((GtkWidget *)(uintptr_t)combo), idx); }
int32_t agtk_combo_get_active(uint64_t combo) { return gtk_combo_box_get_active(GTK_COMBO_BOX((GtkWidget *)(uintptr_t)combo)); }

uint64_t agtk_check_new(const char *lbl, int32_t active) { GtkWidget *c = gtk_check_button_new_with_label(lbl ? lbl : ""); gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(c), active != 0); return (uint64_t)(uintptr_t)c; }
int32_t agtk_check_get(uint64_t chk) { return gtk_toggle_button_get_active(GTK_TOGGLE_BUTTON((GtkWidget *)(uintptr_t)chk)) ? 1 : 0; }
void agtk_check_set(uint64_t chk, int32_t active) { gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON((GtkWidget *)(uintptr_t)chk), active != 0); }

uint64_t agtk_progress_new(void) { GtkWidget *p = gtk_progress_bar_new(); gtk_progress_bar_set_show_text(GTK_PROGRESS_BAR(p), TRUE); return (uint64_t)(uintptr_t)p; }
void agtk_progress_set(uint64_t pb, int32_t pct, const char *txt) {
    GtkProgressBar *p = GTK_PROGRESS_BAR((GtkWidget *)(uintptr_t)pb);
    double f = (double)pct / 100.0; if (f < 0.0) f = 0.0; if (f > 1.0) f = 1.0;
    gtk_progress_bar_set_fraction(p, f);
    if (txt) gtk_progress_bar_set_text(p, txt);
}

uint64_t agtk_notebook_new(void) { GtkWidget *nb = gtk_notebook_new(); gtk_notebook_set_show_tabs(GTK_NOTEBOOK(nb), FALSE); gtk_notebook_set_show_border(GTK_NOTEBOOK(nb), FALSE); return (uint64_t)(uintptr_t)nb; }
void agtk_notebook_add(uint64_t nb, uint64_t page) { gtk_notebook_append_page(GTK_NOTEBOOK((GtkWidget *)(uintptr_t)nb), (GtkWidget *)(uintptr_t)page, NULL); }
void agtk_notebook_set_page(uint64_t nb, int32_t idx) { gtk_notebook_set_current_page(GTK_NOTEBOOK((GtkWidget *)(uintptr_t)nb), idx); }

uint64_t agtk_image_load(const char *icon_or_path, int32_t size) {
    if (icon_or_path && access(icon_or_path, R_OK) == 0) {
        GdkPixbuf *pb = gdk_pixbuf_new_from_file_at_scale(icon_or_path, size, size, TRUE, NULL);
        if (pb) { GtkWidget *img = gtk_image_new_from_pixbuf(pb); g_object_unref(pb); return (uint64_t)(uintptr_t)img; }
    }
    GtkIconTheme *theme = gtk_icon_theme_get_default();
    if (icon_or_path && gtk_icon_theme_has_icon(theme, icon_or_path)) {
        GdkPixbuf *pb = gtk_icon_theme_load_icon(theme, icon_or_path, size, GTK_ICON_LOOKUP_FORCE_SIZE, NULL);
        if (pb) { GtkWidget *img = gtk_image_new_from_pixbuf(pb); g_object_unref(pb); return (uint64_t)(uintptr_t)img; }
    }
    GtkWidget *fb = gtk_image_new_from_icon_name(icon_or_path ? icon_or_path : "application-x-executable", GTK_ICON_SIZE_LARGE_TOOLBAR);
    gtk_image_set_pixel_size(GTK_IMAGE(fb), size);
    return (uint64_t)(uintptr_t)fb;
}
uint64_t agtk_image_load_rect(const char *path, int32_t w, int32_t h) {
    if (path && access(path, R_OK) == 0) {
        GdkPixbuf *pb = gdk_pixbuf_new_from_file_at_scale(path, w, h, FALSE, NULL);
        if (pb) { GtkWidget *img = gtk_image_new_from_pixbuf(pb); g_object_unref(pb); return (uint64_t)(uintptr_t)img; }
    }
    return (uint64_t)(uintptr_t)gtk_image_new();
}
void agtk_image_set_rect(uint64_t img, const char *path, int32_t w, int32_t h) {
    if (path && access(path, R_OK) == 0) {
        GdkPixbuf *pb = gdk_pixbuf_new_from_file_at_scale(path, w, h, FALSE, NULL);
        if (pb) { gtk_image_set_from_pixbuf(GTK_IMAGE((GtkWidget *)(uintptr_t)img), pb); g_object_unref(pb); }
    }
}

void agtk_add_class(uint64_t w, const char *cls) { gtk_style_context_add_class(gtk_widget_get_style_context((GtkWidget *)(uintptr_t)w), cls); }
void agtk_remove_class(uint64_t w, const char *cls) { gtk_style_context_remove_class(gtk_widget_get_style_context((GtkWidget *)(uintptr_t)w), cls); }
void agtk_set_size(uint64_t w, int32_t width, int32_t height) { gtk_widget_set_size_request((GtkWidget *)(uintptr_t)w, width, height); }
void agtk_set_margins(uint64_t w, int32_t l, int32_t r, int32_t t, int32_t b) {
    GtkWidget *gw = (GtkWidget *)(uintptr_t)w;
    gtk_widget_set_margin_start(gw, l); gtk_widget_set_margin_end(gw, r);
    gtk_widget_set_margin_top(gw, t); gtk_widget_set_margin_bottom(gw, b);
}
void agtk_set_sensitive(uint64_t w, int32_t s) { gtk_widget_set_sensitive((GtkWidget *)(uintptr_t)w, s != 0); }

void agtk_on_clicked(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "clicked", G_CALLBACK(tramp_void), c, (GClosureNotify)free, 0); }
void agtk_on_hover(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "enter-notify-event", G_CALLBACK(tramp_event), c, (GClosureNotify)free, 0); }
void agtk_on_search_changed(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "search-changed", G_CALLBACK(tramp_void), c, (GClosureNotify)free, 0); }
void agtk_on_changed(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "changed", G_CALLBACK(tramp_void), c, (GClosureNotify)free, 0); }
void agtk_on_activate(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "activate", G_CALLBACK(tramp_void), c, (GClosureNotify)free, 0); }
void agtk_on_key_escape(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "key-press-event", G_CALLBACK(tramp_key_esc), c, (GClosureNotify)free, 0); }
void agtk_on_key_enter(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "key-press-event", G_CALLBACK(tramp_key_enter), c, (GClosureNotify)free, 0); }
void agtk_on_key_f10(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "key-press-event", G_CALLBACK(tramp_key_f10), c, (GClosureNotify)free, 0); }
void agtk_on_focus_out(uint64_t w, void *cb, int64_t tag) { CbCtx *c = (CbCtx *)malloc(sizeof(CbCtx)); c->fn = (AeroCb1)cb; c->tag = tag; g_signal_connect_data((GtkWidget *)(uintptr_t)w, "focus-out-event", G_CALLBACK(tramp_event), c, (GClosureNotify)free, 0); }
void agtk_on_destroy_quit(uint64_t w) { g_signal_connect((GtkWidget *)(uintptr_t)w, "destroy", G_CALLBACK(gtk_main_quit), NULL); }
void agtk_timeout_sec(int32_t sec, void *cb, int64_t tag) { TimerCtx *c = (TimerCtx *)malloc(sizeof(TimerCtx)); c->fn = (AeroTimerCb)cb; c->tag = tag; g_timeout_add_seconds_full(G_PRIORITY_DEFAULT, (guint)sec, tramp_timer, c, (GDestroyNotify)free); }
void agtk_timeout_ms(int32_t ms, void *cb, int64_t tag) { TimerCtx *c = (TimerCtx *)malloc(sizeof(TimerCtx)); c->fn = (AeroTimerCb)cb; c->tag = tag; g_timeout_add_full(G_PRIORITY_DEFAULT, (guint)ms, tramp_timer, c, (GDestroyNotify)free); }
void agtk_on_sigusr1(void *cb) { g_unix_signal_add(SIGUSR1, tramp_sigusr1, cb); }
