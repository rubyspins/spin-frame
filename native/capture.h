// Live pictures of other apps' windows, through Wayland's standard capture
// protocols. Knows nothing of GTK: it is given the display connection, whose
// owner dispatches the events, and hands over pixels.
// spin_frame/pictures takes it into the program, so only apps with pictures need Wayland's headers.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>
#include "protocols/ext-foreign-toplevel-list.h"
#include "protocols/ext-image-capture-source.h"
#include "protocols/ext-image-copy-capture.h"
#include "protocols/ext-foreign-toplevel-list-code.h"
#include "protocols/ext-image-capture-source-code.h"
#include "protocols/ext-image-copy-capture-code.h"

// Declared here, because sys/mman.h does so only for _GNU_SOURCE and may be in already.
int memfd_create(const char *name, unsigned int flags);
#ifndef MFD_CLOEXEC
#define MFD_CLOEXEC 1U
#endif

typedef void (*frame_fn)(long number, void *pixels, int width, int height, int stride);

struct window {
  struct wl_list link;
  struct ext_foreign_toplevel_handle_v1 *handle;
  char *identifier;
};

static struct wl_display *display;
// The list of windows has a queue of its own, so it can be brought up to date at
// any time without handling anyone else's events.
static struct wl_event_queue *list_queue;
static struct wl_shm *shm;
static struct ext_foreign_toplevel_list_v1 *list;
static struct ext_foreign_toplevel_image_capture_source_manager_v1 *sources;
static struct ext_image_copy_capture_manager_v1 *captures;
static struct wl_list windows;

// One window being captured. number comes back with each of its pictures.
struct capture {
  struct ext_image_copy_capture_session_v1 *session;
  struct ext_image_copy_capture_frame_v1 *frame;
  struct wl_buffer *buffer;
  void *pixels;
  // Where pictures are made smaller, small enough for wanted_width.
  uint32_t *small;
  uint32_t wanted_width;
  size_t size;
  uint32_t width, height;
  int resized, has_format;
  frame_fn on_frame;
  long number;
};

static void window_closed(void *data, struct ext_foreign_toplevel_handle_v1 *handle) {
  struct window *window = data;
  wl_list_remove(&window->link);
  ext_foreign_toplevel_handle_v1_destroy(handle);
  free(window->identifier);
  free(window);
}
static void ignore_done(void *data, struct ext_foreign_toplevel_handle_v1 *handle) {}
static void ignore_text(void *data, struct ext_foreign_toplevel_handle_v1 *handle, const char *text) {}
static void window_identifier(void *data, struct ext_foreign_toplevel_handle_v1 *handle, const char *text) {
  struct window *window = data;
  free(window->identifier);
  window->identifier = strdup(text);
}
static const struct ext_foreign_toplevel_handle_v1_listener window_listener = {
  .closed = window_closed, .done = ignore_done, .title = ignore_text, .app_id = ignore_text, .identifier = window_identifier,
};

static void list_window(void *data, struct ext_foreign_toplevel_list_v1 *from, struct ext_foreign_toplevel_handle_v1 *handle) {
  struct window *window = calloc(1, sizeof *window);
  if (!window) return;
  window->handle = handle;
  wl_list_insert(&windows, &window->link);
  ext_foreign_toplevel_handle_v1_add_listener(handle, &window_listener, window);
}
static void list_finished(void *data, struct ext_foreign_toplevel_list_v1 *from) {}
static const struct ext_foreign_toplevel_list_v1_listener list_listener = { .toplevel = list_window, .finished = list_finished };

static void found(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
  if (!strcmp(interface, wl_shm_interface.name)) shm = wl_registry_bind(registry, name, &wl_shm_interface, 1);
  else if (!strcmp(interface, ext_foreign_toplevel_list_v1_interface.name)) list = wl_registry_bind(registry, name, &ext_foreign_toplevel_list_v1_interface, 1);
  else if (!strcmp(interface, ext_foreign_toplevel_image_capture_source_manager_v1_interface.name)) sources = wl_registry_bind(registry, name, &ext_foreign_toplevel_image_capture_source_manager_v1_interface, 1);
  else if (!strcmp(interface, ext_image_copy_capture_manager_v1_interface.name)) captures = wl_registry_bind(registry, name, &ext_image_copy_capture_manager_v1_interface, 1);
}
static void lost(void *data, struct wl_registry *registry, uint32_t name) {}
static const struct wl_registry_listener registry_listener = { .global = found, .global_remove = lost };

