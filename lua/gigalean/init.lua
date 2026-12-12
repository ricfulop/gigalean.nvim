local M = { server = 'https://api.gigalean.org', telescope = true }

function M.setup(opts)
  opts = opts or {}
  local url = (opts.server or M.server):gsub('/+$', '')
  if not (url:match('^https://[^/]+') or url:match('^http://127%.0%.0%.1:%d+$') or url:match('^http://localhost:%d+$'))
      or url:find('[@?#%s]') then error('Use HTTPS or loopback HTTP for GigaLean') end
  M.server, M.telescope = url, opts.telescope ~= false
end

local routes = { theorem={'typesearch','hits'}, type={'typesearch','hits'}, paper={'papers','papers'}, missing={'leaderboard','entries'} }
local function pinned(item)
  local url = item.url or ''
  local sha = url:match('^https://github%.com/[%w._%-]+/[%w._%-]+/blob/(%x+)')
      or url:match('^https://github%.com/[%w._%-]+/[%w._%-]+/tree/(%x+)')
  if sha and #sha == 40 and (not item.head_sha or item.head_sha == sha) and not url:find('/%.%./') then return url end
end

function M.query(mode, query, callback)
  local route = assert(routes[mode], 'Unknown GigaLean search')
  if mode == 'theorem' and query:match('^[%w_.]+$') then query = '"'..query..'"' end
  local args = {'curl','-q','-fsS','--max-time','30','--get','--data-urlencode','q='..query,
    '--data-urlencode','limit=25','--data-urlencode','include_upstream=false','--url',M.server..'/api/v1/'..route[1]}
  return vim.system(args, {text=true}, vim.schedule_wrap(function(proc)
    local ok, body = pcall(vim.json.decode,proc.stdout or '')
    if proc.code ~= 0 then return callback(nil,proc.stderr or 'GigaLean transport failed') end
    if not ok or type(body) ~= 'table' or type(body[route[2]]) ~= 'table' then
      return callback(nil,'Invalid GigaLean response')
    end
    callback(body[route[2]])
  end))
end

local function label(item)
  return (item.name or item.paper_id)..'  ·  '..item.repo
end

local function open(item)
  local url = pinned(item)
  if not url then return vim.notify('No pinned source',vim.log.levels.WARN) end
  vim.ui.open(url)
end

function M.results(items)
  if #items == 0 then return vim.notify('GigaLean found no matches') end
  local ok, pickers = pcall(require,'telescope.pickers')
  if not M.telescope or not ok then
    return vim.ui.select(items,{prompt='GigaLean · Open source',format_item=label},function(item) if item then open(item) end end)
  end
  local actions = require('telescope.actions')
  pickers.new({},{
    prompt_title='GigaLean', results_title='Indexed sources',
    finder=require('telescope.finders').new_table({results=items,entry_maker=function(item)
      return {value=item,ordinal=label(item),display=label(item)}
    end}),
    sorter=require('telescope.config').values.generic_sorter({}),
    previewer=require('telescope.previewers').new_buffer_previewer({title='Declaration',define_preview=function(self,entry)
      local item=entry.value
      local body=label(item)..'\n\n'..(item.type_sig or tostring(item.file_count)..' files')..'\n\n'..(item.doc or '')..'\n'..(pinned(item) or 'Unpinned')
      vim.api.nvim_buf_set_lines(self.state.bufnr,0,-1,false,vim.split(body,'\n'))
    end}),
    attach_mappings=function(buf)
      actions.select_default:replace(function()
        local entry=require('telescope.actions.state').get_selected_entry()
        actions.close(buf)
        if entry then open(entry.value) end
      end)
      return true
    end,
  }):find()
end

function M.search(mode, initial)
  vim.ui.input({prompt='Send query to '..M.server..': ',default=initial or ''},function(q)
    if not q or (q=='' and mode~='missing') then return end
    M.query(mode,q,function(items,err)
      if err then return vim.notify(err,vim.log.levels.ERROR) end
      M.results(items)
    end)
  end)
end
return M
