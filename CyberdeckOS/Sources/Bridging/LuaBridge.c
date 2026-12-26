#include "LuaBridge.h"
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#include <stdlib.h>
#include <string.h>
#include <stdio.h>

struct CyberLuaVM {
    lua_State *L;
    CyberHostCallbacks cb;
    int32_t maxInstructions;
    int32_t instructionTicks;
};

static const char *CYBER_VM_REGISTRY_KEY = "cyber_lua_vm_ptr";

static CyberLuaVM *get_vm(lua_State *L) {
    lua_getfield(L, LUA_REGISTRYINDEX, CYBER_VM_REGISTRY_KEY);
    CyberLuaVM *vm = (CyberLuaVM *)lua_touserdata(L, -1);
    lua_pop(L, 1);
    return vm;
}

static void watchdog_hook(lua_State *L, lua_Debug *ar) {
    (void)ar;
    CyberLuaVM *vm = get_vm(L);
    if (!vm) return;
    vm->instructionTicks += 10000;
    if (vm->instructionTicks > vm->maxInstructions) {
        luaL_error(L, "Watchdog: applet exceeded per-frame instruction budget");
    }
}

static void reset_watchdog(CyberLuaVM *vm) {
    vm->instructionTicks = 0;
    lua_sethook(vm->L, watchdog_hook, LUA_MASKCOUNT, 10000);
}

static void copy_error(lua_State *L, char *errBuf, int32_t errBufSize) {
    if (errBuf && errBufSize > 0) {
        const char *msg = lua_tostring(L, -1);
        if (!msg) msg = "Unknown Lua error";
        snprintf(errBuf, (size_t)errBufSize, "%s", msg);
    }
    lua_pop(L, 1);
}

// MARK: - Graphics Bindings

static int l_cls(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t col = (int32_t)luaL_optinteger(L, 1, 0);
    if (vm && vm->cb.cls) vm->cb.cls(vm->cb.ctx, col);
    return 0;
}

static int l_pix(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t x = (int32_t)luaL_checknumber(L, 1);
    int32_t y = (int32_t)luaL_checknumber(L, 2);
    int32_t col = (int32_t)luaL_optinteger(L, 3, 7);
    if (vm && vm->cb.pix) vm->cb.pix(vm->cb.ctx, x, y, col);
    return 0;
}

static int l_line(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t x0 = (int32_t)luaL_checknumber(L, 1);
    int32_t y0 = (int32_t)luaL_checknumber(L, 2);
    int32_t x1 = (int32_t)luaL_checknumber(L, 3);
    int32_t y1 = (int32_t)luaL_checknumber(L, 4);
    int32_t col = (int32_t)luaL_optinteger(L, 5, 7);
    if (vm && vm->cb.line) vm->cb.line(vm->cb.ctx, x0, y0, x1, y1, col);
    return 0;
}

static int l_rect(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t x = (int32_t)luaL_checknumber(L, 1);
    int32_t y = (int32_t)luaL_checknumber(L, 2);
    int32_t w = (int32_t)luaL_checknumber(L, 3);
    int32_t h = (int32_t)luaL_checknumber(L, 4);
    int32_t col = (int32_t)luaL_optinteger(L, 5, 7);
    if (vm && vm->cb.rect) vm->cb.rect(vm->cb.ctx, x, y, w, h, col);
    return 0;
}

static int l_rectf(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t x = (int32_t)luaL_checknumber(L, 1);
    int32_t y = (int32_t)luaL_checknumber(L, 2);
    int32_t w = (int32_t)luaL_checknumber(L, 3);
    int32_t h = (int32_t)luaL_checknumber(L, 4);
    int32_t col = (int32_t)luaL_optinteger(L, 5, 7);
    if (vm && vm->cb.rectf) vm->cb.rectf(vm->cb.ctx, x, y, w, h, col);
    return 0;
}

static int l_circ(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t cx = (int32_t)luaL_checknumber(L, 1);
    int32_t cy = (int32_t)luaL_checknumber(L, 2);
    int32_t r = (int32_t)luaL_checknumber(L, 3);
    int32_t col = (int32_t)luaL_optinteger(L, 4, 7);
    if (vm && vm->cb.circ) vm->cb.circ(vm->cb.ctx, cx, cy, r, col);
    return 0;
}

