local M = {
  server = 'https://api.gigalean.org',
  telescope = true,
  prefer_mathlib = true,
  prefer_cslib = 'auto',
  exclude_private = true,
  sorry_free = true,
  t0_only = false,
  include_compiled = true,
  deduplicate = true,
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
  if opts.prefer_cslib ~= nil then M.prefer_cslib = opts.prefer_cslib end
  if opts.exclude_private ~= nil then M.exclude_private = opts.exclude_private end
  if opts.sorry_free ~= nil then M.sorry_free = opts.sorry_free end
  if opts.t0_only ~= nil then M.t0_only = opts.t0_only end
  if opts.include_compiled ~= nil then M.include_compiled = opts.include_compiled end
  if opts.deduplicate ~= nil then M.deduplicate = opts.deduplicate end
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

local function is_cslib_core(item)
  if type(item.is_cslib_core) == 'boolean' then return item.is_cslib_core end
  local r = (item.repo or ''):lower()
  return r == 'leanprover/cslib' or r == 'cslib' or r:match('/cslib$') ~= nil
end

local function is_foundation_core(item)
  if type(item.is_foundation_core) == 'boolean' then return item.is_foundation_core end
  return is_mathlib_core(item) or is_cslib_core(item)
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

local function detect_has_cslib()
  local dir = vim.fn.getcwd()
  for _ = 1, 6 do
    local mf = dir .. '/lake-manifest.json'
    if vim.fn.filereadable(mf) == 1 then
      local content = table.concat(vim.fn.readfile(mf), '\n'):lower()
      if content:find('"cslib"', 1, true) or content:find('leanprover/cslib', 1, true) then
        return true
      end
      return false
    end
    local parent = vim.fn.fnamemodify(dir, ':h')
    if parent == dir then break end
    dir = parent
  end
  return false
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

local function resolve_prefer_cslib()
  if type(M.prefer_cslib) == 'boolean' then
    return M.prefer_cslib and 'true' or 'false'
  end
  local val = tostring(M.prefer_cslib or 'auto')
  if val == 'auto' and detect_has_cslib() then
    return 'true'
  end
  return val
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
    table.insert(args, '--data-urlencode'); table.insert(args, 'prefer_cslib='..resolve_prefer_cslib())
    table.insert(args, '--data-urlencode'); table.insert(args, 'sorry_free='..(M.sorry_free and 'true' or 'false'))
    table.insert(args, '--data-urlencode'); table.insert(args, 't0_only='..(M.t0_only and 'true' or 'false'))
    table.insert(args, '--data-urlencode'); table.insert(args, 'include_compiled='..(M.include_compiled and 'true' or 'false'))
    table.insert(args, '--data-urlencode'); table.insert(args, 'deduplicate='..(M.deduplicate and 'true' or 'false'))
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

function M.spec_audit(source, informal, callback)
  if not source or source:gsub('%s+', '') == '' then
    return callback(nil, 'Select or enter a Lean 4 statement to audit')
  end
  local obj = { source = source }
  if informal and informal:gsub('%s+', '') ~= '' then
    obj.informal_statement = informal
  end
  local payload = vim.json.encode(obj)
  local args = {
    'curl', '-q', '-fsS', '--max-time', '30',
    '-X', 'POST', '-H', 'Content-Type: application/json',
    '--data-raw', payload,
  }
  append_auth(args)
  table.insert(args, '--url')
  table.insert(args, M.server..'/api/v1/spec-audit')
  return vim.system(args, {text=true}, vim.schedule_wrap(function(proc)
    local ok, body = pcall(vim.json.decode, proc.stdout or '')
    if proc.code ~= 0 then return callback(nil, proc.stderr or 'GigaLean spec-audit failed') end
    if not ok or type(body) ~= 'table' then return callback(nil, 'Invalid GigaLean spec-audit response') end
    local lines = {
      '# GigaLean Statement Alignment Audit',
      '',
      '- **Alignment status:** `' .. tostring(body.alignment_status or 'unknown') .. '`',
    }
    if body.english_reading and body.english_reading ~= '' then
      table.insert(lines, '- **English reading:** ' .. tostring(body.english_reading))
    end
    table.insert(lines, '')
    table.insert(lines, '## Findings')
    local findings = type(body.findings) == 'table' and body.findings or {}
    if #findings == 0 then
      table.insert(lines, '- (no alignment flags)')
    else
      for _, f in ipairs(findings) do
        table.insert(lines, string.format('- [%s] `%s`: %s',
          tostring(f.severity or 'info'), tostring(f.code or 'flag'), tostring(f.message or '')))
      end
    end
    callback(table.concat(lines, '\n'))
  end))
end

local function scope_tag(item)
  if is_mathlib_core(item) then return '[Mathlib/Core]' end
  if is_cslib_core(item) then return '[CSLib]' end
  if is_foundation_core(item) then return '[Core]' end
  return '[External]'
end

local function label(item)
  if item.paper_id then
    return item.paper_id..'  ·  '..item.repo
  end
  local t0 = item.t0_verified == true and ' [T0]' or ''
  local dup = (type(item.duplicate_count) == 'number' and item.duplicate_count > 1)
      and (' (+' .. tostring(item.duplicate_count - 1) .. ')') or ''
  return scope_tag(item)..t0..' '..item.name..'  ·  '..item.repo..dup
end

local function open(item)
  local url = pinned(item)
  if not url then return vim.notify('No pinned source', vim.log.levels.WARN) end
  vim.ui.open(url)
end

local function open_scratch_markdown(text)
  vim.cmd('new')
  local buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].buftype = 'nofile'
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].filetype = 'markdown'
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(tostring(text), '\n'))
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
      local meta = {}
      if not item.paper_id then
        local scope = is_mathlib_core(item) and 'Directly Callable (Mathlib / Core)'
            or is_cslib_core(item) and 'Directly Callable (CSLib)'
            or is_foundation_core(item) and 'Directly Callable (Foundation Core)'
            or 'External Reference'
        table.insert(meta, 'Scope: '..scope)
        if item.t0_verified == true then
          table.insert(meta, 'Assurance: ✓ T0 Kernel Verified' .. (item.t0_receipt_url and (' ('..item.t0_receipt_url..')') or ''))
        elseif item.assurance_level and item.assurance_level ~= '' then
          table.insert(meta, 'Assurance: '..tostring(item.assurance_level))
        end
        if item.lean_toolchain and item.lean_toolchain ~= '' then
          table.insert(meta, 'Toolchain: '..tostring(item.lean_toolchain))
        end
        if type(item.duplicate_count) == 'number' and item.duplicate_count > 1 then
          table.insert(meta, 'Duplicates: canonical across '..tostring(item.duplicate_count)..' locations')
        end
      end
      local elab = (item.elaborated_type and item.elaborated_type ~= '' and item.elaborated_type ~= header)
          and ('\n\n-- Compiled .olean elaborated type:\n'..item.elaborated_type) or ''
      local body = label(item)..'\n'..table.concat(meta, '\n')..'\n\n'..header..elab..'\n\n'..(item.doc or '')..'\n'..(pinned(item) or 'Unpinned')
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
      open_scratch_markdown(text)
    end)
  end
  if initial and initial ~= '' then
    return run(initial)
  end
  vim.ui.input({prompt='Lean 4 code to translate ('..M.server..'): '}, run)
end

function M.spec_audit_interactive(initial)
  local run = function(src)
    if not src or src == '' then return end
    vim.ui.input({prompt='Optional informal statement (Enter to skip): '}, function(informal)
      M.spec_audit(src, informal, function(text, err)
        if err then return vim.notify(err, vim.log.levels.ERROR) end
        open_scratch_markdown(text)
      end)
    end)
  end
  if initial and initial ~= '' then
    return run(initial)
  end
  vim.ui.input({prompt='Lean 4 statement to spec-audit ('..M.server..'): '}, run)
end

return M
