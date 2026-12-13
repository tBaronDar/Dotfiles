-- Java tweaks on top of LazyVim's lang.java extra: Gradle/Maven runners + jdtls settings.
-- jdtls uses whatever `java` is on PATH (the global mise Java).

---@alias BuildArgs string|string[]|fun(root: string): string|string[]

-- last run per build tool + project root: zellij pane id (string) or Snacks terminal
local runs = {} ---@type table<string, string|snacks.win>
local last ---@type string|snacks.win|nil

--- Run `cmd` in a floating zellij pane, replacing the previous pane for `key`.
local function run_zellij(key, cmd, root)
  if type(runs[key]) == "string" then
    vim.system({ "zellij", "action", "close-pane", "--pane-id", runs[key] }):wait()
  end
  -- stylua: ignore
  local zcmd = {
    "zellij", "run", "--floating", "--name", (table.concat(cmd, " "):gsub("^%S*/", "")), "--cwd", root,
    "--x", "10%", "--y", "10%", "--width", "80%", "--height", "80%", "--border-style", "rounded", "--",
  }
  vim.list_extend(zcmd, cmd)
  local res = vim.system(zcmd, { text = true }):wait()
  if res.code ~= 0 then
    vim.notify("zellij run failed: " .. (res.stderr or ""), vim.log.levels.ERROR)
    return
  end
  runs[key] = vim.trim(res.stdout or "")
  last = runs[key]
end

--- Fallback outside zellij: bordered Snacks floating terminal.
local function run_snacks(key, cmd, root)
  if type(runs[key]) == "table" then
    runs[key]:close()
  end
  runs[key] = Snacks.terminal.open(cmd, {
    cwd = root,
    interactive = false,
    auto_close = false,
    win = { position = "float", border = "rounded", width = 0.8, height = 0.8 },
  })
  last = runs[key]
end

--- Returns a factory of keymap callbacks that run `args` with a build tool,
--- preferring the project's wrapper script (e.g. ./gradlew, ./mvnw) over the global binary.
---@param wrapper string wrapper script name in the project root
---@param fallback string global executable used when there is no wrapper
---@return fun(args: BuildArgs): fun()
local function build_tool(wrapper, fallback)
  return function(args)
    return function()
      local root = LazyVim.root()
      local wrapper_path = root .. "/" .. wrapper
      local cmd = vim.uv.fs_stat(wrapper_path) and { wrapper_path } or { fallback }
      local a = type(args) == "function" and args(root) or args
      vim.list_extend(cmd, type(a) == "string" and vim.split(a, " ", { trimempty = true }) or a)
      local key = wrapper .. ":" .. root
      if vim.env.ZELLIJ then
        run_zellij(key, cmd, root)
      else
        run_snacks(key, cmd, root)
      end
    end
  end
end

--- Hide / show the run window.
local function toggle_run()
  if vim.env.ZELLIJ then
    vim.system({ "zellij", "action", "toggle-floating-panes" })
  elseif type(last) == "table" then
    last:toggle()
  end
end

local gradle = build_tool("gradlew", "gradle")
local maven = build_tool("mvnw", "mvn")

-- libGDX projects run from the lwjgl3 subproject
local function gradle_run(root)
  return vim.uv.fs_stat(root .. "/lwjgl3") and "lwjgl3:run" or "run"
end

-- Spring Boot projects have their own run goal; plain projects use exec-maven-plugin
local function maven_run(root)
  local ok, lines = pcall(vim.fn.readfile, root .. "/pom.xml")
  if ok and table.concat(lines, "\n"):find("spring-boot-maven-plugin", 1, true) then
    return "spring-boot:run"
  end
  return "exec:java"
end

return {
  {
    "mfussenegger/nvim-jdtls",
    keys = {
      -- Gradle
      { "<leader>jgr", gradle(gradle_run), desc = "Run", ft = "java" },
      { "<leader>jgb", gradle("build"), desc = "Build", ft = "java" },
      { "<leader>jgt", gradle("test"), desc = "Test", ft = "java" },
      { "<leader>jgc", gradle("clean"), desc = "Clean", ft = "java" },
      -- Maven
      { "<leader>jmr", maven(maven_run), desc = "Run", ft = "java" },
      { "<leader>jmb", maven("package -DskipTests"), desc = "Build (package, skip tests)", ft = "java" },
      { "<leader>jmt", maven("test"), desc = "Test", ft = "java" },
      { "<leader>jmc", maven("clean"), desc = "Clean", ft = "java" },
      { "<leader>jmi", maven("install"), desc = "Install", ft = "java" },
      -- hide / show the run window (in zellij also: Alt f)
      { "<leader>jo", toggle_run, desc = "Toggle Run Window", ft = "java" },
    },
    opts = {
      settings = {
        java = {
          import = {
            gradle = { enabled = true, wrapper = { enabled = true } },
          },
          configuration = { updateBuildConfiguration = "automatic" },
          maven = { downloadSources = true },
          eclipse = { downloadSources = true },
          completion = {
            -- keep java.awt.Rectangle/Color etc. out of auto-import suggestions
            filteredTypes = {
              "java.awt.*",
              "com.sun.*",
              "sun.*",
              "jdk.*",
              "org.graalvm.*",
              "io.micrometer.shaded.*",
            },
            favoriteStaticMembers = {
              "com.badlogic.gdx.math.MathUtils.*",
              "org.junit.jupiter.api.Assertions.*",
            },
            importOrder = { "java", "javax", "com", "org" },
          },
          sources = {
            organizeImports = { starThreshold = 99, staticStarThreshold = 99 },
          },
          saveActions = { organizeImports = true },
        },
      },
    },
  },
  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        { "<leader>j", group = "java", icon = { cat = "extension", name = "java" } },
        { "<leader>jg", group = "gradle", icon = { cat = "extension", name = "gradle" } },
        { "<leader>jm", group = "maven", icon = { cat = "filetype", name = "xml" } },
      },
    },
  },
}