static int l_circf(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t cx = (int32_t)luaL_checknumber(L, 1);
    int32_t cy = (int32_t)luaL_checknumber(L, 2);
    int32_t r = (int32_t)luaL_checknumber(L, 3);
    int32_t col = (int32_t)luaL_optinteger(L, 4, 7);
    if (vm && vm->cb.circf) vm->cb.circf(vm->cb.ctx, cx, cy, r, col);
    return 0;
}

static int l_text(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    const char *str = luaL_tolstring(L, 1, NULL);
    int32_t x = (int32_t)luaL_optnumber(L, 2, 0);
    int32_t y = (int32_t)luaL_optnumber(L, 3, 0);
    int32_t col = (int32_t)luaL_optinteger(L, 4, 7);
    if (vm && vm->cb.text && str) vm->cb.text(vm->cb.ctx, str, x, y, col);
    lua_pop(L, 1);
    return 0;
}

static int l_spr(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    const char *hex = luaL_checkstring(L, 1);
    int32_t x = (int32_t)luaL_checknumber(L, 2);
    int32_t y = (int32_t)luaL_checknumber(L, 3);
    int32_t scale = (int32_t)luaL_optinteger(L, 4, 1);
    if (vm && vm->cb.spr) vm->cb.spr(vm->cb.ctx, hex, x, y, scale);
    return 0;
}

// MARK: - Input, Audio, Sensors, Storage, Sys Bindings

static int l_btn(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t idx = (int32_t)luaL_checkinteger(L, 1);
    bool val = (vm && vm->cb.btn) ? vm->cb.btn(vm->cb.ctx, idx) : false;
    lua_pushboolean(L, val ? 1 : 0);
    return 1;
}

static int l_touch_x(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    lua_pushinteger(L, (vm && vm->cb.touch_x) ? vm->cb.touch_x(vm->cb.ctx) : 0);
    return 1;
}

static int l_touch_y(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    lua_pushinteger(L, (vm && vm->cb.touch_y) ? vm->cb.touch_y(vm->cb.ctx) : 0);
    return 1;
}

static int l_touch_down(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    bool val = (vm && vm->cb.touch_down) ? vm->cb.touch_down(vm->cb.ctx) : false;
    lua_pushboolean(L, val ? 1 : 0);
    return 1;
}

static int l_sfx(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    double freq = luaL_optnumber(L, 1, 440.0);
    double dur = luaL_optnumber(L, 2, 0.12);
    int32_t wave = (int32_t)luaL_optinteger(L, 3, 0);
    double vol = luaL_optnumber(L, 4, 0.3);
    if (vm && vm->cb.sfx) vm->cb.sfx(vm->cb.ctx, freq, dur, wave, vol);
    return 0;
}

static int l_sensor_ax(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_ax) ? vm->cb.sensor_ax(vm->cb.ctx) : 0.0); return 1; }
static int l_sensor_ay(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_ay) ? vm->cb.sensor_ay(vm->cb.ctx) : 0.0); return 1; }
static int l_sensor_az(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_az) ? vm->cb.sensor_az(vm->cb.ctx) : 0.0); return 1; }
static int l_sensor_pitch(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_pitch) ? vm->cb.sensor_pitch(vm->cb.ctx) : 0.0); return 1; }
static int l_sensor_roll(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_roll) ? vm->cb.sensor_roll(vm->cb.ctx) : 0.0); return 1; }
static int l_sensor_emf(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_emf) ? vm->cb.sensor_emf(vm->cb.ctx) : 0.0); return 1; }
static int l_sensor_pressure(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sensor_pressure) ? vm->cb.sensor_pressure(vm->cb.ctx) : 101.3); return 1; }

static int l_sensor_lidar(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int32_t gx = (int32_t)luaL_checkinteger(L, 1);
    int32_t gy = (int32_t)luaL_checkinteger(L, 2);
    double depth = (vm && vm->cb.sensor_lidar) ? vm->cb.sensor_lidar(vm->cb.ctx, gx, gy) : 2.5;
    lua_pushnumber(L, depth);
    return 1;
}