// Says whether the compositor can capture windows.
int spin_capture_connect(void *wl_display) {
  if (!wl_display) return 0;
  display = wl_display;
  wl_list_init(&windows);
  list_queue = wl_display_create_queue(display);
  struct wl_display *queued = wl_proxy_create_wrapper(display);
  wl_proxy_set_queue((struct wl_proxy *)queued, list_queue);
  struct wl_registry *registry = wl_display_get_registry(queued);
  wl_proxy_wrapper_destroy(queued);
  wl_registry_add_listener(registry, &registry_listener, NULL);
  wl_display_roundtrip_queue(display, list_queue);
  if (!shm || !list || !sources || !captures) return 0;
  ext_foreign_toplevel_list_v1_add_listener(list, &list_listener, NULL);
  // Pictures come with the owner's events.
  wl_proxy_set_queue((struct wl_proxy *)shm, NULL);
  wl_proxy_set_queue((struct wl_proxy *)captures, NULL);
  wl_proxy_set_queue((struct wl_proxy *)sources, NULL);
  return 1;
}

static void drop_buffer(struct capture *c) {
  if (c->buffer) wl_buffer_destroy(c->buffer);
  if (c->pixels) munmap(c->pixels, c->size);
  free(c->small);
  c->buffer = NULL;
  c->pixels = NULL;
  c->small = NULL;
}

static int make_buffer(struct capture *c) {
  drop_buffer(c);
  c->size = (size_t)c->width * c->height * 4;
  if (c->size > INT32_MAX) return 0;
  int fd = memfd_create("spin-frame-capture", MFD_CLOEXEC);
  if (fd < 0) return 0;
  void *pixels = ftruncate(fd, c->size) < 0 ? MAP_FAILED : mmap(NULL, c->size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  if (pixels == MAP_FAILED) { close(fd); return 0; }
  c->pixels = pixels;
  struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, c->size);
  c->buffer = wl_shm_pool_create_buffer(pool, 0, c->width, c->height, c->width * 4, WL_SHM_FORMAT_XRGB8888);
  wl_shm_pool_destroy(pool);
  close(fd);
  return 1;
}

static void frame_transform(void *data, struct ext_image_copy_capture_frame_v1 *f, uint32_t transform) {}
static void frame_damage(void *data, struct ext_image_copy_capture_frame_v1 *f, int32_t x, int32_t y, int32_t w, int32_t h) {}
static void frame_time(void *data, struct ext_image_copy_capture_frame_v1 *f, uint32_t hi, uint32_t lo, uint32_t nsec) {}

static void drop_frame(struct capture *c) {
  if (c->frame) ext_image_copy_capture_frame_v1_destroy(c->frame);
  c->frame = NULL;
}

// Averages blocks of times by times pixels into small. The three
// colors are added up in one number, 20 bits each: room for 256 pixels.
// GCC uses vector instructions for it at -O3 only, which makes it 3 times faster.
#if defined(__GNUC__) && !defined(__clang__)
__attribute__((optimize("O3")))
#endif
static void shrink(struct capture *c, uint32_t times, uint32_t width, uint32_t height) {
  const uint32_t *pixels = c->pixels;
  uint32_t count = times * times;
  for (uint32_t y = 0; y < height; y++) {
    for (uint32_t x = 0; x < width; x++) {
      uint64_t sum = 0;
      for (uint32_t dy = 0; dy < times; dy++) {
        const uint32_t *row = pixels + (size_t)(y * times + dy) * c->width + x * times;
        for (uint32_t dx = 0; dx < times; dx++) {
          uint64_t pixel = row[dx];
          sum += (pixel & 0xff) | (pixel & 0xff00) << 12 | (pixel & 0xff0000) << 24;
        }
      }
      uint32_t blue = (sum & 0xfffff) / count, green = (sum >> 20 & 0xfffff) / count, red = (sum >> 40 & 0xfffff) / count;
      c->small[(size_t)y * width + x] = 0xff000000u | red << 16 | green << 8 | blue;
    }
  }
}

// The callback may stop the capture, so nothing here touches it afterwards.
static void frame_ready(void *data, struct ext_image_copy_capture_frame_v1 *f) {
  struct capture *c = data;
  drop_frame(c);
  uint32_t times = c->width / c->wanted_width;
  if (times > 16) times = 16;
  if (times > c->height) times = c->height;
  if (times > 1 && !c->small) c->small = malloc((size_t)(c->width / times) * (c->height / times) * 4);
  if (times < 2 || !c->small) {
    c->on_frame(c->number, c->pixels, c->width, c->height, c->width * 4);
    return;
  }
  uint32_t width = c->width / times, height = c->height / times;
  shrink(c, times, width, height);
  c->on_frame(c->number, c->small, width, height, width * 4);
}

