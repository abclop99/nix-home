-- A command runner with completions, offered as launcher rows.
--
-- GetEntries runs once per keystroke with the whole typed line, so this is the
-- only place a completion source can hook in. The work itself is done by
-- `files/walker/scripts/fish-complete`, which is a separate program so this menu
-- stays a thin shim and the completer can be run and tested on its own.
--
-- Two things worth knowing:
--
-- * Selecting a row RUNS the completed line (RunLine). The shell is fish, the
--   same one that produces the completions.
-- * Reading the typed line means the entries change with every keystroke.
--   Elephant calls GetEntries synchronously, so a slow completion delays the
--   keystroke that triggered it -- hence the empty-query short circuit.

local HELPER = "@helper@"
local FISH = "@fish@"
local SETSID = "@setsid@"

-- A Lua menu is rejected unless both of these are set; Elephant reads them as
-- globals after evaluating the file (createLuaMenu in pkg/common/menucfg.go).
-- The provider is `menus:commands` -- derived from Name, not the filename.
Name = "commands"
NamePretty = "Commands"
Description = "Run commands, with fish completions"
Icon = "utilities-terminal"

-- Single-quoted for the `sh` that both io.popen and os.execute spawn: the line
-- has to reach the next program as one argument, and a typed apostrophe must not
-- break out of it.
local function shell_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Splits a line into (text, description) using the first tab, matching what
-- the helper prints.
local function split_row(row)
  local text, desc = row:match("^([^\t]*)\t(.*)$")
  if not text then
    return row, ""
  end
  return text, desc
end

function GetEntries(query)
  local entries = {}

  -- Nothing typed, nothing to complete. Returning early keeps an empty query
  -- from spawning fish for every completion it knows.
  if query == nil or query == "" then
    return entries
  end

  -- A line of only spaces is not a query either, and spawning fish for it
  -- would produce nothing to show.
  local trimmed = query:gsub("%s+$", "")
  if trimmed == "" then
    return entries
  end

  -- Complete the command word as well as its arguments: nothing else
  -- enumerates commands now, so a typed `grimblast` needs a row of its own
  -- before the space arrives.
  local head = query:match("^(.*%s)[^%s]*$") or ""

  -- Quoted for the shell rather than for the reader: io.popen is `sh -c`, and
  -- double quotes would still expand $VAR, $(...) and backticks -- running the
  -- line before the helper saw it, and completing the expansion instead of
  -- what was typed.
  local pipe = io.popen(
    string.format("%s %s 2>/dev/null", HELPER, shell_quote(query)),
    "r"
  )
  if not pipe then
    return entries
  end

  local seen = {}

  -- `head` is the line with the word being completed removed, and the helper
  -- answers with candidates for what that word becomes, so a row replaces the
  -- partial word rather than being appended to the line as typed. Otherwise
  -- `git st` + `stash` becomes the nonsense `git st stash`.
  for row in pipe:lines() do
    local text, desc = split_row(row)

    if text ~= "" and not seen[text] then
      seen[text] = true
      local completed = head .. text
      table.insert(entries, {
        -- Walker re-ranks rows itself for a non-empty query, fuzzy-matching the
        -- raw typed text against this field (sort_items_fuzzy, src/data.rs); it
        -- ignores the score Elephant returns. Building Text from the typed
        -- prefix keeps it a strong match while still being a real command line.
        Text = completed,
        Subtext = desc,
        -- The ACTION receives this, so it is the whole line rather than the
        -- fragment: RunLine can execute it as-is. An earlier version stored
        -- only the fragment and the action copied to the clipboard, which made
        -- every completion a dead end.
        Value = completed,
        Actions = { default = "lua:RunLine" },
        Icon = "utilities-terminal",
      })
    end
  end

  pipe:close()

  -- When nothing matches, offer to run the line as typed. This is the escape
  -- hatch for everything the corpus does not cover: a command with no
  -- completion at all (rustdesk), an unknown flag (rustdesk --irrelevant-flag),
  -- or a completion that is simply missing. It is not added when completions
  -- exist, where it would be a second, differently-labelled copy of one.
  --
  -- Subtext explains rather than being blank, so a row that is not a
  -- completion is distinguishable from one that is.
  if #entries == 0 then
    table.insert(entries, {
      Text = trimmed,
      Subtext = "run as typed",
      Value = trimmed,
      Actions = { default = "lua:RunLine" },
      Icon = "system-run",
    })
  end

  return entries
end

-- Selecting a completion runs the completed line. fish is used because it is
-- what produced the completion; it and setsid are substituted at build time,
-- so neither depends on the daemon's PATH.
--
-- The line runs detached (`setsid`, its own session) so completing a GUI
-- command does not tie it to Elephant: a launcher must not block its provider
-- on whatever the user launched.
function RunLine(line)
  if line == nil or line == "" then
    return
  end
  os.execute(
    string.format("%s %s -c %s >/dev/null 2>&1 &", SETSID, FISH, shell_quote(line))
  )
end
