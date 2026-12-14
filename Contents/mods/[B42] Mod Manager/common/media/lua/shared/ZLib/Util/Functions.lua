Functions = {};

-- Registry: weak keys (owner tables), values are tables keyed by method name.
--   registry[tbl][key] = { orig, pre = {...}, post = {...}, dispatcher }
local registry = setmetatable({}, { __mode = "k" });

local function describeTable(tbl)
    if type(tbl) == "table" then
        for name, value in pairs(_G) do
            if value == tbl then return name; end
        end
    end
    return tostring(tbl);
end

local modDirs;
local function describeMod(hook)
    local ok, filename = pcall(getFilenameOfClosure, hook);
    if not ok or type(filename) ~= "string" then return "unknown"; end
    filename = string.gsub(filename, "\\", "/");
    if not modDirs then
        modDirs = {};
        local ids = getActivatedMods();
        for i = 0, ids:size() - 1 do
            local mod = getModInfoByID(ids:get(i));
            local dir = mod and mod:getDir();
            if dir then
                local label = mod:getName();
                if not label or label == "" then label = mod:getId(); end
                modDirs[#modDirs + 1] = { dir = string.gsub(dir, "\\", "/"), label = label };
            end
        end
        table.sort(modDirs, function(a, b) return #a.dir > #b.dir; end);
    end
    for i = 1, #modDirs do
        local entry = modDirs[i];
        if string.sub(filename, 1, #entry.dir) == entry.dir then
            return entry.label;
        end
    end
    return "Vanilla";
end

local function error(kind, tbl, key, hook)
    DebugType.Lua:error(
        "Functions (ZLib) -> the %s-hook on %s.%s failed ((MOD:%s))",
        kind, describeTable(tbl), tostring(key), describeMod(hook)
    );
end

-- Get or create the hook entry for (tbl, key), capturing the current value and
-- installing the dispatcher into tbl[key].
local function getEntry(tbl, key)
    local perTable = registry[tbl];
    if not perTable then
        perTable = {};
        registry[tbl] = perTable;
    end
    local entry = perTable[key];
    if entry then return entry; end

    entry = { orig = tbl[key], pre = {}, post = {} };
    perTable[key] = entry;

    -- Dispatcher: pre-hooks, then the original, then post-hooks. Hooks run under
    -- pcall so a broken hook cannot prevent the original from running; a failing
    -- hook is reported by error. The original is called without pcall, so its
    -- errors surface exactly as they would without hooks.
    local dispatcher = function(...)
        local results;

        -- Iterate a copy: a hook may add or remove hooks while running.
        if #entry.pre > 0 then
            ---@diagnostic disable-next-line: deprecated
            local snapshot = { unpack(entry.pre) };
            for i = 1, #snapshot do
                if not pcall(snapshot[i], ...) then
                    error("pre", tbl, key, snapshot[i]);
                end
            end
        end

        if entry.orig ~= nil then
            results = { entry.orig(...) };
        end

        if #entry.post > 0 then
            ---@diagnostic disable-next-line: deprecated
            local snapshot = { unpack(entry.post) };
            for i = 1, #snapshot do
                if not pcall(snapshot[i], ...) then
                    error("post", tbl, key, snapshot[i]);
                end
            end
        end

        ---@diagnostic disable-next-line: deprecated
        return unpack(results or {});
    end
    entry.dispatcher = dispatcher;
    tbl[key] = dispatcher;

    return entry;
end

-- Restore the original and drop the entry when no hooks remain. tbl[key] is
-- restored only while our dispatcher is still installed, so a foreign wrapper
-- survives hook removal.
local function maybeCleanup(tbl, key, entry)
    if #entry.pre > 0 or #entry.post > 0 then return; end
    if tbl[key] == entry.dispatcher then
        tbl[key] = entry.orig;
    end
    local perTable = registry[tbl];
    if perTable then
        perTable[key] = nil;
        local hasEntries = false;
        for _ in pairs(perTable) do
            hasEntries = true;
            break;
        end
        if not hasEntries then
            registry[tbl] = nil;
        end
    end
end

-- Remove a callback from a list (first match). Add deduplicates, so a callback
-- can appear at most once per list.
local function removeCallback(list, func)
    for i = 1, #list do
        if list[i] == func then
            table.remove(list, i);
            return true;
        end
    end
    return false;
end

-- Shared bodies of the Pre/PostHook APIs. `listName` selects the hook list.
local function addHook(tbl, key, func, listName)
    if type(func) ~= "function" then return; end
    local entry = getEntry(tbl, key);
    local list = entry[listName];
    for i = 1, #list do
        if list[i] == func then return; end
    end
    list[#list + 1] = func;
end

local function removeHook(tbl, key, func, listName)
    local perTable = registry[tbl];
    if not perTable then return; end
    local entry = perTable[key];
    if not entry then return; end
    if removeCallback(entry[listName], func) then
        maybeCleanup(tbl, key, entry);
    end
end

Functions.PreHook = {};

-- Functions.PreHook.Add(tbl, key, func)
--   Run `func` before `tbl[key]`, with the same arguments. Hooks are observers
--   only: return values are ignored, the original always runs.
function Functions.PreHook.Add(tbl, key, func)
    addHook(tbl, key, func, "pre");
end

-- Functions.PreHook.Remove(tbl, key, func)
function Functions.PreHook.Remove(tbl, key, func)
    removeHook(tbl, key, func, "pre");
end

Functions.PostHook = {};

-- Functions.PostHook.Add(tbl, key, func)
--   Run `func` after `tbl[key]`, with the same arguments. Hooks are observers
--   only: return values are ignored.
function Functions.PostHook.Add(tbl, key, func)
    addHook(tbl, key, func, "post");
end

-- Functions.PostHook.Remove(tbl, key, func)
function Functions.PostHook.Remove(tbl, key, func)
    removeHook(tbl, key, func, "post");
end