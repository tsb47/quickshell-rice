#define _POSIX_C_SOURCE 200809L
/* Read-only lock and output-power observer. No locking or power-setting calls. */
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "lock-notify-client.h"
#include "output-power-client.h"

struct state;
struct output {
    struct state *state;
    struct output *next;
    struct wl_output *object;
    struct zwlr_output_power_v1 *power;
    uint32_t id;
    char *name;
    int on;
};
struct state {
    struct hyprland_lock_notifier_v1 *lock_manager;
    struct zwlr_output_power_manager_v1 *power_manager;
    struct output *outputs;
    bool locked, ready;
};

static void json_string(const char *text) {
    putchar('"');
    for (const unsigned char *p = (const unsigned char *)text; *p; ++p) {
        if (*p == '"' || *p == '\\') putchar('\\');
        if (*p < 32) printf("\\u%04x", *p); else putchar(*p);
    }
    putchar('"');
}
static void publish(struct state *s) {
    if (!s->ready) return;
    printf("{\"locked\":%s,\"outputs\":{", s->locked ? "true" : "false");
    bool first = true;
    for (struct output *o = s->outputs; o; o = o->next) {
        if (!o->name) continue;
        if (!first) putchar(',');
        first = false;
        json_string(o->name);
        printf(":%s", o->on < 0 ? "null" : o->on ? "true" : "false");
    }
    puts("}}");
    fflush(stdout);
}
static void locked(void *data, struct hyprland_lock_notification_v1 *notification) {
    (void)notification;
    struct state *s = data;
    if (!s->locked) { s->locked = true; publish(s); }
}
static void unlocked(void *data, struct hyprland_lock_notification_v1 *notification) {
    (void)notification;
    struct state *s = data;
    if (s->locked) { s->locked = false; publish(s); }
}
static void power_mode(void *data, struct zwlr_output_power_v1 *power, uint32_t mode) {
    (void)power;
    struct output *o = data;
    int on = mode == ZWLR_OUTPUT_POWER_V1_MODE_ON;
    if (on != o->on) { o->on = on; publish(o->state); }
}
static void power_failed(void *data, struct zwlr_output_power_v1 *power) {
    struct output *o = data;
    zwlr_output_power_v1_destroy(power);
    o->power = NULL;
    o->on = -1;
    publish(o->state);
}
static const struct zwlr_output_power_v1_listener power_listener = {power_mode, power_failed};
static void attach_power(struct output *o) {
    if (!o->state->power_manager || o->power) return;
    o->power = zwlr_output_power_manager_v1_get_output_power(o->state->power_manager, o->object);
    zwlr_output_power_v1_add_listener(o->power, &power_listener, o);
}
static void geometry(void *data, struct wl_output *output, int32_t x, int32_t y,
                     int32_t pw, int32_t ph, int32_t subpixel, const char *make,
                     const char *model, int32_t transform) {
    (void)data; (void)output; (void)x; (void)y; (void)pw; (void)ph;
    (void)subpixel; (void)make; (void)model; (void)transform;
}
static void mode(void *data, struct wl_output *o, uint32_t flags, int32_t w, int32_t h, int32_t refresh) {
    (void)data; (void)o; (void)flags; (void)w; (void)h; (void)refresh;
}
static void done(void *data, struct wl_output *o) { (void)data; (void)o; }
static void scale(void *data, struct wl_output *o, int32_t factor) { (void)data; (void)o; (void)factor; }
static void name(void *data, struct wl_output *output, const char *value) {
    (void)output;
    struct output *o = data;
    free(o->name); o->name = strdup(value);
    publish(o->state);
}
static void description(void *data, struct wl_output *o, const char *value) { (void)data; (void)o; (void)value; }
static const struct wl_output_listener output_listener = {geometry, mode, done, scale, name, description};
static void global(void *data, struct wl_registry *registry, uint32_t id, const char *interface, uint32_t version) {
    struct state *s = data;
    if (!strcmp(interface, "hyprland_lock_notifier_v1")) {
        s->lock_manager = wl_registry_bind(registry, id, &hyprland_lock_notifier_v1_interface, 1);
    } else if (!strcmp(interface, "zwlr_output_power_manager_v1")) {
        s->power_manager = wl_registry_bind(registry, id, &zwlr_output_power_manager_v1_interface, 1);
        for (struct output *o = s->outputs; o; o = o->next) attach_power(o);
    } else if (!strcmp(interface, "wl_output")) {
        struct output *o = calloc(1, sizeof(*o));
        if (!o) exit(1);
        o->state = s; o->id = id; o->on = -1;
        o->next = s->outputs; s->outputs = o;
        o->object = wl_registry_bind(registry, id, &wl_output_interface, version < 4 ? version : 4);
        wl_output_add_listener(o->object, &output_listener, o);
        attach_power(o);
    }
}
static void removed(void *data, struct wl_registry *registry, uint32_t id) {
    (void)registry;
    struct state *s = data;
    struct output **link = &s->outputs;
    while (*link) {
        struct output *o = *link;
        if (o->id == id) {
            *link = o->next;
            if (o->power) zwlr_output_power_v1_destroy(o->power);
            wl_output_destroy(o->object);
            free(o->name); free(o);
            publish(s); return;
        }
        link = &o->next;
    }
}
int main(int argc, char **argv) {
    bool once = argc == 2 && !strcmp(argv[1], "--once");
    if (argc > 1 && !once) { fputs("usage: rice-session-activity [--once]\n", stderr); return 2; }
    alarm(4);
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) return 1;
    struct state state = {0};
    struct wl_registry *registry = wl_display_get_registry(display);
    static const struct wl_registry_listener registry_listener = {global, removed};
    wl_registry_add_listener(registry, &registry_listener, &state);
    if (wl_display_roundtrip(display) < 0 || !state.lock_manager) return 1;
    struct hyprland_lock_notification_v1 *notification = hyprland_lock_notifier_v1_get_lock_notification(state.lock_manager);
    static const struct hyprland_lock_notification_v1_listener lock_listener = {locked, unlocked};
    hyprland_lock_notification_v1_add_listener(notification, &lock_listener, &state);
    if (wl_display_roundtrip(display) < 0) return 1;
    state.ready = true;
    publish(&state);
    alarm(0);
    if (!once) while (wl_display_dispatch(display) >= 0) {}
    wl_display_disconnect(display);
    return once ? 0 : 1;
}
