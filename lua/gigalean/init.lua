local M = {
  server = 'https://api.gigalean.org',
  telescope = true,
  prefer_mathlib = true,
  exclude_private = true,
  sorry_free = false,
  lean_version = nil,
  api_key = nil,
}

function M.setup(opts)
  opts = opts or {}
  local url = (opts.server or M.server):gsub('/+$', '')
  if not (url:match('^https://[^/]+') or url:match('^http://127%.0%.0%.1:%d+$') or url:match('^http://localhost:%d+$'))
      or url:find('[@?#%s]') then error('Use HTTPS or loopback HTTP for GigaLean') end
  M.server = url
  M.telescope = opts.telescope ~= false
  if opts.prefer_mathlib ~= nil then M.prefer_mathlib = opts.prefer_mathlib end
  if opts.exclude_private ~= nil then M.exclude_private = opts.exclude_private end
  if opts.sorry_free ~= nil then M.sorry_free = opts.sorry_free end
  if opts.lean_version ~= nil then M.lean_version = opts.lean_version end
  if opts.api_key ~= nil then M.api_key = opts.api_key end
end

local routes = {
  theorem = {'typesearch', 'hits'},
  type = {'typesearch', 'hits'},
  paper = {'papers', 'papers'},
  missing = {'leaderboard', 'entries'},
}

local core_repos = {
  ['leanprover-community/mathlib4'] = true,
  ['mathlib4'] = true,
  ['leanprover/lean4'] = true,
  ['leanprover-community/batteries'] = true,
  ['leanprover-community/aesop'] = true,
  ['leanprover-community/quote4'] = true,
  ['leanprover-community/importgraph'] = true,
  ['leanprover-community/proofwidgets4'] = true,
}

local function is_mathlib_core(item)
  if type(item.is_mathlib_core) == 'boolean' then return item.is_mathlib_core end
  local r = (item.repo or ''):lower()
  if core_repos[r] then return true end
  return r:match('/mathlib4$') ~= nil or r:match('/lean4$') ~= nil or r:match('/batteries$') ~= nil
end

local function detect_lean_version()
  local dir = vim.fn.getcwd()
  for _ = 1, 6 do
    local tc = dir .. '/lean-toolchain'
    if vim.fn.filereadable(tc) == 1 then
      local lines = vim.fn.readfile(tc, '', 1)
      local raw = (lines[1] or ''):gsub('^%s+', ''):gsub('%s+$', '')
      local v = raw:match(':v(.+)$') or raw:match(':(.+)$') or raw
      v = v:gsub('^v', '')
      if v ~= '' then return v end
      return nil
    end
    local parent = vim.fn.fnamemodify(dir, ':h')
    if parent == dir then break end
    dir = parent
  end
  return nil
end

local function pinned(item)
  local url = item.url or ''
  local sha = url:match('^https://github%.com/[%w._%-]+/[%w._%-]+/blob/(%x+)')
      or url:match('^https://github%.com/[%w._%-]+/[%w._%-]+/tree/(%x+)')
  if sha and #sha == 40 and (not item.head_sha or item.head_sha == sha) and not url:find('/%.%./') then return url end
end

local function append_auth(args)
  local key = M.api_key or vim.env.GIGALEAN_KEY
  if key and key ~= '' then
    table.insert(args, '-H')
    table.insert(args, 'X-GigaLean-Key: ' .. key)
  end
end

function M.query(mode, query, callback)
  local route = assert(routes[mode], 'Unknown GigaLean search')
  if mode == 'theorem' and query:match('^[%w_.]+$') then query = '"'..query..'"' end
  local args = {
    'curl', '-q', '-fsS', '--max-time', '30', '--get',
    '--data-urlencode', 'q='..query,
    '--data-urlencode', 'limit=25',
    '--data-urlencode', 'include_upstream=false',
  }
  if mode == 'theorem' or mode == 'type' then
    table.insert(args, '--data-urlencode'); table.insert(args, 'exclude_private='..(M.exclude_private and 'true' or 'false'))
    table.insert(args, '--data-urlencode'); table.insert(args, 'prefer_mathlib='..(M.prefer_mathlib and 'true' or 'false'))
    if M.sorry_free then
      table.insert(args, '--data-urlencode'); table.insert(args, 'sorry_free=true')
    end
    local lv = M.lean_version == 'auto' and detect_lean_version() or M.lean_version
    if lv and lv ~= '' then
      table.insert(args, '--data-urlencode'); table.insert(args, 'lean_version='..lv)
    end
  end
  append_auth(args)
  table.insert(args, '--url')
  table.insert(args, M.server..'/api/v1/'..route[1])

  return vim.system(args, {text=true}, vim.schedule_wrap(function(proc)
    local ok, body = pcall(vim.json.decode, proc.stdout or '')
    if proc.code ~= 0 then return callback(nil, proc.stderr or 'GigaLean transport failed') end
    if not ok or type(body) ~= 'table' or type(body[route[2]]) ~= 'table' then
      return callback(nil, 'Invalid GigaLean response')
    end
    callback(body[route[2]])
  end))
