-- Metadata
-- languages: misc
-- url: https://github.com/hermes-labs-ai/lintlang

local sourceText = require('efmls-configs.utils').sourceText
local fs = require('efmls-configs.fs')

-- EFM invokes sh on macOS and Linux, independently of Neovim's configured shell.
local function quote_sh(value)
  return "'" .. (value:gsub("'", "'\\''")) .. "'"
end

local linter = 'lintlang'
local executable = quote_sh(fs.executable(linter))
local jq = quote_sh(fs.executable('jq'))

local sarif_to_errorformat = [[
  def inline: gsub("[\r\n]+"; " ");
  def severity: if . == "error" then "error" elif . == "warning" then "warning" else "info" end;
  try fromjson catch null |
  if (.runs | type) != "array" or (.runs | length) == 0 then
    "stdin:1:1: error: LintLang did not return a SARIF report"
  else
    .runs[] |
      (.results[]? |
        (.locations[0].physicalLocation.region // {}) as $region |
        "stdin:\($region.startLine // 1):\($region.startColumn // 1): " +
        "\(.level | severity): [\(.ruleId)] \(.message.text | inline)"),
      (.invocations[]? | select(.executionSuccessful == false) |
        if (.toolExecutionNotifications | length) == 0 then
          "stdin:1:1: error: LintLang could not inspect the skill"
        else
          .toolExecutionNotifications[] |
            "stdin:1:1: error: [\(.descriptor.id)] \(.message.text | inline)"
        end)
  end
]]

-- A fixed virtual filename selects the skill parser without interpolating the buffer path in the shell.
local command = string.format(
  '%s scan --format sarif --stdin-filename SKILL.md - 2>/dev/null | %s -Rrs %s',
  executable,
  jq,
  quote_sh(sarif_to_errorformat)
)

return {
  prefix = linter,
  lintSource = sourceText(linter),
  lintCommand = command,
  lintStdin = true,
  lintIgnoreExitCode = true,
  lintAfterOpen = true,
  lintFormats = { '%f:%l:%c: %trror: %m', '%f:%l:%c: %tarning: %m', '%f:%l:%c: %tnfo: %m' },
}
