local data_home = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")

for _, integration in ipairs{
  { "rex_durable", function() require("rex_durable") end },
  { "annotate", function() require("annotate").setup() end },
  -- Amber prefers lua/ over rex/, but this checkout also serves Neovim.
  { "rex-navigator", function()
    dofile(data_home .. "/nvim/lazy/rex-navigator.nvim/rex/navigator.lua").setup({ wrap = false })
  end },
} do
  local name, load = integration[1], integration[2]
  local ok, err = pcall(load)
  if not ok then rex.log("warn", name .. ": " .. tostring(err)) end
end
