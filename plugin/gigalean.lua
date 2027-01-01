for cmd, mode in pairs({Search='theorem',Type='type',Paper='paper',Missing='missing'}) do
  vim.api.nvim_create_user_command('GigaLean'..cmd,function(opts)
    local text=opts.args
    if opts.range>0 and text=='' then
      text=table.concat(vim.api.nvim_buf_get_lines(0,opts.line1-1,opts.line2,false),' ')
    end
    require('gigalean').search(mode,text)
  end,{nargs='*',range=true})
end

vim.api.nvim_create_user_command('GigaLeanTranslate',function(opts)
  local text=opts.args
  if opts.range>0 and text=='' then
    text=table.concat(vim.api.nvim_buf_get_lines(0,opts.line1-1,opts.line2,false),'\n')
  end
  require('gigalean').translate_interactive(text)
end,{nargs='*',range=true})

vim.api.nvim_create_user_command('GigaLeanSpecAudit',function(opts)
  local text=opts.args
  if opts.range>0 and text=='' then
    text=table.concat(vim.api.nvim_buf_get_lines(0,opts.line1-1,opts.line2,false),'\n')
  end
  require('gigalean').spec_audit_interactive(text)
end,{nargs='*',range=true})