static int l_sensor_lidar_active(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    bool active = (vm && vm->cb.sensor_lidar_active) ? vm->cb.sensor_lidar_active(vm->cb.ctx) : false;
    lua_pushboolean(L, active ? 1 : 0);
    return 1;
}

static int l_store_get(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    const char *key = luaL_checkstring(L, 1);
    char buf[1024];
    int32_t len = (vm && vm->cb.store_get) ? vm->cb.store_get(vm->cb.ctx, key, buf, (int32_t)sizeof(buf)) : -1;
    if (len < 0) {
        lua_pushnil(L);
    } else {
        lua_pushlstring(L, buf, (size_t)len);
    }
    return 1;
}

static int l_store_set(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    const char *key = luaL_checkstring(L, 1);
    const char *val = luaL_tolstring(L, 2, NULL);
    if (vm && vm->cb.store_set && val) {
        vm->cb.store_set(vm->cb.ctx, key, val);
    }
    lua_pop(L, 1);
    return 0;
}

static int l_sys_time(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sys_time) ? vm->cb.sys_time(vm->cb.ctx) : 0.0); return 1; }
static int l_sys_fps(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sys_fps) ? vm->cb.sys_fps(vm->cb.ctx) : 60.0); return 1; }
static int l_sys_jit(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushboolean(L, (vm && vm->cb.sys_jit && vm->cb.sys_jit(vm->cb.ctx)) ? 1 : 0); return 1; }
static int l_sys_battery(lua_State *L) { CyberLuaVM *vm = get_vm(L); lua_pushnumber(L, (vm && vm->cb.sys_battery) ? vm->cb.sys_battery(vm->cb.ctx) : 1.0); return 1; }

static int l_log(lua_State *L) {
    CyberLuaVM *vm = get_vm(L);
    int nargs = lua_gettop(L);
    char combined[1024];
    size_t offset = 0;
    combined[0] = '\0';
    for (int i = 1; i <= nargs; i++) {
        const char *s = luaL_tolstring(L, i, NULL);
        if (s) {
            if (i > 1 && offset < sizeof(combined) - 2) {
                combined[offset++] = ' ';
            }
            int written = snprintf(combined + offset, sizeof(combined) - offset, "%s", s);
            if (written > 0) {
                size_t step = (size_t)written;
                offset = (offset + step < sizeof(combined)) ? (offset + step) : (sizeof(combined) - 1);
            }
        }
        lua_pop(L, 1);
    }
    if (vm && vm->cb.log_msg) vm->cb.log_msg(vm->cb.ctx, combined);
    return 0;
}

static void register_safe_libs(lua_State *L) {
    // Open only sandboxed standard libraries (no io/os/package filesystem escape)
    static const luaL_Reg safeLibs[] = {
        { LUA_GNAME,       luaopen_base },
        { LUA_TABLIBNAME,  luaopen_table },
        { LUA_STRLIBNAME,  luaopen_string },
        { LUA_MATHLIBNAME, luaopen_math },
        { LUA_UTF8LIBNAME, luaopen_utf8 },
        { LUA_COLIBNAME,   luaopen_coroutine },
        { NULL, NULL }
    };
    for (const luaL_Reg *lib = safeLibs; lib->func != NULL; lib++) {
        luaL_requiref(L, lib->name, lib->func, 1);
        lua_pop(L, 1);
    }

    // Remove unsafe base functions
    lua_pushnil(L); lua_setglobal(L, "dofile");
    lua_pushnil(L); lua_setglobal(L, "loadfile");
}

