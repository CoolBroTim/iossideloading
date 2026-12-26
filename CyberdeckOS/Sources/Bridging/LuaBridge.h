#ifndef LuaBridge_h
#define LuaBridge_h

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct CyberLuaVM CyberLuaVM;

typedef struct CyberHostCallbacks {
    void *ctx;
    void (*cls)(void *ctx, int32_t col);
    void (*pix)(void *ctx, int32_t x, int32_t y, int32_t col);
    void (*line)(void *ctx, int32_t x0, int32_t y0, int32_t x1, int32_t y1, int32_t col);
    void (*rect)(void *ctx, int32_t x, int32_t y, int32_t w, int32_t h, int32_t col);
    void (*rectf)(void *ctx, int32_t x, int32_t y, int32_t w, int32_t h, int32_t col);
    void (*circ)(void *ctx, int32_t cx, int32_t cy, int32_t r, int32_t col);
    void (*circf)(void *ctx, int32_t cx, int32_t cy, int32_t r, int32_t col);
    void (*text)(void *ctx, const char *str, int32_t x, int32_t y, int32_t col);
    void (*spr)(void *ctx, const char *hex256, int32_t x, int32_t y, int32_t scale);

    bool (*btn)(void *ctx, int32_t idx);
    int32_t (*touch_x)(void *ctx);
    int32_t (*touch_y)(void *ctx);
    bool (*touch_down)(void *ctx);

    void (*sfx)(void *ctx, double freq, double dur, int32_t wave, double vol);

    double (*sensor_ax)(void *ctx);
    double (*sensor_ay)(void *ctx);
    double (*sensor_az)(void *ctx);
    double (*sensor_pitch)(void *ctx);
    double (*sensor_roll)(void *ctx);
    double (*sensor_emf)(void *ctx);
    double (*sensor_pressure)(void *ctx);
    double (*sensor_lidar)(void *ctx, int32_t gx, int32_t gy);
    bool (*sensor_lidar_active)(void *ctx);

    /// Copies the stored string for `key` into `outBuf` (null-terminated). Returns length, or -1 if missing.
    int32_t (*store_get)(void *ctx, const char *key, char *outBuf, int32_t bufSize);
    void (*store_set)(void *ctx, const char *key, const char *val);

    double (*sys_time)(void *ctx);
    double (*sys_fps)(void *ctx);
    bool (*sys_jit)(void *ctx);
    double (*sys_battery)(void *ctx);

    void (*log_msg)(void *ctx, const char *msg);
} CyberHostCallbacks;

CyberLuaVM *cyber_lua_create(CyberHostCallbacks callbacks, int32_t maxInstructionsPerCall);
void cyber_lua_destroy(CyberLuaVM *vm);

/// Loads and executes the top-level Lua script, then calls `init()` if defined.
/// Returns true on success; on error writes a message into `errBuf`.
bool cyber_lua_load(CyberLuaVM *vm, const char *source, char *errBuf, int32_t errBufSize);

/// Calls `update(dt)` if defined.
bool cyber_lua_update(CyberLuaVM *vm, double dt, char *errBuf, int32_t errBufSize);

/// Calls `draw()` if defined.
bool cyber_lua_draw(CyberLuaVM *vm, char *errBuf, int32_t errBufSize);

#ifdef __cplusplus
}
#endif

#endif /* LuaBridge_h */