end

function M.translate(source, register, callback)
  if not source or source:gsub('%s+', '') == '' then
    return callback(nil, 'Select or enter Lean 4 code to translate')
  end
  local payload = vim.json.encode({ source = source, register = register or 'est' })
  local args = {
    'curl', '-q', '-fsS', '--max-time', '30',
    '-X', 'POST', '-H', 'Content-Type: application/json',
    '--data-raw', payload,
  }
  append_auth(args)
  table.insert(args, '--url')
  table.insert(args, M.server..'/api/v1/translate')
  return vim.system(args, {text=true}, vim.schedule_wrap(function(proc)
    local ok, body = pcall(vim.json.decode, proc.stdout or '')
    if proc.code ~= 0 then return callback(nil, proc.stderr or 'GigaLean translate failed') end
    if not ok or type(body) ~= 'table' then return callback(nil, 'Invalid GigaLean translate response') end
    local text = body.english or body.translation or vim.inspect(body)
    callback(text)
  end))
end

local function label(item)
  if item.paper_id then
    return item.paper_id..'  ·  '..item.repo
  end
  local tag = is_mathlib_core(item) and '[Mathlib/Core]' or '[External]'
  return tag..' '..item.name..'  ·  '..item.repo
end

local function open(item)
  local url = pinned(item)
  if not url then return vim.notify('No pinned source', vim.log.levels.WARN) end
  vim.ui.open(url)
end

function M.results(items)
  if #items == 0 then return vim.notify('GigaLean found no matches') end
  local ok, pickers = pcall(require, 'telescope.pickers')
  if not M.telescope or not ok then
    return vim.ui.select(items, {prompt='GigaLean · Open source', format_item=label}, function(item) if item then open(item) end end)
  end
  local actions = require('telescope.actions')
  pickers.new({}, {
    prompt_title='GigaLean', results_title='Indexed sources',
    finder=require('telescope.finders').new_table({results=items, entry_maker=function(item)
      return {value=item, ordinal=label(item), display=label(item)}
    end}),
    sorter=require('telescope.config').values.generic_sorter({}),
    previewer=require('telescope.previewers').new_buffer_previewer({title='Declaration', define_preview=function(self, entry)
      local item = entry.value
      local header = item.source_header or item.type_sig or (tostring(item.file_count)..' files')
      local scope = item.paper_id and '' or (is_mathlib_core(item) and 'Scope: Directly Callable (Mathlib / Core)\n' or 'Scope: External Reference\n')
      local body = label(item)..'\n'..scope..'\n'..header..'\n\n'..(item.doc or '')..'\n'..(pinned(item) or 'Unpinned')
      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, vim.split(body, '\n'))
    end}),
    attach_mappings=function(buf)
      actions.select_default:replace(function()
        local entry = require('telescope.actions.state').get_selected_entry()
        actions.close(buf)
        if entry then open(entry.value) end
      end)
      return true
    end,
  }):find()
end

function M.search(mode, initial)
  vim.ui.input({prompt='Send query to '..M.server..': ', default=initial or ''}, function(q)
    if not q or (q=='' and mode~='missing') then return end
    M.query(mode, q, function(items, err)
      if err then return vim.notify(err, vim.log.levels.ERROR) end
      M.results(items)
    end)
  end)
end

function M.translate_interactive(initial)
  local run = function(src)
    if not src or src == '' then return end
    M.translate(src, 'est', function(text, err)
      if err then return vim.notify(err, vim.log.levels.ERROR) end
      vim.cmd('new')
      local buf = vim.api.nvim_get_current_buf()
      vim.bo[buf].buftype = 'nofile'
      vim.bo[buf].bufhidden = 'wipe'
      vim.bo[buf].filetype = 'markdown'
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(tostring(text), '\n'))
    end)
  end
  if initial and initial ~= '' then
    return run(initial)
  end
  vim.ui.input({prompt='Lean 4 code to translate ('..M.server..'): '}, run)
end

return M
