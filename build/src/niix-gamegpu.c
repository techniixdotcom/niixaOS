#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <dlfcn.h>
#include <ctype.h>

static const char *game_id(void)
{
    const char *id = getenv("SteamGameId");
    if (!id || !*id)
        id = getenv("SteamAppId");
    return (id && *id && strcmp(id, "0") != 0) ? id : NULL;
}

static void own_exe(char *exe, size_t size)
{
    ssize_t n = readlink("/proc/self/exe", exe, size - 1);
    exe[n > 0 ? n : 0] = '\0';
}

static int is_webhelper(const char *exe)
{
    const char *base = strrchr(exe, '/');
    base = base ? base + 1 : exe;
    return strncmp(base, "steamwebhelper", 14) == 0;
}

static int is_steam_helper(const char *exe)
{
    const char *base = strrchr(exe, '/');
    base = base ? base + 1 : exe;
    return strncmp(base, "fossilize_replay", 16) == 0;
}

static void request_gamemode(void)
{
    const char *off = getenv("NIIX_GAMEMODE");
    if (off && strcmp(off, "0") == 0)
        return;

    dlopen("libgamemodeauto.so.0", RTLD_NOW | RTLD_GLOBAL);
}

static int own_fps_limit(void)
{
    char path[4096], line[512];
    const char *cfg = getenv("XDG_CONFIG_HOME"), *home = getenv("HOME");
    if (cfg && *cfg)
        snprintf(path, sizeof path, "%s/MangoHud/MangoHud.conf", cfg);
    else if (home && *home)
        snprintf(path, sizeof path, "%s/.config/MangoHud/MangoHud.conf", home);
    else
        return 0;
    FILE *f = fopen(path, "re");
    if (!f)
        return 0;
    int found = 0;
    while (!found && fgets(line, sizeof line, f)) {
        const char *p = line;
        while (isspace((unsigned char) *p))
            p++;
        found = strncmp(p, "fps_limit", 9) == 0 && (p[9] == '=' || isspace((unsigned char) p[9]));
    }
    fclose(f);
    return found;
}

static void fps_limit(void)
{
    const char *off = getenv("NIIX_FPS_LIMIT"), *run = getenv("XDG_RUNTIME_DIR");
    char path[4096], value[256];
    int rate = 0;

    if ((off && strcmp(off, "0") == 0) || getenv("GAMESCOPE_WAYLAND_DISPLAY") || !run || !*run)
        return;
    if (getenv("MANGOHUD_CONFIG") || getenv("NIIX_FPS_LIMIT_SET"))
        return;
    snprintf(path, sizeof path, "%s/niix-vrr-rate", run);
    FILE *f = fopen(path, "re");
    if (!f)
        return;
    if (fscanf(f, "%d", &rate) != 1)
        rate = 0;
    fclose(f);
    if (rate < 48 || rate > 1000 || own_fps_limit())
        return;

    if (getenv("MANGOHUD"))
        snprintf(value, sizeof value, "read_cfg,fps_limit=%d,0", rate - 3);
    else
        snprintf(value, sizeof value, "read_cfg,no_display,fps_limit=%d,0", rate - 3);
    setenv("MANGOHUD_CONFIG", value, 1);
    setenv("MANGOHUD", "1", 0);
    setenv("NIIX_FPS_LIMIT_SET", "1", 1);
}

__attribute__((constructor)) static void niix_gamegpu(void)
{
    const char *list = getenv("NIIX_GAME_ENV");
    const char *id = game_id();
    char exe[4096], buf[2048], set[2048] = "";

    if (!id)
        return;
    own_exe(exe, sizeof exe);
    if (is_webhelper(exe) || is_steam_helper(exe))
        return;
    request_gamemode();
    fps_limit();
    if (!list || !*list)
        return;

    snprintf(buf, sizeof buf, "%s", list);
    for (char *save = NULL, *item = strtok_r(buf, " ", &save); item; item = strtok_r(NULL, " ", &save)) {
        char *eq = strchr(item, '=');
        if (!eq || eq == item)
            continue;
        *eq = '\0';
        if (getenv(item))
            continue;
        setenv(item, eq + 1, 0);
        size_t used = strlen(set);
        snprintf(set + used, sizeof set - used, "%s%s", used ? " " : "", item);
    }
    if (!*set)
        return;

    char path[64];
    snprintf(path, sizeof path, "/tmp/niix-gamegpu-%u.log", (unsigned) getuid());
    FILE *log = fopen(path, "ae");
    if (log) {
        fprintf(log, "game %s: %s <- %s\n", id, exe, set);
        fclose(log);
    }
}
