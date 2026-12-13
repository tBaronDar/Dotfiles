-- Multi-language debugging on top of LazyVim's dap.core extra.
-- <leader>dc (no session) already opens a picker with every config for the current filetype:
-- dap.configurations[ft] + dap.providers.configs (jdtls "Launch <Main>", .vscode/launch.json, ...).
-- This file adds per-language extras through one registry: to support a new language,
-- add an entry to `langs` (and install its adapter via Mason / the LazyVim lang extra).

local function isdir(p)
  local st = vim.uv.fs_stat(p)
  return st and st.type == "directory"
end

---@class DebugLang
---@field configs? fun(root: string): dap.Configuration[] extra entries for the <leader>dc picker
---@field on_config? fun(config: dap.Configuration): dap.Configuration rewrite a config right before it starts

---@type table<string, DebugLang> keyed by filetype (= dap adapter type)
local langs = {
  java = {
    configs = function()
      return {
        {
          type = "java",
          request = "attach",
          name = "Attach - Remote (pick port)",
          hostName = "127.0.0.1",
          port = function()
            return tonumber(vim.fn.input("Debug port: ", "5005"))
          end,
        },
      }
    end,
    -- jdtls "Launch ...Lwjgl3Launcher" configs run from the project root without the JVM flags
    -- Gradle's `run` task adds. For libGDX projects (assets/ + lwjgl3/), rewrite them to match
    -- `./gradlew lwjgl3:run`. Other Java projects are untouched.
    on_config = function(config)
      if config.request ~= "launch" or type(config.cwd) ~= "string" then
        return config
      end
      local root = config.cwd
      if not (isdir(root .. "/assets") and isdir(root .. "/lwjgl3")) then
        return config
      end
      local c = vim.deepcopy(config)
      c.cwd = root .. "/assets" -- assets load relative to here, like the Gradle run task
      local flags = {
        "--enable-native-access=ALL-UNNAMED",
        "--add-exports=java.base/jdk.internal.misc=ALL-UNNAMED",
        "--sun-misc-unsafe-memory-access=deny",
      }
      c.vmArgs = vim.trim((c.vmArgs or "") .. " " .. table.concat(flags, " "))
      -- stop StartupHelper from respawning the JVM on NVIDIA (debugger would miss the child)
      c.env = vim.tbl_extend("force", c.env or {}, { __GL_THREADED_OPTIMIZATIONS = "0" })
      return c
    end,
  },
  -- python = { configs = function(root) return { ... } end },
}

--- Pick from every config of every language, regardless of the current buffer's filetype.
local function pick_any()
  local dap = require("dap")
  local items = {}
  local fts = vim.tbl_keys(dap.configurations)
  for ft in pairs(langs) do
    if not dap.configurations[ft] then
      table.insert(fts, ft)
    end
  end
  table.sort(fts)
  local root = LazyVim.root()
  for _, ft in ipairs(fts) do
    local configs = vim.list_extend({}, dap.configurations[ft] or {})
    if langs[ft] and langs[ft].configs then
      vim.list_extend(configs, langs[ft].configs(root))
    end
    for _, config in ipairs(configs) do
      table.insert(items, { ft = ft, config = config })
    end
  end
  if #items == 0 then
    return vim.notify("No debug configurations", vim.log.levels.WARN)
  end
  vim.ui.select(items, {
    prompt = "Debug",
    format_item = function(item)
      return ("[%s] %s"):format(item.ft, item.config.name)
    end,
  }, function(item)
    if item then
      dap.run(item.config)
    end
  end)
end

return {
  {
    "mfussenegger/nvim-dap",
    optional = true,
    keys = {
      { "<leader>dd", pick_any, desc = "Debug: Pick (any language)" },
    },
    -- opts (not config) so LazyVim dap.core's own config still runs
    opts = function()
      local dap = require("dap")
      dap.providers.configs["dotfiles.langs"] = function(bufnr)
        local lang = langs[vim.bo[bufnr].filetype]
        return lang and lang.configs and lang.configs(LazyVim.root()) or {}
      end
      for ft, lang in pairs(langs) do
        if lang.on_config then
          dap.listeners.on_config["dotfiles." .. ft] = function(config)
            return config.type == ft and lang.on_config(config) or config
          end
        end
      end
    end,
  },
}