static void register_cyberdeck_api(lua_State *L) {
    static const luaL_Reg funcs[] = {
        { "cls", l_cls },
        { "pix", l_pix },
        { "line", l_line },
        { "rect", l_rect },
        { "rectf", l_rectf },
        { "circ", l_circ },
        { "circf", l_circf },
        { "text", l_text },
        { "spr", l_spr },
        { "btn", l_btn },
        { "touch_x", l_touch_x },
        { "touch_y", l_touch_y },
        { "touch_down", l_touch_down },
        { "sfx", l_sfx },
        { "sensor_ax", l_sensor_ax },
        { "sensor_ay", l_sensor_ay },
        { "sensor_az", l_sensor_az },
        { "sensor_pitch", l_sensor_pitch },
        { "sensor_roll", l_sensor_roll },
        { "sensor_emf", l_sensor_emf },
        { "sensor_pressure", l_sensor_pressure },
        { "sensor_lidar", l_sensor_lidar },
        { "sensor_lidar_active", l_sensor_lidar_active },
        { "store_get", l_store_get },
        { "store_set", l_store_set },
        { "sys_time", l_sys_time },
        { "sys_fps", l_sys_fps },
        { "sys_jit", l_sys_jit },
        { "sys_battery", l_sys_battery },
        { "log", l_log },
        { "print", l_log },
        { NULL, NULL }
    };
    for (const luaL_Reg *f = funcs; f->name != NULL; f++) {
        lua_register(L, f->name, f->func);
    }
}

CyberLuaVM *cyber_lua_create(CyberHostCallbacks callbacks, int32_t maxInstructionsPerCall) {
    lua_State *L = luaL_newstate();
    if (!L) return NULL;

    CyberLuaVM *vm = (CyberLuaVM *)calloc(1, sizeof(CyberLuaVM));
    if (!vm) {
        lua_close(L);
        return NULL;
    }
    vm->L = L;
    vm->cb = callbacks;
    vm->maxInstructions = maxInstructionsPerCall > 10000 ? maxInstructionsPerCall : 250000;

    lua_pushlightuserdata(L, vm);
    lua_setfield(L, LUA_REGISTRYINDEX, CYBER_VM_REGISTRY_KEY);

    register_safe_libs(L);
    register_cyberdeck_api(L);
    return vm;
}

void cyber_lua_destroy(CyberLuaVM *vm) {
    if (!vm) return;
    if (vm->L) {
        lua_close(vm->L);
        vm->L = NULL;
    }
    free(vm);
}

bool cyber_lua_load(CyberLuaVM *vm, const char *source, char *errBuf, int32_t errBufSize) {
    if (!vm || !vm->L || !source) return false;
    reset_watchdog(vm);

    if (luaL_loadstring(vm->L, source) != LUA_OK) {
        copy_error(vm->L, errBuf, errBufSize);
        return false;
    }
    if (lua_pcall(vm->L, 0, 0, 0) != LUA_OK) {
        copy_error(vm->L, errBuf, errBufSize);
        return false;
    }

    // Call init() if defined
    lua_getglobal(vm->L, "init");
    if (lua_isfunction(vm->L, -1)) {
        reset_watchdog(vm);
        if (lua_pcall(vm->L, 0, 0, 0) != LUA_OK) {
            copy_error(vm->L, errBuf, errBufSize);
            return false;
        }
    } else {
        lua_pop(vm->L, 1);
    }
    return true;
}

bool cyber_lua_update(CyberLuaVM *vm, double dt, char *errBuf, int32_t errBufSize) {
    if (!vm || !vm->L) return false;
    lua_getglobal(vm->L, "update");
    if (!lua_isfunction(vm->L, -1)) {
        lua_pop(vm->L, 1);
        return true;
    }
    lua_pushnumber(vm->L, dt);
    reset_watchdog(vm);
    if (lua_pcall(vm->L, 1, 0, 0) != LUA_OK) {
        copy_error(vm->L, errBuf, errBufSize);
        return false;
    }
    return true;
}

bool cyber_lua_draw(CyberLuaVM *vm, char *errBuf, int32_t errBufSize) {
    if (!vm || !vm->L) return false;
    lua_getglobal(vm->L, "draw");
    if (!lua_isfunction(vm->L, -1)) {
        lua_pop(vm->L, 1);
        return true;
    }
    reset_watchdog(vm);
    if (lua_pcall(vm->L, 0, 0, 0) != LUA_OK) {
        copy_error(vm->L, errBuf, errBufSize);
        return false;
    }
    return true;
}