static void frame_failed(void *data, struct ext_image_copy_capture_frame_v1 *f, uint32_t reason) {
  struct capture *c = data;
  drop_frame(c);
  // The window was resized: its new size comes next, and starts a new picture.
  if (reason == EXT_IMAGE_COPY_CAPTURE_FRAME_V1_FAILURE_REASON_BUFFER_CONSTRAINTS) return;
  c->on_frame(c->number, NULL, 0, 0, 0);
}

static const struct ext_image_copy_capture_frame_v1_listener frame_listener = {
  .transform = frame_transform, .damage = frame_damage, .presentation_time = frame_time, .ready = frame_ready, .failed = frame_failed,
};

// Asks for the next picture. It comes once the window has changed since the
// last one, so a window that stands still costs nothing.
void spin_capture_next(void *handle) {
  struct capture *c = handle;
  if (c->frame || !c->has_format || !c->width || !c->height) return;
  int whole = c->resized || !c->buffer;
  if (whole && !make_buffer(c)) return;
  c->resized = 0;
  c->frame = ext_image_copy_capture_session_v1_create_frame(c->session);
  ext_image_copy_capture_frame_v1_add_listener(c->frame, &frame_listener, c);
  ext_image_copy_capture_frame_v1_attach_buffer(c->frame, c->buffer);
  if (whole) ext_image_copy_capture_frame_v1_damage_buffer(c->frame, 0, 0, c->width, c->height);
  ext_image_copy_capture_frame_v1_capture(c->frame);
  wl_display_flush(display);
}

static void session_size(void *data, struct ext_image_copy_capture_session_v1 *s, uint32_t w, uint32_t h) {
  struct capture *c = data;
  c->resized = c->resized || w != c->width || h != c->height;
  c->width = w;
  c->height = h;
}
static void session_shm(void *data, struct ext_image_copy_capture_session_v1 *s, uint32_t format) {
  if (format == WL_SHM_FORMAT_XRGB8888) ((struct capture *)data)->has_format = 1;
}
static void session_device(void *data, struct ext_image_copy_capture_session_v1 *s, struct wl_array *device) {}
static void session_dmabuf(void *data, struct ext_image_copy_capture_session_v1 *s, uint32_t format, struct wl_array *modifiers) {}
static void session_done(void *data, struct ext_image_copy_capture_session_v1 *s) { spin_capture_next(data); }
static void session_stopped(void *data, struct ext_image_copy_capture_session_v1 *s) {
  struct capture *c = data;
  c->on_frame(c->number, NULL, 0, 0, 0);
}
static const struct ext_image_copy_capture_session_v1_listener session_listener = {
  .buffer_size = session_size, .shm_format = session_shm, .dmabuf_device = session_device,
  .dmabuf_format = session_dmabuf, .done = session_done, .stopped = session_stopped,
};

// Ends a capture and frees it.
void spin_capture_stop(void *handle) {
  struct capture *c = handle;
  drop_frame(c);
  ext_image_copy_capture_session_v1_destroy(c->session);
  drop_buffer(c);
  wl_display_flush(display);
  free(c);
}

// Captures the window with this identifier, which in Hyprland is its stableId.
// Pictures go to the callback with the number, and without pixels once the
// window is gone. They are made smaller when that leaves them wanted_width wide
// or more. NULL when there is no such window.
void *spin_capture_start(const char *identifier, int wanted_width, frame_fn on_frame, long number) {
  struct window *window;
  wl_display_roundtrip_queue(display, list_queue);
  wl_list_for_each(window, &windows, link) {
    if (!window->identifier || strcmp(window->identifier, identifier)) continue;
    struct capture *c = calloc(1, sizeof *c);
    if (!c) return NULL;
    c->on_frame = on_frame;
    c->number = number;
    c->wanted_width = wanted_width > 0 ? wanted_width : 1;
    struct ext_image_capture_source_v1 *source = ext_foreign_toplevel_image_capture_source_manager_v1_create_source(sources, window->handle);
    c->session = ext_image_copy_capture_manager_v1_create_session(captures, source, 0);
    ext_image_capture_source_v1_destroy(source);
    ext_image_copy_capture_session_v1_add_listener(c->session, &session_listener, c);
    wl_display_flush(display);
    return c;
  }
  return NULL;
}
